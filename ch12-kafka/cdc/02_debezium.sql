-- Préparation de la base « club » pour la capture des données modifiées (section 12.6)
\c club
-- un rôle réservé à la capture : lecture et réplication, sans droits d'écriture
CREATE ROLE debezium WITH LOGIN REPLICATION PASSWORD 'MotDePasse123';
GRANT USAGE ON SCHEMA public TO debezium;
GRANT SELECT ON public."réservations", public.membres TO debezium;
-- la publication indique à PostgreSQL les tables à diffuser
CREATE PUBLICATION dbz_publication FOR TABLE public."réservations", public.membres;
-- sans ce réglage, les événements ne contiennent pas l'ancienne valeur complète
ALTER TABLE public."réservations" REPLICA IDENTITY FULL;
ALTER TABLE public.membres REPLICA IDENTITY FULL;
