#!/usr/bin/env bash
# Exécute les solutions du corrigé Neo4j (version du 22 décembre 2026) sur un graphe
# rechargé à neuf. Seuls ajouts : CALL db.awaitIndexes() au défi 6A et la création
# du client CUST_NEW_001 (exercice 1.1 du guide), prérequis du défi 2A.
# Usage : ./verification/verif_annexe_a3.sh
cd "$(dirname "$0")/.." || exit 1
RACINE="$(pwd)"
OUT="$RACINE/verification/resultats_annexe_a3.txt"
exec > >(tee "$OUT") 2>&1
stop() { echo "!! ARRÊT : $1"; exit 1; }
bloc() { echo; echo "=================================================================="; echo "== $1"; }
echo "# Corrigé Neo4j ; $(date)"; echo "# $(uname -a)"
docker info >/dev/null 2>&1 || stop "Docker Desktop n'est pas démarré"
cd ch07-neo4j || exit 1
for d in Neo4j_projet leveldb-tp; do
  if [ -d "$d" ]; then git -C "$d" pull -q --ff-only || stop "mise à jour de $d"
  else git clone -q "https://github.com/rodNTprojects/$d.git" || stop "clonage de $d"; fi
  echo "$d : $(git -C "$d" log -1 --format='%h %ad' --date=short)"
