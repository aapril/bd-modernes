#!/usr/bin/env bash
# Essai du chapitre 7 : charge le jeu de données, exécute les exemples et les solutions
# des exercices, et consigne tout dans sortie_ch07.txt (sur le bureau).
# ATTENTION : supprime les volumes Neo4j de ce chapitre.
ICI="$(cd "$(dirname "$0")" && pwd)"
OUT="$HOME/Desktop/sortie_ch07.txt"
cd "$ICI/../ch07-neo4j" || exit 1
SOURCES="$(mktemp -d)"
NEO() { docker exec -i neo4j cypher-shell -u neo4j -p MotDePasse123 --fail-at-end "$@"; }
court() { awk '{l[NR]=$0} END {if (NR<=24) for(i=1;i<=NR;i++) print l[i]; else {for(i=1;i<=18;i++) print l[i]; print "[... " NR-23 " lignes retirées ...]"; for(i=NR-4;i<=NR;i++) print l[i]}}'; }
run()  { echo "@@BEGIN $1"; NEO --format verbose 2>&1 | court; echo "@@END $1"; }
tout() { echo "@@BEGIN $1"; NEO --format verbose 2>&1; echo "@@END $1"; }
{
  echo "# Chapitre 7 ; $(date)"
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
run ex_7-2 <<'FIN_CY'
// Deux utilisateurs et leur amitié
CREATE (alice:User {name: 'Alice',
                    email: 'alice@email.com'}),
       (bob:User {name: 'Bob', email: 'bob@email.com'}),
       (alice)-[:FRIEND {since: date('2024-01-15')}]->(bob);

// Requête : les amis d'amis d'Alice
MATCH (:User {name: 'Alice'})-[:FRIEND]->()
      -[:FRIEND]->(fof:User)
RETURN DISTINCT fof.name;
FIN_CY
run ex_7-3 <<'FIN_CY'
// Vérifier la connexion
RETURN 'Bonjour Neo4j !' AS message;

// Créer un premier nœud de test
CREATE (test:TestNode {name: "Premier test",
                       created: datetime()});

// Vérifier qu'il a été créé
MATCH (test:TestNode) RETURN test;

// Le supprimer
MATCH (test:TestNode) DELETE test;
FIN_CY
tout ex_7-4 <<'FIN_CY'
// Contrainte d'unicité
CREATE CONSTRAINT customer_id_unique IF NOT EXISTS
FOR (c:Customer) REQUIRE c.customer_id IS UNIQUE;
// Contrainte d'existence (édition Enterprise)
CREATE CONSTRAINT customer_email_exists 
FOR (c:Customer) REQUIRE c.email IS NOT NULL;
// Contrainte de type (édition Enterprise)
CREATE CONSTRAINT customer_email_string
FOR (c:Customer) REQUIRE c.email IS :: STRING;
FIN_CY
tout ex_7-5 <<'FIN_CY'
// Index simple
CREATE INDEX customer_city_index IF NOT EXISTS
FOR (c:Customer) ON (c.city);
// Index composite
CREATE INDEX customer_location_index 
FOR (c:Customer) ON (c.city, c.state);
// Index de texte intégral et recherche
// (exemple générique : les produits d'Olist n'ont ni nom ni description)
CREATE FULLTEXT INDEX product_text
FOR (p:Product) ON EACH [p.name, p.description];
CALL db.index.fulltext.queryNodes('product_text',
                                  'casque sans fil')
YIELD node, score
RETURN node.name, score;
// Index de points, pour les requêtes spatiales
CREATE POINT INDEX geo_location
FOR (g:Geolocation) ON (g.location);
// Lister les contraintes et les index
SHOW CONSTRAINTS;
SHOW INDEXES;
FIN_CY
run ex_7-6 <<'FIN_CY'
// Cypher : Simple et direct
MATCH (c:Customer)
RETURN c;
FIN_CY
run ex_7-7 <<'FIN_CY'
// Cypher : Filtrage intégré dans le pattern
MATCH (c:Customer {state: 'SP', city: 'sao paulo'})
RETURN c.customer_id, c.customer_unique_id;
FIN_CY
run ex_7-8 <<'FIN_CY'
// Cypher : Pattern visuel intuitif
MATCH (c:Customer)-[:PLACED]->(o:Order)
RETURN c.customer_unique_id, o.order_id;
FIN_CY
run ex_7-9 <<'FIN_CY'
// Retourne TOUS les clients, même ceux sans commande
MATCH (c:Customer)
OPTIONAL MATCH (c)-[:PLACED]->(o:Order)
RETURN c.customer_unique_id, COUNT(o) as order_count;
FIN_CY
run ex_7-10 <<'FIN_CY'
// Produits achetés par un client : un chemin de trois
// relations, de types PLACED, CONTAINS puis OF_PRODUCT
MATCH (c:Customer {customer_id: 'CUST_001'})
      -[:PLACED|CONTAINS|OF_PRODUCT*3]->(p:Product)
RETURN DISTINCT p.product_id;
FIN_CY
run ex_7-11 <<'FIN_CY'
// Cypher : Création flexible, propriétés dynamiques
CREATE (c:Customer {
    customer_id: 'CUST_001',
    city: 'São Paulo',
    state: 'SP',
    signup_date: datetime(),
    preferences: ['electronics', 'books']
});
FIN_CY
run ex_7-12 <<'FIN_CY'
// Une relation peut porter ses propres propriétés
MATCH (c:Customer {customer_id: 'CUST_001'})
MATCH (p:Product {product_id: 'PROD_001'})
CREATE (c)-[:VIEWED {
    date: datetime(),
    duration_s: 45,
    channel: 'mobile_app'
}]->(p);
FIN_CY
run ex_7-13 <<'FIN_CY'
// MATCH : trouve le client, ou ne retourne rien
MATCH (c:Customer {customer_id: 'CUST_001'}) RETURN c;
// CREATE : crée un nouveau nœud, même s'il en existe un
CREATE (c:Customer {customer_id: 'CUST_001'}) RETURN c;
// MERGE : trouve le client ou le crée
MERGE (c:Customer {customer_id: 'CUST_001'}) RETURN c;
FIN_CY
run ex_7-14 <<'FIN_CY'
// Commandes livrées depuis 2018 dans deux États
MATCH (c:Customer)-[:PLACED]->(o:Order)
WHERE c.state IN ['SP', 'RJ']
  AND o.purchase_timestamp >= datetime('2018-01-01')
  AND o.status = 'delivered'
RETURN c.customer_unique_id, COUNT(o) AS delivered_orders;
FIN_CY
run ex_7-15 <<'FIN_CY'
// Clients qui n'ont publié aucun avis sur un produit acheté
MATCH (c:Customer)-[:PLACED]->(:Order)
      -[:CONTAINS]->(:OrderItem)-[:OF_PRODUCT]->(p:Product)
WHERE NOT EXISTS {
  (c)-[:WROTE]->(:Review)-[:ABOUT]->(p)
}
RETURN DISTINCT c.customer_unique_id AS customers_without_reviews;
FIN_CY
run ex_7-16 <<'FIN_CY'
// Statistiques d'achat de chaque client
MATCH (c:Customer)-[:PLACED]->(o:Order)
      -[:CONTAINS]->(oi:OrderItem)
RETURN c.customer_unique_id AS client,
       COUNT(DISTINCT o) AS order_count,
       COUNT(oi) AS item_count,
       SUM(oi.price) AS total_spent,
       AVG(oi.price) AS avg_item_price,
       MAX(o.purchase_timestamp) AS last_order_date
ORDER BY order_count DESC
LIMIT 10;
FIN_CY
run ex_7-17 <<'FIN_CY'
// Catégories achetées et historique de chaque client
MATCH (c:Customer)-[:PLACED]->(o:Order)
      -[:CONTAINS]->(oi:OrderItem)
      -[:OF_PRODUCT]->(p:Product)
      -[:BELONGS_TO]->(cat:Category)
RETURN c.customer_unique_id,
       COLLECT(DISTINCT cat.name) AS purchased_categories,
       COLLECT({
           order_id: o.order_id,
           product: p.product_id,
           price: oi.price,
           date: o.purchase_timestamp
       }) AS purchase_history,
       COUNT(DISTINCT o) AS order_count;
FIN_CY
tout ex_7-28 <<'FIN_CY'
EXPLAIN
MATCH (c:Customer {customer_id: 'CUST123'})
      -[:PLACED]->(o:Order)
RETURN c.customer_id, COUNT(o) AS order_count;
FIN_CY
tout ex_7-29 <<'FIN_CY'
PROFILE
MATCH (c:Customer {customer_id: 'CUST123'})
      -[:PLACED]->(o:Order)-[:CONTAINS]->(oi:OrderItem)
WHERE oi.price > 100
RETURN c.customer_id,
       SUM(oi.price) AS total_high_value_purchases;
FIN_CY
tout ex_7-30 <<'FIN_CY'
CREATE DATABASE ventes
TOPOLOGY 3 PRIMARIES 2 SECONDARIES;
SHOW DATABASES;
FIN_CY
tout ex_7-31 <<'FIN_CY'
CREATE COMPOSITE DATABASE ventes;
CREATE ALIAS ventes.ameriques FOR DATABASE `ventes-am`;
CREATE ALIAS ventes.europe FOR DATABASE `ventes-eu`;

UNWIND graph.names() AS g
CALL {
  USE graph.byName(g)
  MATCH (c:Customer)-[:PLACED]->(o:Order)
  RETURN c.customer_id AS client, o.total AS total
}
RETURN client, total;
FIN_CY
run reel_variable <<'FIN_CY'
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED|CONTAINS|OF_PRODUCT*3]->(p:Product)
RETURN DISTINCT p.product_id;
FIN_CY
tout reel_explain <<'FIN_CY'
EXPLAIN
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED]->(o:Order)
RETURN c.customer_id, COUNT(o) AS order_count;
FIN_CY
tout reel_profile <<'FIN_CY'
PROFILE
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED]->(o:Order)-[:CONTAINS]->(oi:OrderItem)
WHERE oi.price > 100
RETURN c.customer_id,
       SUM(oi.price) AS total_high_value_purchases;
