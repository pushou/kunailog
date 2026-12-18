# kunailog

Pipeline complet pour l'analyse de logs kunai (EDR événementiel) avec détection de compromission.

## Vue d'ensemble

`kunailog` est un outil d'analyse forensique pour les logs [kunai](https://github.com/kunai-project), un EDR (Endpoint Detection and Response) qui capture les événements système en temps réel. Le projet combine :

- **Moteur Rust** : Conversion, filtrage et détection optimisés pour la performance
- **Visualisation Nushell** : Exploration interactive des données
- **IOC MISP** : 488 105 indicateurs de compromission pour la détection de menaces connues

## Architecture

```
kunailog/
├── src/                      # Code Rust (moteur principal)
│   ├── main.rs              # CLI principal (to-parquet, filter-events, scan)
│   ├── engine.rs            # Moteur de détection (9 familles)
│   ├── load.rs              # Chargement des données (parquet, ndjson, gz)
│   ├── report.rs            # Génération des rapports (markdown, JSON, parquet)
│   ├── cfg.rs               # Configuration et règles
│   └── rules.rs             # Règles de détection
├── scripts/                  # Scripts Nushell (visualisation uniquement)
│   ├── kunai_detect_compromise.nu # Détection (version Nushell historique)
│   └── kunai_filter_events.nu     # Filtrage (version Nushell historique)
├── tests/                    # Tests de parité et validation
├── thrift/                   # Décodeur Thrift Compact (format kunai)
├── nukunai/                  # Sous-repo (version Nushell historique)
├── misp.iocs                # IOC MISP (88 Mo, 488 105 IOC)
├── Cargo.toml               # Dépendances Rust
└── README.md                # Ce fichier
```

## Installation

### Prérequis

- **Rust** 1.70+ (pour compiler le moteur)
- **Nushell** 0.80+ (pour la visualisation)
- **Python 3.8+** (pour les tests de parité)

### Cloner le repository

```bash
git clone https://github.com/pushou/kunailog.git
cd kunailog
```

### Compiler le moteur Rust

```bash
cargo build --release
```

Le binaire sera disponible dans `target/release/nukunai_rust`.

## Utilisation

### Pipeline complet avec Rust

Le pipeline complet s'effectue entièrement avec le moteur Rust :

#### 1. Conversion en Parquet

Convertir les logs kunai (`.gz` ou `.jsonl`) en format parquet :

```bash
./target/release/nukunai_rust to-parquet <fichier.gz|jsonl>
```

**Options** :
- `--infer-schema <N>` : Lignes d'inférence du schéma (défaut : 200000)
- `--noflat` : Ne pas aplatir data/info
- `-o, --output <fichier>` : Nom du parquet de sortie

**Exemple** :
```bash
./target/release/nukunai_rust to-parquet events.log.gz
# Sortie : events.log.parquet
```

#### 2. Filtrage d'événements

Filtrer les événements par type pour l'analyse :

```bash
./target/release/nukunai_rust filter-events <fichier.parquet> -e <ids> -s
```

**Options** :
- `-e, --events <ids>` : Liste CSV d'event_id à conserver (ex: `1,5,6`)
- `-s, --save` : Sauvegarder le résultat dans un parquet (nom : `<stem>_<ids>.parquet`)
- `--infer-schema <N>` : Lignes d'inférence du schéma

**Exemple** :
```bash
# Filtrer les événements 1, 5, 6 et sauvegarder
./target/release/nukunai_rust filter-events events.log.parquet -e 1,5,6 -s
# Sortie : events_1,5,6.parquet
```

#### 3. Détection de compromission

Analyser les logs avec le moteur de détection :

```bash
./target/release/nukunai_rust -I misp.iocs <fichier.parquet>
```

**Options principales** :
- `-f, --family <famille>` : Analyser une seule famille (execve, file_create, connect, send_data, dns_query, kill, bpf_prog_load, mmap_exec, prctl, ioc)
- `-n, --num <N>` : Nombre de lignes affichées par famille (défaut : 20)
- `-p, --profile <csv>` : Profils de configuration (dns, network, docker, elk, kube, all)
- `-I, --ioc <fichier>` : Fichier IOC MISP (JSONL)
- `-x, --explore` : Mode exploration interactive

**Exemple** :
```bash
# Détection complète avec IOC MISP
./target/release/nukunai_rust -I misp.iocs events.log.parquet

# Détection d'une seule famille
./target/release/nukunai_rust -f connect -I misp.iocs events.log.parquet
```

### Visualisation avec Nushell

Pour explorer les données de manière interactive :

```bash
# Explorer un fichier parquet
nu -c "polars open events.log.parquet | polars explore"

# Explorer les résultats d'une détection
nu -c "polars open scanresult20261218_102049/detections_connect.parquet | polars explore"
```

### Exemple complet : Pipeline de bout en bout

