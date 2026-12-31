# Prépare Python 3.12 et plyvel pour les scripts du chapitre 13. À charger avec « source » depuis la racine du dépôt.
# Définit la fonction py ; sous macOS, sans la bibliothèque LevelDB de Homebrew, py utilise un conteneur Linux.
preparer_plyvel() { # $1 : dossier temporaire
  T_PLYVEL="$1"
  if [ "$(uname)" = Darwin ] && ! brew list leveldb >/dev/null 2>&1; then
    echo "LevelDB n'est pas installé avec Homebrew : plyvel est essayé dans un conteneur python:3.12."
    docker rm -f essai-plyvel >/dev/null 2>&1
    docker run -d --name essai-plyvel --platform linux/amd64 -v "$(pwd)":/depot:ro -v "$T_PLYVEL":"$T_PLYVEL" -w /depot python:3.12-slim sleep 3600 >/dev/null \
      && docker exec essai-plyvel pip install -q --root-user-action=ignore -r ch13-registre/requirements.txt
    py() { docker exec essai-plyvel python "$@"; }
    return
  fi
  local V="$T_PLYVEL/venv"
  if command -v brew >/dev/null 2>&1; then
    export CPPFLAGS="-I$(brew --prefix)/include -fno-rtti" LDFLAGS="-L$(brew --prefix)/lib"
  fi
  if command -v uv >/dev/null 2>&1; then
    uv venv -q -p 3.12 "$V" && uv pip install -q --no-cache -p "$V/bin/python" -r ch13-registre/requirements.txt
  else
    python3.12 -m venv "$V" && "$V/bin/pip" install -q --no-cache-dir -r ch13-registre/requirements.txt
  fi
  PY_PLYVEL="$V/bin/python"
  py() { "$PY_PLYVEL" "$@"; }
}
terminer_plyvel() { docker rm -f essai-plyvel >/dev/null 2>&1; true; }
