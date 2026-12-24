#!/usr/bin/env bash
# Vérifie les exercices 13.1 à 13.3 tels qu'ils figurent à l'annexe A18.
# Usage : ./verification/verif_chapitre13_exercices.sh
cd "$(dirname "$0")/.." || exit 1
COMPOSE=ch13-registre/compose.yaml
if [ ! -f "$COMPOSE" ] || [ ! -f ch13-registre/registre.py ]; then
  echo "Arrêt : ce script n'est pas dans le dossier verification du dépôt ($(pwd))."; exit 1
fi
RACINE="$(pwd)"
OUT="$RACINE/verification/resultats_chapitre13_exercices.txt"
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 13 : exercices ; $(date)"; echo "# $(uname -a)"
ECHECS=0
verifie() { if [ -n "$2" ] && [ "$2" = "$3" ]; then echo "OK    $1"; else echo "ÉCHEC $1 : attendu « $2 », obtenu « $3 »"; ECHECS=$((ECHECS+1)); fi; }
bloc() { echo; echo "== $1"; }
T="$(mktemp -d)"; V="$T/venv"
if command -v brew >/dev/null 2>&1; then
  export CPPFLAGS="-I$(brew --prefix)/include -fno-rtti" LDFLAGS="-L$(brew --prefix)/lib"
fi
if command -v uv >/dev/null 2>&1; then
  uv venv -q -p 3.12 "$V" && uv pip install -q --no-cache -p "$V/bin/python" -r ch13-registre/requirements.txt
else
  python3.12 -m venv "$V" && "$V/bin/pip" install -q --no-cache-dir -r ch13-registre/requirements.txt
fi

bloc "Exercice 13.1 : parcours par plage"
cat > "$T/ex131.py" <<'PY'
import plyvel

db = plyvel.DB("/tmp/ex131", create_if_missing=True)
with db.write_batch() as lot:
    for n in range(1, 6):
        lot.put(f"tx:{n:06d}".encode(),
                f"transaction {n}".encode())
for cle, val in db.iterator(start=b"tx:000002",
                            stop=b"tx:000005"):
    print(cle.decode(), val.decode())
PY
rm -rf /tmp/ex131
R1="$("$V/bin/python" "$T/ex131.py" 2>&1)"; echo "$R1"
verifie "transactions 2 à 4" "tx:000002 transaction 2,tx:000003 transaction 3,tx:000004 transaction 4" "$(echo "$R1" | paste -sd, -)"
rm -rf /tmp/ex131

bloc "Exercice 13.2 : historique d'un véhicule"
# le programme du dépôt, suivi de la fonction de l'annexe
{ cat ch13-registre/registre.py; echo; cat <<'PY'
def historique(vin: str) -> list:
    proprietaires = []
    for cle, val in db.iterator(prefix=b"tx:"):
        tx = json.loads(val)
        if tx["vin"] == vin:
            proprietaires.append(tx["proprietaire"])
    return proprietaires
print(historique("5YJ3E1EA7JF000001"))
PY
} > "$T/ex132.py"
R2="$("$V/bin/python" "$T/ex132.py" 2>&1 | tail -1)"; echo "$R2"
verifie "liste des propriétaires" "['Julie Tremblay', 'Minh Nguyen']" "$R2"
rm -rf /tmp/registre_vehicules

bloc "Exercice 13.3 : conflit de réplication"
docker compose -f "$COMPOSE" down -v >/dev/null 2>&1; docker compose -f "$COMPOSE" up -d
export C=http://admin:MotDePasse123@localhost:5984
for i in $(seq 1 60); do curl -sf "$C/" >/dev/null 2>&1 && break; sleep 2; done
if ! curl -sf "$C/"; then echo "ÉCHEC CouchDB ne répond pas ; arrêt."; exit 1; fi
json() { python3 -c "import sys,json; d=json.load(sys.stdin); print($1)" 2>/dev/null; }
curl -X PUT $C/garage_a
curl -X PUT $C/garage_b
curl -X PUT $C/garage_a/v1 -H "Content-Type: application/json" \
       -d '{"proprietaire": "Julie"}'
A=http://admin:MotDePasse123@localhost:5984/garage_a
B=http://admin:MotDePasse123@localhost:5984/garage_b
curl -X POST $C/_replicate -H "Content-Type: application/json" \
       -d "{\"source\": \"$A\", \"target\": \"$B\"}"
REV=$(curl -s $C/garage_a/v1 | json "d['_rev']")
echo "révision lue : $REV"
curl -X PUT $C/garage_a/v1 -H "Content-Type: application/json" \
       -d "{\"_rev\": \"$REV\", \"proprietaire\": \"Minh\"}"
curl -X PUT $C/garage_b/v1 -H "Content-Type: application/json" \
       -d "{\"_rev\": \"$REV\", \"proprietaire\": \"Karim\"}"
curl -X POST $C/_replicate -H "Content-Type: application/json" \
       -d "{\"source\": \"$A\", \"target\": \"$B\"}"
curl -X POST $C/_replicate -H "Content-Type: application/json" \
       -d "{\"source\": \"$B\", \"target\": \"$A\"}"
LA=$(curl -s "$C/garage_a/v1?conflicts=true"); LB=$(curl -s "$C/garage_b/v1?conflicts=true")
echo "$LA"; echo "$LB"
GA=$(echo "$LA" | json "d['_rev']"); PERDANT=$(echo "$LA" | json "d['_conflicts'][0]")
verifie "même gagnant dans les deux bases" "$GA" "$(echo "$LB" | json "d['_rev']")"
verifie "même liste _conflicts" "$PERDANT" "$(echo "$LB" | json "d['_conflicts'][0]")"
verifie "les deux révisions sont de génération 2" "2 2" "${GA%%-*} ${PERDANT%%-*}"
verifie "la plus grande empreinte gagne" "$(printf '%s\n%s\n' "$GA" "$PERDANT" | LC_ALL=C sort | tail -1)" "$GA"
curl -s -X DELETE "$C/garage_a/v1?rev=$PERDANT"
curl -s -X POST $C/_replicate -H "Content-Type: application/json" -d "{\"source\": \"$A\", \"target\": \"$B\"}" >/dev/null
for base in garage_a garage_b; do
  L=$(curl -s "$C/$base/v1?conflicts=true")
  verifie "$base : le gagnant reste après la suppression" "$GA" "$(echo "$L" | json "d['_rev']")"
  verifie "$base : plus de conflit" "aucun" "$(echo "$L" | json "d.get('_conflicts','aucun')")"
done
docker compose -f "$COMPOSE" down -v >/dev/null 2>&1
echo; echo "Échecs : $ECHECS"
echo "Résultats : $OUT"
