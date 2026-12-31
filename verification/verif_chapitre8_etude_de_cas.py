"""Lance figure_8_13.py et figure_8_14.py sans les modifier, puis les autres requêtes de la section 8.5."""
import os, runpy, subprocess, sys, time
import sentence_transformers

def titre(t):
    print("\n" + "=" * 66 + "\n== " + t + "\n" + "=" * 66, flush=True)

complet = os.environ.get("COMPLET") == "1"
Original = sentence_transformers.SentenceTransformer
if not complet:
    import torch
    appareil = "mps" if torch.backends.mps.is_available() else "cuda" if torch.cuda.is_available() else "cpu"

    def limite(*args, **kwargs):
        kwargs["device"] = appareil
        modele = Original(*args, **kwargs)
        modele.max_seq_length = 512
        return modele
    sentence_transformers.SentenceTransformer = limite

titre("Figure 8.13 : " + ("telle qu'imprimée" if complet else f"appareil {appareil}, 512 jetons"))
debut = time.time()
runpy.run_path("figure_8_13.py", run_name="__main__")
print(f"durée : {(time.time() - debut) / 60:.1f} minutes")
sentence_transformers.SentenceTransformer = Original

titre("Figure 8.14 : « Immigration au Québec »")
sys.stdout.flush()
subprocess.run([sys.executable, "figure_8_14.py"])

import chromadb
collection = chromadb.PersistentClient(path="vectordb").get_collection("donnees_quebec")
modele = Original("Qwen/Qwen3-Embedding-0.6B")
print("\nespace :", collection.configuration_json.get("hnsw"), "| dimension :",
      len(collection.get(limit=1, include=["embeddings"])["embeddings"][0]))
textes = collection.get(include=["documents"])["documents"]
print("entrées :", len(textes), "| descriptions vides :", sum(not (x or "").strip() for x in textes),
      "| description la plus longue, en jetons :", max(len(modele.tokenizer(x or "")["input_ids"]) for x in textes))

for requete in ("Immigration au Québec", "caserne de pompier", "nombre d’étudiants dans chaque université du Québec",
                "nombre d’élèves universitaires au Québec"):
    for legende, prompt in (("avec instruction", "query"), ("sans instruction", None)):
        titre(f"{requete} ({legende})")
        vecteur = modele.encode([requete], prompt_name=prompt, normalize_embeddings=True)
        r = collection.query(query_embeddings=vecteur, n_results=5)
        for d, m in zip(r["distances"][0], r["metadatas"][0]):
            print(f"{d:.3f}  {m['titre']}")
