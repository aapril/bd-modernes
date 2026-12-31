#!/usr/bin/env bash
# « Les bases de données modernes » : vérifie les commandes des travaux pratiques
# du chapitre 13. Usage, depuis la racine du dépôt : bash verification/verif_chapitre13_tp.sh
# Les TP (ch13-registre/tp-*) sont copiés dans un dossier temporaire. Le script refuse de toucher
# à un conteneur qui existait avant lui et ne supprime que ce qu'il a créé.
# SANS_DOCKER=1 : ne vérifie que les outils LevelDB.
cd "$(dirname "$0")/.." || exit 1
export COMPOSE_PROGRESS=quiet
[ -f ch13-registre/compose.yaml ] || { echo "Dépôt bd-modernes introuvable."; exit 1; }
OUT="$(pwd)/verification/resultats_chapitre13_tp.txt"
exec > >(tee "$OUT") 2>&1
echo "# TP du chapitre 13 ; $(date)"; echo "# $(uname -a)"

ECHECS=0; CREE_C=0; CREE_B=0; GRAPPE=0
ok()    { echo "  OK    $1"; }
echec() { echo "  ÉCHEC $1"; ECHECS=$((ECHECS+1)); }
bloc()  { echo; echo "== $1"; }
TMP=$(mktemp -d /tmp/verif13tp.XXXXXX) || exit 1
# Nom de projet par défaut (« docker »), comme dans le livre : bin/setup relance lui-même docker compose.
COMPOSE() { docker compose -f "$TMP/tp-couchdb/docker/docker-compose-cluster.yml" "$@"; }
menage() {
  [ $CREE_C = 1 ] && docker rm -f -v couchdb >/dev/null 2>&1
  [ $CREE_B = 1 ] && docker rm -f -v couchdb-banc >/dev/null 2>&1
  [ $GRAPPE = 1 ] && COMPOSE down -v >/dev/null 2>&1
  chmod -R u+w "$TMP" 2>/dev/null; rm -rf "$TMP"
}
trap menage EXIT

if [ -z "$SANS_DOCKER" ]; then
  docker info >/dev/null 2>&1 || { echo "Docker n'est pas démarré."; exit 1; }
  docker --version
  for n in couchdb couchdb-banc couchdb-na-1 couchdb-na-2 couchdb-eu-1 couchdb-ap-1; do
    docker container inspect "$n" >/dev/null 2>&1 && { echo "Le conteneur $n existe déjà ; le script s'arrête sans y toucher."; exit 1; }
  done
  for v in docker_couchdb_na1 docker_couchdb_na2 docker_couchdb_eu1 docker_couchdb_ap1; do
    docker volume inspect "$v" >/dev/null 2>&1 && { echo "Le volume $v existe déjà ; le script s'arrête sans y toucher."; exit 1; }
  done
fi

