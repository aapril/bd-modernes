# Chapitre 11 : exemples de code du livre

Ce fichier reprend, dans l’ordre du chapitre, les blocs de code du livre « Les bases de données modernes ». Copiez-les plutôt que de les retaper. Le titre de section et la phrase qui précède chaque bloc vous aident à les situer.


## 11.3.2 Le partitionnement des fichiers

> Pour éviter de lire tout le lac à chaque requête, on range les fichiers selon des préfixes qui encodent les valeurs d’une colonne, souvent la date. Cette convention, héritée de Hive, utilise la forme colonne=valeur :

```
s3://lac-club/argent/reservations/date=2023-09-13/part-0.parquet
s3://lac-club/argent/reservations/date=2023-09-14/part-0.parquet
```


## 11.4 Installer MinIO et manipuler des objets

> MinIO, présenté à la section 11.1, offre une API compatible avec S3 et s’exécute sur un poste de travail. L’image de Chainguard (cgr.dev/chainguard/minio) contient à la fois le serveur et le client mc (Chainguard s.d.). Le fichier compose.yaml du dossier ch11-lac-de-donnees démarre le serveur, nommé…

```
% cd bd-modernes/ch11-lac-de-donnees
% docker compose up -d
% python3 -m venv .venv && source .venv/bin/activate
% pip install -r requirements.txt
```

> Sans le dépôt, la commande suivante démarre le même serveur :

```
% docker run -d --name minio -p 9000:9000 -p 9001:9001 \
    -e MINIO_ROOT_USER=minioadmin \
    -e MINIO_ROOT_PASSWORD=minioadmin \
    cgr.dev/chainguard/minio server /data --console-address ":9001"
```

> La commande suivante interroge le point de santé de MinIO ; elle doit retourner le code 200 :

```
% curl -s -o /dev/null -w "%{http_code}\n" \
       http://localhost:9000/minio/health/live
```

> Le résultat attendu est le suivant :

```
200
```

> Les fichiers vins.csv et Films.json viennent du chapitre 3. Les réservations du Club Sportif sont lues dans la base club : le programme exporter_reservations.py du dossier les écrit, une journée par fichier, dans la zone bronze (CSV) et dans la zone argent (Parquet) du compartiment lac-club, comme l…

```
% python exporter_reservations.py
```

> Lorsque vous aurez terminé les exemples du chapitre, les commandes suivantes libèrent les ressources :

```
% docker compose down -v
```

> La console Web, accessible à l’adresse http://localhost:9001, se limite maintenant à un explorateur d’objets. En ligne de commande, le client mc, exécuté dans le conteneur avec docker exec, manipule les compartiments et les objets. Le fichier vins.csv du chapitre 3 est visible dans le conteneur sous…

```
% docker exec minio mc alias set local http://localhost:9000 minioadmin minioadmin
% docker exec minio mc mb local/lac-club
% docker exec minio mc cp /donnees/vins.csv local/lac-club/bronze/vins/vins.csv
% docker exec minio mc ls --recursive local/lac-club
```

> En Python, la bibliothèque boto3, le client officiel d’AWS, fonctionne aussi avec MinIO. Le paramètre endpoint_url est la seule différence avec Amazon S3 :

```
import boto3

s3 = boto3.client("s3", endpoint_url="http://localhost:9000",
                  aws_access_key_id="minioadmin",
                  aws_secret_access_key="minioadmin")
s3.upload_file("../ch03-acces-programme/donnees/Films.json", "lac-club", "bronze/films/Films.json")
for obj in s3.list_objects_v2(Bucket="lac-club",
                              Prefix="bronze/")["Contents"]:
    print(obj["Key"], obj["Size"])
```


## 11.5.1 DuckDB

> DuckDB est une BD analytique embarquée, souvent décrite comme le SQLite de l’analyse. Elle s’exécute dans le processus de l’application (Python, R, ligne de commande), sans serveur, et lit directement les fichiers Parquet, CSV et JSON, y compris sur S3. C’est un excellent outil pour explorer un lac …

```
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
```

> Pour exécuter ces instructions, le fichier interroger_lac.sql du dossier les contient :

```
% python -c "import duckdb; duckdb.sql(open('interroger_lac.sql').read()).show(max_rows=6)"
```


## 11.5.2 Charger un fichier Parquet dans PostgreSQL

> La commande COPY de PostgreSQL lit les formats texte, CSV et binaire propre à PostgreSQL, mais pas Parquet. Le programme charger_parquet.py du dossier ch11-lac-de-donnees fait donc la lecture avec PyArrow, puis transmet les lignes à PostgreSQL avec COPY … FROM STDIN, par l’intermédiaire de psycopg …

