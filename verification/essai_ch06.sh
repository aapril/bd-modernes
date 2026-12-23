#!/usr/bin/env bash
# Essai du chapitre 6 : exécute les exemples et les solutions du livre, dans l'ordre,
# puis le script donnees/cours.sql, et consigne tout dans sortie_ch06.txt (sur le bureau).
# ATTENTION : supprime le volume du conteneur timescaledb de ce chapitre.
ICI="$(cd "$(dirname "$0")" && pwd)"
OUT="$HOME/Desktop/sortie_ch06.txt"
cd "$ICI/../ch06-timescaledb" || exit 1
psqlc() { docker exec -i -e PGPASSWORD=MotDePasse123 timescaledb psql -h 127.0.0.1 -U postgres -d bourse "$@"; }
neuf() {
  docker compose down -v >/dev/null 2>&1
  docker compose up -d || exit 1
  for i in $(seq 1 90); do
    [ "$(psqlc -tAc "select count(*) from pg_extension where extname='timescaledb_toolkit'" 2>/dev/null)" = "1" ] && return 0
    sleep 2
  done
  echo "Le serveur n'est pas prêt." ; exit 1
}
{
  echo "# Chapitre 6 ; $(date)"
  neuf
  psqlc < "$ICI/essai_ch06.sql"
  echo "@@BEGIN cours_sql"
  neuf
  psqlc < donnees/cours.sql
  psqlc -c "SELECT proc_name, hypertable_name, config FROM timescaledb_information.jobs WHERE hypertable_name = 'cours';"
  echo "@@END cours_sql"
  docker compose down -v
} 2>&1 | tee "$OUT"
echo; echo "Terminé. Envoyez-moi le fichier $OUT"
