"""Section 3.10.7 : importer un fichier GeoJSON et un Shapefile dans PostGIS."""
import json
import os
from pathlib import Path
import psycopg
import shapefile  # paquet pyshp

url = os.environ.get("GEO_URL",
                     "postgresql://postgres:MotDePasse123@localhost:5433/geo")
donnees = Path(__file__).resolve().parent.parent / "donnees"

with psycopg.connect(url) as cn, cn.cursor() as cur:
    cur.execute("CREATE EXTENSION IF NOT EXISTS postgis")
    cur.execute("DROP TABLE IF EXISTS succursales, zones")
    cur.execute("""CREATE TABLE succursales
                   (nom text PRIMARY KEY, position geometry(Point, 4326))""")
    cur.execute("""CREATE TABLE zones
                   (nom text PRIMARY KEY, contour geometry(MultiPolygon, 4326))""")

    # GeoJSON : du texte JSON ; coordonnées (longitude, latitude)
    collection = json.loads(
        (donnees / "succursales.geojson").read_text(encoding="utf-8"))
    for f in collection["features"]:
        cur.execute("""INSERT INTO succursales
                       VALUES (%s,
                         ST_SetSRID(ST_GeomFromGeoJSON(%s), 4326))""",
                    (f["properties"]["nom"], json.dumps(f["geometry"])))

    # Shapefile : .shp (formes), .dbf (attributs), .shx (index)
    with shapefile.Reader(str(donnees / "zones"), encoding="utf-8") as sf:
        for forme in sf.iterShapeRecords():
            cur.execute("""INSERT INTO zones VALUES
                (%s, ST_Multi(
                  ST_SetSRID(ST_GeomFromGeoJSON(%s), 4326)))""",
                (forme.record["nom"],
                 json.dumps(forme.shape.__geo_interface__)))

    cur.execute("CREATE INDEX ON succursales USING GIST (position)")
    cur.execute("CREATE INDEX ON zones USING GIST (contour)")

    print("Zone de chaque succursale :")
    for nom, zone in cur.execute("""
            SELECT s.nom, z.nom FROM succursales s
            LEFT JOIN zones z ON ST_Contains(z.contour, s.position)
            ORDER BY s.nom"""):
        print(f"  {nom:14} {zone or 'aucune'}")

    print("Distance depuis la succursale Centre-ville :")
    for nom, km in cur.execute("""
            SELECT b.nom,
                   ST_Distance(a.position::geography, b.position::geography) / 1000
            FROM succursales a JOIN succursales b ON b.nom <> a.nom
            WHERE a.nom = 'Centre-ville' ORDER BY 2"""):
        print(f"  {nom:14} {km:5.1f} km")
