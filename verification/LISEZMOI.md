# Vérification des exemples du livre

Ces scripts exécutent les exemples du livre tels qu’ils sont imprimés et consignent les résultats, pour que l’auteur puisse les comparer au texte.

Prérequis : Docker Desktop démarré (8 Go de mémoire recommandés), Git, Python 3.12, uv (chapitre 10), et facultativement Maven (chapitre 12).

```
cd bd-modernes/verification
./verifier_tout.sh        # environ 20 à 30 minutes
```

Un seul chapitre : `./verif_chapitre7.sh`. Les résultats sont écrits dans `resultats_chapitreN.txt`. Le chapitre 9 (HBase) a son propre script dans `ch09-hbase`.

Le chapitre 8 (Chroma) se vérifie sans Docker avec `./verif_chapitre8.sh`, avec Python 3.12 à 3.14.

Le corrigé des défis Neo4j : `./verif_annexe_a3.sh`, qui écrit `resultats_annexe_a3.txt`.
Les conteneurs sont arrêtés après chaque chapitre ; `docker compose down -v` dans chaque dossier les supprime ensuite.

Le chapitre 12 (`bash verification/verif_chapitre12.sh`) exécute aussi le travail pratique ; `--sans-tp` l’omet. Maven n’est pas nécessaire : la compilation se fait dans un conteneur.
Les exercices du chapitre 12 (annexe A17) se vérifient avec `bash verification/verif_annexe_a17.sh`.
Les travaux pratiques du chapitre 13 se vérifient avec `bash verification/verif_chapitre13_tp.sh` (travaux pratiques copiés dans un dossier temporaire, supprimé à la fin).
