# Chapitre 7 : exemples de code du livre

Ce fichier reprend, dans l’ordre du chapitre, les blocs de code du livre « Les bases de données modernes ». Copiez-les plutôt que de les retaper. Le titre de section et la phrase qui précède chaque bloc vous aident à les situer.


## 7.1.2 Modèle de graphes vs modèle relationnel

> Schéma relationnel (SQL), à exécuter dans PostgreSQL et non dans Neo4j

```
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
-- Requête : Trouver les amis d'amis (3 jointures)
SELECT DISTINCT u3.name
FROM users u1
JOIN friendships f1 ON u1.id = f1.user1_id
JOIN friendships f2 ON f1.user2_id = f2.user1_id
JOIN users u3 ON f2.user2_id = u3.id
WHERE u1.name = 'Alice';
```

> Graphe équivalent (Neo4j) :

```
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
```


## 7.3.1 Installer Neo4j avec Docker

> Le fichier compose.yaml du dossier ch07-neo4j démarre le serveur, nommé neo4j, avec le mot de passe MotDePasse123 et la bibliothèque APOC. Il rend aussi le dossier import du dépôt visible par LOAD CSV : Le fichier compose.override.yaml du même dossier, que Docker Compose lit automatiquement, port…

```
% cd bd-modernes/ch07-neo4j
% docker compose up -d
```

> Sans le dépôt, la commande suivante démarre le même serveur, sans APOC :

```
% docker run -d --name neo4j \
      -p 7474:7474 -p 7687:7687 \
      -e NEO4J_AUTH=neo4j/MotDePasse123 \
      -e NEO4J_server_memory_heap_max__size=2G \
      neo4j:2026-community
```


## 7.3.3 Installer Neo4j Community Server sous Linux

> Sous Ubuntu ou Debian, Neo4j s’installe à partir de son dépôt APT. Il faut d’abord ajouter la clé de signature et le dépôt, puis installer le paquet et définir le mot de passe initial avant le premier démarrage :

```
# Clé de signature et dépôt de Neo4j
K=/etc/apt/keyrings/neotechnology.gpg
D="https://debian.neo4j.com stable latest"
sudo mkdir -p /etc/apt/keyrings
wget -O - https://debian.neo4j.com/neotechnology.gpg.key \
  | sudo gpg --dearmor -o $K
sudo chmod a+r $K
echo "deb [signed-by=$K] $D" \
  | sudo tee /etc/apt/sources.list.d/neo4j.list
# Installation et mot de passe initial
sudo apt-get update
sudo apt-get install neo4j
sudo neo4j-admin dbms set-initial-password MotDePasse123
sudo systemctl enable --now neo4j
```


## 7.3.4 Utiliser Neo4j Browser

> Quelques tests :

```
// Vérifier la connexion
RETURN 'Bonjour Neo4j !' AS message;

// Créer un premier nœud de test
CREATE (test:TestNode {name: "Premier test",
                       created: datetime()});

// Vérifier qu'il a été créé
MATCH (test:TestNode) RETURN test;

// Le supprimer
MATCH (test:TestNode) DELETE test;
```


## 7.3.5 Vérifier l’installation et charger les données

> La commande suivante exécute une requête avec l’outil cypher-shell du conteneur :

```
% docker exec -it neo4j cypher-shell -u neo4j \
       -p MotDePasse123 --format plain \
       "RETURN 'Bonjour Neo4j !' AS message;"
```

> Le résultat attendu est le suivant :

```
message
"Bonjour Neo4j !"
```

> Le graphe de commerce électronique de l’étude de cas TechMarket est chargé à partir des fichiers CSV du jeu de données public Olist. Les fichiers CSV se trouvent dans le dépôt compagnon (ch13-registre/donnees/olist.zip) et le script de chargement, dans un autre dépôt du cours. Décompressez les fi…

```
% git clone https://github.com/aapril/bd-modernes.git
% git clone https://github.com/rodNTprojects/Neo4j_projet.git
% unzip -o bd-modernes/ch13-registre/donnees/olist.zip -d import/
% sed 's/^:auto //' Neo4j_projet/script_chargement.cypher \
    | docker exec -i neo4j cypher-shell -u neo4j -p MotDePasse123
```