cp -R ch13-registre/tp-leveldb ch13-registre/tp-couchdb "$TMP/" || exit 1
mkdir -p "$TMP/donnees" && unzip -oq ch13-registre/donnees/olist.zip -d "$TMP/donnees" || exit 1
rm -rf "$TMP"/tp-leveldb/leveldb-stores/*/* "$TMP"/tp-leveldb/snapshots/node*
touch "$TMP"/tp-leveldb/leveldb-stores/node1/.gitkeep
echo "dépôt $(git rev-parse --short HEAD)"

# Go local s'il est installé, sinon compilation dans un conteneur golang pour ce système.
if command -v go >/dev/null 2>&1; then
  go version
  compiler() { (cd "$TMP/$1" && GOFLAGS=-mod=mod go build -o "$2" "$3"); }
else
  [ -n "$SANS_DOCKER" ] && { echo "Go est requis avec SANS_DOCKER."; exit 1; }
  OS=$(uname -s | tr '[:upper:]' '[:lower:]'); ARCH=$(uname -m); [ "$ARCH" = x86_64 ] && ARCH=amd64; [ "$ARCH" = aarch64 ] && ARCH=arm64
  echo "Go absent : compilation dans golang:1.22 pour $OS/$ARCH"
  compiler() { docker run --rm -v "$TMP":/src -w "/src/$1" -e GOOS=$OS -e GOARCH=$ARCH -e CGO_ENABLED=0 -e GOFLAGS=-mod=mod -e GOPATH=/src/gopath golang:1.22 go build -o "$2" "$3"; }
fi

attendre() { for i in $(seq 1 60); do curl -sf "$1" >/dev/null 2>&1 && return 0; sleep 2; done; return 1; }

if [ -z "$SANS_DOCKER" ]; then
  bloc "Section 13.6 : serveur démarré avec docker run"
  if docker run -d --name couchdb -p 127.0.0.1:5984:5984 \
       -e COUCHDB_USER=admin -e COUCHDB_PASSWORD=MotDePasse123 couchdb:3 >/dev/null; then
    CREE_C=1; C=http://admin:MotDePasse123@localhost:5984
    if attendre "$C/"; then R=$(curl -s "$C/"); echo "$R"
      echo "$R" | grep -q '"version":"3.5' && ok "CouchDB répond (3.5.x)" || echec "version inattendue"
    else echec "CouchDB ne répond pas"; fi
    docker port couchdb | grep -q '0\.0\.0\.0' && echec "port publié sur toutes les interfaces" || ok "port limité à 127.0.0.1"
    docker rm -f -v couchdb >/dev/null && { ok "docker rm -f -v couchdb"; CREE_C=0; } || echec "suppression du conteneur"
  else echec "docker run (le port 5984 est-il libre ?)"; CREE_C=1; fi
fi

bloc "TP LevelDB : compilation"
for o in setup loader query replicator compare; do
  compiler tp-leveldb "bin/$o" "./cmd/$o" && ok "bin/$o" || echec "compilation de $o"
done
# Mission 0.3 complétée ici comme le ferait un étudiant.
python3 -I - "$TMP/tp-leveldb/missions/mission_0_3.go" <<'PY'
import sys
f=sys.argv[1]; s=open(f,encoding='utf-8').read(); a='// Ligne 1: créer la clé'
assert a in s
s=s.replace(a,'key := fmt.Sprintf("order:%05d", i)\n        entries[key] = map[string]interface{}{"order_id": key, "amount": 100.0 + float64(i)}')
open(f,'w',encoding='utf-8').write(s)
PY
compiler tp-leveldb bin/mission_0_3 missions/mission_0_3.go || echec "compilation de la mission 0.3"
compiler tp-leveldb bin/modifier missions/mission_0_4_modify.go || echec "compilation de la mission 0.4"
cd "$TMP/tp-leveldb" || exit 1

bloc "Mission 0.1 : fichiers après l'initialisation"
./bin/setup >/dev/null 2>&1; ls leveldb-stores/node1
[ "$(ls leveldb-stores/node1 | tr '\n' ' ')" = "000001.log CURRENT LOCK LOG MANIFEST-000000 " ] && ok "liste conforme au livre" || echec "liste différente de celle du livre"

bloc "Mission 0.4 : copie, modification, restauration"
./bin/mission_0_3 >/dev/null 2>&1 || echec "mission 0.3"
./bin/loader -csv ../donnees -limit 1000 >/dev/null 2>&1 || echec "chargement"
AVANT=$(./bin/query -count 2>&1); echo "$AVANT"
ls leveldb-stores/node1/*.ldb >/dev/null 2>&1 && ok "fichiers .ldb présents après le chargement" || echec "aucun fichier .ldb"
./bin/setup -snapshot node1 >/dev/null 2>&1
S=$(ls -d snapshots/node1_* 2>/dev/null | head -1)
[ -n "$S" ] && ok "copie $S" || echec "copie absente"
./bin/modifier >/dev/null 2>&1
./bin/query -get order:00001 2>&1 | grep -q 'MODIFIÉ' && ok "order:00001 modifiée" || echec "modification absente"
./bin/setup -restore "node1,$S" >/dev/null 2>&1
R=$(./bin/query -get order:00001 2>&1)
echo "$R" | grep -q '"amount": 101' && ok "order:00001 restaurée" || echec "restauration"
APRES=$(./bin/query -count 2>&1); echo "$APRES"
[ -n "$AVANT" ] && [ "$AVANT" = "$APRES" ] && ok "même nombre de documents" || echec "nombre de documents différent"

if [ -z "$SANS_DOCKER" ]; then
  bloc "Mission 1.4 : banc d'essai avec le serveur temporaire"
  if docker run -d --name couchdb-banc -p 127.0.0.1:5987:5984 \
      -e COUCHDB_USER=admin -e COUCHDB_PASSWORD=ecommerce2024 \
      couchdb:3 >/dev/null; then
    CREE_B=1; B=http://admin:ecommerce2024@localhost:5987
    attendre "$B/" || echec "couchdb-banc ne répond pas"
    ./bin/compare -dataset 5000 2>&1 | tee compare.txt
    grep -q 'Connexion CouchDB réussie' compare.txt && ok "connexion" || echec "connexion à CouchDB"
    N=$(curl -s "$B/benchmark_test" | grep -o '"doc_count":[0-9]*' | cut -d: -f2); echo "benchmark_test : ${N:-?} documents"
    [ "${N:-0}" -ge 5000 ] && ok "documents écrits dans CouchDB" || echec "moins de 5000 documents"
    curl -s "$B/benchmark_test/_index" | grep -q '"region"' && ok "index CouchDB sur region" || echec "index CouchDB absent"
  else echec "docker run couchdb-banc (le port 5987 est-il libre ?)"; CREE_B=1; fi
fi

bloc "TP LevelDB : arrêter et nettoyer"
./bin/setup -clean >/dev/null 2>&1; rm -rf snapshots/node1_*
[ ! -d leveldb-stores ] && ! ls -d snapshots/node1_* >/dev/null 2>&1 && ok "nœuds et copies supprimés" || echec "nettoyage LevelDB"
if [ $CREE_B = 1 ]; then docker rm -f -v couchdb-banc >/dev/null && { ok "docker rm -f -v couchdb-banc"; CREE_B=0; } || echec "suppression de couchdb-banc"; fi

if [ -z "$SANS_DOCKER" ]; then
  bloc "TP CouchDB : compilation"
  for o in setup loader monitor; do
    compiler tp-couchdb "bin/$o" "./cmd/$o" && ok "bin/$o" || echec "compilation de $o"
  done
  compiler tp-couchdb bin/scenario-a ./cmd/scenario_offline_equipA.go && ok "scenario-a" || echec "scenario-a"
  compiler tp-couchdb bin/scenario-b ./cmd/scenario_offline_equipB.go && ok "scenario-b" || echec "scenario-b"
  compiler tp-couchdb bin/cleanup ./cmd/cleanup && ok "bin/cleanup" || echec "compilation de cleanup"
  cd "$TMP/tp-couchdb" || exit 1

  bloc "TP CouchDB : grappe de quatre nœuds"
  if COMPOSE up -d; then
    GRAPPE=1
    for p in 5987 5988 5989 5990; do
      attendre "http://admin:ecommerce2024@localhost:$p/" && ok "nœud sur le port $p" || echec "nœud sur le port $p"
    done
    docker port couchdb-na-1 | grep -q '0\.0\.0\.0' && echec "grappe publiée sur toutes les interfaces" || ok "grappe limitée à 127.0.0.1"
    ./bin/setup -mode setup > setup.txt 2>&1; R=$?; tail -15 setup.txt
    [ $R = 0 ] && grep -q 'terminee avec succes' setup.txt && ok "setup -mode setup" || { echec "setup -mode setup"; grep -i -m10 'erreur\|echec' setup.txt; }
    ./bin/setup -mode verify > verify.txt 2>&1; R=$?; tail -15 verify.txt
    [ $R = 0 ] && ok "setup -mode verify" || echec "setup -mode verify"
    # Extrait de 500 lignes par fichier, pour que la vérification reste courte.
    python3 -I - "$TMP/donnees" "$TMP/data500" <<'PY'
import csv,sys,os,itertools
src,dst=sys.argv[1:3]; os.makedirs(dst,exist_ok=True); csv.field_size_limit(10**7)
for n in os.listdir(src):
    if n.endswith('.csv'):
        with open(os.path.join(src,n),encoding='utf-8',newline='') as a, open(os.path.join(dst,n),'w',encoding='utf-8',newline='') as b:
            csv.writer(b).writerows(itertools.islice(csv.reader(a),501))
PY
    ./bin/loader -csv "$TMP/data500" -verbose > loader.txt 2>&1; R=$?; tail -20 loader.txt
    [ $R = 0 ] && ok "loader (code de retour)" || echec "loader"
    compte() { curl -s "http://admin:ecommerce2024@localhost:$1/$2" | grep -o '"doc_count":[0-9]*' | cut -d: -f2; }
    for i in $(seq 1 30); do
      A=$(compte 5987 ecommerce_orders); B=$(compte 5988 ecommerce_orders)
      [ "${A:-0}" -gt 0 ] && [ "$A" = "$B" ] && break; sleep 2
    done
    for db in ecommerce_orders ecommerce_products ecommerce_sellers ecommerce_leads; do
      L="$db :"
      for p in 5987 5988 5989 5990; do N=$(compte $p $db); L="$L ${N:--}"; done
      echo "$L   (NA1 NA2 EU1 AP1 ; le chargement écrit sur NA1, les autres nœuds reçoivent par réplication)"
      A=$(compte 5987 $db); B=$(compte 5988 $db)
      [ "${A:-0}" -gt 0 ] && [ "$A" = "$B" ] && ok "$db : $A documents sur NA1 et NA2" || echec "$db : NA1=${A:-absente} NA2=${B:-absente}"
    done
    COMPOSE down -v && { ok "docker compose down -v"; GRAPPE=0; } || echec "arrêt de la grappe"
  else echec "démarrage de la grappe (ports 5987 à 5990 libres ?)"; GRAPPE=1; fi
fi

echo; echo "Échecs : $ECHECS"
