#!/usr/bin/env bash
# Vérifie les étapes d'installation et de nettoyage du chapitre 12, telles qu'imprimées.
# Prérequis : Docker Desktop. Résultats : verification/resultats_install_chapitre12.txt
# Usage, depuis la racine du dépôt : bash verification/verif_install_chapitre12.sh
cd "$(dirname "$0")/.."
RACINE="$(pwd)"
OUT="$RACINE/verification/resultats_install_chapitre12.txt"
exec > >(tee "$OUT") 2>&1
echo "# Installation et nettoyage, chapitre 12 ; $(date)"
K=/opt/kafka/bin
BS="--bootstrap-server localhost:9092"
TOUT="docker compose -f compose.yaml -f cdc/compose.cdc.yaml -f avro/compose.registre.yaml"
bloc() { echo; echo "== $1"; }
pret() { for i in $(seq 1 60); do docker exec "$1" $K/kafka-topics.sh $BS --list >/dev/null 2>&1 && return 0; sleep 2; done; echo "!! courtier non prêt"; }

cd ch12-kafka
$TOUT down -v >/dev/null 2>&1; docker rm -f kafka >/dev/null 2>&1
VOLUMES_AVANT=$(docker volume ls -q | sort)

bloc "Courtier seul avec docker run"
docker run -d --name kafka -p 9092:9092 apache/kafka:4.4.0 >/dev/null; pret kafka
docker exec kafka $K/kafka-topics.sh $BS --list && echo "OK : liste sans erreur"
docker rm -f -v kafka >/dev/null

bloc "Programme Java avec mvn exec:java (Maven dans un conteneur)"
docker compose up -d >/dev/null 2>&1; pret kafka
docker run --rm --network container:kafka -v "$RACINE/ch12-kafka/java":/w -v bdm-m2:/root/.m2 -w /w maven:3.9-eclipse-temurin-21 \
  sh -c "mvn -B -q compile && mvn -B -q exec:java -Dexec.mainClass=Producteur" 2>&1 | grep -v "^SLF4J\| INFO "

bloc "Tous les services, puis la commande de nettoyage du livre"
$TOUT up -d >/dev/null 2>&1; sleep 30
docker ps -a --filter name='^(kafka|connect|pg-cdc|registre)$' --format '{{.Names}} : {{.Status}}'
docker inspect -f '{{.Name}} :{{range .Mounts}} {{.Destination}}={{.Type}}{{end}}' kafka connect pg-cdc registre
$TOUT down -v >/dev/null 2>&1
echo "Conteneurs restants : [$(docker ps -a --filter name='^(kafka|connect|pg-cdc|registre)$' --format '{{.Names}}' | tr '\n' ' ')]"
echo "Nouveaux volumes restants : $(comm -13 <(echo "$VOLUMES_AVANT") <(docker volume ls -q | sort) | grep -cv '^bdm-m2$')"

bloc "Travail pratique : ports limités au poste"
cd tp
AVANT_TP=$(docker volume ls -q | sort)
docker compose up -d >/dev/null 2>&1; pret broker
docker port broker; docker port webui
sleep 20; echo "Interface Web : HTTP $(curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/)"
docker compose logs --tail 3 order_generator 2>&1 | cut -c1-200
docker compose down -v >/dev/null 2>&1
echo "Nouveaux volumes restants : $(comm -13 <(echo "$AVANT_TP") <(docker volume ls -q | sort) | grep -c .)"
echo; echo "FIN. Joignez le fichier verification/resultats_install_chapitre12.txt."
