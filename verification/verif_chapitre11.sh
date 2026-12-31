#!/usr/bin/env bash
# Exécute les exemples du chapitre 11 et les exercices de l'annexe A16 tels qu'ils figurent dans le livre ;
# résultats dans resultats_chapitre11.txt. Avec SANS_TRINO=1, l'exemple Trino de la section 11.6 est omis.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre11.sh
# Attention : le script recrée le conteneur « minio » du chapitre et efface ses données.
cd "$(dirname "$0")/.." || exit 1
OUT="$(pwd)/verification/resultats_chapitre11.txt"
docker info >/dev/null 2>&1 || { echo "ERREUR : démarrez Docker Desktop, puis relancez."; exit 1; }
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 11 : MinIO, DuckDB et Iceberg ; $(date)"; echo "# $(uname -a)"; docker --version
attendre() { for i in $(seq 1 90); do eval "$1" >/dev/null 2>&1 && return 0; sleep 2; done; echo "!! service non prêt : $1"; }
bloc() { echo; echo "=================================================================="; echo "== $1"; echo "=================================================================="; }
(cd ch02-postgresql && docker compose --progress quiet up -d)
attendre "docker exec pg-club pg_isready -h 127.0.0.1 -U postgres -d club"
cd ch11-lac-de-donnees && docker compose down -v >/dev/null 2>&1; docker compose --progress quiet pull; docker compose --progress quiet up -d
attendre "curl -sf http://localhost:9000/minio/health/live"
for p in python3.12 python3.13 python3.14 python3.15 python3; do
  command -v "$p" >/dev/null && "$p" -c 'import sys; sys.exit(sys.version_info < (3, 12))' && PY=$p && break
done
[ -n "$PY" ] || { echo "!! Python 3.12 ou plus récent introuvable (python3 désigne : $(python3 --version 2>&1))"; exit 1; }
$PY -m venv --clear .venv && source .venv/bin/activate && pip install -q -r requirements.txt || { echo "!! installation des bibliothèques impossible"; exit 1; }
bloc "Versions"
python --version; pip list 2>/dev/null | grep -iE '^(boto3|duckdb|pandas|pyarrow|pyiceberg|s3fs|psycopg|sqlalchemy) '
docker exec minio minio --version | head -1; docker exec minio mc --version | head -1
bloc "11.4 Santé (attendu : 200)"
curl -s -o /dev/null -w "%{http_code}\n" \
       http://localhost:9000/minio/health/live
bloc "11.4 Commandes mc"
set -x
docker exec minio mc alias set local http://localhost:9000 minioadmin minioadmin
docker exec minio mc mb local/lac-club
docker exec minio mc cp /donnees/vins.csv local/lac-club/bronze/vins/vins.csv
docker exec minio mc ls --recursive local/lac-club
{ set +x; } 2>/dev/null
bloc "11.4 Export des réservations"
python exporter_reservations.py
bloc "11.4 boto3"
python - <<'FIN_PY'
import boto3

s3 = boto3.client("s3", endpoint_url="http://localhost:9000",
                  aws_access_key_id="minioadmin",
                  aws_secret_access_key="minioadmin")
s3.upload_file("../ch03-acces-programme/donnees/Films.json", "lac-club", "bronze/films/Films.json")
for obj in s3.list_objects_v2(Bucket="lac-club",
                              Prefix="bronze/")["Contents"]:
    print(obj["Key"], obj["Size"])
FIN_PY
bloc "11.5.1 DuckDB, avec la commande du livre (31 journées)"
python -c "import duckdb; duckdb.sql(open('interroger_lac.sql').read()).show(max_rows=6)"
diff <(grep -v "^--" interroger_lac.sql) - <<'FIN_SQL' && echo "interroger_lac.sql est identique au livre"
INSTALL httpfs; LOAD httpfs;
CREATE SECRET minio (TYPE s3, KEY_ID 'minioadmin',
       SECRET 'minioadmin', ENDPOINT 'localhost:9000',
       URL_STYLE 'path', USE_SSL false);

SELECT date, count(*) AS reservations,
       sum(emplacement) / 2.0 AS heures
FROM   read_parquet('s3://lac-club/argent/reservations/*/*.parquet',
                    hive_partitioning = true)
WHERE  date >= '2023-09-01'
GROUP  BY date ORDER BY date;
FIN_SQL
bloc "11.5.2 Charger un fichier Parquet dans PostgreSQL"
python charger_parquet.py
rm -f vins.parquet
bloc "11.6.1 Table Iceberg"
python iceberg_reservations.py || echo "!! iceberg_reservations.py a échoué"
docker exec minio mc ls --recursive local/lac-club/iceberg/ | tail -n 12
rm -f catalogue_iceberg.db
bloc "11.7 Étape 2 : nettoyer vers la zone argent"
python - <<'FIN_PY'
import pandas as pd

