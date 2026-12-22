"""Section 3.6 : DB-API, insertion par lots et bassin de connexions."""
import os
from datetime import datetime

import psycopg
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

url = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:MotDePasse123@localhost:5432/club")
nouvelles_reservations = [
    (9001, 2, 27, datetime(2023, 9, 20, 18, 0), 2),
    (9002, 2, 28, datetime(2023, 9, 20, 19, 0), 2),
]
with psycopg.connect(url, row_factory=dict_row) as cn:
    lignes = cn.execute(
        "SELECT nom, coût_pour_membre FROM activités "
        "WHERE coût_pour_membre < %s ORDER BY nom", (10,)
    ).fetchall()
    for a in lignes:
        print(f"{a['nom']:28} {a['coût_pour_membre']:8.2f}")
    with cn.cursor() as cur:           # insertion par lots
        cur.executemany(
            "INSERT INTO réservations (numéro_réservation, "
            "numéro_activité, numéro_membre, "
            "temps_de_début, emplacement) "
            "VALUES (%s, %s, %s, %s, %s)",
            nouvelles_reservations)
        print("réservations insérées :", cur.rowcount)

with ConnectionPool(url, min_size=2, max_size=10) as bassin:
    with bassin.connection() as cn:
        n = cn.execute(
            "SELECT count(*) FROM réservations "
            "WHERE numéro_membre = %s", (27,)).fetchone()[0]
        print("réservations du membre 27 :", n)
    with bassin.connection() as cn:    # nettoyage
        cn.execute("DELETE FROM réservations "
                   "WHERE numéro_réservation >= 9000")