```bash
# 1. Convertir un fichier kunai en parquet
./target/release/nukunai_rust to-parquet /path/to/kunai/events.log.gz
# → events.log.parquet (18 Mo)

# 2. Filtrer les événements réseau (connect=1, send_data=5)
./target/release/nukunai_rust filter-events events.log.parquet -e 1,5 -s
# → events_1,5.parquet

# 3. Analyser avec détection de compromission
./target/release/nukunai_rust -I misp.iocs events_1,5.parquet
# → scanresult20261218_103045/
#   ├── kunai_connect34_send_data29.md
#   ├── kunai_connect34_send_data29.json
#   ├── detections_connect.parquet
#   └── detections_send_data.parquet

# 4. Explorer les résultats
nu -c "polars open scanresult20261218_103045/detections_connect.parquet | polars explore"
```

**Performance** (avec `misp.iocs` de 88 Mo) :
- **Conversion** : ~44s pour un fichier de 44 Mo
- **Filtrage** : <1s
- **Détection** : 7.4s pour un fichier de 18 Mo

## Familles de détection

Le moteur détecte 9 familles de compromission :

1. **execve** : Exécution de processus suspects
2. **file_create** : Création de fichiers dans des répertoires temporaires
3. **connect** : Connexions réseau sortantes vers des destinations suspectes
4. **send_data** : Exfiltration de données vers des destinations externes
5. **dns_query** : Requêtes DNS vers des domaines malveillants
6. **kill** : Envoi de signaux suspects entre processus
7. **bpf_prog_load** : Chargement de programmes BPF (eBPF) suspects
8. **mmap_exec** : Exécution de code depuis la mémoire
9. **prctl** : Modifications de propriétés de processus (dumpable, no_new_privs)
10. **ioc** : Correspondance avec les IOC MISP (hash, IP, domain)

## IOC MISP

Le fichier `misp.iocs` contient 488 105 indicateurs de compromission récupérés depuis :

- **Instance MISP personnelle** : `your-misp-instance.fr`
- **Feed ANSSI** : `misp.cert.ssi.gouv.fr`

### Répartition par type

| Type | Nombre |
|------|--------|
| domain | 278 921 |
| ip-dst | 191 204 |
| sha256 | 8 906 |
| md5 | 4 238 |
| hostname | 2 719 |
| sha1 | 2 117 |

### Mise à jour des IOC

Pour mettre à jour les IOC depuis MISP :

```bash
# Utiliser l'outil pykunai
misp-to-kunai -c /path/to/config.toml -l 2000 --all -o misp.iocs
```

## Performance

### Comparaison des versions

Avec le fichier `misp.iocs` (88 Mo, 488 105 IOC) :

| Opération | Version | Temps | RAM |
|-----------|---------|-------|-----|
| Conversion .gz → .parquet | Rust | 44s | ~500 Mo |
| Filtrage | Rust | <1s | ~500 Mo |
| Détection (.parquet) | Rust | 7.4s | ~500 Mo |
| Détection (.gz) | Rust | 5m57s | 2.8 Go |

### Recommandations

1. **Toujours convertir en parquet** avant l'analyse (44s de conversion pour 5min de gain)
2. **Filtrer les événements** avant la détection pour réduire le volume à analyser
3. **Limiter le nombre de familles** analysées avec `-f` pour des analyses ciblées

## Développement

### Compiler et tester

```bash
# Compiler
cargo build --release

# Lancer les tests
cargo test

# Vérifier la parité avec la version Nushell
python3 tests/gen_parite_rust_nu.py
```

### Structure du code

- **`src/main.rs`** : Point d'entrée CLI, gestion des arguments (to-parquet, filter-events, scan)
- **`src/engine.rs`** : Moteur de détection, implémentation des 9 familles
- **`src/load.rs`** : Chargement des données (parquet, ndjson, gz)
- **`src/report.rs`** : Génération des rapports (markdown, JSON, parquet)
- **`src/cfg.rs`** : Configuration, règles, allowlists
- **`src/rules.rs`** : Règles de détection par famille

### Tests de parité

Le projet inclut des tests pour vérifier la parité entre la version Rust et la version Nushell :

```bash
# Générer le contrat de parité
python3 tests/gen_parite_rust_nu.py

# Vérifier la parité
python3 tests/check_parite_rust_nu.py
```

## Sous-repo nukunai

Le répertoire `nukunai/` contient la version Nushell historique du projet, conservée pour :

- **Référence** : Comparaison avec la version Rust
- **Compatibilité** : Scripts existants qui dépendent de la version Nushell
- **Développement** : Tests de parité et validation

La version Nushell n'est plus activement développée. La version Rust est la référence pour toutes les opérations (conversion, filtrage, détection).

## Licence

MIT

## Auteur

**pouchou**

## Remerciements

- [kunai-project](https://github.com/kunai-project) pour l'EDR kunai
- [MISP](https://www.misp-project.org/) pour la plateforme de partage de menaces
- [ANSSI](https://www.ssi.gouv.fr/) pour le feed de menaces
- [Nushell](https://www.nushell.sh/) pour le shell scriptant
- [Polars](https://www.pola.rs/) pour la bibliothèque de dataframes

---

**Note** : Ce projet est un portage Rust du projet original [nukunai](https://github.com/pushou/nukunai), optimisé pour la performance et la scalabilité. Toutes les opérations (conversion, filtrage, détection) sont effectuées par le moteur Rust. Nushell n'est utilisé que pour la visualisation interactive des résultats.