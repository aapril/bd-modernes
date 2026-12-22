"""Section 11.5.3 : charger un fichier Parquet dans PostgreSQL."""
import os
from pathlib import Path

import psycopg
import pyarrow.csv as csv
import pyarrow.parquet as pq

url = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:MotDePasse123@localhost:5432/club")
ici = Path(__file__).resolve().parent
donnees = ici.parent / "ch03-acces-programme" / "donnees"
colonnes = ["année", "prix", "pluie_hiver", "tmsc",
            "pluie_récolte", "âge", "pop_france"]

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
