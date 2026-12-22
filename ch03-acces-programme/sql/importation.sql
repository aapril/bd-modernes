-- Section 3.10 : à exécuter dans une base vide qui contient schema.sql
CREATE TABLE vins (
    année integer PRIMARY KEY, prix numeric, pluie_hiver numeric,
    tmsc numeric, pluie_récolte numeric, âge integer, pop_france numeric);
COPY vins (année, prix, pluie_hiver, tmsc, pluie_récolte, âge, pop_france)
FROM '/donnees/vins.csv' WITH (FORMAT csv, HEADER true);
SELECT count(*), min(année), max(année), round(avg(prix), 3) FROM vins;

CREATE TABLE films_transit (doc jsonb);
INSERT INTO films_transit
SELECT pg_read_file('/donnees/Films.json')::jsonb;
CREATE TABLE films (
    id_film integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    titre text NOT NULL, année integer, détails jsonb);
INSERT INTO films (titre, année, détails)
SELECT f ->> 'titre', (f ->> 'annee')::integer, f
FROM films_transit, jsonb_array_elements(doc -> 'films' -> 'film') AS f;
CREATE INDEX films_détails_gin ON films USING GIN (détails);
SELECT count(*) AS tableau FROM films
WHERE détails @> '{"genre": ["Drama"]}';
SELECT count(*) AS chaîne FROM films
WHERE détails @> '{"genre": "Drama"}'
  AND jsonb_typeof(détails -> 'genre') = 'string';

CREATE TABLE clients_transit (doc xml);
INSERT INTO clients_transit
SELECT XMLPARSE(DOCUMENT pg_read_file('/donnees/clients_utf8.xml'));
INSERT INTO client (id_client, nom, prénom, courriel, date_naissance)
SELECT x.*
FROM clients_transit,
     XMLTABLE('/clients/client' PASSING doc
       COLUMNS id_client integer PATH '@id',
               nom text PATH 'nom-famille',
               prénom text PATH 'prenom',
               courriel text PATH 'courriel',
               date_naissance date PATH 'anniversaire') AS x;
SELECT id_client, nom, prénom, date_naissance
FROM client ORDER BY id_client LIMIT 3;
