// Sections 3.8.2 et 3.8.3 : une API GraphQL sur PostgreSQL, MongoDB et Redis.
import { ApolloServer } from "@apollo/server";
import { startStandaloneServer } from "@apollo/server/standalone";
import DataLoader from "dataloader";
import { MongoClient } from "mongodb";
import pgPilote from "pg";
import { createClient } from "redis";

const pg = new pgPilote.Pool({ connectionString: process.env.DATABASE_URL
  ?? "postgresql://postgres:MotDePasse123@localhost:5432/club" });
const redis = createClient({
  url: process.env.REDIS_URL ?? "redis://localhost:6379/15" });
const clientMongo = new MongoClient(
  process.env.MONGO_URL ?? "mongodb://localhost:27017");
const mongo = clientMongo.db("demo_ch03");

let requetesSql = 0;                       // compteur pour la section 3.8.3
const interroger = pg.query.bind(pg);
pg.query = (...args) => { requetesSql++; return interroger(...args); };

const typeDefs = `
type Membre {
  id: Int!
  prenom: String!
  nom: String!
  rang: Int
  reservations(limite: Int = 5): [Reservation!]!
}
type Reservation {
  debut: String!
  demiHeures: Int!
  activite: Activite!
}
type Activite {
  id: Int!
  nom: String!
  commentaires(limite: Int = 3): [Commentaire!]!
}
type Commentaire { auteur: String!, texte: String!, note: Int }
type Query { membre(id: Int!): Membre }`;

const resolvers = {
  Query: {
    membre: async (_, { id }) => (await pg.query(
      "SELECT numéro_membre AS id, prénom AS prenom, " +
      "nom_famille AS nom FROM membres WHERE numéro_membre = $1",
      [id])).rows[0],
  },
  Membre: {
    rang: async (m) => {
      const r = await redis.zRevRank("classement:2023-09",
                                     `membre:${m.id}`);
      return r === null ? null : r + 1;
    },
    reservations: async (m, { limite }) => (await pg.query(
      "SELECT to_char(temps_de_début, 'YYYY-MM-DD HH24:MI') AS debut, " +
      "emplacement AS " +
      "\"demiHeures\", numéro_activité AS id_activite " +
      "FROM réservations WHERE numéro_membre = $1 " +
      "ORDER BY temps_de_début DESC LIMIT $2",
      [m.id, limite])).rows,
  },
  Reservation: {
    activite: (r, _, ctx) => ctx.activites.load(r.id_activite),
  },
  Activite: {
    commentaires: (a, { limite }) =>
      mongo.collection("commentaires")
      .find({ activite: a.id }).sort({ date: -1 })
      .limit(limite).toArray(),
  },
};

const chargeurActivites = () => new DataLoader(async (ids) => {
  const { rows } = await pg.query(
    "SELECT numéro_activité AS id, nom FROM activités " +
    "WHERE numéro_activité = ANY($1)", [ids]);
  const parId = new Map(rows.map((a) => [a.id, a]));
  return ids.map((id) => parId.get(id));   // même ordre que ids
});

// Sans DataLoader : une requête SQL par réservation
const sansChargeur = () => ({ load: async (id) => (await pg.query(
  "SELECT numéro_activité AS id, nom FROM activités " +
  "WHERE numéro_activité = $1", [id])).rows[0] });

const requete = `query {
  membre(id: 27) {
    prenom
    rang
    reservations(limite: 3) {
      debut
      activite { nom  commentaires(limite: 2) { auteur texte } }
    }
  }
}`;

async function preparer() {                // données de démonstration
  await redis.zAdd("classement:2023-09", [
    { score: 120, value: "membre:1" }, { score: 95, value: "membre:27" },
    { score: 80, value: "membre:5" }]);
  const { rows } = await interroger(
    "SELECT numéro_activité AS id FROM réservations " +
    "WHERE numéro_membre = 27 ORDER BY temps_de_début DESC LIMIT 3");
  await mongo.collection("commentaires").deleteMany({});
  await mongo.collection("commentaires").insertMany(
    [...new Set(rows.map((r) => r.id))].map((activite) => ({
      activite, auteur: "Anne", texte: "Très bonne installation.",
      note: 5, date: new Date("2023-09-25") })));
}

async function executer(titre, chargeur) {
  const serveur = new ApolloServer({ typeDefs, resolvers });
  const { url } = await startStandaloneServer(serveur, {
    listen: { port: 4000 },
    context: async () => ({ activites: chargeur() }),
  });
  requetesSql = 0;
  const reponse = await fetch(url, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ query: requete }),
  });
  const json = await reponse.json();
  console.log(`${titre} : ${requetesSql} requêtes SQL`);
  await serveur.stop();
  return json;
}

await redis.connect();
try {
  await preparer();
  const json = await executer("Sans DataLoader", sansChargeur);
  await executer("Avec DataLoader", chargeurActivites);
  console.log(JSON.stringify(json, null, 2));
} finally {
  await redis.del("classement:2023-09");   // nettoyage
  await mongo.dropDatabase();
  await redis.quit();
  await clientMongo.close();
  await pg.end();
}
