"""Section 3.10.6 : importer les données d'une API Web paginée."""
import json
import os
import urllib.request
import psycopg
from psycopg.types.json import Jsonb

url = os.environ.get("DATABASE_URL",
                     "postgresql://postgres:MotDePasse123@localhost:5432/club")
api = os.environ.get("API_URL", "http://localhost:8000/evenements")

def pages():
    """Demande les pages tant que l'API en annonce une suivante."""
    page = 1
    while page is not None:
        adresse = f"{api}?page={page}"
        with urllib.request.urlopen(adresse, timeout=10) as reponse:
            contenu = json.load(reponse)
        yield contenu["donnees"]
        page = contenu["suivante"]

with psycopg.connect(url) as cn, cn.cursor() as cur:
    cur.execute("""CREATE TABLE IF NOT EXISTS evenements (
                     id integer PRIMARY KEY, nom text NOT NULL,
                     date_evenement date NOT NULL, places integer,
                     détails jsonb)""")
    for lot in pages():
        cur.executemany("""
            INSERT INTO evenements VALUES (%s, %s, %s, %s, %s)
            ON CONFLICT (id) DO UPDATE SET
              nom = EXCLUDED.nom, date_evenement = EXCLUDED.date_evenement,
              places = EXCLUDED.places, détails = EXCLUDED.détails""",
            [(e["id"], e["nom"], e["date"], e["places"], Jsonb(e))
             for e in lot])
        print("page importée :", len(lot), "événements")
    total, places = cur.execute(
        "SELECT count(*), sum(places) FROM evenements").fetchone()
    print("dans la table :", total, "événements,", places, "places")
