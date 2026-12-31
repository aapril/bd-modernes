#!/usr/bin/env bash
# Vérifie les solutions des travaux pratiques du chapitre 13 (annexes A4 et A5).
# Usage : depuis le dossier verification du dépôt : ./verif_annexes_a4_a5.sh
# Les TP sont copiés dans un dossier temporaire et complétés avec les solutions du livre.
# LIGNES=2000 (par défaut) : nombre de lignes chargées par fichier ; LIGNES=0 charge toutes les données.
cd "$(dirname "$0")/.." || exit 1
export COMPOSE_PROGRESS=quiet
[ -f ch13-registre/compose.yaml ] || { echo "Dépôt bd-modernes introuvable."; exit 1; }
V="$(pwd)/verification"; OUT="$V/resultats_annexes_a4_a5.txt"; LIGNES="${LIGNES:-2000}"
exec > >(tee "$OUT") 2>&1
echo "# Annexes A4 et A5 ; $(date)"; echo "# $(uname -a)"
ECHECS=0; GRAPPE=0
ok()    { echo "  OK    $1"; }
echec() { echo "  ÉCHEC $1"; ECHECS=$((ECHECS+1)); }
bloc()  { echo; echo "== $1"; }
contient() { if printf '%s' "$2" | grep -qF -- "$3"; then ok "$1"; else echec "$1 : « $3 » absent"; printf '%s\n' "$2" | tail -5; fi; }
docker info >/dev/null 2>&1 || { echo "Docker n'est pas démarré."; exit 1; }
docker --version
for n in couchdb-na-1 couchdb-na-2 couchdb-eu-1 couchdb-ap-1; do
  docker container inspect "$n" >/dev/null 2>&1 && { echo "Le conteneur $n existe déjà ; le script s'arrête sans y toucher."; exit 1; }
done
for v in na1 na2 eu1 ap1; do
  docker volume inspect "docker_couchdb_$v" >/dev/null 2>&1 && { echo "Le volume docker_couchdb_$v existe déjà ; le script s'arrête sans y toucher."; exit 1; }