FIN_CY
run a12_72 <<'FIN_CY'
CREATE CONSTRAINT membre_id IF NOT EXISTS
FOR (m:Membre) REQUIRE m.id IS UNIQUE;
CREATE CONSTRAINT activite_id IF NOT EXISTS
FOR (a:Activite) REQUIRE a.id IS UNIQUE;
UNWIND [{id: 27, nom: 'Julie Tremblay'},
        {id: 58, nom: 'Karim Haddad'}] AS l
MERGE (m:Membre {id: l.id}) SET m.nom = l.nom;
UNWIND [{id: 3, nom: 'Tennis de table'},
        {id: 7, nom: 'Badminton'}] AS l
MERGE (a:Activite {id: l.id}) SET a.nom = l.nom;
UNWIND [[27, 3, '2023-09-03'], [27, 7, '2023-09-10'],
        [58, 3, '2023-09-05']] AS l
MATCH (m:Membre {id: l[0]}), (a:Activite {id: l[1]})
MERGE (m)-[s:SUIT]->(a)
SET s.depuis = date(l[2]);
FIN_CY
run a12_72_bis <<'FIN_CY'
CREATE CONSTRAINT membre_id IF NOT EXISTS
FOR (m:Membre) REQUIRE m.id IS UNIQUE;
CREATE CONSTRAINT activite_id IF NOT EXISTS
FOR (a:Activite) REQUIRE a.id IS UNIQUE;
UNWIND [{id: 27, nom: 'Julie Tremblay'},
        {id: 58, nom: 'Karim Haddad'}] AS l
