#!/usr/bin/env bash
# Chapitre 4 : module JSON, politiques d'éviction, étude de cas 4.7 et exercices (annexe A9).
# Il ne faut que Docker. La base club (chapitre 2) est démarrée ; l'étude de cas remet le coût modifié.
# Usage : depuis le dossier verification du dépôt : ./verif_chapitre4_programmes.sh
cd "$(dirname "$0")/.."
OUT="$(pwd)/verification/resultats_chapitre4_programmes.txt"
exec > >(tee "$OUT") 2>&1
echo "# Chapitre 4 : programmes ; $(date)"; docker --version
attendre() { for i in $(seq 1 60); do eval "$1" >/dev/null 2>&1 && return 0; sleep 2; done; echo "!! service non prêt : $1"; }
bloc() { echo; echo "== $1"; }
cli() { grep -v '^$' | while IFS= read -r l; do echo "> $l"; printf '%s\n' "$l" | docker exec -i verif4-redis redis-cli; done; }
(cd ch02-postgresql && docker compose up -d postgres)
# Un Redis temporaire, sur le réseau de pg-club : localhost y désigne PostgreSQL et Redis.
docker rm -f verif4-redis >/dev/null 2>&1
docker run -d --name verif4-redis --network container:pg-club redis:8.10 >/dev/null
attendre "docker exec verif4-redis redis-cli PING | grep PONG"
attendre "docker exec pg-club psql -U postgres -d club -c 'select 1 from réservations limit 1'"
bloc "Version, module JSON (4.3)"
docker exec verif4-redis redis-cli INFO server | grep redis_version
docker exec verif4-redis redis-cli JSON.SET essai '$' '{"ok":1}'
bloc "Politiques d'éviction du tableau 4.1"
docker exec verif4-redis redis-cli CONFIG GET maxmemory-policy
for p in allkeys-lru allkeys-lfu allkeys-lrm volatile-lru volatile-lfu volatile-lrm volatile-random volatile-ttl allkeys-random noeviction; do
  echo "$p : $(docker exec verif4-redis redis-cli CONFIG SET maxmemory-policy $p)"; done
bloc "4.4.6 : flux, avec l'identifiant retourné par XADD"
docker exec verif4-redis redis-cli XGROUP CREATE flux:résa compta 0 MKSTREAM
M1=$(docker exec verif4-redis redis-cli XADD flux:résa '*' membre 27 activité 3 action créée)
M2=$(docker exec verif4-redis redis-cli XADD flux:résa '*' membre 44 activité 1 action créée)
cli <<FIN
XREADGROUP GROUP compta t1 COUNT 10 STREAMS flux:résa >
XPENDING flux:résa compta
XAUTOCLAIM flux:résa compta t2 0 0-0 COUNT 10
XPENDING flux:résa compta - + 10
XACK flux:résa compta $M1
XACK flux:résa compta $M2
FIN
bloc "Exercices 4.1 et 4.2"
cli <<'FIN'
HSET panier:27 article:raquette 1 article:balles 3
HINCRBY panier:27 article:balles 2
HDEL panier:27 article:raquette
EXPIRE panier:27 7200
HGETALL panier:27
PFADD visites:2023-09-12 27 31 44
PFADD visites:2023-09-13 27 58
PFCOUNT visites:2023-09-12 visites:2023-09-13
PFMERGE visites:s46 visites:2023-09-12 visites:2023-09-13
PFCOUNT visites:s46
FIN
bloc "4.7 : étude de cas ; exercices 4.3, 4.4 et 4.6"
cat > verification/.essai_ch4.py <<'FIN'
import os, runpy, threading
import redis, psycopg
m = runpy.run_path("/src/ch04-redis/etude_de_cas.py")
r, pg = m["r"], m["pg"]
m["demo_cache"](); m["demo_classement"](); m["demo_limiteur"]()
print("--- exercice 4.3 (attendu : 0 puis 1)")
LIBERER = r.register_script("""
if redis.call('GET', KEYS[1]) == ARGV[1] then
    return redis.call('DEL', KEYS[1])
end
return 0
""")
r.set("verrou:rapport", "srv-2", nx=True, ex=30)
print(LIBERER(keys=["verrou:rapport"], args=["srv-3"]))
print(LIBERER(keys=["verrou:rapport"], args=["srv-2"]))
print("--- exercice 4.4 (attendu : True, False, puis 5 réussites sur 20)")
def réserver_place(activité, membre):
    clé = f"activité:{activité}:places"
    inscrits = f"activité:{activité}:inscrits"
    with r.pipeline() as p:
        while True:
            try:
                p.watch(clé)
                if int(p.get(clé) or 0) <= 0:
                    p.unwatch()
                    return False
                p.multi()
                p.decr(clé)
                p.sadd(inscrits, membre)
                p.execute()
                return True
            except redis.WatchError:
                continue
r.set("activité:3:places", 1)
print(réserver_place(3, 58), réserver_place(3, 59))
r.set("activité:4:places", 5); res = []
T = [threading.Thread(target=lambda i=i: res.append(réserver_place(4, i))) for i in range(20)]
[t.start() for t in T]; [t.join() for t in T]
print(sum(res), "réussites, places restantes :", r.get("activité:4:places"))
print("--- exercice 4.6 (attendu : 29, puis membre:3 avec 123)")
def reconstruire_classement(mois):
    lignes = pg.execute(
        "SELECT numéro_membre, count(*) FROM réservations"
        " WHERE to_char(temps_de_début, 'YYYY-MM') = %s"
        " AND numéro_membre <> 0"
        " GROUP BY numéro_membre", (mois,)).fetchall()
    clé = f"classement:{mois}"
    with r.pipeline(transaction=True) as p:
        p.delete(clé)
        if lignes:
            p.zadd(clé, {f"membre:{m}": n for m, n in lignes})
        p.execute()
    return len(lignes)
print(reconstruire_classement("2023-09"), r.zrange("classement:2023-09", 0, 0, desc=True, withscores=True))
print("redis-py", redis.__version__, "- psycopg", psycopg.__version__)
FIN
docker run --rm --network container:pg-club -v "$PWD":/src:ro python:3.12 bash -c '
  pip install -q --root-user-action=ignore -r /src/ch04-redis/requirements.txt
  cd /src/verification
  DATABASE_URL=postgresql://postgres:MotDePasse123@localhost:5432/club python .essai_ch4.py' \
  && echo ">> OK : étude de cas et exercices" || echo ">> ÉCHEC : étude de cas et exercices"
rm -f verification/.essai_ch4.py
docker rm -f verif4-redis >/dev/null
