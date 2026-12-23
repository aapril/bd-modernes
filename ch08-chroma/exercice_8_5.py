import chromadb
import numpy as np

N, DIM, Q, K = 10_000, 128, 100, 10

alea = np.random.default_rng(42)
vecteurs = alea.normal(size=(N, DIM)).astype(np.float32)
requetes = alea.normal(size=(Q, DIM)).astype(np.float32)
vecteurs /= np.linalg.norm(vecteurs, axis=1, keepdims=True)
requetes /= np.linalg.norm(requetes, axis=1, keepdims=True)
ids = [str(i) for i in range(N)]

# Recherche exacte : chaque requête est comparée aux 10 000 vecteurs
exacts = np.argsort(-(requetes @ vecteurs.T), axis=1)[:, :K]

client = chromadb.Client()
for ef in (10, 100, 500):
    collection = client.create_collection(
        name=f"rappel_{ef}",
        configuration={"hnsw": {"space": "cosine", "ef_search": ef}},
    )
    for i in range(0, N, 1000):
        collection.add(ids=ids[i:i+1000], embeddings=vecteurs[i:i+1000])
    trouves = collection.query(query_embeddings=requetes, n_results=K)["ids"]
    communs = sum(len({str(j) for j in e} & set(t))
                  for e, t in zip(exacts, trouves))
    print(f"ef_search = {ef:3d}   rappel@{K} = {communs / (Q * K):.3f}")
