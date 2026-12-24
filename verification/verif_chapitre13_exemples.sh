#!/usr/bin/env bash
# Vérifie les exemples corrigés du chapitre 13 : registre LevelDB et révision gagnante de CouchDB.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre13_exemples.sh
cd "$(dirname "$0")/.." || exit 1
COMPOSE=ch13-registre/compose.yaml
if [ ! -f "$COMPOSE" ] || [ ! -f ch13-registre/requirements.txt ]; then
  echo "Arrêt : ce script n'est pas dans le dossier verification du dépôt ($(pwd))."; exit 1
fi
OUT="$(pwd)/verification/resultats_chapitre13_exemples.txt"
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 13 : exemples ; $(date)"; echo "# $(uname -a)"
ECHECS=0
verifie() { if [ -n "$2" ] && [ "$2" = "$3" ]; then echo "OK    $1"; else echo "ÉCHEC $1 : attendu « $2 », obtenu « $3 »"; ECHECS=$((ECHECS+1)); fi; }
bloc() { echo; echo "== $1"; }

bloc "LevelDB : registre.py (section 13.9)"
V="$(mktemp -d)/venv"
if command -v brew >/dev/null 2>&1; then
  export CPPFLAGS="-I$(brew --prefix)/include -fno-rtti" LDFLAGS="-L$(brew --prefix)/lib"
  brew list leveldb >/dev/null 2>&1 || echo "!! LevelDB absent : brew install leveldb"
fi
if command -v uv >/dev/null 2>&1; then
  uv venv -q -p 3.12 "$V" && uv pip install -q --no-cache -p "$V/bin/python" -r ch13-registre/requirements.txt
else
  python3.12 -m venv "$V" && "$V/bin/pip" install -q --no-cache-dir -r ch13-registre/requirements.txt
fi
if "$V/bin/python" -c "import plyvel; print('plyvel installé, LevelDB', plyvel.__leveldb_version__)"; then
  UN="$("$V/bin/python" ch13-registre/registre.py 2>&1)"; S1=$?; echo "$UN"
  DEUX="$("$V/bin/python" ch13-registre/registre.py 2>&1)"; S2=$?
  verifie "les deux exécutions se terminent sans erreur" "0 0" "$S1 $S2"
  verifie "deux exécutions donnent le même résultat" "$UN" "$DEUX"
  ATTENDU="True False False True False True"
  OBTENU="$(echo "$UN" | grep -oE '(True|False)$' | tr '\n' ' ' | sed 's/ $//')"
  verifie "détections attendues" "$ATTENDU" "$OBTENU"
else
  verifie "installation de plyvel" "réussie" "échouée"
fi

bloc "CouchDB : choix de la révision gagnante (section 13.6 et exercice 13.3)"
docker compose -f "$COMPOSE" down -v >/dev/null 2>&1; docker compose -f "$COMPOSE" up -d
C=http://admin:MotDePasse123@localhost:5984
for i in $(seq 1 60); do curl -sf "$C/" >/dev/null 2>&1 && break; sleep 2; done
if ! curl -sf "$C/"; then
  echo "ÉCHEC CouchDB ne répond pas sur le port 5984 ; arrêt."; exit 1
fi
echo
A="$C/garage_a"; B="$C/garage_b"
json() { python3 -c "import sys,json; d=json.load(sys.stdin); print($1)"; }
ecrire() { curl -s -X PUT "$1" -H "Content-Type: application/json" -d "$2" | json "d['rev']"; }
repliquer() { curl -s -X POST "$C/_replicate" -H "Content-Type: application/json" -d "{\"source\": \"$1\", \"target\": \"$2\"}" >/dev/null; }
curl -s -X PUT "$A" >/dev/null; curl -s -X PUT "$B" >/dev/null

# 1. Même génération : la plus grande empreinte gagne
R1=$(ecrire "$A/v1" '{"proprietaire": "Julie"}'); repliquer "$A" "$B"
RA=$(ecrire "$A/v1" "{\"_rev\": \"$R1\", \"proprietaire\": \"Minh\"}")
RB=$(ecrire "$B/v1" "{\"_rev\": \"$R1\", \"proprietaire\": \"Karim\"}")
repliquer "$A" "$B"; repliquer "$B" "$A"
GRAND=$(printf '%s\n%s\n' "$RA" "$RB" | LC_ALL=C sort | tail -1)
PERDANT=$(printf '%s\n%s\n' "$RA" "$RB" | LC_ALL=C sort | head -1)
verifie "même génération, gagnant sur A" "$GRAND" "$(curl -s "$A/v1" | json "d['_rev']")"
verifie "même génération, gagnant sur B" "$GRAND" "$(curl -s "$B/v1" | json "d['_rev']")"
verifie "perdant listé dans _conflicts" "$PERDANT" "$(curl -s "$A/v1?conflicts=true" | json "d['_conflicts'][0]")"

# 2. Supprimer le perdant (génération 3, supprimée) ne le fait pas gagner
curl -s -X DELETE "$A/v1?rev=$PERDANT"; echo
verifie "après suppression du perdant, le gagnant reste" "$GRAND" "$(curl -s "$A/v1" | json "d['_rev']")"

# 3. La génération la plus élevée gagne
R1=$(ecrire "$A/v2" '{"n": 0}'); repliquer "$A" "$B"
RA=$(ecrire "$A/v2" "{\"_rev\": \"$R1\", \"n\": 1}")
RA=$(ecrire "$A/v2" "{\"_rev\": \"$RA\", \"n\": 2}")
RB=$(ecrire "$B/v2" "{\"_rev\": \"$R1\", \"n\": 9}")
repliquer "$A" "$B"; repliquer "$B" "$A"
verifie "génération 3 contre génération 2, gagnant sur B" "$RA" "$(curl -s "$B/v2" | json "d['_rev']")"

# 4. Une révision supprimée perd contre une révision vivante, même de génération inférieure
curl -s -X DELETE "$A/v2?rev=$RA"; echo
verifie "branche longue supprimée, la branche courte gagne" "$RB" "$(curl -s "$A/v2" | json "d['_rev']")"

docker compose -f "$COMPOSE" down -v >/dev/null 2>&1
echo; echo "Échecs : $ECHECS"
echo "Résultats : $OUT"
