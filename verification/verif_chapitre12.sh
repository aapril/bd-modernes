#!/usr/bin/env bash
# Généré pour « Les bases de données modernes ». Exécute les exemples du chapitre 12
# et consigne les résultats dans resultats_chapitre12.txt.
# Prérequis : Docker Desktop (8 Go) et uv. Maven n'est pas nécessaire.
# Usage : bash verification/verif_chapitre12.sh   (option : --sans-tp)
cd "$(dirname "$0")/.."
export COMPOSE_PROGRESS=quiet
RACINE="$(pwd)"
OUT="$RACINE/verification/resultats_chapitre12.txt"
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 12 : Kafka 4.4 ; $(date)"; echo "# $(uname -a)"; docker --version
bloc() { echo; echo "=================================================================="; echo "== $1"; echo "=================================================================="; }
attendre() { for i in $(seq 1 90); do eval "$1" >/dev/null 2>&1 && return 0; sleep 2; done; echo "!! service non prêt : $1"; }
K=/opt/kafka/bin
BS="--bootstrap-server localhost:9092"
kc() { echo "\$ $*"; docker exec -i kafka bash -c "cd $K && $*"; }
PRET="docker exec kafka $K/kafka-topics.sh $BS --list"
CDC="docker compose -f compose.yaml -f cdc/compose.cdc.yaml"
REG="docker compose -f compose.yaml -f avro/compose.registre.yaml"
APPLIS="verif-consommateur verif-occupation verif-jointure"
nettoyer() { docker rm -f $APPLIS >/dev/null 2>&1; $CDC down -v >/dev/null 2>&1; $REG down -v >/dev/null 2>&1; docker rm -f kafka >/dev/null 2>&1; }

cd ch12-kafka
nettoyer
docker compose up -d
attendre "$PRET"

bloc "12.3 Créer le sujet, produire, consommer"
kc "./kafka-topics.sh $BS --create --topic passages --partitions 6 --replication-factor 1"
kc "./kafka-topics.sh $BS --describe --topic passages"
printf '27:{"membre":27,"site":"Centre-ville","sens":"ENTREE"}\n44:{"membre":44,"site":"Plateau","sens":"ENTREE"}\n' | kc "./kafka-console-producer.sh $BS --topic passages --reader-property parse.key=true --reader-property key.separator=:"
kc "./kafka-console-consumer.sh $BS --topic passages --group tableau-de-bord --from-beginning --formatter-property print.key=true --timeout-ms 10000"
kc "./kafka-consumer-groups.sh $BS --describe --group tableau-de-bord"
echo; echo "Depuis un autre conteneur (kafka:19092) :"
docker run --rm --network "$(docker inspect kafka --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}')" apache/kafka:4.4.0 $K/kafka-topics.sh --bootstrap-server kafka:19092 --list

bloc "12.4 et 12.5 Compilation Java (Maven dans un conteneur, JDK 21)"
MVN="docker run --rm -v $RACINE/ch12-kafka/java:/w -v bdm-m2:/root/.m2 -w /w maven:3.9-eclipse-temurin-21"
$MVN mvn -B -q compile dependency:build-classpath -Dmdep.outputFile=target/cp.txt && echo "COMPILATION RÉUSSIE"
# les programmes partagent le réseau du courtier : localhost:9092 fonctionne tel quel
OPTS="--network container:kafka -v $RACINE/ch12-kafka/java:/w -v bdm-m2:/root/.m2 -w /w maven:3.9-eclipse-temurin-21"
CP='java -cp "target/classes:$(cat target/cp.txt)"'
lancer() { docker run -d --name "$1" $OPTS bash -c "$CP $2" >/dev/null; }
journal() { echo "--- $1"; docker logs "$1" 2>&1 | grep -v "^SLF4J\|DEBUG\| INFO " | tail -15; }

bloc "12.4 Producteur et consommateur"
docker run --rm $OPTS bash -c "$CP Producteur" 2>&1 | grep -v "^SLF4J\| INFO "
lancer verif-consommateur Consommateur; sleep 20; journal verif-consommateur
docker rm -f verif-consommateur >/dev/null

bloc "12.5.4 et 12.5.5 Occupation des sites et jointure"
kc "./kafka-topics.sh $BS --create --topic membres --partitions 6 --replication-factor 1"
kc "./kafka-topics.sh $BS --create --topic occupation-5min --partitions 1 --replication-factor 1"
printf '27:{"membre":27,"categorie":"adulte"}\n44:{"membre":44,"categorie":"junior"}\n' | kc "./kafka-console-producer.sh $BS --topic membres --reader-property parse.key=true --reader-property key.separator=:"
lancer verif-occupation Occupation
lancer verif-jointure Jointure
sleep 30
printf '27:{"membre":27,"site":"Centre-ville","sens":"ENTREE"}\n44:{"membre":44,"site":"Plateau","sens":"ENTREE"}\n27:{"membre":27,"site":"Centre-ville","sens":"SORTIE"}\n' | kc "./kafka-console-producer.sh $BS --topic passages --reader-property parse.key=true --reader-property key.separator=:"
sleep 45
kc "./kafka-console-consumer.sh $BS --topic occupation-5min --from-beginning --formatter-property print.key=true --value-deserializer org.apache.kafka.common.serialization.LongDeserializer --timeout-ms 10000"
journal verif-occupation
journal verif-jointure
docker rm -f $APPLIS >/dev/null 2>&1
docker compose down -v >/dev/null 2>&1

bloc "12.6 Capture des données modifiées (Debezium 3.8)"
$CDC up -d
attendre "curl -sf http://localhost:8083/connectors"
attendre "docker exec pg-cdc psql -U postgres -d club -h localhost -Atc 'select 1 from pg_publication' | grep -q 1"
curl -s -X POST -H "Content-Type: application/json" --data-binary @cdc/connecteur-club.json http://localhost:8083/connectors; echo
sleep 30
echo "--- état du connecteur"; curl -s http://localhost:8083/connectors/club-postgres/status; echo
sql() { echo "club=# $1"; docker exec pg-cdc psql -U postgres -d club -c "$1"; }
sql "UPDATE public.membres SET adresse = '1100 rue Notre-Dame Ouest, Montreal' WHERE \"numéro_membre\" = 27;"
sql 'UPDATE public."réservations" SET emplacement = emplacement + 1 WHERE "numéro_réservation" = 0;'
sql 'DELETE FROM public."réservations" WHERE "numéro_réservation" = 1;'
sleep 10
echo "--- sujets"; docker exec kafka $K/kafka-topics.sh $BS --list
for t in club.public.membres club.public.reservations; do
  echo "--- $t : modifications (op u ou d)"
  docker exec kafka $K/kafka-console-consumer.sh $BS --topic $t --from-beginning --timeout-ms 15000 2>/dev/null | grep '"op":"[ud]"' | cut -c1-700
done
echo "--- journal de Connect (erreurs)"; docker logs connect 2>&1 | grep -E " ERROR |Exception" | head -15
$CDC down -v >/dev/null 2>&1

bloc "12.6.1 Avro et registre de schémas"
$REG up -d
attendre "curl -sf http://localhost:8081/subjects"
uv run --python 3.12 --no-project --with-requirements avro/requirements.txt python avro/demo_avro.py --registre
$REG down -v >/dev/null 2>&1

cd "$RACINE"
if [ "$1" != "--sans-tp" ]; then
  bloc "12.8 Travail pratique"
  bash verification/verif_chapitre12_tp.sh
fi
echo; echo "FIN. Joignez le fichier verification/resultats_chapitre12.txt."
