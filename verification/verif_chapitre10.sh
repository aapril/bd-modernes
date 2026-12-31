#!/bin/bash
# Vérification du chapitre 10 : exécute les exemples du livre et enregistre les sorties.
# Prérequis : Docker Desktop démarré ; uv (section 10.8.1) pour la partie Dagster, omise s'il est absent.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre10.sh
# Le script travaille dans ~/essai_ch10 et dans des conteneurs d'essai ; il ne touche pas à pg-club.
# Résultat : verification/resultats_chapitre10.txt

DEPOT="${DEPOT:-$(cd "$(dirname "$0")/.." && pwd)}"
TRAVAIL="$HOME/essai_ch10"
PG=essai-ch10-pg
SORTIE="$DEPOT/verification/resultats_chapitre10.txt"

[ -f "$DEPOT/ch10-dagster/compose.yaml" ] || { echo "ERREUR : dépôt introuvable dans $DEPOT"; exit 1; }
docker info >/dev/null 2>&1 || { echo "ERREUR : démarrez Docker Desktop, puis relancez."; exit 1; }
if [ -e "$TRAVAIL" ] && [ ! -e "$TRAVAIL/.essai_chapitre10" ]; then echo "ERREUR : $TRAVAIL existe déjà et n'a pas été créé par ce script."; exit 1; fi
if docker ps -a --format '{{.Names}}' | grep -qx citus; then echo "ERREUR : un conteneur « citus » existe déjà. Le script le supprimerait à la fin : retirez-le d'abord (docker rm -f -v citus) s'il ne contient rien à conserver."; exit 1; fi
rm -rf "$TRAVAIL"; mkdir -p "$TRAVAIL"; touch "$TRAVAIL/.essai_chapitre10"

exec > >(tee "$SORTIE") 2>&1
export NO_COLOR=1
titre() { echo; echo "=================== $1"; }
cmd() { echo; echo "\$ $*"; "$@"; }
attendre() { for i in $(seq 1 90); do docker exec "$1" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1 && return 0; sleep 2; done; echo "ERREUR : $1 ne répond pas."; }

titre "Environnement"
sw_vers 2>/dev/null | head -2
uv --version 2>/dev/null || echo "uv absent"
docker --version

titre "PostgreSQL 18 d'essai avec la base club (chapitre 2)"
docker rm -f -v $PG >/dev/null 2>&1
docker run -d --name $PG -p 127.0.0.1:5439:5432 -e POSTGRES_PASSWORD=MotDePasse123 \
  -v "$DEPOT/ch02-postgresql/donnees:/docker-entrypoint-initdb.d:ro" postgres:18 >/dev/null
attendre $PG
BASE=club
docker exec $PG psql -U postgres -d club -Atc "SELECT version(); SELECT count(*) FROM réservations;"

titre "10.5.1 Partitionnement déclaratif"
docker exec -i $PG psql -U postgres -d $BASE -a <<'FIN_SQL'
CREATE TABLE réservations_p (
    numéro_réservation integer   NOT NULL,
    numéro_activité    integer   NOT NULL,
    numéro_membre      integer   NOT NULL,
    temps_de_début     timestamp NOT NULL,
    emplacement        integer   NOT NULL,
    PRIMARY KEY (numéro_réservation, temps_de_début)
) PARTITION BY RANGE (temps_de_début);

CREATE TABLE réservations_2023_08 PARTITION OF réservations_p
    FOR VALUES FROM ('2023-08-01') TO ('2023-09-01');
CREATE TABLE réservations_2023_09 PARTITION OF réservations_p
    FOR VALUES FROM ('2023-09-01') TO ('2023-10-01');
CREATE TABLE réservations_défaut PARTITION OF réservations_p
    DEFAULT;
FIN_SQL
titre "10.5.1 Contenu des partitions et élagage"
docker exec -i $PG psql -U postgres -d $BASE -a <<'FIN_SQL'
INSERT INTO réservations_p SELECT * FROM réservations;
SELECT tableoid::regclass AS partition, COUNT(*) AS lignes
FROM réservations_p GROUP BY 1 ORDER BY 1;
EXPLAIN (COSTS OFF)
SELECT COUNT(*) FROM réservations_p
WHERE temps_de_début >= '2023-09-01' AND temps_de_début < '2023-10-01';
FIN_SQL
titre "10.5.1 Détacher une partition"
docker exec -i $PG psql -U postgres -d $BASE -a <<'FIN_SQL'
ALTER TABLE réservations_p
    DETACH PARTITION réservations_2023_08;
