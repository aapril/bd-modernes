# Chapitre 7 : Les bases de données graphes (Neo4j)

## 1. Prérequis

- Docker Desktop, démarré, ou Neo4j Desktop (section 7.3.2),
- les fichiers CSV du jeu de données de commerce électronique (section 7.3.5).

Le dépôt utilise l’image neo4j:2026-community et la bibliothèque APOC. Les requêtes Cypher du chapitre ont été vérifiées avec Neo4j 2026.11.0, édition Community. Le script verification/verif_chapitre7.sh du dépôt permet de les exécuter de nouveau sur votre poste.

## 2. Installer

Le fichier compose.yaml du dossier ch07-neo4j démarre le serveur, nommé neo4j, avec le mot de passe MotDePasse123 et la bibliothèque APOC. Il rend aussi le dossier import du dépôt visible par LOAD CSV :
```
cd bd-modernes/ch07-neo4j
docker compose up -d
```

## 3. Vérifier l’installation

La commande suivante exécute une requête avec l’outil cypher-shell du conteneur :
```
docker exec -it neo4j cypher-shell -u neo4j \
       -p MotDePasse123 --format plain \
       "RETURN 'Bonjour Neo4j !' AS message;"
```
Résultat attendu :
```
message
"Bonjour Neo4j !"
```
Neo4j Browser est accessible à l’adresse http://localhost:7474 (section 7.3.4).

## 4. Charger les données

Le graphe de commerce électronique de l’étude de cas TechMarket est chargé à partir des fichiers CSV du jeu de données public Olist. Les fichiers CSV se trouvent dans ce dépôt (ch13-registre/donnees/olist.zip) et le script de chargement, dans un autre dépôt du cours. À partir du dossier ch07-neo4j, décompressez les fichiers dans le dossier import, puis exécutez le script. Le préfixe :auto, propre à Neo4j Browser, est retiré avant l’exécution avec cypher-shell. Le chargement dure environ une minute :
```
git clone https://github.com/rodNTprojects/Neo4j_projet.git
unzip -o ../ch13-registre/donnees/olist.zip -d import/
sed 's/^:auto //' Neo4j_projet/script_chargement.cypher \
    | docker exec -i neo4j cypher-shell -u neo4j -p MotDePasse123
```

## 5. En cas de problème

- **LOAD CSV ne trouve pas le fichier** : le fichier doit se trouver dans le dossier import, et l’adresse s’écrit file:///nom.csv ;
- **le chargement s’arrête sur order_reviews.csv** : la copie des fichiers est périmée ; mettez à jour ce dépôt (`git pull`) et décompressez de nouveau olist.zip ;
- **le chargement manque de mémoire** : augmentez la mémoire allouée à Docker Desktop à au moins 4 Go ;
- **le mot de passe est refusé** : il est fixé au premier démarrage ; supprimez le volume avec `docker compose down -v` pour en changer.

## 6. Arrêter et nettoyer

Lorsque vous aurez terminé les exemples du chapitre :
```
docker compose down -v
```
Avec Neo4j Desktop, arrêtez l’instance dans l’application.
