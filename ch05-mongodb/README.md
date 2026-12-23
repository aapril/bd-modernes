# Chapitre 5 : Les bases de données orientées documents (MongoDB)

## 1. Prérequis

- Docker Desktop, démarré,
- Node.js 22 LTS ou plus récent, pour l’exemple Mongoose de la section 5.6,
- facultativement, l’outil graphique MongoDB Compass.

Les commandes du chapitre ont été vérifiées avec MongoDB 9.0 (version 9.0.9), l’image utilisée par le dépôt, mongosh 2.14 et Mongoose 9.

## 2. Installer

L’image officielle mongo contient le serveur et le shell mongosh. Le fichier compose.yaml du dossier ch05-mongodb démarre le serveur, nommé mongo, sur le port 27017, accessible seulement depuis le poste :
```
cd bd-modernes/ch05-mongodb
docker compose up -d
docker exec -it mongo mongosh
```
Sans le dépôt, la commande suivante démarre le même conteneur :
```
docker run -d --name mongo -p 127.0.0.1:27017:27017 mongo:9.0
```

## 3. Autres méthodes d’installation

- **macOS** : Homebrew, à partir du dépôt mongodb/brew (`brew install mongodb-community`),
- **Windows et Linux** : les installateurs de la page de téléchargement de mongodb.com, qui proposent aussi mongosh séparément.

L’outil graphique MongoDB Compass se connecte au serveur avec l’adresse mongodb://localhost:27017 (figure 5.9).

## 4. Vérifier l’installation

La commande suivante affiche la version du serveur :
```
docker exec -it mongo mongosh --quiet --eval "db.version()"
```
Résultat attendu :
```
9.0.9
```
Le dernier chiffre de la version peut différer.

## 5. Sécuriser le serveur

Le serveur du chapitre démarre sans authentification. Son port est donc publié sur 127.0.0.1 seulement. L’essai suivant active l’authentification dans un second conteneur :
```
docker run -d --name mongo-auth -p 127.0.0.1:27018:27017 \
    -e MONGO_INITDB_ROOT_USERNAME=admin \
    -e MONGO_INITDB_ROOT_PASSWORD=MotDePasse123 mongo:9.0

# refusé : aucune identification
docker exec -it mongo-auth mongosh --quiet \
    --eval 'db.getSiblingDB("club").membres.find()'

docker exec -it mongo-auth mongosh -u admin -p MotDePasse123 \
    --authenticationDatabase admin
use club
db.createUser({ user: "app", pwd: "AutreMotDePasse456",
  roles: [ { role: "readWrite", db: "club" } ] })
exit

docker exec -it mongo-auth mongosh -u app -p AutreMotDePasse456 \
    --authenticationDatabase club --quiet
use club
db.membres.insertOne({ nom: "Tremblay" })     // acceptée
use librairie
db.livres.insertOne({ titre: "Essai" })       // refusée
exit

docker rm -f -v mongo-auth
```
Ces mots de passe servent à l’apprentissage seulement.

## 6. Charger les données

Les bases de ce chapitre (employee, librairie et club) sont créées par les commandes du chapitre lui-même. Le fichier exemples_du_livre.md du dossier les reprend toutes, dans l’ordre, pour que vous puissiez les copier. Pour l’exemple Mongoose, installez les dépendances du dossier node :
```
cd node && npm install
```

## 7. En cas de problème

- **le port 27017 est déjà utilisé** par un MongoDB installé sur le poste : arrêtez-le, ou changez le port dans compose.yaml,
- **`mongosh` est introuvable** dans un terminal du poste : utilisez la forme `docker exec -it mongo mongosh`, ou installez mongosh,
- **les ObjectId ne correspondent pas à ceux du livre** : c’est normal, MongoDB les génère à chaque insertion.

## 8. Arrêter et nettoyer

Lorsque vous aurez terminé les exemples du chapitre :
```
docker compose down -v
```
L’option -v supprime aussi le volume qui contient les bases.
