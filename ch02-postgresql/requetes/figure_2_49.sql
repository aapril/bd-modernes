SELECT REGEXP_REPLACE(REGEXP_REPLACE(téléphone, '[^0-9]', '', 'g'), '^([0-9]{3})([0-9]{3})([0-9]{4})$', '(\1) \2-\3') AS téléphone_formaté FROM membres ORDER BY numéro_membre;
