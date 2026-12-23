#!/usr/bin/env bash
# Exécute les exemples de la section 8.4 et les exercices 8.1 à 8.3 et 8.5 ; résultats dans resultats_chapitre8.txt.
# Les programmes de la section 8.5 (figure_8_13.py et figure_8_14.py) se lancent à part.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre8.sh
cd "$(dirname "$0")/.."
OUT="$(pwd)/verification/resultats_chapitre8.txt"
for p in python3.14 python3.13 python3.12; do command -v "$p" >/dev/null && PY=$p && break; done
[ -n "$PY" ] || { echo "Python 3.12 à 3.14 introuvable."; exit 1; }
cd ch08-chroma && $PY -m venv .venv && source .venv/bin/activate && pip install -q -r requirements.txt || exit 1
python ../verification/verif_chapitre8.py 2>&1 | tee "$OUT"
echo "--- Exercice 8.5" | tee -a "$OUT"
python exercice_8_5.py 2>&1 | tee -a "$OUT"
