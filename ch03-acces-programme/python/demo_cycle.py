"""Section 3.1.2 : le cycle de vie d'une requête."""
import os

import psycopg
from psycopg import errors

url = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:MotDePasse123@localhost:5432/club")


def requete_preparee(cn):
    sql = ("SELECT nom FROM activités "
           "WHERE coût_pour_membre < %s ORDER BY nom")
    for plafond in (1, 10):
        lignes = cn.execute(sql, (plafond,), prepare=True).fetchall()
        print(f"coût < {plafond:2} $ : {len(lignes)} activités")
    texte, executions = cn.execute(
        "SELECT statement, generic_plans + custom_plans "
        "FROM pg_prepared_statements").fetchone()
    print("préparée côté serveur :", texte)
    print("nombre d'exécutions   :", executions)


def lecture_par_blocs(cn):
    with cn.transaction():       # un curseur vit dans une transaction
        with cn.cursor(name="parcours") as cur:   # curseur serveur
            cur.execute("SELECT * FROM réservations")
            tailles = []
            while bloc := cur.fetchmany(1000):
                tailles.append(len(bloc))
    print(f"{sum(tailles)} lignes lues en {len(tailles)} blocs, "
          f"le dernier de {tailles[-1]}")


def types_et_null(cn):
    ligne = cn.execute(
        "SELECT m.numéro_membre, m.prénom, m.ancienneté, "
        "       m.recommandé_par, a.coût_pour_membre "
        "FROM membres m, activités a "
        "WHERE m.numéro_membre = 1 AND a.numéro_activité = 0")
    for colonne, valeur in zip(ligne.description, ligne.fetchone()):
        print(f"{colonne.name:17} {type(valeur).__name__:9} {valeur}")


def avec_reprise(cn, operation, essais=3):
    for essai in range(1, essais + 1):
        try:
            with cn.transaction():
                operation(essai)
            print(f"essai {essai} : validé")
            return
        except (errors.SerializationFailure,
                errors.DeadlockDetected) as e:
            print(f"essai {essai} : annulé, SQLSTATE {e.sqlstate}")
    raise RuntimeError("abandon après plusieurs essais")


def erreurs_et_reprise(cn):
    try:
        cn.execute("SELECT * FROM membre")   # table inexistante
    except psycopg.Error as e:
        print("erreur de programmation, SQLSTATE", e.sqlstate)
    cn.execute("DROP TABLE IF EXISTS essai_places")
    cn.execute("CREATE TABLE essai_places (restantes integer)")
    cn.execute("INSERT INTO essai_places VALUES (10)")
    cn.isolation_level = psycopg.IsolationLevel.REPEATABLE_READ

    def reserver(essai):
        n = cn.execute(
            "SELECT restantes FROM essai_places").fetchone()[0]
        if essai == 1:       # un autre client écrit entre-temps
            with psycopg.connect(url) as autre:
                autre.execute(
                    "UPDATE essai_places SET restantes = restantes - 1")
        cn.execute("UPDATE essai_places SET restantes = %s", (n - 1,))

    avec_reprise(cn, reserver)
    reste = cn.execute("SELECT restantes FROM essai_places").fetchone()[0]
    print("places restantes :", reste)
    cn.execute("DROP TABLE essai_places")


with psycopg.connect(url, autocommit=True) as cn:
    for titre, etape in [("Requête préparée", requete_preparee),
                         ("Lecture par blocs", lecture_par_blocs),
                         ("Types et NULL", types_et_null),
                         ("Erreurs et reprise", erreurs_et_reprise)]:
        print(f"--- {titre} ---")
        etape(cn)
