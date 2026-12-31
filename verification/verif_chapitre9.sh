#!/usr/bin/env bash
# Installe HBase comme à la section 9.3, dans un dossier neuf (ch09-hbase/essai), puis lance verifier_chapitre9.sh.
# Résultats dans verification/resultats_chapitre9.txt.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre9.sh
cd "$(dirname "$0")/.." || exit 1
RACINE="$(pwd)"; V=2.6.7
# JDK 17 : JAVA_HOME s'il est défini, sinon une installation existante, sinon une copie locale de Temurin 17.
est17() { [ -x "$1/bin/javac" ] && "$1/bin/java" -version 2>&1 | grep -q '"17[."]'; }
mkdir -p "$RACINE/ch09-hbase/essai"
LOCAL="$RACINE/ch09-hbase/essai/jdk17"
if [ "$(uname)" = Darwin ]; then SE=mac; SUFFIXE=/Contents/Home; else SE=linux; SUFFIXE=; fi
case "$(uname -m)" in arm64|aarch64) ARCHI=aarch64 ;; *) ARCHI=x64 ;; esac
JH=
for c in "$JAVA_HOME" "$(brew --prefix openjdk@17 2>/dev/null)/libexec/openjdk.jdk/Contents/Home" \
         "$(/usr/libexec/java_home -v 17 2>/dev/null)" /usr/lib/jvm/java-17-openjdk-* "$LOCAL$SUFFIXE"; do
  est17 "$c" && JH="$c" && break
done
if [ -z "$JH" ]; then
  echo "Aucun JDK 17 trouvé : téléchargement de Temurin 17 dans ch09-hbase/essai (environ 180 Mo)."
  mkdir -p "$LOCAL"
  curl -fL -o "$LOCAL.tar.gz" "https://api.adoptium.net/v3/binary/latest/17/ga/$SE/$ARCHI/jdk/hotspot/normal/eclipse" \
    && tar xzf "$LOCAL.tar.gz" -C "$LOCAL" --strip-components 1 || { echo "Téléchargement du JDK impossible."; exit 1; }
  JH="$LOCAL$SUFFIXE"
  est17 "$JH" || { echo "Le JDK téléchargé ne fonctionne pas."; exit 1; }
fi
export JAVA_HOME="$JH"; echo "JAVA_HOME=$JAVA_HOME"
for port in 2181 16000 16010 16020 16030; do
  if lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Le port $port est occupé par :"; lsof -nP -iTCP:$port -sTCP:LISTEN
    echo "Arrêtez ce programme, puis relancez ce script."; exit 1
  fi
done
mkdir -p ch09-hbase/essai && cd ch09-hbase/essai || exit 1
if [ ! -x hbase-$V/bin/hbase ]; then
  curl -fO https://dlcdn.apache.org/hbase/$V/hbase-$V-bin.tar.gz || { echo "Téléchargement impossible."; exit 1; }
  tar xzf hbase-$V-bin.tar.gz || exit 1
fi
cd hbase-$V || exit 1
cp "$RACINE/ch09-hbase/verifier_chapitre9.sh" .
export SORTIE="$RACINE/verification/resultats_chapitre9.txt"
bash verifier_chapitre9.sh
