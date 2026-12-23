# Chapitre 3 : Accéder à une BD à partir d’un programme

## 1. Prérequis

- le serveur PostgreSQL du chapitre 2 (dossier ch02-postgresql), démarré,
- pour Java (sections 3.4 et 3.11) : un JDK 21 et Maven 3.9, ou un environnement comme IntelliJ IDEA qui les fournit,
- pour Python (section 3.6) : Python 3.12 ou plus récent,
- pour Node.js (sections 3.7 et 3.8) : Node.js 22 LTS ou plus récent,
- pour ODBC (section 3.5) : le pilote psqlODBC, offert par le projet PostgreSQL pour Windows, macOS et Linux.

Les exemples JDBC et Python ont été vérifiés avec PostgreSQL 16, pgJDBC 42.7 et psycopg 3 ; les exemples Prisma, Spring Data JPA, Django, Testcontainers et ODBC suivent la documentation officielle de ces outils.

## 2. Installer

Ce chapitre n’ajoute aucun serveur : il utilise le conteneur pg-club du chapitre 2. Le dossier ch03-acces-programme du dépôt contient un projet Maven (java/pom.xml), les dépendances Python (python/requirements.txt) et Node.js (node/package.json), ainsi que les fichiers de données. Installez les dépendances une fois :
```
cd bd-modernes/ch03-acces-programme
(cd java && mvn -q dependency:resolve)
python3 -m venv .venv && source .venv/bin/activate
pip install -r python/requirements.txt
(cd node && npm install)
```
Sous Windows, activez l’environnement virtuel Python avec .venv\Scripts\activate.

## 3. Autres méthodes d’installation

- **JDK** : Eclipse Temurin (adoptium.net) pour Windows, macOS et Linux, ou `brew install openjdk@21` sous macOS,
- **Maven** : maven.apache.org, ou `brew install maven` et `sudo apt install maven`,
- **psqlODBC** : l’installateur de postgresql.org pour Windows, `brew install psqlodbc` sous macOS et `sudo apt install odbc-postgresql` sous Ubuntu.

## 4. Vérifier l’installation

Le programme python/verifier.py se connecte à la base club et affiche la version du serveur et le nombre de membres :
```
python python/verifier.py
```
Résultat attendu :
```
Connexion réussie : PostgreSQL 18.1
Membres : 31
Fichiers de données : vins.csv, Films.json, clients_utf8.xml, films_utf8.xml, personnes_utf8.xml, nouveaux.csv
```
Le numéro de version exact du serveur peut différer. Pour Java, la commande `mvn -q compile` du dossier java doit se terminer sans erreur.

### Le cycle de vie d’une requête (section 3.1.2)

```bash
python python/demo_cycle.py
```

Montre une requête préparée, la lecture par blocs, les types et la valeur NULL,
puis la reprise d’une transaction après un conflit (la table d’essai est supprimée à la fin).

### .NET (section 3.4.1) et accès asynchrone (section 3.6.1)

```bash
python python/demo_async.py
docker run --rm -v "$PWD/dotnet":/app -w /app \
  -e CLUB_DB="Host=host.docker.internal;Database=club;Username=postgres;Password=MotDePasse123" \
  mcr.microsoft.com/dotnet/sdk:10.0 dotnet run
```

Avec le SDK .NET 10 installé, `cd dotnet && dotnet run` suffit. Ces programmes ne font que lire la base club.
Sous Linux, ajoutez `--add-host=host.docker.internal:host-gateway` à la commande Docker.
Sous Windows, psycopg asynchrone exige la boucle d’événements `SelectorEventLoop` ; le programme la demande déjà.

### Démonstrations des sections 3.3.3 et 3.3.4

Les deux programmes écrivent la réservation 9001 dans la base club, puis la suppriment :
```
(cd java && mvn -q compile exec:java -Dexec.mainClass=DemoDao)
python python/demo_active_record.py
```

### Autres démonstrations

| Section | Programme ou script |
| --- | --- |
| 3.4 | java : Activites et LotReservations |
| 3.5 | python/demo_odbc.py (exige psqlODBC et un DSN nommé club) |
| 3.6 | python/demo_psycopg.py |
| 3.9.3 | python/demo_places.py |
| 3.9.4 | sql/pagination.sql |
| 3.10.2 à 3.10.4 | sql/importation.sql (base vide contenant schema.sql) |
| 3.10.5 | python/importer_excel.py |
| 3.10.6 | python/serveur_api.py et python/importer_api.py |
| 3.10.7 | postgis/compose.yaml et python/importer_geo.py |
| 3.12 | sql/declencheur_essai.sql (schema.sql et declencheur.sql) |

### Node, Spring Data et Testcontainers

| Section | Dossier | Commande |
| --- | --- | --- |
| 3.3.5 | java-spring | mvn spring-boot:run |
| 3.7.2 | node | npx prisma generate && npx tsx src/demo_prisma.ts |
| 3.8 | node (Redis et MongoDB démarrés) | node demo_graphql.js |
| 3.9.6 | java-tests (Docker requis) | mvn test |

## 5. Charger les données

Les fichiers de la section 3.10 et de l’étude de cas sont dans le dossier donnees : vins.csv, Films.json, clients_utf8.xml, films_utf8.xml, personnes_utf8.xml et nouveaux.csv (exercice 3.6). Les sections 3.10.5 et 3.10.7 utilisent inscriptions.xlsx, succursales.geojson et le Shapefile zones. Le fichier compose.yaml du chapitre 2 rend ce dossier visible dans le conteneur pg-club sous le chemin /donnees ; c’est ce chemin qu’utilisent les commandes COPY et pg_read_file du chapitre.
```
docker exec -it pg-club ls /donnees
```

## 6. En cas de problème

- **`mvn` ou `java` est introuvable** : vérifiez que le dossier bin du JDK et de Maven figure dans la variable PATH, puis ouvrez un nouveau terminal,
- **COPY ne trouve pas le fichier** : le chemin est celui du serveur ; utilisez /donnees/vins.csv avec COPY, ou la méta-commande \copy de psql pour un fichier de votre poste,
- **psycopg ne s’installe pas** : installez la variante précompilée, `pip install "psycopg[binary,pool]"`.

## 7. Arrêter et nettoyer

Lorsque vous aurez terminé les exemples du chapitre :
```
deactivate                 # quitte l’environnement Python
docker compose -f ../ch02-postgresql/compose.yaml stop
```
Les tables créées dans ce chapitre (vins, films, client) restent dans la base club ; le script du chapitre 2 remet la base dans son état initial.

## Importer Excel, une API Web et des données géographiques (sections 3.10.5 à 3.10.7)

Depuis le dossier ch03-acces-programme, avec le serveur du chapitre 2 démarré :
```bash
pip install -r python/requirements.txt
python python/importer_excel.py
python python/serveur_api.py          # premier terminal
python python/importer_api.py         # second terminal
docker compose -f postgis/compose.yaml up -d --build
python python/importer_geo.py         # serveur PostGIS, port 5434
```
Les fichiers d'essai (données fictives) sont dans `donnees/` ; `python/creer_fichiers.py` les recrée.
Arrêter PostGIS : `docker compose -f postgis/compose.yaml down`
