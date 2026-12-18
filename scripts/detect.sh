#!/bin/bash
# Détection de compromission kunai
# Usage: ./scripts/detect.sh <fichier.parquet> [options]

set -e

if [ $# -lt 1 ]; then
    echo "Usage: $0 <fichier.parquet> [options]"
    echo "Options:"
    echo "  -f, --family <famille>   all (défaut) ou une seule famille"
    echo "  -n, --num <N>            lignes affichées par famille (défaut 20)"
    echo "  -p, --profile <csv>      fonctions local_cfg actives (défaut all)"
    echo "  -I, --ioc <fichier>      IOC MISP (JSONL) pour la famille ioc"
    echo "  -x, --explore            affichage dataframe"
    exit 1
fi

# Utiliser la version Rust si disponible, sinon Nushell
if [ -f "./target/release/nukunai_rust" ]; then
    ./target/release/nukunai_rust "$@"
else
    echo "Version Rust non compilée, utilisation de Nushell..."
    nu scripts/kunai_detect_compromise.nu "$@"
fi
