// Section 3.7.2 : une requête avec Prisma.
import { PrismaClient } from "./generated/prisma/client";
import { PrismaPg } from "@prisma/adapter-pg";

const adapter = new PrismaPg({
  connectionString: process.env.DATABASE_URL
    ?? "postgresql://postgres:MotDePasse123@localhost:5432/club" });
const prisma = new PrismaClient({ adapter,
  log: [{ emit: "event", level: "query" }] });
let requetes = 0;
prisma.$on("query", () => { requetes++; });

const membres = await prisma.membre.findMany({
  where: { nomFamille: { startsWith: "T" } },
  include: { reservations: {
    where: { debut: {
      gte: new Date("2023-01-01") } } } },
  orderBy: { nomFamille: "asc" },
});

for (const m of membres) {
  console.log(`${m.nomFamille}, ${m.prenom} : `
    + `${m.reservations.length} réservations`);
}
console.log(`Requêtes SQL exécutées : ${requetes}`);
await prisma.$disconnect();
