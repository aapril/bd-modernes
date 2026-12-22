SELECT numéro_activité FROM activités EXCEPT SELECT numéro_activité FROM réservations WHERE numéro_membre = 1;
