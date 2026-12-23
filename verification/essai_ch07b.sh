#!/usr/bin/env bash
# Essai 7b : recharge les données, exécute les exemples corrigés du chapitre 7, et consigne tout dans sortie_ch07b.txt (sur le bureau).
# ATTENTION : supprime les volumes Neo4j de ce chapitre.
ICI="$(cd "$(dirname "$0")" && pwd)"
OUT="$HOME/Desktop/sortie_ch07b.txt"
cd "$ICI/../ch07-neo4j" || exit 1
SOURCES="$(mktemp -d)"
NEO() { docker exec -i neo4j cypher-shell -u neo4j -p MotDePasse123 --fail-at-end "$@"; }
court() { awk '{l[NR]=$0} END {if (NR<=24) for(i=1;i<=NR;i++) print l[i]; else {for(i=1;i<=18;i++) print l[i]; print "[... " NR-23 " lignes retirées ...]"; for(i=NR-4;i<=NR;i++) print l[i]}}'; }
run()  { echo "@@BEGIN $1"; NEO --format verbose 2>&1 | court; echo "@@END $1"; }
tout() { echo "@@BEGIN $1"; NEO --format verbose 2>&1; echo "@@END $1"; }
{
  echo "# Chapitre 7b ; $(date)"
  git clone -q --depth 1 https://github.com/rodNTprojects/leveldb-tp.git "$SOURCES/leveldb-tp" || exit 1
  git clone -q --depth 1 https://github.com/rodNTprojects/Neo4j_projet.git "$SOURCES/Neo4j_projet" || exit 1
  cp "$SOURCES"/leveldb-tp/data/*.csv import/ || exit 1
  docker compose down -v >/dev/null 2>&1
  docker compose up -d || exit 1
  pret=0
  for i in $(seq 1 90); do
    echo "RETURN 1;" | NEO >/dev/null 2>&1 && { pret=1; break; }
    sleep 2
  done
  [ "$pret" = 1 ] || { echo "Le serveur n'est pas prêt."; docker logs --tail 30 neo4j; exit 1; }
  docker exec neo4j neo4j --version
  echo "CALL dbms.components() YIELD name, versions, edition RETURN *;" | run version
  echo "@@BEGIN chargement"
  debut=$(date +%s)
  sed 's/^:auto //' "$SOURCES/Neo4j_projet/script_chargement.cypher" | NEO --format plain 2>&1 | tail -n 40
  echo "Durée du chargement : $(( $(date +%s) - debut )) s"
  echo "@@END chargement"
tout amis <<'FIN_CY'
// Trois utilisateurs et deux amitiés
CREATE (alice:User {name: 'Alice', email: 'alice@email.com'}),
       (bob:User {name: 'Bob', email: 'bob@email.com'}),
       (carla:User {name: 'Carla', email: 'carla@email.com'}),
       (alice)-[:FRIEND {since: date('2024-01-15')}]->(bob),
       (bob)-[:FRIEND {since: date('2024-03-02')}]->(carla);

// Requête : les amis d'amis d'Alice
MATCH (:User {name: 'Alice'})-[:FRIEND]->()
      -[:FRIEND]->(fof:User)
RETURN DISTINCT fof.name;
FIN_CY
tout client <<'FIN_CY'
CREATE (c:Customer {
    customer_id: 'CUST_001',
    city: 'São Paulo',
    state: 'SP',
    signup_date: datetime(),
    preferences: ['electronics', 'books']
});
FIN_CY
tout consulte <<'FIN_CY'
// Une relation peut porter ses propres propriétés
MATCH (c:Customer {customer_id: 'CUST_001'})
MATCH (p:Product {product_id: '1dc7685f4fdb9622d84ae2ec658d5bbf'})
CREATE (c)-[v:VIEWED {
    date: datetime(),
    duration_s: 45,
    channel: 'mobile_app'
}]->(p)
RETURN type(v) AS relation, v.duration_s, v.channel;
FIN_CY
tout points <<'FIN_CY'
// Ajouter le point à partir de la latitude et de la longitude
MATCH (g:Geolocation)
SET g.location = point({latitude: g.lat, longitude: g.lng});
CREATE POINT INDEX geo_location IF NOT EXISTS
FOR (g:Geolocation) ON (g.location);
CALL db.awaitIndexes(300);
FIN_CY
tout distance <<'FIN_CY'
// Codes postaux à moins de 2 km du centre de São Paulo
PROFILE
MATCH (g:Geolocation)
WHERE point.distance(g.location,
        point({latitude: -23.5505, longitude: -46.6333})) < 2000
RETURN count(g) AS codes_postaux;
FIN_CY
  docker compose down -v
} 2>&1 | tee "$OUT"
rm -rf "$SOURCES"
echo; echo "Terminé. Envoyez-moi le fichier $OUT"
