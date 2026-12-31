#!/usr/bin/env bash
# Chapitre 7 : exécute les exemples tels qu'ils figurent dans le livre, puis les exercices (annexe A12).
# Il faut Docker, git et unzip. Les solutions de l'annexe A3 ont leur script : verif_annexe_a3.sh.
# Résultats : resultats_chapitre7.txt. Usage : depuis le dossier verification : ./verif_chapitre7.sh
cd "$(dirname "$0")/.."
OUT="$(pwd)/verification/resultats_chapitre7.txt"
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 7 : Neo4j ; $(date)"; echo "# $(uname -a)"; docker --version
attendre() { for i in $(seq 1 90); do eval "$1" >/dev/null 2>&1 && return 0; sleep 2; done; echo "!! service non prêt : $1"; }
bloc() { echo; echo "=================================================================="; echo "== $1"; echo "=================================================================="; }
couper() { cut -c1-600 | awk -v n="$1" 'NR<=n; END {if (NR>n) print "... (" NR " lignes au total)"}'; }
CS="docker exec -i neo4j cypher-shell -u neo4j -p MotDePasse123 --format plain --fail-at-end"
(cd ch07-neo4j && docker compose down -v >/dev/null 2>&1; docker compose up -d --quiet-pull 2>&1 | tail -2)
attendre "docker exec neo4j cypher-shell -u neo4j -p MotDePasse123 'RETURN 1'"
bloc "Versions et test de la section 7.3.5"
echo "CALL dbms.components() YIELD name, versions, edition RETURN name, versions, edition; RETURN apoc.version() AS apoc;" | $CS
docker exec neo4j cypher-shell -u neo4j -p MotDePasse123 --format plain "RETURN 'Bonjour Neo4j !' AS message;"

bloc "7.3.5 : chargement du jeu de données, avec les fichiers du dépôt"
cd ch07-neo4j
[ -d Neo4j_projet ] || git clone -q --depth 1 https://github.com/rodNTprojects/Neo4j_projet.git
unzip -qo ../ch13-registre/donnees/olist.zip -d import/
time (sed 's/^:auto //' Neo4j_projet/script_chargement.cypher | docker exec -i neo4j cypher-shell -u neo4j -p MotDePasse123 --format plain 2>&1 | tail -5)
cd ..
echo "MATCH (n) RETURN labels(n)[0] AS etiquette, count(*) AS nb ORDER BY nb DESC;" | $CS
echo "MATCH ()-[r]->() RETURN type(r) AS relation, count(*) AS nb ORDER BY nb DESC;" | $CS

bloc "7.1.2 : schéma relationnel, dans PostgreSQL (attendu : Carla)"
(cd ch02-postgresql && docker compose up -d --quiet-pull postgres 2>&1 | tail -1)
attendre "docker exec pg-club psql -h localhost -U postgres -c 'select 1'"
docker exec pg-club psql -q -U postgres -c "DROP DATABASE IF EXISTS essai7" -c "CREATE DATABASE essai7"
docker exec -i pg-club psql -U postgres -d essai7 <<'FIN_SQL'
-- Table des utilisateurs
CREATE TABLE users (
    id INT PRIMARY KEY,
    name VARCHAR(100),
    email VARCHAR(100)
);
-- Table des relations d'amitié
CREATE TABLE friendships (
    id INT PRIMARY KEY,
    user1_id INT REFERENCES users(id),
    user2_id INT REFERENCES users(id),
    created_date DATE
);
INSERT INTO users VALUES (1,'Alice','alice@email.com'),(2,'Bob','bob@email.com'),(3,'Carla','carla@email.com');
INSERT INTO friendships VALUES (1,1,2,'2024-01-15'),(2,2,3,'2024-03-02');
-- Requête : Trouver les amis d'amis (3 jointures)
SELECT DISTINCT u3.name 
FROM users u1
JOIN friendships f1 ON u1.id = f1.user1_id
JOIN friendships f2 ON f1.user2_id = f2.user1_id  
JOIN users u3 ON f2.user2_id = u3.id
WHERE u1.name = 'Alice';
FIN_SQL
docker exec pg-club psql -q -U postgres -c "DROP DATABASE essai7"

