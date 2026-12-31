#!/usr/bin/env bash
# Exécute les exemples de la section 8.4 et les exercices 8.1 à 8.3 et 8.5 ; résultats dans resultats_chapitre8.txt.
# L'étude de cas de la section 8.5 (figures 8.13 et 8.14) se vérifie avec verif_chapitre8_etude_de_cas.sh.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre8.sh
cd "$(dirname "$0")/.." || exit 1
OUT="$(pwd)/verification/resultats_chapitre8.txt"
for p in python3.14 python3.13 python3.12; do command -v "$p" >/dev/null && PY=$p && break; done
[ -n "$PY" ] || { echo "Python 3.12 à 3.14 introuvable."; exit 1; }
cd ch08-chroma && $PY -m venv .venv && source .venv/bin/activate && pip install -q -r requirements.txt || exit 1
{
  echo "# Chapitre 8 : Chroma ; $(date)"; uname -a
  pip list 2>/dev/null | grep -iE '^(chromadb|sentence-transformers|transformers|torch|onnxruntime|numpy|requests) '
  python -c "import chromadb; print(chromadb.__version__)"
  python ../verification/verif_chapitre8.py
  echo "--- Exercice 8.5"
  python exercice_8_5.py
  echo "== Fin du chapitre 8"
} 2>&1 | tee "$OUT"