opts = {"key": "minioadmin", "secret": "minioadmin",
        "client_kwargs": {"endpoint_url": "http://localhost:9000"}}

brut = pd.read_csv(
    "s3://lac-club/bronze/reservations/date=2023-09-14/res.csv",
    storage_options=opts, parse_dates=["temps_de_debut"])
propre = (brut.drop_duplicates("numero_reservation")
              .query("emplacement > 0")
              .assign(date=lambda d: d.temps_de_debut.dt.date
                                      .astype(str)))
propre.to_parquet("s3://lac-club/argent/reservations/",
                  partition_cols=["date"], index=False,
                  existing_data_behavior="delete_matching",
                  storage_options=opts)
FIN_PY
docker exec minio mc ls --recursive local/lac-club/argent/reservations/date=2023-09-14/
bloc "11.7 Étape 3 : agréger vers la zone or"
python - <<'FIN_PY'
import duckdb
con = duckdb.connect()
con.sql("""INSTALL httpfs; LOAD httpfs;
CREATE SECRET minio (TYPE s3, KEY_ID 'minioadmin',
       SECRET 'minioadmin', ENDPOINT 'localhost:9000',
       URL_STYLE 'path', USE_SSL false);""")
con.sql("""COPY (
  SELECT numero_activite,
         date_trunc('week', temps_de_debut) AS semaine,
         sum(emplacement) / 2.0 AS heures_reservees
  FROM   read_parquet(
           's3://lac-club/argent/reservations/*/*.parquet',
           hive_partitioning = true)
  GROUP  BY ALL
) TO 's3://lac-club/or/occupation_hebdo.parquet' (FORMAT parquet);""")
FIN_PY
bloc "A16 Exercice 11.3 : la zone or"
python - <<'FIN_PY'
import duckdb
con = duckdb.connect()
con.sql("""INSTALL httpfs; LOAD httpfs;
CREATE SECRET minio (TYPE s3, KEY_ID 'minioadmin',
       SECRET 'minioadmin', ENDPOINT 'localhost:9000',
       URL_STYLE 'path', USE_SSL false);""")
con.sql("""COPY (
  SELECT numero_activite,
         sum(emplacement) / 2.0 AS heures
  FROM   read_parquet(
           's3://lac-club/argent/reservations/*/*.parquet',
           hive_partitioning = true)
  WHERE  date BETWEEN '2023-09-01' AND '2023-09-30'
  GROUP  BY numero_activite
  ORDER  BY heures DESC
) TO 's3://lac-club/or/heures_septembre.parquet'
  (FORMAT parquet);""")
FIN_PY
bloc "Contenu de la zone or"
python - <<'FIN_PY'
import duckdb
con = duckdb.connect()
con.sql("""INSTALL httpfs; LOAD httpfs;
CREATE SECRET minio (TYPE s3, KEY_ID 'minioadmin',
       SECRET 'minioadmin', ENDPOINT 'localhost:9000',
       URL_STYLE 'path', USE_SSL false);""")
for f in ("occupation_hebdo", "heures_septembre"):
    print(f)
    con.sql(f"SELECT * FROM read_parquet('s3://lac-club/or/{f}.parquet')").show(max_rows=10)
print(con.sql("SELECT count(*) FROM read_parquet('s3://lac-club/argent/reservations/*/*.parquet')").fetchall())
FIN_PY
bloc "A16 Exercice 11.1"
set -x
docker exec minio mc alias set local \
       http://localhost:9000 minioadmin minioadmin
docker exec minio mc mb --ignore-existing local/lac-club
docker exec minio mc cp /donnees/Films.json \
       local/lac-club/bronze/films/Films.json
docker exec minio mc ls --recursive local/lac-club/bronze/films
{ set +x; } 2>/dev/null
bloc "A16 Exercice 11.2 : partitions"
python - <<'FIN_PY'
import boto3

s3 = boto3.client("s3", endpoint_url="http://localhost:9000",
                  aws_access_key_id="minioadmin",
                  aws_secret_access_key="minioadmin")
pages = s3.get_paginator("list_objects_v2").paginate(
    Bucket="lac-club", Prefix="argent/reservations/",
    Delimiter="/")
dates = [p["Prefix"].split("date=")[1].rstrip("/")
         for page in pages
         for p in page.get("CommonPrefixes", [])]
print(len(dates), dates[0], dates[-1])
FIN_PY
bloc "A16 Exercice 11.4"
python - <<'FIN_PY'
import psycopg
import pyarrow as pa
import pyarrow.csv as csv
import pyarrow.parquet as pq
url = "postgresql://postgres:MotDePasse123@localhost:5432/club"
colonnes = ["numéro_activité", "numéro_membre",
            "temps_de_début", "emplacement"]