```
# 1. Convertir le CSV en Parquet (pour disposer d'un fichier d'essai)
table = csv.read_csv(donnees / "vins.csv").rename_columns(colonnes)
pq.write_table(table, ici / "vins.parquet")
 
# 2. Examiner le fichier : le schéma et les types y sont enregistrés
fichier = pq.ParquetFile(ici / "vins.parquet")
for champ in fichier.schema_arrow:
    print(f"{champ.name:14} {champ.type}")
print("lignes :", fichier.metadata.num_rows,
      "| groupes de lignes :", fichier.num_row_groups)
for chemin in (donnees / "vins.csv", ici / "vins.parquet"):
    print(f"{chemin.name:14} {chemin.stat().st_size} octets")
 
# 3. Charger dans PostgreSQL, par lots, avec COPY
with psycopg.connect(url) as cn:
    cn.execute("DROP TABLE IF EXISTS vins_parquet")
    cn.execute("""CREATE TABLE vins_parquet (
        année integer PRIMARY KEY, prix numeric, pluie_hiver numeric,
        tmsc numeric, pluie_récolte numeric, âge integer,
        pop_france numeric)""")
    ordre = f"COPY vins_parquet ({', '.join(colonnes)}) FROM STDIN"
    with cn.cursor() as cur, cur.copy(ordre) as copie:
        for lot in fichier.iter_batches(batch_size=1000):
            for ligne in lot.to_pylist():
                copie.write_row([ligne[c] for c in colonnes])
 
    # 4. Vérifier : mêmes valeurs qu'à la section 3.10.2
    print(cn.execute("""SELECT count(*), min(année), max(année),
        round(avg(prix), 3)::float FROM vins_parquet""").fetchone())
```


## 11.6 Les formats de table ouverts et le lakehouse

> Avec Trino, une table Iceberg se crée et s’interroge en SQL standard.

```
CREATE TABLE lac.reservations (
    numero_reservation int, numero_membre int,
    numero_activite int, temps_de_debut timestamp(6),
    emplacement int)
WITH (format = 'PARQUET',
      partitioning = ARRAY['day(temps_de_debut)']);

DELETE FROM lac.reservations WHERE numero_membre = 58;

SELECT count(*) FROM lac.reservations
FOR TIMESTAMP AS OF TIMESTAMP '2023-09-01 00:00:00 UTC';
```


## 11.6.1 Exemple : une table Iceberg sur MinIO

> Programme complet : iceberg_reservations.py.

```
import pyarrow as pa
import pyarrow.dataset as ds
from pyarrow import fs
from pyiceberg.catalog import load_catalog
from pyiceberg.expressions import EqualTo

argent = fs.S3FileSystem(access_key="minioadmin", secret_key="minioadmin",
                         endpoint_override="localhost:9000", scheme="http",
                         region="us-east-1")

catalogue = load_catalog(
    "club", type="sql", uri="sqlite:///catalogue_iceberg.db",
    warehouse="s3://lac-club/iceberg",
    **{"s3.endpoint": "http://localhost:9000",
       "s3.access-key-id": "minioadmin",
       "s3.secret-access-key": "minioadmin",
       "s3.region": "us-east-1"})

reservations = ds.dataset("lac-club/argent/reservations",
                          filesystem=argent, format="parquet").to_table()
# Iceberg (format version 2) conserve les horodatages à la microseconde
i = reservations.schema.get_field_index("temps_de_debut")
reservations = reservations.set_column(
    i, "temps_de_debut",
    reservations["temps_de_debut"].cast(pa.timestamp("us")))

# On repart d'une table vide à chaque exécution
catalogue.create_namespace_if_not_exists("lac")
if catalogue.table_exists("lac.reservations"):
    catalogue.purge_table("lac.reservations")
table = catalogue.create_table("lac.reservations",
                               schema=reservations.schema)

table.append(reservations)
avant = table.current_snapshot().snapshot_id

# Correction : la première réservation dure une demi-heure de plus
# (la colonne emplacement compte les demi-heures réservées)
numero = min(reservations["numero_reservation"].to_pylist())
critere = EqualTo("numero_reservation", numero)
ligne = table.scan(row_filter=critere).to_arrow()
j = ligne.schema.get_field_index("emplacement")
corrigee = ligne.set_column(
    j, ligne.schema.field(j),
    pa.array([ligne["emplacement"][0].as_py() + 1], ligne.schema.field(j).type))
table.overwrite(corrigee, overwrite_filter=critere)


def emplacement(**instantane):
    lu = table.scan(row_filter=critere, **instantane).to_arrow()
    return lu["emplacement"][0].as_py()


print("lignes :", table.scan().to_arrow().num_rows)
print("réservation", numero)
print("  demi-heures avant la correction :", emplacement(snapshot_id=avant))
print("  demi-heures après la correction :", emplacement())
print("instantanés :",
      [s.summary.operation.value for s in table.metadata.snapshots])
```


## 11.7 Étude de cas : le lac de données du Club Sportif

> Étape 2 : nettoyer vers la zone argent. Un programme Python lit le fichier brut, vérifie les types, retire les doublons et écrit un fichier Parquet partitionné par date. La bibliothèque pandas lit et écrit directement dans MinIO grâce à s3fs (pip install pandas pyarrow s3fs) :

```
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
```

> Étape 3 : agréger vers la zone or. Une requête DuckDB calcule le nombre d’heures réservées pour chaque activité, par semaine, et écrit le résultat dans la zone or, où le tableau de bord le lit :

```
COPY (
  SELECT numero_activite,
         date_trunc('week', temps_de_debut) AS semaine,
         sum(emplacement) / 2.0 AS heures_reservees
  FROM   read_parquet(
           's3://lac-club/argent/reservations/*/*.parquet',
           hive_partitioning = true)
  GROUP  BY ALL
) TO 's3://lac-club/or/occupation_hebdo.parquet' (FORMAT parquet);
```
