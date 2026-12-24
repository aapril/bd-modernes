# Chapitre 12 : Les plateformes de diffusion de données en continu (Kafka)

## 1. Prérequis

- Docker Desktop, démarré, avec au moins 4 Go de mémoire (8 Go pour le travail pratique),
- un JDK 21 et Maven 3.9, ou IntelliJ IDEA, pour les programmes Java des sections 12.4 et 12.5 (dossier java),
- Python 3.12 ou plus récent, avec la bibliothèque fastavro (pip install -r avro/requirements.txt), pour l’exemple Avro de la section 12.6.1.

Le dépôt utilise l’image apache/kafka:4.4.0 et les bibliothèques kafka-clients et kafka-streams 4.4.0 ; les options --reader-property et --formatter-property des commandes du chapitre exigent Kafka 4.2 ou plus récent.

## 2. Installer

L’image Docker officielle démarre un courtier unique en mode KRaft, suffisant pour les exercices. Le fichier compose.yaml du dossier ch12-kafka démarre le courtier, nommé kafka, sur le port 9092 :
```
cd bd-modernes/ch12-kafka
docker compose up -d
```
Sans le dépôt, la commande suivante démarre le même courtier :
```
docker run -d --name kafka -p 9092:9092 apache/kafka:4.4.0
```

## 3. Autres méthodes d’installation

- **archive binaire** : sous macOS et Linux, l’archive de kafka.apache.org/downloads s’exécute avec un JDK 17 ou plus récent (`bin/kafka-server-start.sh`) ; sous Windows, utilisez WSL 2,
- **Homebrew** : `brew install kafka` sous macOS.

## 4. Vérifier l’installation

La commande suivante liste les sujets du courtier ; sur un courtier neuf, la liste est vide et la commande se termine sans erreur :
```
docker exec -it kafka /opt/kafka/bin/kafka-topics.sh \
       --bootstrap-server localhost:9092 --list
```
Pour les programmes Java, la commande `mvn -q compile` du dossier java doit se terminer sans erreur ; le fichier pom.xml déclare les dépendances kafka-clients, kafka-streams, jackson-databind et le pilote PostgreSQL.

## 5. Charger les données

Les sujets et les messages des sections 12.3 à 12.5 sont créés par les commandes et les programmes du chapitre. Le travail pratique de la section 12.8 utilise sa propre base de code, dans le dossier ch12-kafka/tp du dépôt : un projet Maven de départ et un fichier docker-compose.yml qui démarre un autre serveur Kafka et les générateurs d’événements. Arrêtez le serveur du chapitre (docker compose stop) avant de démarrer celui du travail pratique, car les deux utilisent le port 9092.
```
cd java && mvn -q compile
```

## 6. En cas de problème

- **le client ne joint pas le courtier** : l’adresse est localhost:9092 depuis le poste, mais kafka:19092 depuis un autre conteneur du même fichier compose,
- **le courtier s’arrête au démarrage** : Docker Desktop manque de mémoire ; allouez-lui au moins 4 Go,
- **Maven ne trouve pas les dépendances** : vérifiez la connexion au dépôt Maven Central, ou ouvrez le projet dans IntelliJ IDEA, qui les télécharge,
- **curl sous Windows PowerShell** : la commande peut désigner un autre programme ; tapez curl.exe.

## Exécuter les programmes Java (sections 12.4 et 12.5)

Depuis le dossier ch12-kafka/java, après la création des sujets passages et membres :

```bash
mvn -q compile
mvn -q exec:java -Dexec.mainClass=Producteur
```

Remplacez Producteur par Consommateur, Occupation ou Jointure ; ces trois programmes s’arrêtent avec Ctrl+C.

## Capture des données modifiées (section 12.6)

```bash
docker compose -f compose.yaml -f cdc/compose.cdc.yaml up -d
curl -X POST -H "Content-Type: application/json" \
     --data-binary @cdc/connecteur-club.json http://localhost:8083/connectors
curl http://localhost:8083/connectors/club-postgres/status
docker compose -f compose.yaml -f cdc/compose.cdc.yaml down -v
```

PostgreSQL démarre avec wal_level=logical, la base « club » du chapitre 2 et le rôle debezium (cdc/02_debezium.sql). Le mot de passe de cdc/pg.properties est un mot de passe d’exercice.

## 7. Arrêter et nettoyer

Lorsque vous aurez terminé les exemples du chapitre :
```
docker compose -f compose.yaml -f cdc/compose.cdc.yaml \
       -f avro/compose.registre.yaml down -v
```
Cette commande retire aussi les services ajoutés pour la capture des données modifiées et le registre de schémas. Si vous avez démarré le courtier avec docker run, supprimez-le avec docker rm -f -v kafka.

Le travail pratique se nettoie de la même façon avec son propre fichier docker-compose.yml (section 12.8.4).

## Avro et registre de schémas (section 12.6.1)

Depuis le dossier ch12-kafka :

```bash
pip install -r avro/requirements.txt
python avro/demo_avro.py
docker compose -f compose.yaml -f avro/compose.registre.yaml up -d
python avro/demo_avro.py --registre
```

La première commande python n’a besoin d’aucun serveur. La seconde utilise le registre de schémas sur le port 8081 ; attendez qu’il réponde (curl http://localhost:8081/subjects) avant de la lancer.
