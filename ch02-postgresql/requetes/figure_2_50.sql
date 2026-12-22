WITH revenus AS (
    SELECT a.nom,
           SUM(CASE WHEN r.numéro_membre = 0
                    THEN a.coût_pour_invités
                    ELSE a.coût_pour_membre END
               * r.emplacement) AS revenu
    FROM   réservations r
    JOIN   activités a ON a.numéro_activité = r.numéro_activité
    GROUP  BY a.nom
)
SELECT nom, revenu
FROM   revenus
WHERE  revenu > (SELECT AVG(revenu) FROM revenus)
ORDER  BY revenu DESC;
