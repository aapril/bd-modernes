"""Essai des blocs de la section 8.4 et des exercices 8.1 à 8.3 (Chroma 1.5.9)."""
import sys, platform, logging, math
logging.basicConfig(stream=sys.stdout, format="JOURNAL %(levelname)s: %(message)s", level=logging.WARNING)
import chromadb
from chromadb.utils import embedding_functions

def titre(t):
    print("\n" + "=" * 66 + "\n== " + t + "\n" + "=" * 66, flush=True)

def voir(r):
    for cle in ("ids", "documents", "metadatas", "distances"):
        if r.get(cle) is not None:
            print(f"{cle}: {r[cle]}")

def espace(c):
    try:
        conf = c.configuration_json
        return conf.get("hnsw")
    except Exception as e:
        return f"non disponible ({e})"

titre("Versions")
print("Python", platform.python_version(), "| Chroma", chromadb.__version__, "|", platform.platform())

client = chromadb.Client()
emb_fn = embedding_functions.SentenceTransformerEmbeddingFunction(model_name="all-MiniLM-L6-v2")

titre("8.4.2 Créer une collection")
collection = client.create_collection(name="nom", embedding_function=emb_fn)
print(collection.name)
collection = client.get_or_create_collection(name='nom', embedding_function=emb_fn)
print(collection.name, "| éléments :", collection.count())
print("hnsw (SentenceTransformer) :", espace(collection))
collection_c = client.create_collection(name="collection_cosinus",
                                        configuration={"hnsw": {"space": "cosine"}})
print("hnsw (collection_cosinus) :", espace(collection_c))
print("hnsw (fonction par défaut) :", espace(client.create_collection(name="defaut")))
print("collections :", sorted(c.name for c in client.list_collections()))

titre("8.4.3 add")
collection.add(
    ids=["id1", "id2"],
    documents=["Le club ouvre une ligue de badminton.",
               "Le cours de yoga du samedi est complet."],
    metadatas=[{"Titre": "Ex1", "Date": "2021"},
               {"Titre": "Ex2", "Date": "2024"}])
print("count:", collection.count())
v = collection.get(ids=["id1"], include=["embeddings"])["embeddings"][0]
print("dimension:", len(v), "| longueur du vecteur:", round(math.sqrt(sum(float(x) ** 2 for x in v)), 4))
print("-- add d'un identifiant existant")
collection.add(ids=["id1"], documents=["Autre texte."])
print("count:", collection.count()); voir(collection.get(ids=["id1"]))

titre("8.4.4 get_collection et get")
collection = client.get_collection(name='nom', embedding_function=emb_fn)
voir(collection.get(ids=["id1", "id2"], where={"Date": "2024"}))

titre("8.4.4 update")
collection.update(ids=["id2"],
                  documents=["Le cours de yoga du samedi a deux places libres."],
                  metadatas=[{"Titre": "Ex2", "Date": "2025"}])
voir(collection.get(ids=["id2"]))
print("-- update d'un identifiant absent")
collection.update(ids=["id9"], documents=["Fantôme."])
print("count:", collection.count())

titre("8.4.4 upsert")
collection.upsert(
    ids=["id2", "id3"],
    documents=["Le cours de yoga du samedi est annulé.",
               "Le tournoi de tennis aura lieu en juin."],
    metadatas=[{"Titre": "Ex2", "Date": "2025"},
               {"Titre": "Ex3", "Date": "2025"}])
print("count:", collection.count()); voir(collection.get())

titre("8.4.5 delete")
collection.delete(ids=["id1", "id3"], where={"Date": "2025"})
print("count:", collection.count()); voir(collection.get())
client.delete_collection(name="collection_cosinus")
print("collections :", sorted(c.name for c in client.list_collections()))

titre("8.4.6 query")
resultats = collection.query(query_texts=["activités de raquette"], n_results=2)
voir(resultats)
print("-- avec les deux filtres")
voir(collection.query(query_texts=["activités de raquette"], n_results=2,
                      where={"Date": "2025"}, where_document={"$contains": "yoga"}))

titre("8.4.1 fonction de plongement par défaut (ONNX Runtime)")
defaut = client.get_collection("defaut")
defaut.add(ids=["d1", "d2"], documents=["Le club ouvre une ligue de badminton.", "Le cours de yoga du samedi est complet."])
v = defaut.get(ids=["d1"], include=["embeddings"])["embeddings"][0]
print("dimension:", len(v), "| longueur du vecteur:", round(math.sqrt(sum(float(x) ** 2 for x in v)), 4))
voir(defaut.query(query_texts=["activités de raquette"], n_results=2))

titre("8.3 PersistentClient : la collection survit à un second processus")
import subprocess, tempfile
dossier = tempfile.mkdtemp()
persistant = chromadb.PersistentClient(path=dossier)
persistant.create_collection(name="nom", embedding_function=emb_fn).add(ids=["p1"], documents=["Le tournoi de tennis aura lieu en juin."])
code = ("import sys, chromadb; c = chromadb.PersistentClient(path=sys.argv[1]).get_collection('nom'); "
        "print('relu :', c.count(), c.get()['documents'], c.query(query_texts=['tournoi'], n_results=1)['ids'])")
r = subprocess.run([sys.executable, "-c", code, dossier], capture_output=True, text=True)
print(r.stdout, r.stderr[-1500:] if r.returncode else "", sep="")

titre("Exercice 8.1")
for nom, x, y in (("(a, b)", (1, 2, 2), (2, 4, 4)), ("(a, c)", (1, 2, 2), (2, -1, 0))):
    l2 = sum((i - j) ** 2 for i, j in zip(x, y))
    cos = 1 - sum(i * j for i, j in zip(x, y)) / (math.hypot(*x) * math.hypot(*y))
    l1 = sum(abs(i - j) for i, j in zip(x, y))
    print(f"{nom} : l2 = {l2} | cosinus = {round(cos, 4)} | Manhattan = {l1}")

titre("Exercice 8.2")
coll = client.create_collection(name="activites",
                                configuration={"hnsw": {"space": "cosine"}},
                                embedding_function=None)
coll.add(
    ids=["a1", "a2", "a3", "a4"],
    documents=["Tennis de table en soirée", "Badminton pour débutants",
               "Yoga doux le samedi matin", "Méditation et étirements"],
    embeddings=[[0.9, 0.1, 0.0], [0.8, 0.3, 0.1], [0.1, 0.9, 0.3], [0.0, 0.8, 0.5]],
    metadatas=[{"categorie": "raquette", "cout": 0}, {"categorie": "raquette", "cout": 25},
               {"categorie": "bien-être", "cout": 40}, {"categorie": "bien-être", "cout": 0}])
q = [[0.2, 0.9, 0.4]]
for legende, extra in (("sans filtre", {}), ("gratuites", {"where": {"cout": 0}}),
                       ("contient samedi", {"where_document": {"$contains": "samedi"}})):
    r = coll.query(query_embeddings=q, n_results=2, **extra)
    print(f"{legende:16} ids: {r['ids']} distances: {[[round(d, 4) for d in r['distances'][0]]]}")

titre("Exercice 8.3")
coll.upsert(ids=["a2", "a5"],
            documents=["Badminton tous niveaux", "Pickleball en double"],
            embeddings=[[0.8, 0.3, 0.1], [0.85, 0.2, 0.05]],
            metadatas=[{"categorie": "raquette", "cout": 0}, {"categorie": "raquette", "cout": 15}])
print("count:", coll.count())
coll.delete(where={"categorie": "bien-être"})
print("count:", coll.count(), "|", coll.get()["ids"])

titre("FIN")