\d+ réservations_p
FIN_SQL

titre "10.5.2 Citus"
( cd "$DEPOT/ch10-dagster" && docker compose up -d citus )
attendre citus
sleep 5
docker exec $PG pg_dump -U postgres -d club \
    -t membres -t activités -t réservations \
    --section=pre-data --section=data \
  | docker exec -i citus psql -U postgres
BASE=postgres
docker exec citus psql -U postgres -Atc "SELECT version(); SELECT extversion FROM pg_extension WHERE extname='citus';"
docker exec -i citus psql -U postgres -d $BASE -a <<'FIN_SQL'
CREATE EXTENSION IF NOT EXISTS citus;

SELECT create_distributed_table('réservations', 'numéro_membre');
SELECT create_distributed_table('membres',      'numéro_membre');
SELECT create_reference_table('activités');
FIN_SQL
docker exec -i citus psql -U postgres -d $BASE -a <<'FIN_SQL'
SELECT table_name, citus_table_type, distribution_column, shard_count
FROM citus_tables ORDER BY 1;
EXPLAIN (COSTS OFF)
SELECT COUNT(*) FROM réservations WHERE numéro_membre = 27;
EXPLAIN (COSTS OFF)
SELECT COUNT(*) FROM réservations;
FIN_SQL
( cd "$DEPOT/ch10-dagster" && docker compose down -v )

if ! command -v uv >/dev/null; then
  titre "Fin (uv n'est pas installé : la partie Dagster, sections 10.8 et 10.9, a été omise)"
  docker rm -f -v $PG >/dev/null
  echo "Fichier écrit : $SORTIE"; exit 0
fi

titre "10.8.2 Créer le projet"
cd "$TRAVAIL"
uvx create-dagster@latest project club-sportif --uv-sync
cd club-sportif || exit 1
source .venv/bin/activate
cmd uv add pandas sqlalchemy "psycopg[binary]" pyarrow
cmd uv add --dev pytest
echo "DATABASE_URL=postgresql+psycopg://postgres:MotDePasse123@localhost:${PORT_PG:-5439}/club" > .env
mkdir -p data tests
cp "$DEPOT/ch03-acces-programme/donnees/vins.csv" data/

titre "10.8.3 Vérifier l'installation"
cmd dg --version
cmd dg check defs

titre "10.9.2 Acquérir des données"
cat > src/club_sportif/defs/ressources.py <<'FIN_FICHIER'
# src/club_sportif/defs/ressources.py
import dagster as dg
from sqlalchemy import create_engine

class PostgresResource(dg.ConfigurableResource):
    url: str

    def moteur(self):
        return create_engine(self.url)

@dg.definitions
def ressources():
    return dg.Definitions(resources={
        "postgres": PostgresResource(url=dg.EnvVar("DATABASE_URL"))})
FIN_FICHIER
cat > src/club_sportif/defs/vins.py <<'FIN_FICHIER'
# src/club_sportif/defs/vins.py
import dagster as dg
import pandas as pd
from .ressources import PostgresResource

COLONNES = ["année", "prix", "pluie_hiver", "tmsc",
            "pluie_récolte", "âge", "pop_france"]

@dg.asset(group_name="vins")
def vins_bruts(context: dg.AssetExecutionContext) -> pd.DataFrame:
    df = pd.read_csv("data/vins.csv")
    df.columns = COLONNES
    context.log.info(f"{len(df)} lignes lues")
    return df

@dg.asset(group_name="vins")
def table_vins(vins_bruts: pd.DataFrame,
               postgres: PostgresResource) -> dg.MaterializeResult:
    vins_bruts.to_sql("vins_dagster", postgres.moteur(),
                      if_exists="replace", index=False)
    return dg.MaterializeResult(metadata={"lignes": len(vins_bruts)})
FIN_FICHIER
cat >> src/club_sportif/defs/vins.py <<'FIN_FICHIER'

