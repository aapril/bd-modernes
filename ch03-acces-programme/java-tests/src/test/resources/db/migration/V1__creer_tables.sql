CREATE TABLE membres (numéro_membre integer PRIMARY KEY);
CREATE TABLE activités (numéro_activité integer PRIMARY KEY);
CREATE TABLE réservations (
    numéro_réservation integer PRIMARY KEY,
    numéro_activité    integer NOT NULL REFERENCES activités,
    numéro_membre      integer NOT NULL REFERENCES membres,
    temps_de_début     timestamp NOT NULL,
    emplacement        integer NOT NULL CHECK (emplacement > 0)
);
INSERT INTO membres VALUES (27);
INSERT INTO activités VALUES (3);
