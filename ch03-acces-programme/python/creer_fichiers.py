"""Crée les fichiers d'essai des sections 3.10.5 à 3.10.7 (données fictives)."""
import json
from datetime import date
from pathlib import Path
import openpyxl
import shapefile  # paquet pyshp

donnees = Path(__file__).resolve().parent.parent / "donnees"

classeur = openpyxl.Workbook()
feuille = classeur.active
feuille.title = "Inscriptions"
for ligne in [
    ["Nom", "Prénom", "Courriel", "Date d'inscription", "Téléphone"],
    ["Tremblay", "Julie", "julie.tremblay@exemple.ca", date(2023, 9, 5), "514 555-0101"],
    ["Gagnon", "Marc", "MARC.GAGNON@exemple.ca ", "15/09/2023", "(438) 555-0102"],
    ["Roy", "Amira", "amira.roy@exemple.ca", date(2023, 10, 2), "4505550103"],
    ["Côté", "Louis", None, "03/11/2023", None],
    [None, None, None, None, None],
]:
    feuille.append(ligne)
classeur.save(donnees / "inscriptions.xlsx")

succursales = [("Plateau", -73.58, 45.52), ("Centre-ville", -73.57, 45.50),
               ("Verdun", -73.57, 45.46), ("Laval", -73.75, 45.57)]
collection = {"type": "FeatureCollection", "features": [
    {"type": "Feature",
     "geometry": {"type": "Point", "coordinates": [lon, lat]},
     "properties": {"nom": nom}}
    for nom, lon, lat in succursales]}
(donnees / "succursales.geojson").write_text(
    json.dumps(collection, ensure_ascii=False, indent=1), encoding="utf-8")

# Deux zones rectangulaires fictives ; l'anneau extérieur d'un Shapefile est horaire
with shapefile.Writer(str(donnees / "zones"), shapeType=shapefile.POLYGON,
                      encoding="utf-8") as sf:
    sf.field("nom", "C", 30)
    for nom, x1, y1, x2, y2 in [("Zone Nord", -73.62, 45.51, -73.55, 45.55),
                                ("Zone Sud", -73.62, 45.44, -73.55, 45.51)]:
        sf.poly([[[x1, y1], [x1, y2], [x2, y2], [x2, y1], [x1, y1]]])
        sf.record(nom)
(donnees / "zones.cpg").write_text("UTF-8", encoding="ascii")
(donnees / "zones.prj").write_text(
    'GEOGCS["GCS_WGS_1984",DATUM["D_WGS_1984",SPHEROID["WGS_1984",6378137.0,'
    '298.257223563]],PRIMEM["Greenwich",0.0],UNIT["Degree",0.0174532925199433]]',
    encoding="ascii")
print("Fichiers créés dans", donnees.name)
