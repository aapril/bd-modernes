#!/usr/bin/env bash
# Exécute les exercices 12.1 à 12.3 (annexe A17) et consigne les résultats
# dans verification/resultats_annexe_a17.txt. Prérequis : Docker Desktop.
# Usage, depuis la racine du dépôt : bash verification/verif_annexe_a17.sh
cd "$(dirname "$0")/.."
export COMPOSE_PROGRESS=quiet
OUT="$(pwd)/verification/resultats_annexe_a17.txt"
exec > >(tee "$OUT") 2>&1
echo "# Annexe A17 ; $(date)"
K=/opt/kafka/bin
BS="--bootstrap-server localhost:9092"
C="ex-c1 ex-c2 ex-c3 ex-c4"
bloc() { echo; echo "== $1"; }
kc() { echo "\$ $*"; docker exec -i kafka bash -c "cd $K && $*"; }
consommateur() { docker rm -f "$1" >/dev/null 2>&1; docker run -d --name "$1" --network container:kafka --entrypoint $K/kafka-console-consumer.sh apache/kafka:4.4.0 $BS --topic reservations --group compta >/dev/null; }
arreter() { docker stop "$@" >/dev/null; }
decrire() { echo; echo "--- $1"; kc "./kafka-consumer-groups.sh $BS --describe --group compta"; }

cd ch12-kafka
docker rm -f $C kafka >/dev/null 2>&1
docker compose down -v >/dev/null 2>&1
docker compose up -d
for i in $(seq 1 60); do docker exec kafka $K/kafka-topics.sh $BS --list >/dev/null 2>&1 && break; sleep 2; done

bloc "Exercice 12.1"
kc "./kafka-topics.sh $BS --create --topic reservations --partitions 3 --replication-factor 1"
printf '27:tennis 18 h\n44:squash 19 h\n58:massage 10 h\n27:tennis 20 h\n44:badminton 9 h\n58:billard 21 h\n' | kc "./kafka-console-producer.sh $BS --topic reservations --reader-property parse.key=true --reader-property key.separator=:"
kc "./kafka-console-consumer.sh $BS --topic reservations --from-beginning --formatter-property print.key=true --formatter-property print.partition=true --timeout-ms 10000" | grep -v "ERROR\|TimeoutException\|KIP-848"

bloc "Exercice 12.2"
consommateur ex-c1; consommateur ex-c2; sleep 25; decrire "deux consommateurs"
arreter ex-c2; sleep 15; decrire "après l'arrêt d'un consommateur"
consommateur ex-c2; consommateur ex-c3; sleep 25; decrire "trois consommateurs"
consommateur ex-c4; sleep 25; decrire "quatre consommateurs"
echo "--- membres"; kc "./kafka-consumer-groups.sh $BS --describe --group compta --members"

bloc "Exercice 12.3"
arreter $C; docker rm $C >/dev/null; sleep 5
for i in 1 2 3 4 5 6 7 8 9 10; do echo "$((i*7)):reservation $i"; done | kc "./kafka-console-producer.sh $BS --topic reservations --reader-property parse.key=true --reader-property key.separator=:"
decrire "dix messages, aucun consommateur"
consommateur ex-c1; sleep 25; decrire "un consommateur relancé"
echo "--- messages lus par le consommateur relancé : $(docker logs ex-c1 2>/dev/null | grep -c '^reservation')"

docker rm -f $C >/dev/null 2>&1
docker compose down -v >/dev/null 2>&1
echo; echo "FIN. Joignez le fichier verification/resultats_annexe_a17.txt."
