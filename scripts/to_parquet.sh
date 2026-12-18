#!/bin/bash
# Conversion d'un fichier kunai en parquet
# Usage: ./scripts/to_parquet.sh <fichier.gz|jsonl> [options]

set -e

if [ $# -lt 1 ]; then
    echo "Usage: $0 <fichier.gz|jsonl> [options]"
    echo "Options:"
    echo "  --infer-schema N   lignes d'inférence du schéma (défaut 200000)"
    echo "  --eager            conversion en mode eager (6x plus rapide, RAM++)"
    echo "  --noflat           ne pas aplatir data/info"
    echo "  --output FILE      nom du fichier parquet de sortie"
    exit 1
fi

nu scripts/kunai_to_parquet.nu "$@"