@dg.asset_check(asset=vins_bruts, blocking=True)
def prix_positifs(vins_bruts: pd.DataFrame) -> dg.AssetCheckResult:
    invalides = int((vins_bruts["prix"] <= 0).sum())
    return dg.AssetCheckResult(passed=invalides == 0,
                               metadata={"invalides": invalides})
FIN_FICHIER
cmd dg check defs
cmd dg launch --assets vins_bruts
titre "10.9.3 Requêtes"
cat >> src/club_sportif/defs/vins.py <<'FIN_FICHIER'

@dg.asset(group_name="vins", deps=[table_vins],
          automation_condition=dg.AutomationCondition.on_cron(
              "0 6 * * *"))
def prix_moyen_par_decennie(
        postgres: PostgresResource) -> pd.DataFrame:
    sql = """
        SELECT (année / 10) * 10           AS décennie,
               ROUND(AVG(prix)::numeric, 2) AS prix_moyen,
               COUNT(*)                     AS nb_millésimes
        FROM vins_dagster GROUP BY 1 ORDER BY 1;"""
    return pd.read_sql(sql, postgres.moteur())
FIN_FICHIER
cmd dg launch --assets "*prix_moyen_par_decennie"
cmd dg list defs
docker exec $PG psql -U postgres -d club -c "SELECT (année / 10) * 10 AS décennie, ROUND(AVG(prix)::numeric, 2) AS prix_moyen, COUNT(*) AS nb_millésimes FROM vins_dagster GROUP BY 1 ORDER BY 1;"
titre "10.9.4 Partitions"
cat > src/club_sportif/defs/reservations.py <<'FIN_FICHIER'
# src/club_sportif/defs/reservations.py
from pathlib import Path
import dagster as dg
import pandas as pd
from .ressources import PostgresResource

jours = dg.DailyPartitionsDefinition(start_date="2023-07-01")

@dg.asset(partitions_def=jours, group_name="club",
          automation_condition=dg.AutomationCondition.eager())
def reservations_du_jour(context: dg.AssetExecutionContext,
                         postgres: PostgresResource) -> None:
    jour = context.partition_key                  # ex. 2023-09-14
    df = pd.read_sql(
        "SELECT * FROM réservations "
        "WHERE temps_de_début::date = %(jour)s",
        postgres.moteur(), params={"jour": jour})
    dossier = Path("data/reservations")
    dossier.mkdir(parents=True, exist_ok=True)
    df.to_parquet(dossier / f"date={jour}.parquet")
    context.add_output_metadata({"lignes": len(df)})
FIN_FICHIER
cmd dg launch --assets reservations_du_jour --partition 2023-09-14
cmd ls data/reservations
cmd python -c "import pandas as pd; df = pd.read_parquet('data/reservations/date=2023-09-14.parquet'); print(len(df)); print(df.head().to_string(index=False))"
titre "10.9.5 Capteur"
cat > src/club_sportif/defs/capteurs.py <<'FIN_FICHIER'
# src/club_sportif/defs/capteurs.py
import os
import dagster as dg

@dg.sensor(target=dg.AssetSelection.groups("vins"),
           minimum_interval_seconds=60)
def nouveau_fichier_vins(context: dg.SensorEvaluationContext):
    chemin = "data/vins.csv"
    if not os.path.exists(chemin):
        return dg.SkipReason("Aucun fichier vins.csv")
    modifie = str(os.path.getmtime(chemin))
    if modifie == context.cursor:
        return dg.SkipReason("Fichier inchangé")
    context.update_cursor(modifie)
    return dg.RunRequest(run_key=modifie)
FIN_FICHIER
cmd dg check defs
cmd python -c "
import dagster as dg
from club_sportif.defs.capteurs import nouveau_fichier_vins
premier = nouveau_fichier_vins(dg.build_sensor_context())
print(premier)
second = nouveau_fichier_vins(dg.build_sensor_context(cursor=premier.run_key))
print(second)
"
titre "10.9.6 Gestionnaire d'entrées et sorties"
cp src/club_sportif/defs/ressources.py ressources_10_9_2.py
python - <<'FIN_PY'
p = "src/club_sportif/defs/ressources.py"
s = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(s[:s.index("@dg.definitions")])
FIN_PY
cat >> src/club_sportif/defs/ressources.py <<'FIN_FICHIER'
# src/club_sportif/defs/ressources.py (suite)
import pandas as pd

