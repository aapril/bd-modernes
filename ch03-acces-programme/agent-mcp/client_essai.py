import asyncio
import os
import sys

from mcp import Client, StdioServerParameters


async def main():
    serveur = StdioServerParameters(
        command=sys.executable,
        args=["serveur_club.py"],
        env={"CLUB_DSN": os.environ["CLUB_DSN"]})
    async with Client(serveur) as client:
        outils = await client.list_tools()
        print("Outils :", [o.name for o in outils.tools])
        resultat = await client.call_tool(
            "reservations_du_membre",
            {"numero_membre": 1, "limite": 3})
        print(resultat.content[0].text if len(resultat.content) == 1
              else "\n".join(c.text for c in resultat.content))


asyncio.run(main())
