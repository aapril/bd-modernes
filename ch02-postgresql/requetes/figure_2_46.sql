SELECT nom, SUBSTRING(nom FROM 1 FOR POSITION(' ' IN nom) - 1) AS premier_mot FROM activités WHERE POSITION(' ' IN nom) > 0;