> Vérifiez ensuite le graphe obtenu. La requête suivante compte les nœuds de chaque étiquette; elle doit trouver notamment 112 650 articles (OrderItem), 103 886 paiements, 99 441 clients, 99 441 commandes, 98 410 avis, 32 951 produits et 3 095 vendeurs :

```
% docker exec neo4j cypher-shell -u neo4j -p MotDePasse123 \
    "MATCH (n) RETURN labels(n)[0] AS etiquette, count(*) AS nb
     ORDER BY nb DESC;"
```

> Lorsque vous aurez terminé les exemples du chapitre, les commandes suivantes libèrent les ressources :

```
% docker compose down -v
```


## 7.4 Créer des contraintes et des index

> Contraintes :

```
// Contrainte d'unicité
CREATE CONSTRAINT customer_id_unique IF NOT EXISTS
FOR (c:Customer) REQUIRE c.customer_id IS UNIQUE;
// Contrainte d'existence (édition Enterprise)
CREATE CONSTRAINT customer_email_exists
FOR (c:Customer) REQUIRE c.email IS NOT NULL;
// Contrainte de type (édition Enterprise)
CREATE CONSTRAINT customer_email_string
FOR (c:Customer) REQUIRE c.email IS :: STRING;
```

> Index :

```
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
```

> La requête suivante utilise l’index de points. Elle compte les codes postaux situés à moins de 2 km d’un point, ici le centre de São Paulo :

```
// Codes postaux à moins de 2 km du centre de São Paulo
PROFILE
MATCH (g:Geolocation)
WHERE point.distance(g.location,
        point({latitude: -23.5505, longitude: -46.6333})) < 2000
RETURN count(g) AS codes_postaux;
```


## Trouver tous les nœuds d’une étiquette

```
// Cypher : Simple et direct
MATCH (c:Customer)
RETURN c;
```


## Filtrer sur des propriétés dans le motif

```
// Cypher : Filtrage intégré dans le pattern
MATCH (c:Customer {state: 'SP', city: 'sao paulo'})
RETURN c.customer_id, c.customer_unique_id;
```


## Suivre des relations

```
// Cypher : Pattern visuel intuitif
MATCH (c:Customer)-[:PLACED]->(o:Order)
RETURN c.customer_unique_id, o.order_id;
```


## OPTIONAL MATCH

```
// Retourne TOUS les clients, même ceux sans commande
MATCH (c:Customer)
OPTIONAL MATCH (c)-[:PLACED]->(o:Order)
RETURN c.customer_unique_id, COUNT(o) as order_count;
```


## Motifs de longueur variable

```
// Produits achetés par un client : un chemin de trois
// relations, de types PLACED, CONTAINS puis OF_PRODUCT
// (identifiant d'un client du jeu de données)
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED|CONTAINS|OF_PRODUCT*3]->(p:Product)
RETURN DISTINCT p.product_id;
```


## Créer des nœuds

```
// Cypher : Création flexible, propriétés dynamiques
CREATE (c:Customer {
    customer_id: 'CUST_001',
    city: 'São Paulo',
    state: 'SP',
    signup_date: datetime(),
    preferences: ['electronics', 'books']
});
```


## Créer des relations qui portent des propriétés

```
// Une relation peut porter ses propres propriétés
MATCH (c:Customer {customer_id: 'CUST_001'})
MATCH (p:Product {product_id: '1dc7685f4fdb9622d84ae2ec658d5bbf'})
CREATE (c)-[v:VIEWED {
    date: datetime(),
    duration_s: 45,
    channel: 'mobile_app'
}]->(p)
RETURN type(v) AS relation, v.duration_s, v.channel;
```


## Différence entre CREATE, MATCH et MERGE

> MERGE : trouve le motif s’il existe, sinon le crée.

```
// MATCH : trouve le client, ou ne retourne rien
MATCH (c:Customer {customer_id: 'CUST_001'}) RETURN c;
// CREATE : crée un nouveau nœud, sauf si une contrainte l'interdit
CREATE (c:Customer {customer_id: 'CUST_001'}) RETURN c;
// MERGE : trouve le client ou le crée
MERGE (c:Customer {customer_id: 'CUST_001'}) RETURN c;
```


