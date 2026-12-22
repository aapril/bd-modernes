SELECT r.numéro_membre FROM réservations r GROUP BY r.numéro_membre HAVING COUNT(DISTINCT r.numéro_activité) = (SELECT COUNT(*) FROM activités);
