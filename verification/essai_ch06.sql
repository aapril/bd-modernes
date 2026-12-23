\pset pager off
\echo '@@BEGIN version'
SELECT extversion FROM pg_extension WHERE extname = 'timescaledb';
\echo '@@END version'
\echo '@@BEGIN creer'
CREATE TABLE cours (
    moment   timestamptz   NOT NULL,
    symbole  text          NOT NULL,
    prix     numeric(10,2) NOT NULL,
    volume   integer
);
SELECT create_hypertable('cours',
       by_range('moment', INTERVAL '1 day'));
CREATE INDEX ON cours (symbole, moment DESC);
\echo '@@END creer'
\echo '@@BEGIN inserer'
INSERT INTO cours (moment, symbole, prix, volume)
SELECT t, s,
       round((100 + 10 * sin(extract(epoch FROM t) / 86400)
              + random() * 2)::numeric, 2),
       (random() * 1000)::int
FROM   generate_series(now() - INTERVAL '30 days', now(),
                       INTERVAL '1 minute') AS t,
       unnest(ARRAY['ETS', 'CLUB', 'MTL']) AS s;
\echo '@@END inserer'
\echo '@@BEGIN fragments'
SELECT chunk_name, range_start, range_end, is_compressed
FROM   timescaledb_information.chunks
WHERE  hypertable_name = 'cours'
ORDER  BY range_start DESC
LIMIT  5;
\echo '@@END fragments'
\echo '@@BEGIN explain'
EXPLAIN SELECT avg(prix) FROM cours
WHERE moment > now() - INTERVAL '2 days';
\echo '@@END explain'
\echo '@@BEGIN taille'
SELECT pg_size_pretty(hypertable_size('cours'));
\echo '@@END taille'
\echo '@@BEGIN chandeliers'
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
\echo '@@END chandeliers'
\echo '@@BEGIN dernier'
SELECT symbole, last(prix, moment) AS dernier_prix,
       max(moment) AS dernier_moment
FROM   cours
WHERE  moment > now() - INTERVAL '1 hour'
GROUP  BY symbole;
\echo '@@END dernier'
\echo '@@BEGIN gapfill'
SELECT time_bucket_gapfill('5 minutes', moment) AS tranche,
       locf(last(prix, moment))        AS prix,
       interpolate(avg(prix))          AS prix_interpolé
FROM   cours
WHERE  symbole = 'CLUB'
AND    moment BETWEEN now() - INTERVAL '2 hours' AND now()
GROUP  BY tranche
ORDER  BY tranche;
\echo '@@END gapfill'
\echo '@@BEGIN cagg'
CREATE MATERIALIZED VIEW cours_horaire
WITH (timescaledb.continuous) AS
SELECT time_bucket('1 hour', moment) AS heure, symbole,
       first(prix, moment) AS ouverture, max(prix) AS haut,
       min(prix) AS bas, last(prix, moment) AS fermeture,
       sum(volume) AS volume
FROM   cours
GROUP  BY heure, symbole
WITH NO DATA;
\echo '@@END cagg'
\echo '@@BEGIN cagg_politique'
SELECT add_continuous_aggregate_policy('cours_horaire',
       start_offset      => INTERVAL '3 days',
       end_offset        => INTERVAL '1 hour',
       schedule_interval => INTERVAL '30 minutes');
\echo '@@END cagg_politique'
\echo '@@BEGIN cagg_alter'
ALTER MATERIALIZED VIEW cours_horaire
SET (timescaledb.materialized_only = false);
\echo '@@END cagg_alter'
\echo '@@BEGIN cagg_select'
SELECT * FROM cours_horaire
WHERE  symbole = 'MTL' ORDER BY heure DESC LIMIT 24;
\echo '@@END cagg_select'
\echo '@@BEGIN columnstore'
ALTER TABLE cours SET (
    timescaledb.enable_columnstore,
    timescaledb.segmentby = 'symbole',
    timescaledb.orderby   = 'moment DESC');
CALL add_columnstore_policy('cours',
                            after => INTERVAL '7 days');
\echo '@@END columnstore'
\echo '@@BEGIN stats'
SELECT pg_size_pretty(before_compression_total_bytes)
         AS avant,
       pg_size_pretty(after_compression_total_bytes)
         AS après
FROM   hypertable_columnstore_stats('cours');
\echo '@@END stats'
\echo '@@BEGIN cinq_min'
SELECT time_bucket('5 minutes', moment) AS tranche,
       round(avg(prix), 2)         AS moyenne,
       round(stddev(prix), 3)      AS écart_type,
       min(prix) AS bas, max(prix) AS haut
