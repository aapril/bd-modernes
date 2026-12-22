WITH RECURSIVE chaîne(numéro_membre, recommandé_par, niveau) AS (
    SELECT numéro_membre, recommandé_par, 0
    FROM   membres
    WHERE  numéro_membre = 27
  UNION ALL
    SELECT m.numéro_membre, m.recommandé_par, c.niveau + 1
    FROM   membres m
    JOIN   chaîne  c ON m.numéro_membre = c.recommandé_par
)
SELECT c.niveau, m.prénom, m.nom_famille
FROM   chaîne c
JOIN   membres m ON m.numéro_membre = c.numéro_membre
ORDER  BY c.niveau;
