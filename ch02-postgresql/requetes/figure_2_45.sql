SELECT nom_famille, SUBSTRING(codepostal FROM 1 FOR 3) AS région FROM membres ORDER BY numéro_membre;
