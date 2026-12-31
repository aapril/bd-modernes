CREATE ROLE agent_lecture LOGIN PASSWORD 'MotDePasse123';
ALTER ROLE agent_lecture SET default_transaction_read_only = on;
ALTER ROLE agent_lecture SET statement_timeout = '5s';

GRANT CONNECT ON DATABASE club TO agent_lecture;
GRANT SELECT ("numéro_membre", nom_famille, "prénom") ON membres TO agent_lecture;
GRANT SELECT ("numéro_activité", nom) ON "activités" TO agent_lecture;
GRANT SELECT ON "réservations" TO agent_lecture;
