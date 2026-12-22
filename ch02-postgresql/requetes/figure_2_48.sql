SELECT téléphone, TRANSLATE(téléphone, '()- ', '') AS téléphone_normalisé FROM membres ORDER BY numéro_membre;