bloc "bloc 7-2 (7.1.2 Modèle de graphes vs modèle relationnel)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Trois utilisateurs et deux amitiés
CREATE (alice:User {name: 'Alice',
                    email: 'alice@email.com'}),
       (bob:User {name: 'Bob', email: 'bob@email.com'}),
       (carla:User {name: 'Carla', email: 'carla@email.com'}),
       (alice)-[:FRIEND {since: date('2024-01-15')}]->(bob),
       (bob)-[:FRIEND {since: date('2024-03-02')}]->(carla);

// Requête : les amis d'amis d'Alice
MATCH (:User {name: 'Alice'})-[:FRIEND]->()
      -[:FRIEND]->(fof:User)
RETURN DISTINCT fof.name;
FIN_CY

bloc "bloc 7-6 (7.3.4 Utiliser Neo4j Browser)"
$CS <<'FIN_CY' 2>&1 | couper 40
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

bloc "bloc 7-12 (7.4Créer des contraintes et des index)"
$CS <<'FIN_CY' 2>&1 | couper 40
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

bloc "bloc 7-13 (7.4Créer des contraintes et des index)"
$CS <<'FIN_CY' 2>&1 | couper 90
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
// Créer la propriété location à partir de lat et de lng
MATCH (g:Geolocation)
SET g.location = point({latitude: g.lat, longitude: g.lng});
// Index de points, pour les requêtes spatiales
CREATE POINT INDEX geo_location
FOR (g:Geolocation) ON (g.location);
// Lister les contraintes et les index
SHOW CONSTRAINTS;
SHOW INDEXES;
FIN_CY

bloc "bloc 7-14 (7.4Créer des contraintes et des index)"
$CS <<'FIN_CY' 2>&1 | couper 40
CALL db.awaitIndexes(300);
// Codes postaux à moins de 2 km du centre de São Paulo
PROFILE
MATCH (g:Geolocation)
WHERE point.distance(g.location,
        point({latitude: -23.5505, longitude: -46.6333})) < 2000
RETURN count(g) AS codes_postaux;
FIN_CY

bloc "bloc 7-15 (Trouver tous les nœuds d’une étiquette)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Cypher : Simple et direct
MATCH (c:Customer)
RETURN c;
FIN_CY

bloc "bloc 7-16 (Filtrer sur des propriétés dans le motif)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Cypher : Filtrage intégré dans le pattern
MATCH (c:Customer {state: 'SP', city: 'sao paulo'})
RETURN c.customer_id, c.customer_unique_id;
FIN_CY

bloc "bloc 7-17 (Suivre des relations)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Cypher : Pattern visuel intuitif
MATCH (c:Customer)-[:PLACED]->(o:Order)
RETURN c.customer_unique_id, o.order_id;
FIN_CY

bloc "bloc 7-18 (OPTIONAL MATCH)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Retourne TOUS les clients, même ceux sans commande
MATCH (c:Customer)
OPTIONAL MATCH (c)-[:PLACED]->(o:Order)
RETURN c.customer_unique_id, COUNT(o) as order_count;
FIN_CY

bloc "bloc 7-19 (Motifs de longueur variable)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Produits achetés par un client : un chemin de trois
// relations, de types PLACED, CONTAINS puis OF_PRODUCT
// (identifiant d'un client du jeu de données)
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED|CONTAINS|OF_PRODUCT*3]->(p:Product)
RETURN DISTINCT p.product_id;
FIN_CY

bloc "bloc 7-20 (Créer des nœuds)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Cypher : Création flexible, propriétés dynamiques
CREATE (c:Customer {
    customer_id: 'CUST_001',
    city: 'São Paulo',
    state: 'SP',
    signup_date: datetime(),
    preferences: ['electronics', 'books']
});
FIN_CY

