#!/usr/bin/env bash
# Chapitre 3 : exécute les programmes du dossier ch03-acces-programme (Python, Java, .NET,
# Node.js, Spring Data, Testcontainers, PostgREST, MCP, PostGIS) dans des conteneurs.
# Il ne faut que Docker : ni Java, ni Maven, ni Node.js sur le poste.
# La base club est rechargée au début et à la fin.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre3_programmes.sh
cd "$(dirname "$0")/.."
RACINE="$(pwd)"; CH3="$RACINE/ch03-acces-programme"
OUT="$RACINE/verification/resultats_chapitre3_programmes.txt"
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 3 : programmes ; $(date)"; echo "# $(uname -a)"; docker --version
attendre() { for i in $(seq 1 60); do eval "$1" >/dev/null 2>&1 && return 0; sleep 2; done; echo "!! service non prêt : $1"; }
bloc() { echo; echo "=================================================================="; echo "== $1"; echo "=================================================================="; }
recharger() { docker exec -i pg-club psql -q -U postgres < ch02-postgresql/donnees/01_club_sportif.sql; }
effacer_roles() {
  for r in club_app agent_lecture; do
    docker exec pg-club psql -q -U postgres -d club -c "DROP OWNED BY $r" -c "DROP ROLE $r" 2>/dev/null
  done
}
# Les conteneurs partagent le réseau de pg-club : localhost:5432 y désigne donc PostgreSQL.
RESEAU="--network container:pg-club"
COPIE='mkdir -p /w && cp -r /src/. /w && cd /w'
ETAT() { [ "$1" -eq 0 ] && echo ">> OK : $2" || echo ">> ÉCHEC ($1) : $2"; }

(cd ch02-postgresql && docker compose up -d postgres)
attendre "docker exec pg-club psql -U postgres -c 'select 1'"
recharger
bloc "Version"; docker exec pg-club psql -U postgres -Atc "select version()"

bloc "3.9.1 : rôle club_app, puis 3.13 : rôle agent_lecture"
effacer_roles
docker exec -i pg-club psql -U postgres -d club -v mdp=MotDePasse123 <<'FIN_SQL'
REVOKE CONNECT ON DATABASE club FROM PUBLIC;
CREATE ROLE club_app LOGIN PASSWORD :'mdp';
GRANT CONNECT ON DATABASE club TO club_app;
GRANT SELECT ON activités, membres TO club_app;
GRANT SELECT, INSERT, UPDATE ON réservations
      TO club_app;
FIN_SQL
docker exec -i pg-club psql -U postgres -d club < ch03-acces-programme/agent-mcp/role_agent.sql

bloc "Python : psycopg, Django, asynchrone, Excel, API Web, MCP"
docker run --rm $RESEAU -v "$CH3":/src:ro python:3.12 bash -c "$COPIE"' && python --version \
  && pip install -q --root-user-action=ignore -r python/requirements.txt "mcp>=2,<3" \
  && export DATABASE_URL=postgresql://postgres:MotDePasse123@localhost:5432/club PGPASSWORD=MotDePasse123
  for p in verifier demo_cycle demo_async demo_active_record demo_psycopg demo_places importer_excel; do
    echo "--- $p"; python python/$p.py && echo ">> OK : $p" || echo ">> ÉCHEC : $p"; done
  echo "--- importer_api"; python python/serveur_api.py >/dev/null 2>&1 & sleep 2
  python python/importer_api.py && echo ">> OK : importer_api" || echo ">> ÉCHEC : importer_api"
  echo "--- serveur MCP"; cd agent-mcp
  CLUB_DSN=postgresql://agent_lecture:MotDePasse123@localhost:5432/club python client_essai.py \
    && echo ">> OK : MCP" || echo ">> ÉCHEC : MCP"'

bloc "3.4 et 3.3.3 : Java 21, Maven et pgJDBC"
recharger
docker run --rm $RESEAU -v "$CH3/java":/src:ro maven:3.9-eclipse-temurin-21 bash -c "$COPIE"' && mvn -v | head -3
  for m in VerifierJdbc Activites DemoDao LotReservations; do
    echo "--- $m"; mvn -q -ntp compile exec:java -Dexec.mainClass=$m && echo ">> OK : $m" || echo ">> ÉCHEC : $m"; done'

bloc "3.3.5 : Spring Data JPA"
docker run --rm $RESEAU -v "$CH3/java-spring":/src:ro maven:3.9-eclipse-temurin-21 bash -c "$COPIE && (mvn -q -ntp spring-boot:run || (sleep 20; mvn -q -ntp spring-boot:run))"
ETAT $? "Spring Data JPA"

