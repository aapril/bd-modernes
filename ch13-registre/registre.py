import hashlib, json, shutil, time, plyvel

CHEMIN = "/tmp/registre_vehicules"
shutil.rmtree(CHEMIN, ignore_errors=True)  # démo : repartir de zéro
db = plyvel.DB(CHEMIN, create_if_missing=True)

def empreinte(tx: dict) -> str:
    texte = json.dumps(tx, sort_keys=True).encode()
    return hashlib.sha256(texte).hexdigest()

def dernier():
    for cle, val in db.iterator(prefix=b"tx:", reverse=True):
        return json.loads(val)
    return None

def ajouter(vin: str, proprietaire: str) -> dict:
    prec = dernier()
    tx = {"no": (prec["no"] + 1) if prec else 1,
          "vin": vin, "proprietaire": proprietaire,
          "moment": time.time(),
          "precedent": prec["hash"] if prec else "0" * 64}
    tx["hash"] = empreinte(tx)
    with db.write_batch() as lot:
        lot.put(f"tx:{tx['no']:09d}".encode(),
                json.dumps(tx).encode())
        lot.put(f"vin:{vin}".encode(), json.dumps(tx).encode())
    return tx
def verifier(publie: str = None) -> bool:
    attendu = "0" * 64
    trouve = publie is None
    for cle, val in db.iterator(prefix=b"tx:"):
        tx = json.loads(val)
        h = tx.pop("hash")
        if tx["precedent"] != attendu or empreinte(tx) != h:
            print("Altération détectée à la transaction", tx["no"])
            return False
        attendu = h
        trouve = trouve or h == publie
    if not trouve:
        print("Condensé publié introuvable dans le registre")
    return trouve

ajouter("5YJ3E1EA7JF000001", "Julie Tremblay")
ajouter("5YJ3E1EA7JF000001", "Minh Nguyen")
publie = dernier()["hash"]     # à publier hors de la base
print(verifier(publie))        # True

# Démonstration des falsifications ; l'état est rétabli après chaque essai
def essai(titre: str, cle: bytes, valeur):
    original = db.get(cle)
    if valeur is None:
        db.delete(cle)
    else:
        db.put(cle, valeur)
    print(titre)
    print("  sans condensé publié :", verifier())
    print("  avec condensé publié :", verifier(publie))
    db.put(cle, original)

tx = json.loads(db.get(b"tx:000000001"))
tx["proprietaire"] = "Fraudeur"
essai("Modification de la transaction 1",
      b"tx:000000001", json.dumps(tx).encode())
essai("Suppression de la dernière transaction", b"tx:000000002", None)
print("Registre rétabli :", verifier(publie))