bloc "bloc 7-21 (Créer des relations qui portent des propriétés)"
$CS <<'FIN_CY' 2>&1 | couper 40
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

bloc "bloc 7-22 (Différence entre CREATE, MATCH et MERGE)"
$CS <<'FIN_CY' 2>&1 | couper 40
// MATCH : trouve le client, ou ne retourne rien
MATCH (c:Customer {customer_id: 'CUST_001'}) RETURN c;
// CREATE : crée un nouveau nœud, sauf si une contrainte l'interdit
CREATE (c:Customer {customer_id: 'CUST_001'}) RETURN c;
// MERGE : trouve le client ou le crée
MERGE (c:Customer {customer_id: 'CUST_001'}) RETURN c;
FIN_CY

bloc "bloc 7-23 (Filtrer sur des propriétés)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Commandes livrées depuis 2018 dans deux États
MATCH (c:Customer)-[:PLACED]->(o:Order)
WHERE c.state IN ['SP', 'RJ']
  AND o.purchase_timestamp >= datetime('2018-01-01')
  AND o.status = 'delivered'
RETURN c.customer_unique_id, COUNT(o) AS delivered_orders;
FIN_CY

bloc "bloc 7-24 (Filtrer sur l’existence d’un motif)"
$CS <<'FIN_CY' 2>&1 | couper 40
// Clients qui n'ont publié aucun avis sur un produit acheté
MATCH (c:Customer)-[:PLACED]->(:Order)
      -[:CONTAINS]->(:OrderItem)-[:OF_PRODUCT]->(p:Product)
WHERE NOT EXISTS {
  (c)-[:WROTE]->(:Review)-[:ABOUT]->(p)
}
RETURN DISTINCT c.customer_unique_id AS customers_without_reviews;
FIN_CY

bloc "bloc 7-25 (7.5.4 Fonctions d’agrégation)"
$CS <<'FIN_CY' 2>&1 | couper 40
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

bloc "bloc 7-26 (Rassembler des valeurs avec COLLECT)"
$CS <<'FIN_CY' 2>&1 | couper 40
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

bloc "bloc 7-27 (Les outils d’analyse des requêtes)"
$CS <<'FIN_CY' 2>&1 | couper 40
EXPLAIN
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED]->(o:Order)
RETURN c.customer_id, COUNT(o) AS order_count;
FIN_CY

bloc "bloc 7-28 (Les outils d’analyse des requêtes)"
$CS <<'FIN_CY' 2>&1 | couper 40
PROFILE
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED]->(o:Order)-[:CONTAINS]->(oi:OrderItem)
WHERE oi.price > 100
RETURN c.customer_id,
       SUM(oi.price) AS total_high_value_purchases;
FIN_CY

bloc "7.5.5 : exemples des deux tableaux de résumé, complétés en requêtes entières"
$CS <<'FIN_CY' 2>&1 | couper 90
CREATE (n:Person {name: 'Alice'});
MERGE (n:Person {id: '123'}) ON CREATE SET n.created = timestamp() ON MATCH SET n.updated = timestamp() RETURN n.id, n.created IS NOT NULL AS cree;
MERGE (n:Person {id: '123'}) ON CREATE SET n.created = timestamp() ON MATCH SET n.updated = timestamp() RETURN n.id, n.updated IS NOT NULL AS modifie;
MATCH (n:Person {name: 'Alice'}) SET n.age = 30, n:Active RETURN labels(n), n.age;
MATCH (n:Person) WHERE n.age > 18 RETURN n.name, n.age;
MATCH (p:Person) OPTIONAL MATCH (p)-[:KNOWS]->(f) RETURN p.name, p.id, f;
MATCH (n:Person) WITH n, count(*) as cnt RETURN n.name, cnt ORDER BY n.name DESC SKIP 1 LIMIT 10;
MATCH (n:Person) RETURN DISTINCT n.city;
MATCH (n:Person) WHERE EXISTS { (n)-[:KNOWS]->() } RETURN count(n) AS avec_ami;
MATCH (n:Person) RETURN n.name, CASE WHEN n.age > 18 THEN 'adult' END AS groupe;
MATCH (n:Person {name: 'Alice'}) REMOVE n.age, n:Inactive RETURN n.age;
CALL () { MATCH (c:Customer) RETURN c.city AS ville UNION MATCH (s:Seller) RETURN s.city AS ville } RETURN count(*) AS villes_distinctes;
UNWIND [1,2,3] as x RETURN x;
FOREACH (x IN [1,2,3] | CREATE (:Node {val: x}));
MATCH (n:Node) DELETE n;
MATCH (n:Person) DETACH DELETE n;
FIN_CY

