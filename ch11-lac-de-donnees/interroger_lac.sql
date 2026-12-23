-- Chapitre 11, section 11.5.1 : interroger la zone argent du lac avec DuckDB.
INSTALL httpfs; LOAD httpfs;
CREATE SECRET minio (TYPE s3, KEY_ID 'minioadmin',
       SECRET 'minioadmin', ENDPOINT 'localhost:9000',
       URL_STYLE 'path', USE_SSL false);

SELECT date, count(*) AS reservations,
       sum(emplacement) / 2.0 AS heures
FROM   read_parquet('s3://lac-club/argent/reservations/*/*.parquet',
                    hive_partitioning = true)
WHERE  date >= '2023-09-01'
GROUP  BY date ORDER BY date;
