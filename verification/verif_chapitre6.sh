#!/usr/bin/env bash
# Chapitre 6 : exécute les exemples tels qu'ils figurent dans le livre, puis les exercices (annexe A11).
# Il ne faut que Docker. Résultats : resultats_chapitre6.txt.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre6.sh
cd "$(dirname "$0")/.."
OUT="$(pwd)/verification/resultats_chapitre6.txt"
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 6 : TimescaleDB ; $(date)"; echo "# $(uname -a)"; docker --version
attendre() { for i in $(seq 1 60); do eval "$1" >/dev/null 2>&1 && return 0; sleep 2; done; echo "!! service non prêt : $1"; }
bloc() { echo; echo "=================================================================="; echo "== $1"; echo "=================================================================="; }
SQL="docker exec -i timescaledb psql -U postgres -P pager=off"
(cd ch06-timescaledb && docker compose down -v >/dev/null 2>&1; docker compose up -d --quiet-pull 2>&1 | tail -2)
# Le premier démarrage se termine par un redémarrage du serveur : on attend le serveur définitif (TCP).
attendre "docker exec timescaledb psql -h localhost -U postgres -d bourse -c \"SELECT lttb(now(), 1.0, 3)\""
bloc "6.3 : versions"
$SQL -d bourse -Atc "SELECT version()" -c "SELECT extname, extversion FROM pg_extension ORDER BY 1"
bloc "Exemples des sections 6.4 à 6.6"
$SQL -d bourse <<'FIN_SQL'
\set ECHO none
\echo '=== bloc 6-7 (6.4Créer une hypertable et insérer des données)'
CREATE TABLE cours (
    moment   timestamptz   NOT NULL,
    symbole  text          NOT NULL,
    prix     numeric(10,2) NOT NULL,
    volume   integer
);

SELECT create_hypertable('cours',
       by_range('moment', INTERVAL '1 day'));

CREATE INDEX ON cours (symbole, moment DESC);
\echo '=== bloc 6-9 (6.4Créer une hypertable et insérer des données)'
INSERT INTO cours (moment, symbole, prix, volume)
SELECT t, s,
       round((100 + 10 * sin(extract(epoch FROM t) / 86400)
              + random() * 2)::numeric, 2),
       (random() * 1000)::int
FROM   generate_series(now() - INTERVAL '30 days', now(),
                       INTERVAL '1 minute') AS t,
       unnest(ARRAY['ETS', 'CLUB', 'MTL']) AS s;
\echo '--- attendu : 129603 lignes, 31 fragments'
SELECT count(*) FROM cours;
SELECT count(*) FROM timescaledb_information.chunks WHERE hypertable_name = 'cours';
\echo '=== bloc 6-10 (6.5.1 Informations générales)'
SELECT chunk_name, range_start, range_end, is_compressed
FROM   timescaledb_information.chunks
WHERE  hypertable_name = 'cours'
ORDER  BY range_start DESC
LIMIT  5;
\echo '=== bloc 6-11 (6.5.1 Informations générales)'
EXPLAIN SELECT avg(prix) FROM cours
WHERE moment > now() - INTERVAL '2 days';

SELECT pg_size_pretty(hypertable_size('cours'));
\echo '=== bloc 6-12 (6.5.2 Requêtes par intervalles de temps (time_bucket))'
SELECT time_bucket('15 minutes', moment) AS tranche,
       first(prix, moment) AS ouverture,
       max(prix)           AS haut,
       min(prix)           AS bas,
       last(prix, moment)  AS fermeture,
       sum(volume)         AS volume
FROM   cours
WHERE  symbole = 'ETS'
AND    moment > now() - INTERVAL '1 day'
GROUP  BY tranche
ORDER  BY tranche;
\echo '=== bloc 6-13 (6.5.2 Requêtes par intervalles de temps (time_bucket))'
SELECT symbole, last(prix, moment) AS dernier_prix,
       max(moment) AS dernier_moment