done
TMP=$(mktemp -d /tmp/verifa4a5.XXXXXX) || exit 1
COMPOSE() { docker compose -f "$TMP/tp-couchdb/docker/docker-compose-cluster.yml" "$@"; }
menage() { [ $GRAPPE = 1 ] && COMPOSE down -v >/dev/null 2>&1; chmod -R u+w "$TMP" 2>/dev/null; rm -rf "$TMP"; }
trap menage EXIT
cp -R ch13-registre/tp-leveldb ch13-registre/tp-couchdb "$TMP/" || exit 1
mkdir -p "$TMP/donnees" "$TMP/extrait" && unzip -oq ch13-registre/donnees/olist.zip -d "$TMP/donnees" || exit 1
rm -rf "$TMP"/tp-leveldb/leveldb-stores/*/* "$TMP"/tp-leveldb/snapshots/node*
python3 -I "$V/annexes_a4_a5.py" completer "$TMP" || { echo "Les solutions n'ont pas pu être insérées."; exit 1; }

if command -v go >/dev/null 2>&1; then
  go version
  compiler() { (cd "$TMP/$1" && GOFLAGS=-mod=mod go build -o "$2" "$3"); }
else
  OS=$(uname -s | tr '[:upper:]' '[:lower:]'); ARCH=$(uname -m); [ "$ARCH" = x86_64 ] && ARCH=amd64; [ "$ARCH" = aarch64 ] && ARCH=arm64
  echo "Go absent : compilation dans golang:1.22 pour $OS/$ARCH"
  compiler() { docker run --rm -v "$TMP":/src -w "/src/$1" -e GOOS=$OS -e GOARCH=$ARCH -e CGO_ENABLED=0 -e GOFLAGS=-mod=mod -e GOPATH=/src/gopath golang:1.22 go build -o "$2" "$3"; }
fi
bloc "Compilation avec les solutions du livre"
for o in setup loader query replicator; do compiler tp-leveldb "bin/$o" "./cmd/$o" && ok "LevelDB : $o" || echec "LevelDB : $o"; done
for m in mission_0_2 mission_0_3 mission_0_4_modify mission_1_1 test_conflict compact; do compiler tp-leveldb "bin/$m" "missions/$m.go" && ok "LevelDB : $m" || echec "LevelDB : $m"; done
for o in setup loader monitor conflict-resolver cleanup; do compiler tp-couchdb "bin/$o" "./cmd/$o" && ok "CouchDB : $o" || echec "CouchDB : $o"; done
compiler tp-couchdb bin/scenario-a ./cmd/scenario_offline_equipA.go && ok "CouchDB : scenario-a" || echec "CouchDB : scenario-a"
compiler tp-couchdb bin/scenario-b ./cmd/scenario_offline_equipB.go && ok "CouchDB : scenario-b" || echec "CouchDB : scenario-b"

cd "$TMP/tp-leveldb" || exit 1
bloc "A4 : missions 0.2 à 0.4"
./bin/setup >/dev/null 2>&1
R=$(./bin/mission_0_2 2>&1); echo "$R" | sed -n '/Clé insérée/,/réussie/p'
contient "mission 0.2, empreinte du livre" "$R" "Hash: f6a026c88a6b1f68a511d740563df5a902eb71252fb6554869266a0dd077e54b"
contient "mission 0.2, intégrité" "$R" "Intégrité: true"
R=$(./bin/mission_0_3 2>&1); echo "$R" | grep insérés
contient "mission 0.3, empreinte du livre" "$R" "Hash: 62565033c75eda98aef1be098a4c1c5c5b49b83fd1336b17930f65a06bd8cfaa"
./bin/loader -csv ../donnees -limit 1000 >/dev/null 2>&1
contient "4100 documents, plus celui de la mission 0.2" "$(./bin/query -count 2>&1)" "4101 documents"
./bin/setup -snapshot node1 >/dev/null 2>&1; ./bin/mission_0_4_modify >/dev/null 2>&1
contient "document modifié" "$(./bin/query -get order:00001 2>&1)" "999.99"
./bin/setup -restore "node1,$(ls -d snapshots/node1_* | head -1)" >/dev/null 2>&1
contient "document restauré" "$(./bin/query -get order:00001 2>&1)" '"amount": 101'

bloc "A4 : missions 1.1 à 1.3"
./bin/mission_1_1 >/dev/null 2>&1
contient "34 commandes NA" "$(./bin/query -index region -value NA 2>&1)" "Trouvé 34 résultat(s)"
./bin/replicator -action export -source node1 -output export.json; ./bin/replicator -action import -target node2 -input export.json
contient "nœuds identiques" "$(./bin/replicator -action validate -node1 node1 -node2 node2 2>&1)" "Les nœuds sont identiques"
R=$(./bin/test_conflict 2>&1); echo "$R" | tail -5
contient "modification de node2 écrasée" "$(echo "$R" | sed -n '/APRÈS/,$p')" "node2: order:00001 = 1000.0"
./bin/setup -clean >/dev/null 2>&1; ./bin/setup >/dev/null 2>&1; ./bin/loader -csv ../donnees -limit 1000 >/dev/null 2>&1
bash scripts/load_batches.sh >/dev/null 2>&1; AV=$(./bin/query -count 2>&1); N1=$(ls leveldb-stores/node1/*.ldb | wc -l); ls -lh leveldb-stores/node1/*.ldb
./bin/compact node1 | tail -1; ls -lh leveldb-stores/node1/*.ldb; N2=$(ls leveldb-stores/node1/*.ldb | wc -l)
[ "$N2" -le "$N1" ] && ok "fichiers .ldb : $((N1)) avant, $((N2)) après" || echec "fichiers .ldb : $((N1)) avant, $((N2)) après"
[ "$AV" = "$(./bin/query -count 2>&1)" ] && ok "aucun document perdu : $AV" || echec "nombre de documents différent"

cd "$TMP/tp-couchdb" || exit 1
bloc "A5 : grappe et douze réplications"
GRAPPE=1
./bin/setup -mode setup > setup.txt 2>&1; contient "setup -mode setup" "$(cat setup.txt)" "terminee avec succes"
curl -s http://admin:ecommerce2024@localhost:5987/
R=$(./bin/setup -mode verify 2>&1 | cut -c21-); [ "$(echo "$R" | grep -c 'Documents de replication: 12')" = 4 ] && ok "12 documents de réplication sur chaque nœud" || echec "documents de réplication"
[ "$(echo "$R" | grep -cE ' ecommerce_[a-z]+: 3 replications')" = 16 ] && ok "3 réplications par base et par nœud" || echec "réplications par base"

bloc "A5 : chargement (LIGNES=$LIGNES)"
D="$TMP/donnees"
if [ "$LIGNES" != 0 ]; then D="$TMP/extrait"; python3 -I - "$TMP/donnees" "$D" "$LIGNES" <<'PY'
import csv,sys,os,itertools
src,dst,n=sys.argv[1:4]; csv.field_size_limit(10**7)
for f in os.listdir(src):
    if f.endswith('.csv'):
        with open(os.path.join(src,f),encoding='utf-8',newline='') as a, open(os.path.join(dst,f),'w',encoding='utf-8',newline='') as b:
            csv.writer(b).writerows(itertools.islice(csv.reader(a),int(n)+1))
PY
fi
./bin/loader -csv "$D" -verbose > loader.txt 2>&1; contient "loader" "$(cat loader.txt)" "termine avec succes"; grep 'Insertion .* terminée' loader.txt | cut -c21-
compte() { curl -s "http://admin:ecommerce2024@localhost:$1/$2" | grep -o '"doc_count":[0-9]*' | cut -d: -f2; }
for db in ecommerce_orders ecommerce_products ecommerce_sellers ecommerce_leads; do
  for i in $(seq 1 300); do L=""; for p in 5987 5988 5989 5990; do L="$L $(compte $p $db)"; done; [ "$(echo $L | tr ' ' '\n' | sort -u | wc -l)" -eq 1 ] && break; sleep 2; done
  [ "$(echo $L | tr ' ' '\n' | sort -u | wc -l)" -eq 1 ] && ok "$db :$L" || echec "$db :$L"
done

bloc "A5 : scénarios et résolution des conflits"
./bin/scenario-a > sa.txt 2>&1; contient "scénario A : conflit sur NA1" "$(sed -n '/sur NA1:/,/sur NA2:/p' sa.txt)" "CONFLIT DÉTECTÉ"; contient "scénario A : la révision de NA2 gagne" "$(grep gagnante sa.txt)" "-conflictna2"
./bin/scenario-b > sb.txt 2>&1; grep 'CONFLIT' sb.txt; for n in NA1 NA2 EU1; do contient "scénario B : conflit sur $n" "$(cat sb.txt)" "CONFLIT DÉTECTÉ SUR $n"; done
bloc "A5 : vues et commandes curl du livre"
python3 -I "$V/annexes_a4_a5.py" vues; sleep 5
python3 -I "$V/annexes_a4_a5.py" commandes; ECHECS=$((ECHECS+$?))
bloc "A5 : résolveur"
for x in ecommerce_orders:test_order_conflict ecommerce_leads:lead_sync_conflict; do
  B=${x%%:*}; I=${x##*:}
  contient "$B : conflit listé" "$(./bin/conflict-resolver -database $B -list 2>&1)" "1. $I"
  ./bin/conflict-resolver -database $B -doc $I 2>&1 | grep 'récente' | cut -c21-
  sleep 4; for p in 5987 5988 5989 5990; do curl -s "http://admin:ecommerce2024@localhost:$p/$B/$I?conflicts=true" | grep -q '_conflicts' && echec "$I : conflit encore présent ($p)" || ok "$I : plus de conflit ($p)"; done
done
contient "monitor : 48 réplications" "$(./bin/monitor -database ecommerce_orders 2>&1)" "Total replications configurees: 48"
./bin/cleanup -full -force > menage.txt 2>&1; docker container inspect couchdb-na-1 >/dev/null 2>&1 && echec "cleanup -full -force" || { ok "cleanup -full -force"; GRAPPE=0; }
echo; echo "Échecs : $ECHECS"