class PostgresIOManager(dg.ConfigurableIOManager):
    url: str

    def handle_output(self, context: dg.OutputContext,
                      obj: pd.DataFrame) -> None:
        table = context.asset_key.path[-1]
        obj.to_sql(table, create_engine(self.url),
                   if_exists="replace", index=False)

    def load_input(self, context: dg.InputContext) -> pd.DataFrame:
        table = context.upstream_output.asset_key.path[-1]
        return pd.read_sql_table(table, create_engine(self.url))

# remplace la fonction ressources() de la section 10.9.2
@dg.definitions
def ressources():
    url = dg.EnvVar("DATABASE_URL")
    return dg.Definitions(resources={
        "postgres": PostgresResource(url=url),
        "io_manager": PostgresIOManager(url=url)})
FIN_FICHIER
cmd dg launch --assets "*prix_moyen_par_decennie"
docker exec $PG psql -U postgres -d club -c "\dt" -c "SELECT * FROM prix_moyen_par_decennie;"
titre "10.9.7 Tests"
cat > tests/test_vins.py <<'FIN_FICHIER'
# tests/test_vins.py
import dagster as dg
import pandas as pd
from club_sportif.defs.vins import prix_positifs, vins_bruts

def test_prix_negatif_detecte():
    df = pd.DataFrame({"prix": [10.0, -2.0]})
    assert not prix_positifs(df).passed

def test_lecture_du_fichier():
    resultat = dg.materialize([vins_bruts])
    assert resultat.success
    assert len(resultat.output_for_node("vins_bruts")) > 0
FIN_FICHIER
cmd uv run pytest -q
titre "A15 Exercice 10.4"
cp src/club_sportif/defs/vins.py vins_avant.py
cat >> src/club_sportif/defs/vins.py <<'FIN_FICHIER'

ANNEES_ABSENTES = {1954, 1956}   # absentes du fichier d’origine
@dg.asset_check(asset=vins_bruts, blocking=True)
def annees_completes(
        vins_bruts: pd.DataFrame) -> dg.AssetCheckResult:
    annees = set(vins_bruts["année"])
    attendues = set(range(min(annees), max(annees) + 1))
    manquantes = sorted(attendues - annees - ANNEES_ABSENTES)
    return dg.AssetCheckResult(
        passed=not manquantes,
        metadata={"manquantes": str(manquantes)})
FIN_FICHIER
cp data/vins.csv vins_complet.csv
cmd dg launch --assets "*prix_moyen_par_decennie"
python - <<'FIN_PY'
lignes = open("data/vins.csv", encoding="utf-8").read().splitlines(True)
i = len(lignes) // 2
print("Ligne retirée :", lignes[i].strip())
open("data/vins.csv", "w", encoding="utf-8").write("".join(lignes[:i] + lignes[i + 1:]))
FIN_PY
cmd dg launch --assets "*prix_moyen_par_decennie"
cp vins_complet.csv data/vins.csv
titre "A15 Exercice 10.5"
rm -rf data/reservations
echo; echo '$ dg launch --assets reservations_du_jour --partition-range "2023-09-01...2023-09-07"'
dg launch --assets reservations_du_jour --partition-range "2023-09-01...2023-09-07" 2>&1 | tail -n 2
for j in 1 2 3 4 5 6 7; do
    cmd dg launch --assets reservations_du_jour --partition 2023-09-0$j
done
cmd ls data/reservations
titre "A15 Exercice 10.6"
cat > tests/test_table_vins.py <<'FIN_FICHIER'
# tests/test_table_vins.py
import dagster as dg
import pandas as pd
from sqlalchemy import create_engine
from club_sportif.defs.ressources import PostgresResource
from club_sportif.defs.vins import vins_bruts, table_vins

def test_chargement_table(tmp_path):
    url = f"sqlite:///{tmp_path / 'essai.db'}"
    resultat = dg.materialize(
        [vins_bruts, table_vins],
        resources={"postgres": PostgresResource(url=url)})
    assert resultat.success
    df = pd.read_sql(
        "SELECT COUNT(*) AS n FROM vins_dagster",
        create_engine(url))
    assert df["n"][0] > 0
FIN_FICHIER
cmd uv run pytest -q

titre "Fin"
docker rm -f -v $PG >/dev/null
echo "Fichier écrit : $SORTIE"