FROM   cours
WHERE  moment > now() - INTERVAL '1 hour'
GROUP  BY symbole;
\echo '=== bloc 6-14 (6.5.2 Requêtes par intervalles de temps (time_bucket))'
SELECT time_bucket_gapfill('5 minutes', moment) AS tranche,
       locf(last(prix, moment))        AS prix,
       interpolate(avg(prix))          AS prix_interpolé
FROM   cours
WHERE  symbole = 'CLUB'
AND    moment BETWEEN now() - INTERVAL '2 hours' AND now()
GROUP  BY tranche
ORDER  BY tranche;
\echo '=== bloc 6-15 (6.5.3 Agrégation continue)'
CREATE MATERIALIZED VIEW cours_horaire
WITH (timescaledb.continuous) AS
SELECT time_bucket('1 hour', moment) AS heure, symbole,
       first(prix, moment) AS ouverture, max(prix) AS haut,
       min(prix) AS bas, last(prix, moment) AS fermeture,
       sum(volume) AS volume
FROM   cours
GROUP  BY heure, symbole
WITH NO DATA;

SELECT add_continuous_aggregate_policy('cours_horaire',
       start_offset      => INTERVAL '3 days',
       end_offset        => INTERVAL '1 hour',
       schedule_interval => INTERVAL '30 minutes');
\echo '=== bloc 6-16 (6.5.3 Agrégation continue)'
ALTER MATERIALIZED VIEW cours_horaire
SET (timescaledb.materialized_only = false);

SELECT * FROM cours_horaire
WHERE  symbole = 'MTL' ORDER BY heure DESC LIMIT 24;
\echo '=== bloc 6-17 (6.5.4 Compression et stockage en colonnes)'
ALTER TABLE cours SET (
    timescaledb.enable_columnstore,
    timescaledb.segmentby = 'symbole',
    timescaledb.orderby   = 'moment DESC');

CALL add_columnstore_policy('cours',
                            after => INTERVAL '7 days');

SELECT pg_size_pretty(before_compression_total_bytes)
         AS avant,
       pg_size_pretty(after_compression_total_bytes)
         AS après
FROM   hypertable_columnstore_stats('cours');
\echo '=== bloc 6-18 (6.5.5 Sous-échantillonner les données)'
SELECT time_bucket('5 minutes', moment) AS tranche,
       round(avg(prix), 2)         AS moyenne,
       round(stddev(prix), 3)      AS écart_type,
       min(prix) AS bas, max(prix) AS haut
FROM   cours
WHERE  symbole = 'ETS' AND moment > now() - INTERVAL '1 day'
GROUP  BY tranche ORDER BY tranche;
\echo '=== bloc 6-19 (6.5.5 Sous-échantillonner les données)'
SELECT time_bucket('30 minutes', moment) AS tranche,
       round(avg(prix), 2) AS moyenne, min(prix), max(prix)
FROM   cours
WHERE  symbole = 'ETS' AND moment > now() - INTERVAL '1 day'
GROUP  BY tranche ORDER BY tranche;
\echo '=== bloc 6-20 (6.5.5 Sous-échantillonner les données)'
SELECT time, value AS prix
FROM   unnest((SELECT lttb(moment, prix::float8, 500)
               FROM   cours WHERE symbole = 'ETS'));
\echo '--- attendu : 500 points'
SELECT count(*) FROM unnest((SELECT lttb(moment, prix::float8, 500) FROM cours WHERE symbole = 'ETS'));
\echo '=== bloc 6-21 (6.5.6 Politique de rétention)'
SELECT add_retention_policy('cours', INTERVAL '90 days');

SELECT job_id, proc_name, schedule_interval, next_start
FROM   timescaledb_information.jobs;
\echo '--- 6.5.3 : la politique remplit la vue en arrière-plan'
SELECT pg_sleep(5);
SELECT symbole, count(*) FROM cours_horaire GROUP BY symbole ORDER BY symbole;
\echo '=== bloc 6-22 (6.6.1 Concevoir l’hypertable)'
CREATE TABLE mesures (
    moment      timestamptz  NOT NULL,
    salle       text         NOT NULL,
    temperature numeric(4,1),
    presences   smallint
);
SELECT create_hypertable('mesures',
       by_range('moment', INTERVAL '7 days'));
