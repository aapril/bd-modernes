"""Section 3.5 : la requête de la section 3.4, par ODBC."""
import os

import pyodbc

mdp = os.environ.get("PGPASSWORD", "MotDePasse123")
cn = pyodbc.connect(f"DSN=club;UID=postgres;PWD={mdp}")
try:
    cur = cn.cursor()
    cur.execute("""SELECT nom, coût_pour_membre
                   FROM activités
                   WHERE coût_pour_membre < ? ORDER BY nom""", 10)
    for nom, coût in cur.fetchall():
        print(f"{nom:28} {coût:8.2f}")
finally:
    cn.close()
