SELECT numéro_membre, temps_de_début, COUNT(*) AS nb FROM réservations GROUP BY numéro_membre, temps_de_début HAVING COUNT(*) > 1 ORDER BY numéro_membre, temps_de_début;
