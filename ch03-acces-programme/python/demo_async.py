"""Section 3.6.1 : l'accès asynchrone avec asyncio et psycopg."""
import asyncio
import os
import time

from psycopg_pool import AsyncConnectionPool

url = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:MotDePasse123@localhost:5432/club")


async def requete(bassin, membre):
    async with bassin.connection() as cn:
        cur = await cn.execute(     # pg_sleep simule une requête lente
            "SELECT count(*), pg_sleep(1) FROM réservations "
            "WHERE numéro_membre = %s", (membre,))
        n = (await cur.fetchone())[0]
        print(f"  membre {membre} : {n} réservations")


async def main():
    async with AsyncConnectionPool(url, min_size=3, open=False) as bassin:
        await bassin.wait()         # les trois connexions sont ouvertes
        debut = time.perf_counter()
        for membre in (1, 2, 3):
            await requete(bassin, membre)
        print(f"l'une après l'autre : {time.perf_counter() - debut:.1f} s")

        debut = time.perf_counter()
        await asyncio.gather(*(requete(bassin, m) for m in (1, 2, 3)))
        print(f"en concurrence      : {time.perf_counter() - debut:.1f} s")


# SelectorEventLoop : exigée par psycopg sous Windows, valide partout
asyncio.run(main(), loop_factory=asyncio.SelectorEventLoop)
