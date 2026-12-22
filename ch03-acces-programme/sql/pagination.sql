-- Section 3.9.4 : pagination par clé (l'index est annulé à la fin)
BEGIN;
CREATE INDEX réservations_membre_début
    ON réservations (numéro_membre,
        temps_de_début DESC, numéro_réservation DESC);
ANALYZE réservations;
\set dernier_debut '''2023-09-29 19:30'''
\set dernier_no 3954
EXPLAIN (COSTS OFF)
SELECT numéro_réservation, temps_de_début
FROM   réservations
WHERE  numéro_membre = 27
  AND  (temps_de_début, numéro_réservation)
       < (:dernier_debut, :dernier_no)
ORDER  BY temps_de_début DESC, numéro_réservation DESC
LIMIT  3;
SELECT numéro_réservation, temps_de_début
FROM   réservations
WHERE  numéro_membre = 27
  AND  (temps_de_début, numéro_réservation)
       < (:dernier_debut, :dernier_no)
ORDER  BY temps_de_début DESC, numéro_réservation DESC
LIMIT  3;
ROLLBACK;