## Filtrer sur des propriétés

```
// Commandes livrées depuis 2018 dans deux États
MATCH (c:Customer)-[:PLACED]->(o:Order)
WHERE c.state IN ['SP', 'RJ']
  AND o.purchase_timestamp >= datetime('2018-01-01')
  AND o.status = 'delivered'
RETURN c.customer_unique_id, COUNT(o) AS delivered_orders;
```


## Filtrer sur l’existence d’un motif

```
// Clients qui n'ont publié aucun avis sur un produit acheté
MATCH (c:Customer)-[:PLACED]->(:Order)
      -[:CONTAINS]->(:OrderItem)-[:OF_PRODUCT]->(p:Product)
WHERE NOT EXISTS {
  (c)-[:WROTE]->(:Review)-[:ABOUT]->(p)
}
RETURN DISTINCT c.customer_unique_id AS customers_without_reviews;
```


## 7.5.4 Fonctions d’agrégation

> L’exemple suivant calcule, pour chaque client, le nombre de commandes et d’articles ainsi que les montants dépensés : Dans le jeu de données Olist, la propriété customer_id change à chaque commande : c’est customer_unique_id qui identifie la personne. Les requêtes par client regroupent donc les r…

```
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
```


## Rassembler des valeurs avec COLLECT

```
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
```


## Les outils d’analyse des requêtes

> EXPLAIN : EXPLAIN montre comment Neo4j prévoit d’exécuter votre requête, sans l’exécuter réellement. C’est comme un GPS qui vous montre le trajet avant de partir.

```
EXPLAIN
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED]->(o:Order)
RETURN c.customer_id, COUNT(o) AS order_count;
```

> PROFILE : PROFILE exécute la requête et fournit des statistiques détaillées sur le temps d’exécution et les ressources consommées. C’est le chronomètre de course.

```
PROFILE
MATCH (c:Customer {customer_id: '8d4537e0c82f0e447a03e88a7113db2c'})
      -[:PLACED]->(o:Order)-[:CONTAINS]->(oi:OrderItem)
WHERE oi.price > 100
RETURN c.customer_id,
       SUM(oi.price) AS total_high_value_purchases;
```


## La grappe Neo4j

> Le fichier neo4j.conf de chacun des trois serveurs d’une grappe minimale contient les paramètres suivants; seule l’adresse annoncée change d’un serveur à l’autre :

```
# Adresse d'écoute et adresse annoncée du serveur
server.default_listen_address=0.0.0.0
server.default_advertised_address=srv1
# Serveurs à contacter pour former la grappe
dbms.cluster.endpoints=srv1:6000,srv2:6000,srv3:6000
# Copies primaires et secondaires des nouvelles bases
initial.dbms.default_primaries_count=3
initial.dbms.default_secondaries_count=0
```

> Illustration (édition Enterprise et grappe requises) : la commande CREATE DATABASE qui suit ne s’exécute pas avec l’image Docker du livre.

```
CREATE DATABASE ventes
TOPOLOGY 3 PRIMARIES 2 SECONDARIES;
SHOW DATABASES;
```

> Un exemple de déroulement du consensus Raft est le suivant :

```
1. Client A propose X=1
2. Leader distribue la proposition aux followers
3. Majorité confirme (2/3 ou 3/5)
4. Leader applique et confirme au client
5. Tous les serveurs sont synchronisés
```


## Les bases composites

> Illustration (édition Enterprise requise) : ces commandes ne s’exécutent pas avec l’image Docker du livre et n’ont pas été vérifiées.

```
CREATE COMPOSITE DATABASE ventes;
CREATE ALIAS ventes.ameriques FOR DATABASE `ventes-am`;
CREATE ALIAS ventes.europe FOR DATABASE `ventes-eu`;

UNWIND graph.names() AS g
CALL () {
  USE graph.byName(g)
  MATCH (c:Customer)-[:PLACED]->(o:Order)
  RETURN c.customer_id AS client, o.total AS total
}
RETURN client, total;
```
