# Vérification des exemples du livre

Ces scripts exécutent les exemples du livre tels qu’ils sont imprimés et consignent les résultats, pour que l’auteur puisse les comparer au texte.

Prérequis : Docker Desktop démarré (8 Go de mémoire recommandés), Git, Python 3.12, uv (chapitre 10), et facultativement Maven (chapitre 12).

```
cd bd-modernes/verification
./verifier_tout.sh        # environ 20 à 30 minutes
```

Un seul chapitre : `./verif_chapitre7.sh`. Les résultats sont écrits dans `resultats_chapitreN.txt`. Le chapitre 9 (HBase) se vérifie sans Docker avec `./verif_chapitre9.sh`, qui installe HBase dans `ch09-hbase/essai` et lance le script de `ch09-hbase` ; il utilise le JDK 17 installé ou, à défaut, en télécharge une copie locale.

Le chapitre 8 (Chroma) se vérifie sans Docker avec `./verif_chapitre8.sh`, avec Python 3.12 à 3.14. L’étude de cas de la section 8.5 a son propre script, `./verif_chapitre8_etude_de_cas.sh`, à lancer ensuite : il télécharge le modèle Qwen3-Embedding-0.6B (plus d’un gigaoctet) et le catalogue de Données Québec.

Le corrigé des défis Neo4j : `./verif_annexe_a3.sh`, qui écrit `resultats_annexe_a3.txt`.
Les conteneurs sont arrêtés après chaque chapitre ; `docker compose down -v` dans chaque dossier les supprime ensuite.

Le chapitre 12 (`bash verification/verif_chapitre12.sh`) exécute aussi le travail pratique ; `--sans-tp` l’omet. Maven n’est pas nécessaire : la compilation se fait dans un conteneur.
Les exercices du chapitre 12 (annexe A17) se vérifient avec `bash verification/verif_annexe_a17.sh`.
Les travaux pratiques du chapitre 13 se vérifient avec `bash verification/verif_chapitre13_tp.sh` (travaux pratiques copiés dans un dossier temporaire, supprimé à la fin). Les solutions des annexes A4 et A5, y compris les vues CouchDB, se vérifient de la même façon avec `verif_annexes_a4_a5.sh`; `LIGNES=0` charge toutes les données.
Les programmes du chapitre 3 (Python, Java, .NET, Node.js, Spring Data, Testcontainers, PostgREST, PostGIS) se vérifient avec `./verif_chapitre3_programmes.sh`, dans des conteneurs : ni Java ni Node.js ne sont exigés sur le poste. Le script recharge la base `club`.
L’étude de cas et les exercices du chapitre 4 se vérifient avec `./verif_chapitre4_programmes.sh`.