done
cp leveldb-tp/data/*.csv import/ || stop "copie des fichiers CSV"
docker compose down -v >/dev/null 2>&1
docker compose up -d || stop "démarrage de Neo4j"
pret=0
for i in $(seq 1 90); do
  docker exec neo4j cypher-shell -u neo4j -p MotDePasse123 'RETURN 1' >/dev/null 2>&1 && { pret=1; break; }; sleep 2
done
[ $pret = 1 ] || stop "Neo4j ne répond pas"
cs() { docker exec -i neo4j cypher-shell -u neo4j -p MotDePasse123 --format "${1:-plain}"; }
echo "CALL dbms.components() YIELD name, versions, edition RETURN *;" | cs

bloc "Chargement"
sed 's/^:auto //' Neo4j_projet/script_chargement.cypher | cs || stop "chargement"
echo "CALL db.awaitIndexes(600);" | cs

BILAN=""
controle() { # libellé, valeur attendue, requête renvoyant une seule valeur
  local v; v="$(echo "$3" | cs | tail -n 1 | tr -d '\r')"
  local e="OK   "; [ "$v" = "$2" ] || e="ÉCART"
  BILAN="$BILAN$e  $1 : attendu $2, obtenu $v"$'\n'
}
controle "Geolocation" 19015 "MATCH (n:Geolocation) RETURN count(n);"
controle "ClosedLead" 842 "MATCH (n:ClosedLead) RETURN count(n);"
controle "CONVERTED_TO" 842 "MATCH ()-[r:CONVERTED_TO]->() RETURN count(r);"
controle "BECAME" 380 "MATCH ()-[r:BECAME]->() RETURN count(r);"
controle "Review" 98410 "MATCH (n:Review) RETURN count(n);"

echo "MERGE (c:Customer {customer_id: 'CUST_NEW_001'}) ON CREATE SET c.customer_unique_id='UUID_NEW_001', c.zip_code_prefix=1310, c.city='sao paulo', c.state='SP';" | cs

bloc "Défi 1A"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 1A"$'\n'
// 1. Vérifier si la géolocalisation existe pour Rio de Janeiro (code postal 20021)
MATCH (g:Geolocation {zip_code_prefix: 20021})
RETURN g;
// Si la géolocalisation n'existe pas, il faut utiliser un code postal existant
// Trouvons un code postal de Rio de Janeiro
MATCH (g:Geolocation)
WHERE g.state = 'RJ' AND g.city CONTAINS 'rio'
RETURN g.zip_code_prefix
LIMIT 5;
// 2. Créer le vendeur et le lier à une géolocalisation existante
MATCH (g:Geolocation {zip_code_prefix: 20021})
CREATE (s:Seller {
seller_id: 'SELLER_TEAM_A_001',
zip_code_prefix: 20021,
city: 'rio de janeiro',
state: 'RJ'
})
CREATE (s)-[:LOCATED_IN]->(g)
RETURN s, g;
// 3. Vérification en une seule requête
MATCH (s:Seller {seller_id: 'SELLER_TEAM_A_001'})-[:LOCATED_IN]->(g:Geolocation)
RETURN s.seller_id AS seller_id,
s.city AS seller_city,
s.state AS seller_state,
g.zip_code_prefix AS zip_code_prefix,
g.lat AS latitude,
g.lng AS longitude;
FIN_CY

bloc "Défi 1B"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 1B"$'\n'
// 1. Vérifier que la catégorie existe
MATCH (cat:Category {name: 'esporte_lazer'})
RETURN cat.name, cat.name_english;
// 2. Créer le produit
CREATE (p:Product {
product_id: 'PROD_TEAM_B_001',
name_length: 60,
description_length: 500,
photos_qty: 8,
weight_g: 1250.75,
length_cm: 35.0,
height_cm: 25.0,
width_cm: 10.0
})
RETURN p;
// 3. Créer la relation BELONGS_TO
MATCH (p:Product {product_id: 'PROD_TEAM_B_001'})
MATCH (cat:Category {name: 'esporte_lazer'})
CREATE (p)-[:BELONGS_TO]->(cat)
RETURN p, cat;
// 4. Retourner le produit avec sa catégorie en un seul résultat
MATCH (p:Product {product_id: 'PROD_TEAM_B_001'})-[:BELONGS_TO]->(cat:Category)
RETURN p.product_id AS product_id,
p.weight_g AS weight,
p.length_cm AS length,
p.height_cm AS height,
p.width_cm AS width,
p.photos_qty AS photos_qty,
cat.name AS category,
cat.name_english AS category_english;
FIN_CY

bloc "Défi 2A"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 2A"$'\n'
// 1. Vérifier que les 2 produits utilisés existent
MATCH (p:Product)
WHERE p.product_id IN ['1e9e8ef04dbcff4541ed26657ea517e5',
'3aa071139cb16b67ca9e5dea641aaa2f']
RETURN p.product_id;
// Doit renvoyer 2 lignes. Sinon, choisir 2 autres produits existants.
// 2. Créer la commande
MATCH (c:Customer {customer_id: 'CUST_NEW_001'})
CREATE (o:Order {
order_id: 'ORD_TEAM_A_001',
status: 'shipped',
purchase_timestamp: datetime()
})
CREATE (c)-[:PLACED]->(o)
RETURN c, o;
// 3. Créer les 2 OrderItems
MATCH (o:Order {order_id: 'ORD_TEAM_A_001'})
MATCH (p1:Product {product_id: '1e9e8ef04dbcff4541ed26657ea517e5'})
MATCH (p2:Product {product_id: '3aa071139cb16b67ca9e5dea641aaa2f'})
CREATE (oi1:OrderItem {
composite_id: 'ORD_TEAM_A_001_1',
order_item_id: 1,
price: 150.00,
freight_value: 15.00
})
CREATE (oi2:OrderItem {
composite_id: 'ORD_TEAM_A_001_2',
order_item_id: 2,
price: 89.90,
freight_value: 12.50
})
CREATE (o)-[:CONTAINS]->(oi1)
CREATE (o)-[:CONTAINS]->(oi2)
CREATE (oi1)-[:OF_PRODUCT]->(p1)
CREATE (oi2)-[:OF_PRODUCT]->(p2)
RETURN o, oi1, oi2, p1, p2;
// 4. Créer le Payment : valeur totale = somme des PRIX des items (énoncé)
MATCH (o:Order {order_id: 'ORD_TEAM_A_001'})-[:CONTAINS]->(oi:OrderItem)
WITH o, sum(oi.price) AS total_amount
CREATE (pay:Payment {
composite_id: 'ORD_TEAM_A_001_1',
payment_sequential: 1,
payment_type: 'credit_card',
installments: 3,
payment_value: total_amount
})
CREATE (o)-[:PAID_BY]->(pay)
RETURN pay, pay.payment_value AS calculated_total;             // attendu : 239.9
// 5. Retourner le chemin complet
MATCH path = (c:Customer {customer_id: 'CUST_NEW_001'})
-[:PLACED]->(o:Order {order_id: 'ORD_TEAM_A_001'})
-[:CONTAINS]->(oi:OrderItem)
-[:OF_PRODUCT]->(p:Product)
RETURN path;
FIN_CY

bloc "Défi 2B"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 2B"$'\n'
// Étape 1 : Trouver un vendeur de RJ
MATCH (s:Seller)-[:LOCATED_IN]->(g:Geolocation {state: 'RJ'})
WITH s.seller_id AS vendeur_id
LIMIT 1
// Étape 2 : Créer les nœuds et relations
MATCH (s:Seller {seller_id: vendeur_id})
CREATE (ql:QualifiedLead {
mql_id: 'MQL_TEAM_B_001',
origin: 'social_media',
first_contact_date: datetime()
})
CREATE (cl:ClosedLead {
mql_id: 'MQL_TEAM_B_001',
business_segment: 'home_decor',
won_date: datetime()
})
MERGE (ql)-[:CONVERTED_TO]->(cl)
MERGE (cl)-[:BECAME]->(s)
// Étape 3 : Retourner le chemin
WITH ql, cl, s
MATCH path = (ql)-[:CONVERTED_TO]->(cl)-[:BECAME]->(s)-[:LOCATED_IN]->(g:Geolocation)
RETURN path;
FIN_CY

bloc "Défi 3A"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 3A"$'\n'
// 1. Ventes, revenu et vendeurs par produit de la catégorie
MATCH (p:Product)-[:BELONGS_TO]->(:Category {name: 'cama_mesa_banho'})
MATCH (s:Seller)-[:SOLD]->(oi:OrderItem)-[:OF_PRODUCT]->(p)
WITH p,
count(oi)         AS nombre_ventes,
sum(oi.price)     AS revenu_total,
count(DISTINCT s) AS nb_vendeurs
WHERE nombre_ventes >= 5
// 2. Note moyenne des reviews (seuls les produits avec reviews peuvent avoir une note >= 4)
MATCH (r:Review)-[:ABOUT]->(p)
WITH p, nombre_ventes, revenu_total, nb_vendeurs, avg(r.score) AS note_moyenne
WHERE note_moyenne >= 4.0
RETURN p.product_id                   AS product_id,
nombre_ventes,
round(note_moyenne, 2)         AS note_moyenne,
round(revenu_total, 2)         AS revenu_total,
nb_vendeurs                    AS nombre_vendeurs
ORDER BY revenu_total DESC
LIMIT 15;
FIN_CY

bloc "Défi 3B"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 3B"$'\n'
MATCH (s:Seller)-[:LOCATED_IN]->(g:Geolocation)
MATCH (s)-[:SOLD]->(oi:OrderItem)-[:OF_PRODUCT]->(p:Product)
-[:BELONGS_TO]->(cat:Category)
WHERE g.state = 'RJ'
WITH s,
collect(DISTINCT cat.name) AS categories,
count(oi) AS total_items,
sum(oi.price) AS total_revenue
WHERE size(categories) >= 3
AND total_revenue > 1000
RETURN s.seller_id,
categories,
total_items,
total_revenue
ORDER BY total_revenue DESC
LIMIT 15;
FIN_CY

bloc "Défi 4A"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 4A"$'\n'
MATCH (cat:Category)<-[:BELONGS_TO]-(p:Product)
<-[:OF_PRODUCT]-(oi:OrderItem)
WITH cat,
count(DISTINCT p) AS product_count,
count(oi) AS total_sales,
sum(oi.price) AS total_revenue,
avg(oi.price) AS avg_price,
min(oi.price) AS min_price,
max(oi.price) AS max_price
WHERE total_sales >= 50
WITH cat,
product_count,
total_sales,
total_revenue,
avg_price,
min_price,
max_price,
((max_price - min_price) / avg_price * 100) AS marge_potentielle
RETURN cat.name_english AS category,
product_count,
total_sales,
round(total_revenue, 2) AS total_revenue,
round(avg_price, 2) AS avg_price,
round(min_price, 2) AS min_price,
round(max_price, 2) AS max_price,
round(marge_potentielle, 2) AS marge_potentielle_pct
ORDER BY total_revenue DESC
LIMIT 10;
FIN_CY

bloc "Défi 4B"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 4B"$'\n'
// 1. Une ligne par commande, avec son montant et son nombre d'articles
MATCH (c:Customer)-[:PLACED]->(o:Order)
OPTIONAL MATCH (o)-[:CONTAINS]->(oi:OrderItem)
WITH c, o,
count(oi)                  AS nb_items,
coalesce(sum(oi.price), 0) AS montant
// 2. Agrégation par état
WITH c.state AS state,
count(DISTINCT c.customer_unique_id) AS customer_count,
count(o)                             AS order_count,
sum(montant)                         AS total_spent,
sum(nb_items)                        AS total_items,
sum(CASE WHEN o.status = 'delivered' THEN 1 ELSE 0 END) AS delivered_count
WHERE order_count >= 100
RETURN state,
customer_count,
order_count,
round(total_spent / order_count, 2)                      AS avg_basket,
round(toFloat(total_items) / order_count, 2)             AS avg_items_per_order,
round(100.0 * delivered_count / order_count, 2)          AS delivery_success_rate_pct
ORDER BY avg_basket DESC
LIMIT 10;
FIN_CY

bloc "Défi 5A"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 5A"$'\n'
// Étape 1 : un client ayant acheté au moins 2 produits distincts (avec catégorie)
MATCH (c:Customer)-[:PLACED]->(:Order)-[:CONTAINS]->(:OrderItem)
-[:OF_PRODUCT]->(p:Product)-[:BELONGS_TO]->(:Category)
WITH c, collect(DISTINCT p) AS achetes
WHERE size(achetes) >= 2
WITH c, achetes
LIMIT 1
// Étape 2 : catégories déjà achetées
UNWIND achetes AS pa
MATCH (pa)-[:BELONGS_TO]->(cat:Category)
WITH c, achetes, collect(DISTINCT cat) AS categories
// Étape 3 : pour chaque catégorie, les 3 produits les plus vendus non encore achetés
UNWIND categories AS cat
CALL {
WITH cat, achetes
MATCH (rec:Product)-[:BELONGS_TO]->(cat)
WHERE NOT rec IN achetes
MATCH (oi:OrderItem)-[:OF_PRODUCT]->(rec)
WITH rec, count(oi) AS nombre_ventes, avg(oi.price) AS prix_moyen
ORDER BY nombre_ventes DESC
LIMIT 3
RETURN rec, nombre_ventes, prix_moyen
}
// Étape 4 : note moyenne (si disponible)
OPTIONAL MATCH (r:Review)-[:ABOUT]->(rec)
WITH rec, cat, nombre_ventes, prix_moyen, avg(r.score) AS note_moyenne
RETURN rec.product_id               AS product_id,
cat.name                     AS categorie,
nombre_ventes,
round(note_moyenne, 2)       AS note_moyenne,
round(prix_moyen, 2)         AS prix_moyen
ORDER BY nombre_ventes DESC
LIMIT 10;
FIN_CY

bloc "Défi 5B"
cs plain <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 5B"$'\n'
// 1. Les 10 produits les plus vendus (avec leur prix moyen de vente)
MATCH (oi:OrderItem)-[:OF_PRODUCT]->(p1:Product)
WITH p1, count(oi) AS ventes, avg(oi.price) AS prix1
ORDER BY ventes DESC
LIMIT 10
// 2. Pour chacun, les 2 produits les plus souvent achetés dans la même commande
CALL {
WITH p1
MATCH (p1)<-[:OF_PRODUCT]-(:OrderItem)<-[:CONTAINS]-(o:Order)
-[:CONTAINS]->(:OrderItem)-[:OF_PRODUCT]->(p2:Product)
WHERE p2 <> p1
WITH p2, count(DISTINCT o) AS achats_ensemble
ORDER BY achats_ensemble DESC
LIMIT 2
RETURN p2, achats_ensemble
}
// 3. Prix moyen du produit complémentaire (sur toutes ses ventes)
CALL {
WITH p2
MATCH (oi2:OrderItem)-[:OF_PRODUCT]->(p2)
RETURN avg(oi2.price) AS prix2
}
OPTIONAL MATCH (p1)-[:BELONGS_TO]->(cat1:Category)
OPTIONAL MATCH (p2)-[:BELONGS_TO]->(cat2:Category)
RETURN p1.product_id            AS product_principal_id,
p2.product_id            AS product_complementaire_id,
cat1.name                AS categorie_principale,
cat2.name                AS categorie_complementaire,
achats_ensemble          AS nombre_achats_ensemble,
round(prix1, 2)          AS prix_moyen_principal,
round(prix2, 2)          AS prix_moyen_complementaire,
round(prix1 + prix2, 2) AS revenu_potentiel_bundle
ORDER BY nombre_achats_ensemble DESC
LIMIT 20;
FIN_CY

bloc "Défi 6A"
cs verbose <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 6A"$'\n'
// 0. Retirer l'index existant pour pouvoir mesurer « sans index »
DROP INDEX review_score IF EXISTS;
// 1. AVANT : requête sans index
PROFILE
MATCH (r:Review {score: 5})<-[:WROTE]-(c:Customer)
WITH DISTINCT c
MATCH (c)-[:PLACED]->(:Order)-[:CONTAINS]->(oi:OrderItem)
WITH c, sum(oi.price) AS total_spent
WHERE total_spent > 500
RETURN c.customer_id AS customer_id, round(total_spent, 2) AS total_spent
ORDER BY total_spent DESC;
// Relever : db hits, temps. Plan attendu : NodeByLabelScan (Review) + Filter (score = 5)
// 2. Créer l'index approprié
CREATE INDEX review_score IF NOT EXISTS
FOR (r:Review) ON (r.score);
CALL db.awaitIndexes();
// 3. APRÈS : même requête, réexécutée
PROFILE
MATCH (r:Review {score: 5})<-[:WROTE]-(c:Customer)
WITH DISTINCT c
MATCH (c)-[:PLACED]->(:Order)-[:CONTAINS]->(oi:OrderItem)
WITH c, sum(oi.price) AS total_spent
WHERE total_spent > 500
RETURN c.customer_id AS customer_id, round(total_spent, 2) AS total_spent
ORDER BY total_spent DESC;
// Relever : db hits, temps. Plan attendu : NodeIndexSeek sur Review(score)
// 4. Documentation attendue (mesures de référence sur la base de test)
// - AVANT : NodeByLabelScan sur Review + Filter → ≈ 1 125 000 db hits au total
// - APRÈS : NodeIndexSeek sur Review(score)     → ≈ 887 000 db hits au total
// - Gain : ≈ -21 % sur le total ; ≈ -81 % sur la lecture des avis (295 245 → 56 911)
// - Résultat identique avant / après : 1 999 clients
// - Index créé : review_score sur Review(score), justifié par le filtre score = 5
// - Gain limité, pour deux raisons attendues dans la justification :
//   * faible sélectivité : environ 58 % des avis ont la note 5 ;
//   * les parcours WROTE / PLACED / CONTAINS (≈ 700 000 db hits) ne changent pas,
//     car aucun index de propriété ne peut les accélérer.
// - Les chiffres exacts varient selon la machine et la version de Neo4j : comparer
//   les ordres de grandeur, pas les valeurs exactes.
FIN_CY

bloc "Défi 6B"
cs verbose <<'FIN_CY' || BILAN="${BILAN}ERREUR  défi 6B"$'\n'
// VERSION 1: Avec agrégation COUNT
PROFILE
MATCH (s:Seller)-[:SOLD]->()-[:OF_PRODUCT]->(p:Product)
-[:BELONGS_TO]->(cat:Category)
WITH s, count(DISTINCT cat) AS category_count
WHERE category_count >= 5
RETURN s.seller_id, category_count
ORDER BY category_count DESC;
// VERSION 2: Avec COLLECT + size()
PROFILE
MATCH (s:Seller)-[:SOLD]->()-[:OF_PRODUCT]->(p:Product)
-[:BELONGS_TO]->(cat:Category)
WITH s, collect(DISTINCT cat.name) AS categories
WHERE size(categories) >= 5
RETURN s.seller_id, size(categories) AS category_count
ORDER BY category_count DESC;
// Comparaison : à MESURER par l'équipe (db hits, temps, étapes du plan).
// Attendu : plans presque identiques ; COUNT(DISTINCT) évite de construire une liste
// par vendeur, d'où un léger avantage en mémoire pour la version 1.
// VERSION 3 : plus optimisée, en matérialisant la relation vendeur → catégorie
// (dénormalisation, calculée une seule fois)
MATCH (s:Seller)-[:SOLD]->()-[:OF_PRODUCT]->()-[:BELONGS_TO]->(cat:Category)
WITH DISTINCT s, cat
CALL { WITH s, cat MERGE (s)-[:SELLS_IN]->(cat) } IN TRANSACTIONS OF 1000 ROWS;
PROFILE
MATCH (s:Seller)
WITH s, COUNT { (s)-[:SELLS_IN]->() } AS category_count
WHERE category_count >= 5
RETURN s.seller_id, category_count
ORDER BY category_count DESC;
FIN_CY

a3="$(sed -n '/^== Défi 3A/,/^== Défi 3B/p' "$OUT" | grep -m1 -o '29997\.36')"
if [ -n "$a3" ]; then BILAN="${BILAN}OK     3A : revenu 29997.36 présent"$'\n'; else BILAN="${BILAN}ÉCART  3A : revenu 29997.36 absent"$'\n'; fi
BASE="MATCH (r:Review {score: 5})<-[:WROTE]-(c:Customer)"
FIN="-[:PLACED]->(:Order)-[:CONTAINS]->(oi:OrderItem)"
controle "6A, lignes par customer_id" 1999 "$BASE WITH DISTINCT c MATCH (c)$FIN WITH c, sum(oi.price) AS t WHERE t > 500 RETURN count(*);"
controle "6A, clients par customer_unique_id" 2128 "MATCH (c:Customer) WITH c.customer_unique_id AS u, collect(c) AS comptes WHERE any(x IN comptes WHERE EXISTS { (x)-[:WROTE]->(:Review {score: 5}) }) UNWIND comptes AS c2 MATCH (c2)-[:PLACED]->(:Order)-[:CONTAINS]->(oi:OrderItem) WITH u, sum(oi.price) AS t WHERE t > 500 RETURN count(*);"
bloc "Index présents à la fin"
echo "SHOW INDEXES YIELD name, labelsOrTypes, properties, state, readCount RETURN * ORDER BY name;" | cs
bloc "BILAN"; printf '%s' "$BILAN"
echo; echo "Résultats complets : $OUT"
