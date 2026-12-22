"""Section 3.9.3 : deux transactions se disputent la dernière place."""
import os
import threading
import time

import psycopg

url = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:MotDePasse123@localhost:5432/club")
VERROU = ("SELECT places_libres FROM activités "
          "WHERE numéro_activité = 3 FOR UPDATE")
PRENDRE = ("UPDATE activités SET places_libres = places_libres - 1 "
           "WHERE numéro_activité = 3")


def transaction_b():
    with psycopg.connect(url) as b:
        print("B : demande le verrou")
        n = b.execute(VERROU).fetchone()[0]    # attend A
        print(f"B : obtient le verrou, places_libres = {n}")
        if n == 0:
            b.rollback()
            print("B : ROLLBACK, réservation refusée")


with psycopg.connect(url, autocommit=True) as cn:
    cn.execute("ALTER TABLE activités ADD COLUMN places_libres "
               "integer NOT NULL DEFAULT 20 CHECK (places_libres >= 0)")
    cn.execute("UPDATE activités SET places_libres = 1 "
               "WHERE numéro_activité = 3")
try:
    with psycopg.connect(url) as a:
        n = a.execute(VERROU).fetchone()[0]
        print(f"A : verrou obtenu, places_libres = {n}")
        fil = threading.Thread(target=transaction_b)
        fil.start()
        time.sleep(1)
        print("A : B est toujours en attente" if fil.is_alive()
              else "A : B n'a pas attendu")
        a.execute(PRENDRE)
        print("A : prend la place, puis COMMIT")
    fil.join()
finally:
    with psycopg.connect(url, autocommit=True) as cn:  # nettoyage
        cn.execute("ALTER TABLE activités DROP COLUMN places_libres")
