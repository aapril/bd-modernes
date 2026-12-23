"""Chapitre 4, section 4.7 : accélérer le Club Sportif avec Redis.

Démarrez Redis (ch04-redis) et PostgreSQL (ch02-postgresql), puis :

    export DATABASE_URL=postgresql://postgres:MotDePasse123@localhost:5432/club
    python etude_de_cas.py
"""
import json, os
import time
import psycopg, redis

r = redis.Redis(host="localhost", port=6379,
                decode_responses=True)
pg = psycopg.connect(os.environ["DATABASE_URL"],
                     autocommit=True)
CLE = "club:activités:liste"

def liste_activités() -> list[dict]:
    en_cache = r.get(CLE)
    if en_cache is not None:              # succès de cache
        return json.loads(en_cache)
    lignes = [{"id": i, "nom": n, "coût": float(c)}
              for i, n, c in pg.execute(       # échec
                  "SELECT numéro_activité, nom, "
                  "coût_pour_membre FROM activités "
                  "ORDER BY nom")]
    r.set(CLE, json.dumps(lignes), ex=600)  # 10 minutes
    return lignes

def modifier_coût(id_activité: int, coût: float) -> None:
    pg.execute("UPDATE activités SET coût_pour_membre = %s"
               " WHERE numéro_activité = %s",
               (coût, id_activité))
    r.delete(CLE)          # la prochaine lecture rechargera

def enregistrer_réservation(membre: int, mois: str) -> None:
    # ... insertion dans PostgreSQL ...
    r.zincrby(f"classement:{mois}", 1, f"membre:{membre}")

def dix_premiers(mois: str):
    return r.zrange(f"classement:{mois}", 0, 9,
                    desc=True, withscores=True)

def autorisé(membre: int, limite: int = 20) -> bool:
    minute = int(time.time() // 60)
    clé = f"débit:{membre}:{minute}"
    with r.pipeline(transaction=True) as p:
        p.incr(clé)
        p.expire(clé, 60)
        nb, _ = p.execute()
    return nb <= limite


def demo_cache() -> None:
    print("--- 4.7.1 Cache ---")
    r.delete(CLE)
    print("Dans le cache avant ?", r.exists(CLE) == 1)
    activités = liste_activités()          # échec de cache
    print("Activités lues :", len(activités))
    print("Dans le cache après ?", r.exists(CLE) == 1,
          "- expire dans", r.ttl(CLE), "s")
    a = liste_activités()[0]               # succès de cache
    print("Première :", a["nom"], a["coût"])
    modifier_coût(a["id"], a["coût"] + 1)
    print("Après modification, dans le cache ?", r.exists(CLE) == 1)
    print("Première :", a["nom"], liste_activités()[0]["coût"])
    modifier_coût(a["id"], a["coût"])      # on remet l'ancien coût


def demo_classement() -> None:
    print("--- 4.7.2 Classement ---")
    mois = "2026-12"
    r.delete(f"classement:{mois}")
    for membre in [27, 27, 44, 58, 27, 44]:
        enregistrer_réservation(membre, mois)
    for rang, (nom, score) in enumerate(dix_premiers(mois), 1):
        print(rang, nom, int(score))


def demo_limiteur() -> None:
    print("--- 4.7.3 Limiteur de débit ---")
    if time.time() % 60 > 55:              # éviter de changer de minute
        time.sleep(6)
    for clé in r.scan_iter("débit:27:*"):
        r.delete(clé)
    réponses = [autorisé(27) for _ in range(22)]
    print("Acceptés :", réponses.count(True),
          "- refusés :", réponses.count(False))


if __name__ == "__main__":
    demo_cache()
    demo_classement()
    demo_limiteur()