MERGE (m:Membre {id: l.id}) SET m.nom = l.nom;
UNWIND [{id: 3, nom: 'Tennis de table'},
        {id: 7, nom: 'Badminton'}] AS l
MERGE (a:Activite {id: l.id}) SET a.nom = l.nom;
UNWIND [[27, 3, '2023-09-03'], [27, 7, '2023-09-10'],
        [58, 3, '2023-09-05']] AS l
MATCH (m:Membre {id: l[0]}), (a:Activite {id: l[1]})
MERGE (m)-[s:SUIT]->(a)
SET s.depuis = date(l[2]);
MATCH (m:Membre) RETURN count(m) AS membres;
MATCH (a:Activite) RETURN count(a) AS activites;
MATCH (:Membre)-[s:SUIT]->(:Activite) RETURN count(s) AS suivis;
FIN_CY
run a12_73 <<'FIN_CY'
MATCH (moi:Membre {id: 58})-[:SUIT]->(:Activite)
      <-[:SUIT]-(autre:Membre)-[:SUIT]->(reco:Activite)
WHERE autre <> moi
  AND NOT (moi)-[:SUIT]->(reco)
RETURN reco.nom AS activite,
       count(DISTINCT autre) AS membres
ORDER BY membres DESC;
FIN_CY
run a12_74_donnees <<'FIN_CY'
// Données d'essai ajoutées : amitiés 27-58 et 58-91
MERGE (n:Membre {id: 91}) SET n.nom = 'Nadia Roy';
UNWIND [[27, 58], [58, 91]] AS l
MATCH (a:Membre {id: l[0]}), (b:Membre {id: l[1]})
MERGE (a)-[:AMI_DE {depuis: date('2024-01-15')}]->(b);
FIN_CY
run a12_74 <<'FIN_CY'
MATCH (moi:Membre {id: 27})-[:AMI_DE]-(ami:Membre)
      -[:AMI_DE]-(fof:Membre)
WHERE fof <> moi
  AND NOT (moi)-[:AMI_DE]-(fof)
RETURN fof.nom AS ami_d_ami, count(DISTINCT ami) AS communs
ORDER BY communs DESC;
FIN_CY
tout a12_75_avant <<'FIN_CY'
DROP CONSTRAINT customer_id_unique IF EXISTS;
PROFILE MATCH (c:Customer) WHERE c.customer_id = 'CUST123'
RETURN c;
FIN_CY
tout a12_75_apres <<'FIN_CY'
CREATE CONSTRAINT customer_id IF NOT EXISTS
FOR (c:Customer) REQUIRE c.customer_id IS UNIQUE;
CALL db.awaitIndexes(300);
PROFILE MATCH (c:Customer) WHERE c.customer_id = 'CUST123'
RETURN c;
FIN_CY
tout a12_75_reel <<'FIN_CY'
PROFILE MATCH (c:Customer) WHERE c.customer_id = '8d4537e0c82f0e447a03e88a7113db2c'
RETURN c;
FIN_CY
run a12_75_retablir <<'FIN_CY'
DROP CONSTRAINT customer_id IF EXISTS;
CREATE CONSTRAINT customer_id_unique IF NOT EXISTS
FOR (c:Customer) REQUIRE c.customer_id IS UNIQUE;
SHOW CONSTRAINTS;
FIN_CY
  docker compose down -v
} 2>&1 | tee "$OUT"
rm -rf "$SOURCES"
echo; echo "Terminé. Envoyez-moi le fichier $OUT"
