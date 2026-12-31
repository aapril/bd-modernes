# Les bases de données modernes : dépôt compagnon

Ce dépôt accompagne le livre *Les bases de données modernes* (Alain April, Mathieu Dupuis et Sion Israel Sion, 2027), publié par ses auteurs. La version PDF du livre est gratuite et offerte sur ce site ; cette gratuité ne s’applique pas à la version papier.
Il contient, pour chaque chapitre pratique, les fichiers nécessaires pour installer la technologie, charger les données et vérifier vos résultats sans aide extérieure.

## Obtenir le dépôt

```
git clone https://github.com/aapril/bd-modernes.git
cd bd-modernes
```

Sans Git, téléchargez l’archive ZIP à partir de la page du dépôt (bouton **Code**, puis **Download ZIP**) et décompressez-la.

## Prérequis communs

- **Docker Desktop** (Windows 10 ou 11 avec WSL 2, une version de macOS encore prise en charge par Docker, soit la version courante ou l’une des deux précédentes, puces Intel ou Apple) ou Docker Engine avec le module compose sous Linux. Réservez-lui au moins 4 Go de mémoire, sur un ordinateur qui en compte au moins 8.
- **Git**, pour cloner ce dépôt et ceux des travaux pratiques.
- **Python 3.12** pour les chapitres 3, 4, 8, 10, 11 et 13 (3.12 plutôt que 3.13 : plyvel, au chapitre 13, n’est offert précompilé que pour 3.12 sous Linux).
- Sous macOS, `python3` peut désigner une version plus ancienne (la 3.9 des outils d’Apple) : vérifiez avec `python3 --version` et, au besoin, écrivez `python3.12` au lieu de `python3` pour créer l’environnement virtuel.
- **Un JDK 21 et Maven 3.9** pour les chapitres 3, 9 (JDK 17) et 12.
- **Node.js 22 LTS** pour les chapitres 3 et 5.
- **uv**, le gestionnaire de paquets recommandé par Dagster, pour le chapitre 10.
- **Go 1.22 ou plus récent** pour les travaux pratiques du chapitre 13 (sections 13.10 et 13.11).
- Sous Windows, les scripts `verifier.sh` s’exécutent dans un terminal Ubuntu sous WSL 2 ou dans Git Bash.

## Synthèse des prérequis par chapitre

| Chapitre | Sujet | À installer |
|---|---|---|
| 2 | PostgreSQL | Docker |
| 3 | Accès par programme | serveur du chapitre 2 ; JDK 21, Maven 3.9, Python 3.12, Node.js 22, pilote psqlODBC ; Docker pour PostGIS (section 3.10.7) |
| 4 | Redis | Docker ; serveur du chapitre 2 et Python 3.12 pour l’étude de cas |
| 5 | MongoDB | Docker ; Node.js 22 pour l’exemple Mongoose |
| 6 | TimescaleDB | Docker |
| 7 | Neo4j | Docker ou Neo4j Desktop ; Git et fichiers CSV du jeu de données Olist |
| 8 | Chroma | Python 3.12 à 3.14 ; environ 2 Go d’espace disque pour le modèle |
| 9 | HBase | JDK 17 (ou 11), installation locale sans Docker ; curl et tar |
| 10 | Dagster | Python 3.12, uv, Docker, serveur du chapitre 2 |
| 11 | Lac de données | Docker, Python 3.12 ; serveur du chapitre 2 pour l’étude de cas |
| 12 | Kafka | Docker, JDK 21, Maven 3.9 ; serveur du chapitre 2 pour un exemple |
| 13 | Registres | Python 3.12, Docker, curl ; Go 1.22 pour les travaux pratiques ; LevelDB de Homebrew sous macOS |

Les numéros de version indiquent le minimum recommandé, sauf pour Python au chapitre 13, où la version 3.12 est conseillée, et au chapitre 8, qui demande Python 3.12 à 3.14.

## Conventions

Tous les serveurs utilisent l’utilisateur administrateur indiqué dans le livre et le mot de passe **MotDePasse123** (MinIO : minioadmin / minioadmin).
Arrêtez les conteneurs d’un chapitre (`docker compose stop`) avant de passer au suivant : plusieurs chapitres utilisent des ports voisins.

| Chapitre | Dossier | Conteneurs | Ports |
|---|---|---|---|
| 2, 3, 4, 10, 11 | ch02-postgresql | pg-club, pgadmin | 5432, 5050 |
| 4 | ch04-redis | redis, redisinsight | 6379, 5540 |
| 5 | ch05-mongodb | mongo | 27017 |
| 3 (section 3.10.7) | ch03-acces-programme/postgis | pg-geo | 5434 |
| 6 | ch06-timescaledb | timescaledb | 5433 |
| 7 | ch07-neo4j | neo4j | 7474, 7687 |
| 9 | ch09-hbase | (installation locale) | 16010 |
| 10 | ch10-dagster | citus (section 10.5.2) | 3000, 5435 |
| 11 | ch11-lac-de-donnees | minio | 9000, 9001 |
| 12 | ch12-kafka | kafka | 9092 |
| 12 (section 12.6.1) | ch12-kafka/avro | registre | 8081 |
| 13 | ch13-registre | couchdb | 5984 |

## Organisation de chaque dossier

Chaque dossier `chNN-…` contient un `README.md` qui suit toujours les mêmes sept étapes que la section d’installation du chapitre :
prérequis, installation, autres méthodes, vérification, chargement des données, problèmes fréquents, arrêt et nettoyage.
Il contient aussi `exemples_du_livre.md`, qui reprend tous les blocs de code du chapitre dans l’ordre, pour que vous puissiez les copier.

## Auteurs

Le livre et ce dépôt ont pour auteurs **Alain April**, **Mathieu Dupuis** et **Sion Israel Sion**.
Rodrigue Tonga Naha a rédigé les essais et les exercices du chapitre 7 et préparé les travaux pratiques du chapitre 13. Élaine Soucy a rédigé le chapitre 8 du livre.

## Licences

Le livre et le dépôt n’ont pas la même licence. Ce tableau reprend celles de la page « Licence du livre ».

| Élément | Licence |
|---|---|
| Texte et figures du livre, sauf les exceptions ci-dessous | [CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/deed.fr) |
| Annexe A2 du livre, « Mise à l’échelle de CouchDB », traduite et adaptée d’un [billet de Gareth Bowen](https://gareth.nz/couchdb-filtered-replication.html) | © Gareth Bowen, utilisée avec son autorisation ; aucune licence Creative Commons |
| Questions et requêtes du chapitre 2 adaptées de [PostgreSQL Exercises](https://pgexercises.com/), d’Alisdair Owens | [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/deed.fr) |
| Données du Club Sportif (chapitres 2, 3, 4, 10 et 11), adaptées du même site | licence de type BSD |
| Données de commerce électronique d’Olist (`ch13-registre/donnees`, chapitres 7 et 13), publiées sur Kaggle | [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/deed.fr) |
| Autres exemples de code et scripts du livre et de ce dépôt | [MIT](LICENSE) |

Les extraits du livre cités dans les fichiers `exemples_du_livre.md` gardent la licence du livre ; les blocs de code suivent le tableau.
Les données de l’étude de cas du chapitre 3 (clients, films, personnes) ont été préparées pour le laboratoire du cours ; les clients sont fictifs.
Les travaux pratiques du chapitre 13 (`ch13-registre/tp-leveldb` et `tp-couchdb`) sont reproduits avec l’autorisation de Rodrigue ([rodNTprojects](https://github.com/rodNTprojects)).
Les dépôts externes conservent leurs propres licences.
