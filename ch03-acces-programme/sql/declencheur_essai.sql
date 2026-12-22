-- Section 3.12 : essai du déclencheur (tout est annulé à la fin)
BEGIN;
INSERT INTO client (id_client, nom, prénom, courriel, date_naissance)
VALUES (1, 'Essai', 'Mineur', 'mineur@exemple.ca',
        current_date - interval '15 years'),
       (2, 'Essai', 'Adulte', 'adulte@exemple.ca',
        current_date - interval '30 years');
INSERT INTO carte_crédit (id_client, type_carte,
                          quatre_derniers, expiration)
VALUES (2, 'Visa', '1234', '2030-01-01');
INSERT INTO carte_crédit (id_client, type_carte,
                          quatre_derniers, expiration)
VALUES (1, 'Visa', '5678', '2030-01-01');
ROLLBACK;