with psycopg.connect(url) as cn:
    lignes = cn.execute(
        f"SELECT {', '.join(colonnes)} FROM réservations "
        "ORDER BY temps_de_début, numéro_activité").fetchall()
    table = pa.table({c: [ligne[i] for ligne in lignes]
                      for i, c in enumerate(colonnes)})
    csv.write_csv(table, "reservations.csv")
    pq.write_table(table, "reservations.parquet")
 
    lu = pq.read_table("reservations.parquet",
                       columns=["numéro_membre", "emplacement"])
    cn.execute("CREATE TEMP TABLE demi_heures "
               "(numéro_membre integer, emplacement integer)")
    with cn.cursor() as cur, cur.copy(
            "COPY demi_heures FROM STDIN") as copie:
        for ligne in lu.to_pylist():
            copie.write_row([ligne["numéro_membre"],
                             ligne["emplacement"]])
    print(cn.execute(
        "SELECT count(*), count(DISTINCT numéro_membre), "
        "sum(emplacement) FROM demi_heures").fetchone())
FIN_PY
ls -l reservations.csv reservations.parquet; rm -f reservations.csv reservations.parquet

if [ "$SANS_TRINO" != 1 ]; then
bloc "11.6 Exemple Trino (serveur Trino et catalogue REST temporaires)"
RES="$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}' minio)"
docker rm -f essai-trino essai-iceberg-rest >/dev/null 2>&1
docker run -d --quiet --name essai-iceberg-rest --network "$RES" \
  -e AWS_ACCESS_KEY_ID=minioadmin -e AWS_SECRET_ACCESS_KEY=minioadmin -e AWS_REGION=us-east-1 \
  -e CATALOG_WAREHOUSE=s3://lac-club/trino -e CATALOG_IO__IMPL=org.apache.iceberg.aws.s3.S3FileIO \
  -e CATALOG_S3_ENDPOINT=http://minio:9000 -e CATALOG_S3_PATH__STYLE__ACCESS=true \
  apache/iceberg-rest-fixture >/dev/null
CONF="$(mktemp -d)"
cat > "$CONF/iceberg.properties" <<'FIN_CONF'
connector.name=iceberg
iceberg.catalog.type=rest
iceberg.rest-catalog.uri=http://essai-iceberg-rest:8181
iceberg.rest-catalog.warehouse=s3://lac-club/trino
fs.s3.enabled=true
s3.endpoint=http://minio:9000
s3.region=us-east-1
s3.path-style-access=true
s3.aws-access-key=minioadmin
s3.aws-secret-key=minioadmin
FIN_CONF
chmod 755 "$CONF"; chmod 644 "$CONF/iceberg.properties"
docker create --quiet --name essai-trino --network "$RES" trinodb/trino >/dev/null
docker cp -q "$CONF/iceberg.properties" essai-trino:/etc/trino/catalog/iceberg.properties
docker start essai-trino >/dev/null
trino() { docker exec -i essai-trino trino --catalog iceberg --output-format ALIGNED 2>&1 | grep -v "org.jline\|dumb terminal"; }
attendre "docker exec essai-trino trino --execute 'SELECT 1'"
docker exec essai-trino trino --version
echo "CREATE SCHEMA IF NOT EXISTS lac;" | trino
trino <<'FIN_SQL'
CREATE TABLE lac.reservations (
    numero_reservation int, numero_membre int,
    numero_activite int, temps_de_debut timestamp(6),
    emplacement int)
WITH (format = 'PARQUET',
      partitioning = ARRAY['day(temps_de_debut)']);

INSERT INTO lac.reservations VALUES (1, 58, 4, TIMESTAMP '2023-09-01 08:00:00', 2), (2, 27, 4, TIMESTAMP '2023-09-02 09:00:00', 1);
FIN_SQL
sleep 2; INSTANT="$(date -u '+%Y-%m-%d %H:%M:%S')"; sleep 2
trino <<'FIN_SQL'
DELETE FROM lac.reservations WHERE numero_membre = 58;

SELECT * FROM lac.reservations;
FIN_SQL
echo "--- requête du livre (attendu ici : refus, la table n'existait pas encore en 2023)"
trino <<'FIN_SQL'
SELECT count(*) FROM lac.reservations
FOR TIMESTAMP AS OF TIMESTAMP '2023-09-01 00:00:00 UTC';
FIN_SQL
echo "--- même requête, à un instant qui précède la suppression (attendu : 2)"
echo "SELECT count(*) FROM lac.reservations FOR TIMESTAMP AS OF TIMESTAMP '$INSTANT UTC';" | trino
docker logs essai-iceberg-rest 2>&1 | grep -iE "exception|error" | head -5
docker logs essai-trino 2>&1 | grep -E "ERROR" | head -5
docker rm -f essai-trino essai-iceberg-rest >/dev/null; rm -r "$CONF"
fi

bloc "Fin du chapitre 11"
deactivate
echo "Fichier écrit : $OUT"