FROM   cours
WHERE  symbole = 'ETS' AND moment > now() - INTERVAL '1 day'
GROUP  BY tranche ORDER BY tranche;
\echo '@@END cinq_min'
\echo '@@BEGIN trente_min'
SELECT time_bucket('30 minutes', moment) AS tranche,
       round(avg(prix), 2) AS moyenne, min(prix), max(prix)
FROM   cours
WHERE  symbole = 'ETS' AND moment > now() - INTERVAL '1 day'
GROUP  BY tranche ORDER BY tranche;
\echo '@@END trente_min'
\echo '@@BEGIN lttb'
SELECT time, value AS prix
FROM   unnest((SELECT lttb(moment, prix::float8, 500)
               FROM   cours WHERE symbole = 'ETS'));
\echo '@@END lttb'
\echo '@@BEGIN retention'
SELECT add_retention_policy('cours', INTERVAL '90 days');
\echo '@@END retention'
\echo '@@BEGIN jobs'
SELECT job_id, proc_name, schedule_interval, next_start
FROM   timescaledb_information.jobs;
\echo '@@END jobs'
\echo '@@BEGIN mesures'
CREATE TABLE mesures (
    moment      timestamptz  NOT NULL,
    salle       text         NOT NULL,
    temperature numeric(4,1),
    presences   smallint
);
SELECT create_hypertable('mesures',
       by_range('moment', INTERVAL '7 days'));
CREATE INDEX ON mesures (salle, moment DESC);
\echo '@@END mesures'
\echo '@@BEGIN mesures_insert'
INSERT INTO mesures (moment, salle, temperature, presences)
SELECT t, s,
       round((21 + 3 * sin(extract(epoch FROM t) / 43200)
              + random())::numeric, 1),
       (random() * 30)::int
FROM   generate_series(now() - INTERVAL '7 days', now(),
                       INTERVAL '1 minute') AS t,
       unnest(ARRAY['A', 'B', 'C']) AS s;
\echo '@@END mesures_insert'
\echo '@@BEGIN mesures_update'
UPDATE mesures SET temperature = 27.5
WHERE  salle = 'B'
AND    moment BETWEEN now() - INTERVAL '2 hours'
                  AND now() - INTERVAL '75 minutes';
\echo '@@END mesures_update'
\echo '@@BEGIN occupation'
CREATE MATERIALIZED VIEW occupation_horaire
WITH (timescaledb.continuous) AS
SELECT time_bucket('1 hour', moment) AS heure, salle,
       round(avg(presences), 1)   AS presences_moy,
       max(presences)             AS presences_max,
       round(avg(temperature), 1) AS temp_moy
FROM   mesures
GROUP  BY heure, salle;
\echo '@@END occupation'
\echo '@@BEGIN occupation_politique'
SELECT add_continuous_aggregate_policy('occupation_horaire',
       start_offset      => INTERVAL '1 day',
       end_offset        => INTERVAL '1 hour',
       schedule_interval => INTERVAL '1 hour');
\echo '@@END occupation_politique'
\echo '@@BEGIN alerte'
SELECT time_bucket('15 minutes', moment) AS tranche, salle,
       min(temperature) AS minimum
FROM   mesures
WHERE  moment > now() - INTERVAL '1 day'
GROUP  BY tranche, salle
HAVING min(temperature) >= 26
ORDER  BY tranche;
\echo '@@END alerte'
\echo '@@BEGIN cycle'
ALTER TABLE mesures SET (
    timescaledb.enable_columnstore,
    timescaledb.segmentby = 'salle',
    timescaledb.orderby   = 'moment DESC');
CALL add_columnstore_policy('mesures',
                            after => INTERVAL '30 days');
SELECT add_retention_policy('mesures', INTERVAL '1 year');
SELECT add_retention_policy('occupation_horaire',
                            INTERVAL '5 years');
\echo '@@END cycle'
\echo '@@BEGIN jobs_final'
SELECT job_id, proc_name, schedule_interval, next_start
FROM   timescaledb_information.jobs;
\echo '@@END jobs_final'
\echo '@@BEGIN ex62'
SELECT time_bucket('1 day', moment) AS jour, symbole,
       sum(volume) AS volume,
       round(avg(prix), 2) AS prix_moyen
FROM   cours
WHERE  moment > now() - INTERVAL '7 days'
GROUP  BY jour, symbole
ORDER  BY jour, symbole;
\echo '@@END ex62'
\echo '@@BEGIN ex63'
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
\echo '@@END ex63'
\echo '@@BEGIN ex64'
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
\echo '@@END ex64'
\echo '@@BEGIN ex65'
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
\echo '@@END ex65'
\echo '@@BEGIN ex66'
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
\echo '@@END ex66'