bloc "bloc A12-2 (Exercice 7.2 : passer du relationnel au graphe)"
$CS <<'FIN_CY' 2>&1 | couper 70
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

bloc "bloc A12-3 (Exercice 7.3 : recommander des activités)"
$CS <<'FIN_CY' 2>&1 | couper 70
MATCH (moi:Membre {id: 58})-[:SUIT]->(:Activite)
      <-[:SUIT]-(autre:Membre)-[:SUIT]->(reco:Activite)
WHERE autre <> moi
  AND NOT (moi)-[:SUIT]->(reco)
RETURN reco.nom AS activite,
       count(DISTINCT autre) AS membres
ORDER BY membres DESC;
FIN_CY

bloc "bloc A12-4 (Exercice 7.4 : les amis d’amis)"
$CS <<'FIN_CY' 2>&1 | couper 70
// Données d'essai : un troisième membre et deux amitiés
MERGE (n:Membre {id: 91}) SET n.nom = 'Nadia Roy';
UNWIND [[27, 58], [58, 91]] AS l
MATCH (a:Membre {id: l[0]}), (b:Membre {id: l[1]})
MERGE (a)-[:AMI_DE {depuis: date('2024-01-15')}]->(b);

MATCH (moi:Membre {id: 27})-[:AMI_DE]-(ami:Membre)
      -[:AMI_DE]-(fof:Membre)
WHERE fof <> moi
  AND NOT (moi)-[:AMI_DE]-(fof)
RETURN fof.nom AS ami_d_ami, count(DISTINCT ami) AS communs
ORDER BY communs DESC;
FIN_CY

bloc "bloc A12-5 (Exercice 7.5 : optimiser une requête)"
$CS <<'FIN_CY' 2>&1 | couper 70
DROP CONSTRAINT customer_id_unique IF EXISTS;

PROFILE MATCH (c:Customer) WHERE c.customer_id = '8d4537e0c82f0e447a03e88a7113db2c'
RETURN c;

CREATE CONSTRAINT customer_id_unique IF NOT EXISTS
FOR (c:Customer) REQUIRE c.customer_id IS UNIQUE;

PROFILE MATCH (c:Customer) WHERE c.customer_id = '8d4537e0c82f0e447a03e88a7113db2c'
RETURN c;
FIN_CY

echo "--- exercice 7.2, seconde exécution (attendu : 2 membres, 2 activités, 3 relations SUIT, puis le membre 91 de l'exercice 7.4)"
$CS <<'FIN_CY'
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
MATCH ()-[s:SUIT]->() RETURN count(s) AS suit;
FIN_CY
bloc "7.7 : commandes réservées à l'édition Enterprise (attendu : refus)"
echo "CREATE DATABASE ventes TOPOLOGY 3 PRIMARIES 2 SECONDARIES; CREATE COMPOSITE DATABASE ventes; SHOW DATABASES YIELD name, currentStatus;" | $CS 2>&1 | couper 20
bloc "Fin du chapitre 7"
