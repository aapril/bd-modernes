import os

import psycopg
from psycopg.rows import dict_row
from mcp.server import MCPServer

mcp = MCPServer("club")


@mcp.tool()
def reservations_du_membre(numero_membre: int,
                           limite: int = 5) -> list[dict]:
    """Dernières réservations d'un membre du club sportif."""
    requete = """
        SELECT a.nom AS "activité",
               r."temps_de_début"::text AS "début",
               r.emplacement AS demi_heures
        FROM "réservations" r
        JOIN "activités" a USING ("numéro_activité")
        WHERE r."numéro_membre" = %s
        ORDER BY r."temps_de_début" DESC
        LIMIT %s
    """
    limite = max(1, min(limite, 50))
    with psycopg.connect(os.environ["CLUB_DSN"],
                         row_factory=dict_row) as connexion:
        return connexion.execute(
            requete, (numero_membre, limite)).fetchall()


if __name__ == "__main__":
    mcp.run()