CREATE INDEX ON mesures (salle, moment DESC);
\echo '=== bloc 6-23 (6.6.2 Alimenter l’hypertable)'
INSERT INTO mesures (moment, salle, temperature, presences)
SELECT t, s,
       round((21 + 3 * sin(extract(epoch FROM t) / 43200)
              + random())::numeric, 1),
       (random() * 30)::int
FROM   generate_series(now() - INTERVAL '7 days', now(),
                       INTERVAL '1 minute') AS t,
       unnest(ARRAY['A', 'B', 'C']) AS s;

UPDATE mesures SET temperature = 27.5
WHERE  salle = 'B'
AND    moment BETWEEN now() - INTERVAL '2 hours'
                  AND now() - INTERVAL '75 minutes';
\echo '=== bloc 6-24 (6.6.3 Interroger les données et gérer leur cycle de vie)'
CREATE MATERIALIZED VIEW occupation_horaire
WITH (timescaledb.continuous) AS
SELECT time_bucket('1 hour', moment) AS heure, salle,
       round(avg(presences), 1)   AS presences_moy,
       max(presences)             AS presences_max,
       round(avg(temperature), 1) AS temp_moy
FROM   mesures
GROUP  BY heure, salle;

SELECT add_continuous_aggregate_policy('occupation_horaire',
       start_offset      => INTERVAL '1 day',
       end_offset        => INTERVAL '1 hour',
       schedule_interval => INTERVAL '1 hour');
\echo '=== bloc 6-25 (6.6.3 Interroger les données et gérer leur cycle de vie)'
SELECT time_bucket('15 minutes', moment) AS tranche, salle,
       min(temperature) AS minimum
FROM   mesures
WHERE  moment > now() - INTERVAL '1 day'
GROUP  BY tranche, salle
HAVING min(temperature) >= 26
ORDER  BY tranche;
\echo '=== bloc 6-26 (6.6.3 Interroger les données et gérer leur cycle de vie)'
ALTER TABLE mesures SET (
    timescaledb.enable_columnstore,
    timescaledb.segmentby = 'salle',
    timescaledb.orderby   = 'moment DESC');
CALL add_columnstore_policy('mesures',
                            after => INTERVAL '30 days');
SELECT add_retention_policy('mesures', INTERVAL '1 year');
SELECT add_retention_policy('occupation_horaire',
                            INTERVAL '5 years');
\echo '--- 6.6.3 : toutes les tâches (attendu : 1003 à 1006 pour l’étude de cas)'
SELECT job_id, proc_name, hypertable_name, schedule_interval FROM timescaledb_information.jobs ORDER BY job_id;
SELECT job_id, last_run_status, total_failures FROM timescaledb_information.job_stats ORDER BY job_id;
FIN_SQL
bloc "Annexe A11 : exercices 6.2 à 6.6"
$SQL -d bourse <<'FIN_SQL'
\echo '=== bloc A11-1 (Exercice 6.2 : le volume quotidien)'
SELECT time_bucket('1 day', moment) AS jour, symbole,
       sum(volume) AS volume,
       round(avg(prix), 2) AS prix_moyen
FROM   cours
WHERE  moment > now() - INTERVAL '7 days'
GROUP  BY jour, symbole
ORDER  BY jour, symbole;
\echo '=== bloc A11-2 (Exercice 6.3 : combler les trous)'
DELETE FROM cours
WHERE  symbole = 'MTL'
AND    moment BETWEEN now() - INTERVAL '2 hours'
                  AND now() - INTERVAL '1 hour';

SELECT time_bucket_gapfill('10 minutes', moment) AS tranche,
       count(prix) AS cotations,
       locf(last(prix, moment)) AS prix
