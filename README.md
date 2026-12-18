# kunailog

Pipeline complet pour l'analyse de logs kunai (EDR événementiel) avec détection de compromission.

## Architecture

- **Rust** : Moteur de détection principal (performance optimisée)
- **Nushell** : Scripts utilitaires pour la conversion et le filtrage
- **IOC MISP** : Indicateurs de compromission pour la détection

## Structure

```
kunailog/
├── src/                 # Code Rust (moteur de détection)
├── scripts/             # Scripts Nushell (conversion, filtrage)
├── tests/               # Tests de parité et validation
├── thrift/              # Décodeur Thrift Compact
├── nukunai/             # Sous-repo (version Nushell historique)
├── misp.iocs           # IOC MISP (88 Mo, 488 105 IOC)
└── Cargo.toml          # Dépendances Rust
```

## Installation

```bash
# Cloner le repo avec les sous-modules
git clone --recursive <url-du-repo>
cd kunailog

# Compiler la version Rust
cargo build --release

# Les scripts Nushell sont dans scripts/
```

## Utilisation

### 1. Conversion en Parquet

```bash
# Conversion d'un fichier .gz ou .jsonl en parquet
nu scripts/kunai_to_parquet.nu <fichier.gz|jsonl>
```

### 2. Détection de compromission

```bash
# Détection avec IOC MISP (version Rust - rapide)
./target/release/nukunai_rust -I misp.iocs <fichier.parquet>

# Détection avec IOC MISP (version Nushell - compatible)
nu scripts/kunai_detect_compromise.nu -I misp.iocs <fichier.parquet>
```

### 3. Filtrage d'événements

```bash
# Filtrer les événements par type
nu scripts/kunai_filter_events.nu <fichier.parquet> -e 1,5,6
```

## Performance

Avec le fichier `misp.iocs` (88 Mo, 488 105 IOC) :

| Format | Version | Temps | RAM |
|--------|---------|-------|-----|
| .parquet | Rust | 7.4s | ~500 Mo |
| .parquet | Nushell | 38.7s | ~500 Mo |
| .gz | Rust | 5m57s | 2.8 Go |
| .gz | Nushell | 1m50s | ~500 Mo |

**Recommandation** : Utiliser le format parquet avec la version Rust pour de meilleures performances.

## IOC MISP

Le fichier `misp.iocs` contient 488 105 indicateurs de compromission récupérés depuis :
- Instance MISP personnelle (your-misp-instance.fr)
- Feed ANSSI (misp.cert.ssi.gouv.fr)

Types d'IOC :
- domain : 278 921
- ip-dst : 191 204
- sha256 : 8 906
- md5 : 4 238
- hostname : 2 719
- sha1 : 2 117

## Développement

```bash
# Compiler
cargo build --release

# Tester
cargo test

# Vérifier la parité avec la version Nushell
python3 tests/gen_parite_rust_nu.py
```

## Licence

MIT

## Auteur

pouchou
