"""Section 3.10.5 : importer un classeur Excel en passant par une table de transit."""
import os
from datetime import date
from pathlib import Path
import openpyxl
import psycopg

url = os.environ.get("DATABASE_URL",
                     "postgresql://postgres:MotDePasse123@localhost:5432/club")
fichier = Path(__file__).resolve().parent.parent / "donnees" / "inscriptions.xlsx"

def texte(valeur):
    """Convertit une cellule en texte (date : AAAA-MM-JJ)."""
    if valeur is None:
        return None
    if isinstance(valeur, date):
        return valeur.strftime("%Y-%m-%d")
    return str(valeur)

# read_only : lecture par ligne ; data_only : valeurs, pas les formules
classeur = openpyxl.load_workbook(fichier, read_only=True, data_only=True)
lignes = classeur["Inscriptions"].iter_rows(min_row=2, values_only=True)

with psycopg.connect(url) as cn, cn.cursor() as cur:
    cur.execute("DROP TABLE IF EXISTS inscriptions_transit, inscriptions")
    cur.execute("""CREATE TABLE inscriptions_transit
                   (nom text, prénom text, courriel text,
                    date_inscription text, téléphone text)""")
    with cur.copy("COPY inscriptions_transit FROM STDIN") as copie:
        for ligne in lignes:
            if any(v is not None for v in ligne):  # sauf lignes vides
                copie.write_row([texte(v) for v in ligne])

    cur.execute(r"""
        CREATE TABLE inscriptions AS
        SELECT trim(nom) AS nom, trim(prénom) AS prénom,
               lower(trim(courriel)) AS courriel,
               CASE WHEN date_inscription ~ '^\d{4}-\d\d-\d\d$'
                    THEN date_inscription::date
                    ELSE to_date(date_inscription, 'DD/MM/YYYY')
               END AS date_inscription,
               regexp_replace(téléphone, '\D', '', 'g') AS téléphone
        FROM inscriptions_transit""")
    for r in cur.execute("""SELECT nom, courriel, date_inscription, téléphone
                            FROM inscriptions ORDER BY date_inscription"""):
        print(" | ".join(str(v) if v is not None else "NULL" for v in r))
classeur.close()