FROM   cours
WHERE  symbole = 'MTL'
AND    moment BETWEEN now() - INTERVAL '3 hours' AND now()
GROUP  BY tranche
ORDER  BY tranche;
\echo '=== bloc A11-3 (Exercice 6.4 : une agrégation continue hiérarchique)'
CREATE MATERIALIZED VIEW cours_quotidien
WITH (timescaledb.continuous) AS
SELECT time_bucket('1 day', heure) AS jour, symbole,
       first(ouverture, heure) AS ouverture,
       max(haut) AS haut, min(bas) AS bas,
       last(fermeture, heure) AS fermeture,
       sum(volume) AS volume
FROM   cours_horaire
GROUP  BY jour, symbole
WITH NO DATA;

CALL refresh_continuous_aggregate('cours_horaire',
                                  NULL, NULL);
CALL refresh_continuous_aggregate('cours_quotidien',
                                  NULL, NULL);

SELECT * FROM cours_quotidien
WHERE  symbole = 'ETS' ORDER BY jour DESC LIMIT 3;
\echo '=== bloc A11-4 (Exercice 6.5 : mesurer la compression)'
-- inutile si l’instruction de la section 6.5.4 a été exécutée
ALTER TABLE cours SET (
    timescaledb.enable_columnstore,
    timescaledb.segmentby = 'symbole',
    timescaledb.orderby   = 'moment DESC');

DO $$
DECLARE c regclass;
BEGIN
  FOR c IN SELECT show_chunks('cours',
                    older_than => INTERVAL '7 days') LOOP
    CALL convert_to_columnstore(c,
                                if_not_columnstore => true);
  END LOOP;
END $$;

SELECT pg_size_pretty(before_compression_total_bytes)
         AS avant,
       pg_size_pretty(after_compression_total_bytes)
         AS après
FROM   hypertable_columnstore_stats('cours');

EXPLAIN (COSTS OFF)
SELECT avg(prix) FROM cours
WHERE  symbole = 'ETS'
AND    moment BETWEEN now() - INTERVAL '20 days'
                  AND now() - INTERVAL '19 days';
\echo '=== bloc A11-5 (Exercice 6.6 : les épisodes de chaleur)'
WITH chaud AS (
  SELECT salle, moment,
         moment - row_number() OVER (PARTITION BY salle
                                     ORDER BY moment)
                  * INTERVAL '1 minute' AS groupe
  FROM   mesures
  WHERE  temperature >= 26)
SELECT salle, min(moment) AS début, max(moment) AS fin,
       count(*) AS minutes
FROM   chaud
GROUP  BY salle, groupe
HAVING count(*) >= 15
ORDER  BY début;
\echo '--- nombre de fragments convertis'
SELECT count(*) FROM timescaledb_information.chunks WHERE hypertable_name = 'cours' AND is_compressed;
FIN_SQL
bloc "6.4 : forme abrégée (CREATE TABLE ... WITH), dans une base vide"
$SQL -c "DROP DATABASE IF EXISTS essai6" -c "CREATE DATABASE essai6"
$SQL -d essai6 <<'FIN_SQL'
CREATE EXTENSION IF NOT EXISTS timescaledb;
CREATE TABLE cours (
    moment   timestamptz   NOT NULL,
    symbole  text          NOT NULL,
    prix     numeric(10,2) NOT NULL,
    volume   integer
) WITH (tsdb.hypertable,
        tsdb.partition_column = 'moment',
        tsdb.chunk_interval   = '1 day',
        tsdb.segmentby        = 'symbole',
        tsdb.orderby          = 'moment DESC');
SELECT hypertable_name, num_dimensions, compression_enabled FROM timescaledb_information.hypertables;
SELECT proc_name, schedule_interval, config FROM timescaledb_information.jobs WHERE hypertable_name = 'cours';
DROP TABLE cours;
FIN_SQL
bloc "6.3 : script donnees/cours.sql, dans la même base d'essai (attendu : 129603)"
$SQL -d essai6 < ch06-timescaledb/donnees/cours.sql
$SQL -d essai6 -Atc "SELECT count(*) FROM cours"
$SQL -c "DROP DATABASE essai6"
bloc "Erreurs relevées"; sleep 1; grep -nE "^(ERROR|psql:|FATAL)" "$OUT" || echo "aucune"
bloc "Fin du chapitre 6"
