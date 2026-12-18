# kunailog

Pipeline complet pour l'analyse de logs kunai (EDR événementiel) avec détection de compromission.

## Vue d'ensemble

`kunailog` est un outil d'analyse forensique pour les logs [kunai](https://github.com/kunai-project), un EDR (Endpoint Detection and Response)开源 qui capture les événements système en temps réel. Le projet combine :

- **Moteur de détection Rust** : Performance optimisée pour l'analyse de gros volumes de logs
- **Scripts Nushell** : Utilitaires pour la conversion, le filtrage et l'exploration
- **IOC MISP** : 488 105 indicateurs de compromission pour la détection de menaces connues

## Architecture

```
kunailog/
├── src/                      # Code Rust (moteur de détection)
│   ├── main.rs              # CLI principal
│   ├── engine.rs            # Moteur de détection (9 familles)
│   ├── load.rs              # Chargement des données (parquet, ndjson, gz)
│   ├── report.rs            # Génération des rapports (markdown, JSON, parquet)
│   ├── cfg.rs               # Configuration et règles
│   └── rules.rs             # Règles de détection
├── scripts/                  # Scripts Nushell utilitaires
│   ├── kunai_to_parquet.nu  # Conversion gz/jsonl → parquet
│   ├── kunai_filter_events.nu # Filtrage par type d'événement
│   ├── kunai_detect_compromise.nu # Détection (version Nushell)
│   ├── to_parquet.sh        # Wrapper bash pour conversion
│   ├── detect.sh            # Wrapper bash pour détection
│   └── filter_events.sh     # Wrapper bash pour filtrage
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
- **Nushell** 0.80+ (pour les scripts utilitaires)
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

### Pipeline complet

Le pipeline typique se compose de trois étapes :

#### 1. Conversion en Parquet

Convertir les logs kunai (`.gz` ou `.jsonl`) en format parquet pour des performances optimales :

```bash
# Avec le wrapper bash
./scripts/to_parquet.sh <fichier.gz|jsonl>

# Ou directement avec Nushell
nu scripts/kunai_to_parquet.nu <fichier.gz|jsonl>

# Options avancées
nu scripts/kunai_to_parquet.nu <fichier.gz> --infer-schema 500000 --eager
```

**Performance** : ~44s pour un fichier de 44 Mo (44 000 événements).

#### 2. Détection de compromission

Analyser les logs avec le moteur de détection :

```bash
# Avec le wrapper bash (utilise Rust si compilé, sinon Nushell)
./scripts/detect.sh <fichier.parquet> -I misp.iocs

# Version Rust (recommandée pour la performance)
./target/release/nukunai_rust -I misp.iocs <fichier.parquet>

# Version Nushell (compatible avec l'original)
nu scripts/kunai_detect_compromise.nu -I misp.iocs <fichier.parquet>
```

**Options principales** :
- `-f, --family <famille>` : Analyser une seule famille (execve, file_create, connect, send_data, dns_query, kill, bpf_prog_load, mmap_exec, prctl, ioc)
- `-n, --num <N>` : Nombre de lignes affichées par famille (défaut : 20)
- `-p, --profile <csv>` : Profils de configuration (dns, network, docker, elk, kube, all)
- `-I, --ioc <fichier>` : Fichier IOC MISP (JSONL)
- `-x, --explore` : Mode exploration interactive

**Performance** (avec `misp.iocs` de 88 Mo) :
- **Rust** : 7.4s pour un fichier de 18 Mo
- **Nushell** : 38.7s pour le même fichier

#### 3. Filtrage d'événements

Filtrer les événements par type pour l'exploration :

```bash
# Avec le wrapper bash
./scripts/filter_events.sh <fichier.parquet> -e 1,5,6 -s

# Ou directement avec Nushell
nu scripts/kunai_filter_events.nu <fichier.parquet> -e 1,5,6 -s
```

**Options** :
- `-e, --events <ids>` : IDs des événements à filtrer (ex: `1,5,6`)
- `-s, --save` : Sauvegarder le résultat dans un fichier parquet

### Exemple complet

```bash
# 1. Convertir un fichier kunai en parquet
./scripts/to_parquet.sh /path/to/kunai/events.log.gz

# 2. Analyser avec détection de compromission
./scripts/detect.sh events.log.parquet -I misp.iocs -f all

# 3. Explorer les événements suspects
./scripts/filter_events.sh events.log.parquet -e 1,5,6 -s
```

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

| Format d'entrée | Version | Temps | RAM |
|----------------|---------|-------|-----|
| .parquet (18 Mo) | Rust | 7.4s | ~500 Mo |
| .parquet (18 Mo) | Nushell | 38.7s | ~500 Mo |
| .gz (44 Mo) | Rust | 5m57s | 2.8 Go |
| .gz (44 Mo) | Nushell | 1m50s | ~500 Mo |

### Recommandations

1. **Toujours convertir en parquet** avant l'analyse (44s de conversion pour 5min de gain)
2. **Utiliser la version Rust** pour la détection (5x plus rapide avec parquet)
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

- **`src/main.rs`** : Point d'entrée CLI, gestion des arguments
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

La version Nushell n'est plus activement développée. La version Rust est la référence.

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

**Note** : Ce projet est un portage Rust du projet original [nukunai](https://github.com/pushou/nukunai), optimisé pour la performance et la scalabilité.