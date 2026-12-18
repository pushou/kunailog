#!/bin/bash
# Filtrage d'événements kunai
# Usage: ./scripts/filter_events.sh <fichier.parquet> -e <ids> [-s]

set -e

if [ $# -lt 3 ]; then
    echo "Usage: $0 <fichier.parquet> -e <ids> [-s]"
    echo "Options:"
    echo "  -e, --events <ids>   IDs des événements à filtrer (ex: 1,5,6)"
    echo "  -s, --save           sauvegarder le résultat dans un parquet"
    exit 1
fi

nu scripts/kunai_filter_events.nu "$@"