bloc "3.9.6 : Testcontainers"
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -e TESTCONTAINERS_HOST_OVERRIDE=host.docker.internal \
  --add-host=host.docker.internal:host-gateway -v "$CH3/java-tests":/src:ro \
  maven:3.9-eclipse-temurin-21 bash -c "$COPIE && mvn -ntp test 2>&1 | grep -E 'Tests run|BUILD|ERROR' | head -20; exit \${PIPESTATUS[0]}"
ETAT $? "Testcontainers"

bloc "3.4.1 : ADO.NET et Entity Framework Core"
docker run --rm $RESEAU -v "$CH3/dotnet":/src:ro \
  -e CLUB_DB="Host=localhost;Database=club;Username=postgres;Password=MotDePasse123" \
  mcr.microsoft.com/dotnet/sdk:10.0 bash -c "$COPIE && dotnet --version && dotnet run"
ETAT $? ".NET"

bloc "3.7.2 et 3.8 : Node.js 22, Prisma, GraphQL avec Redis et MongoDB"
docker rm -f verif3-redis verif3-mongo >/dev/null 2>&1
docker run -d --name verif3-redis $RESEAU redis:8.10 >/dev/null
docker run -d --name verif3-mongo $RESEAU mongo:9.0 >/dev/null
attendre "docker exec verif3-redis redis-cli ping"
attendre "docker exec verif3-mongo mongosh --quiet --eval 'db.runCommand({ping:1})'"
docker run --rm $RESEAU -v "$CH3/node":/src:ro node:22 bash -c "$COPIE"' && rm -rf node_modules src/generated && node -v && npm install --silent --no-fund --no-audit && npm ls --depth=0
  echo "--- Prisma"; npx prisma generate && npx tsx src/demo_prisma.ts && echo ">> OK : Prisma" || echo ">> ÉCHEC : Prisma"
  echo "--- GraphQL"; node demo_graphql.js && echo ">> OK : GraphQL" || echo ">> ÉCHEC : GraphQL"'
docker rm -f verif3-redis verif3-mongo >/dev/null

bloc "3.8.5 : PostgREST (port 3001, car 3000 est souvent occupé)"
effacer_roles   # la base a été rechargée : il faut redonner les droits
docker exec -i pg-club psql -q -U postgres -d club < ch03-acces-programme/agent-mcp/role_agent.sql
docker rm -f verif3-prest >/dev/null 2>&1
docker run -d --name verif3-prest -p 127.0.0.1:3001:3000 --add-host=host.docker.internal:host-gateway \
  -e PGRST_DB_URI="postgres://agent_lecture:MotDePasse123@host.docker.internal:5432/club" \
  -e PGRST_DB_SCHEMAS=public -e PGRST_DB_ANON_ROLE=agent_lecture \
  -e PGRST_DB_CHANNEL_ENABLED=false postgrest/postgrest
attendre "curl -sf http://localhost:3001/"
curl -si "http://localhost:3001/membres?select=pr%C3%A9nom,nom_famille&num%C3%A9ro_membre=eq.1"; echo
curl -si "http://localhost:3001/membres?num%C3%A9ro_membre=eq.1"; echo
curl -s "http://localhost:3001/activit%C3%A9s?select=nom&order=nom.asc"; echo
curl -si -X DELETE "http://localhost:3001/r%C3%A9servations?num%C3%A9ro_r%C3%A9servation=eq.-1"; echo
docker logs verif3-prest 2>&1 | head -3; docker rm -f verif3-prest >/dev/null

bloc "3.10.7 : PostGIS sur PostgreSQL 18"
docker compose -f ch03-acces-programme/postgis/compose.yaml up -d --build --quiet-pull 2>&1 | tail -3
attendre "docker exec pg-geo psql -h localhost -U postgres -d geo -c 'select 1'"
docker run --rm --network container:pg-geo -v "$CH3":/src:ro \
  -e GEO_URL=postgresql://postgres:MotDePasse123@localhost:5432/geo python:3.12 \
  bash -c "$COPIE && pip install -q --root-user-action=ignore 'psycopg[binary]' pyshp && python python/importer_geo.py"
ETAT $? "PostGIS"
docker exec pg-geo psql -U postgres -d geo -Atc "select version()" -c "select postgis_version()"
docker compose -f ch03-acces-programme/postgis/compose.yaml down >/dev/null 2>&1

recharger
bloc "Bilan"; sleep 1; grep -E "^>> |^!!" "$OUT"
