# Chapitre 13 : Les bases de données registre (LevelDB, CouchDB)

# Partie A : LevelDB (section 13.5)

## 1. Prérequis

- Python 3.12 ; sous Linux, plyvel est offert précompilé, avec LevelDB inclus,
- sous macOS, la bibliothèque LevelDB de Homebrew (`brew install leveldb`),
- sous Windows, une distribution Ubuntu sous WSL 2 : plyvel n’est pas offert pour Windows.

Les exemples LevelDB ont été vérifiés avec plyvel 1.5.1, sous Linux (LevelDB 1.22) et sous macOS (LevelDB 1.23).

## 2. Installer

Placez-vous dans le dossier ch13-registre du dépôt, créez un environnement virtuel et installez plyvel :
```
cd bd-modernes/ch13-registre
python3.12 -m venv .venv && source .venv/bin/activate
pip install plyvel
```
Sous macOS, plyvel doit être compilé avec la bibliothèque LevelDB de Homebrew :
```
brew install leveldb
CPPFLAGS="-I$(brew --prefix)/include -fno-rtti" \
  LDFLAGS="-L$(brew --prefix)/lib" pip install --no-cache-dir plyvel
```

## 3. Vérifier l’installation

La commande suivante affiche la version de LevelDB utilisée par plyvel :
```
python -c "import plyvel; print(plyvel.__leveldb_version__)"
```
Résultat attendu :
```
1.22
```
Sous macOS, la version affichée est celle de Homebrew.

## 4. Charger les données

Les exemples de cette section et l’étude de cas de la section 13.9 créent leurs propres bases dans /tmp ; le programme registre.py du dossier reprend l’étude de cas complète, falsifications comprises.
```
python registre.py
```

## 5. En cas de problème

- **pip compile plyvel et échoue** : aucune version précompilée ne correspond à votre système ; installez LevelDB (Homebrew ou `sudo apt install libleveldb-dev`), ou utilisez Python 3.12 sous Linux,
- **« symbol not found … leveldb10ComparatorE » à l’importation** : LevelDB 1.23 est compilée sans l’information de type de C++ (RTTI) ; réinstallez plyvel avec l’option -fno-rtti et --no-cache-dir, comme à la section 2 ([CMakeLists de LevelDB](https://github.com/google/leveldb/blob/1.23/CMakeLists.txt)),
- **« IO error: lock »** : un autre programme a déjà ouvert la même base ; LevelDB n’accepte qu’un seul processus à la fois.

## 6. Arrêter et nettoyer

Lorsque vous aurez terminé les exemples du chapitre :
```
rm -rf /tmp/registre /tmp/registre_vehicules
```

# Partie B : CouchDB (section 13.6)

## 1. Prérequis

- Docker Desktop, démarré,
- curl, présent par défaut sous macOS, Linux et Windows 10 ou plus récent.

Le dépôt utilise l’image couchdb:3.

## 2. Installer

Le fichier compose.yaml du dossier ch13-registre démarre un serveur CouchDB, nommé couchdb, sur le port 5984, avec l’administrateur admin et le mot de passe MotDePasse123 :
```
docker compose up -d
export C=http://admin:MotDePasse123@localhost:5984
```
Sans le dépôt, la commande suivante démarre le même serveur. Sous Windows, dans PowerShell, remplacez export par $env:C = "…" et utilisez curl.exe :
```
docker run -d --name couchdb -p 127.0.0.1:5984:5984 \
      -e COUCHDB_USER=admin -e COUCHDB_PASSWORD=MotDePasse123 \
      couchdb:3
```

## 3. Vérifier l’installation

Le serveur répond par un document JSON de bienvenue :
```
curl $C/
```
Résultat attendu :
```
{"couchdb":"Welcome","version":"3.5.4", ...}
```
L’interface Web Fauxton est accessible à l’adresse http://localhost:5984/_utils.

## 4. Charger les données

La base vehicules est créée par les commandes de cette section. Les deux travaux pratiques (sections 13.10 et 13.11) ont leurs propres dépôts, avec leurs données et leurs programmes en Go ; il faut alors Go 1.22 ou plus récent et Git.

## 5. En cas de problème

- **curl répond 401** : l’utilisateur ou le mot de passe est incorrect dans la variable C,
- **le port 5984 est occupé** : un autre CouchDB s’exécute déjà, par exemple celui du travail pratique,
- **la réponse est 409 (conflit)** : c’est le comportement attendu lorsque la révision fournie n’est pas la révision courante.

## 6. Arrêter et nettoyer

Lorsque vous aurez terminé les exemples du chapitre :
```
docker compose down -v
```
Si le serveur a été démarré avec la commande docker run :
```
docker rm -f -v couchdb
```

## Travaux pratiques

- LevelDB (section 13.10) : `git clone https://github.com/rodNTprojects/leveldb-tp.git`, puis suivez son README (Go 1.22 ou plus récent). Ce TP utilise goleveldb, une réécriture en Go de LevelDB : la bibliothèque C++ n’est pas nécessaire.
- CouchDB (section 13.11) : `git clone https://github.com/rodNTprojects/couchdb-tp.git`, puis suivez le fichier TP_IND500_CouchDB.md (Go 1.22 ou plus récent).

Problèmes connus, constatés en compilant ces dépôts le 23 décembre 2026 (leveldb-tp 2fd5dd6, couchdb-tp 86b7eaf) :
- les consignes proposent `make build`, mais aucun des deux dépôts n’a de Makefile : utilisez les commandes `go build` ;
- dans couchdb-tp, `cmd/cleanup/main.go` (ligne 98) utilise `node.Name`, qui n’existe pas ; remplacez-le par `node.Description` ;
- dans couchdb-tp, `pkg/conflict/resolver.go` ne compile pas tant que les trois zones « TODO » ne sont pas complétées : c’est voulu ;
- dans leveldb-tp, `missions/mission_0_2.go` ne compile pas tant qu’elle n’est pas complétée : c’est voulu ;
- dans leveldb-tp, terminez la mission 0.3 avant la mission 0.4, qui modifie les commandes créées à la mission 0.3.
- dans leveldb-tp, le tableau final de `bin/compare` indique 10K écritures et 2K lectures, alors qu’il s’agit de 5 000 et de 1 000 avec `-dataset 5000`.

Deux autres points, constatés le 24 décembre 2026, sont à corriger par la personne qui maintient les dépôts :
- dans couchdb-tp, `pkg/cluster/cluster.go`, utilisé par `bin/setup`, configure déjà les 12 réplications (commentaire « SOLUTION COMPLÈTE ») ; aucun programme n’appelle le `config.go` que les étudiants doivent compléter ;
- dans leveldb-tp, `bin/compare` ne mesure ni la taille sur disque ni la mémoire de CouchDB (valeurs calculées ou fixées dans le code) et ne crée aucun index CouchDB pour le test de recherche.

Dans couchdb-tp, `bin/setup` lance lui-même `docker-compose` : la commande doit être disponible, et la grappe doit avoir été démarrée sans l’option `-p`.
