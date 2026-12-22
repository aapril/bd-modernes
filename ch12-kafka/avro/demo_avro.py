"""Section 12.6 : Avro, évolution des schémas et registre de schémas."""
import io
import json
import struct
import sys
import urllib.request

from fastavro import parse_schema, schemaless_reader, schemaless_writer
from fastavro.read import SchemaResolutionError


def schema(*ajouts):
    """Schéma d'une commande, avec d'éventuels champs ajoutés."""
    champs = [
        {"name": "uuid", "type": "string"},
        {"name": "date", "type": "string"},
        {"name": "statut", "type": "string"},
        {"name": "articles", "type": {"type": "array", "items": {
            "type": "record", "name": "Article", "fields": [
                {"name": "nom", "type": "string"},
                {"name": "quantite", "type": "int"},
                {"name": "prix", "type": "double"}]}}},
    ]
    return {"type": "record", "name": "Commande",
            "fields": champs + list(ajouts)}


V1 = schema()
V2 = schema({"name": "canal", "type": "string", "default": "web"})
V3 = schema({"name": "code_promo", "type": "string"})   # sans défaut

commande = {
    "uuid": "55b33d0f-20e5-4901-b9d6-70730a868785",
    "date": "2025-09-08 21:05:41",
    "statut": "created",
    "articles": [{"nom": "Eau minérale 500 ml",
                  "quantite": 3, "prix": 2.5}],
}

# 1. Encoder : le binaire Avro ne contient pas les noms des champs
tampon = io.BytesIO()
schemaless_writer(tampon, parse_schema(V1), commande)
octets = tampon.getvalue()
texte = json.dumps(commande, ensure_ascii=False,
                   separators=(",", ":")).encode()
print(f"JSON : {len(texte)} octets | Avro : {len(octets)} octets")

# 2. Relire un ancien message (écrit avec V1) avec un nouveau schéma
for nom, lecteur in (("V2", V2), ("V3", V3)):
    try:
        lu = schemaless_reader(io.BytesIO(octets), parse_schema(V1),
                               parse_schema(lecteur))
        print(f"lecture avec {nom} : réussie, canal =", lu["canal"])
    except SchemaResolutionError:
        print(f"lecture avec {nom} : refusée, champ sans défaut")


# 3. Avec le registre de schémas (option --registre)
def registre(methode, chemin, corps):
    requete = urllib.request.Request(
        "http://localhost:8081" + chemin, method=methode,
        data=json.dumps(corps).encode(),
        headers={"Content-Type":
                 "application/vnd.schemaregistry.v1+json"})
    with urllib.request.urlopen(requete) as reponse:
        return json.load(reponse)


if "--registre" in sys.argv:
    sujet = "commandes-avro-value"
    registre("PUT", f"/config/{sujet}", {"compatibility": "BACKWARD"})
    numero = registre("POST", f"/subjects/{sujet}/versions",
                      {"schema": json.dumps(V1)})["id"]
    print("V1 enregistré, identifiant", numero)
    for nom, nouveau in (("V2", V2), ("V3", V3)):
        ok = registre(
            "POST", f"/compatibility/subjects/{sujet}/versions/latest",
            {"schema": json.dumps(nouveau)})["is_compatible"]
        print(f"{nom} compatible : {ok}")
    # Format d'un message Kafka : octet 0, identifiant, données Avro
    message = b"\x00" + struct.pack(">I", numero) + octets
    print("message :", len(message), "octets, début",
          message[:5].hex(" "))
