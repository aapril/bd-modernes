#!/usr/bin/env bash
# Exécute l'étude de cas de la section 8.5 ; résultats dans resultats_chapitre8_etude_de_cas.txt.
# Les programmes des figures 8.13 et 8.14 sont lancés sans modification. Par défaut, comme pour l'essai
# de cinq minutes décrit dans le livre, le modèle utilise le processeur graphique et 512 jetons par description.
# Avec COMPLET=1, la figure 8.13 s'exécute exactement comme imprimée, sur le processeur central (beaucoup plus long).
# Usage : après verif_chapitre8.sh : ./verif_chapitre8_etude_de_cas.sh
cd "$(dirname "$0")/.." || exit 1
OUT="$(pwd)/verification/resultats_chapitre8_etude_de_cas.txt"
cd ch08-chroma || exit 1
[ -d .venv ] || { echo "Lancez d'abord verif_chapitre8.sh."; exit 1; }
source .venv/bin/activate
if [ -e vectordb ]; then
  mv vectordb "vectordb_ancien_$(date +%Y%m%d%H%M%S)" && echo "Un dossier vectordb existait ; il a été renommé."
fi
{
  echo "# Chapitre 8, étude de cas ; $(date)"
  python ../verification/verif_chapitre8_etude_de_cas.py
  echo "== Fin de l'étude de cas"
} 2>&1 | tee "$OUT"
