"""Section 3.3.4 : l'enregistrement actif avec l'ORM de Django."""
import os
from datetime import datetime

import django
from django.conf import settings

settings.configure(
    DATABASES={"default": {
        "ENGINE": "django.db.backends.postgresql",
        "NAME": "club", "USER": "postgres", "PASSWORD": "MotDePasse123",
        "HOST": "localhost", "PORT": os.environ.get("PGPORT", "5432")}},
    USE_TZ=False)
django.setup()

from django.db import connection, models


class Reservation(models.Model):
    id = models.IntegerField(primary_key=True,
                             db_column="numéro_réservation")
    activite_id = models.IntegerField(db_column="numéro_activité")
    membre_id = models.IntegerField(db_column="numéro_membre")
    debut = models.DateTimeField(db_column="temps_de_début")
    demi_heures = models.PositiveSmallIntegerField(db_column="emplacement")

    class Meta:
        app_label = "club"
        db_table = "réservations"
        managed = False          # Django ne crée ni ne modifie la table

    def __str__(self):
        return (f"réservation {self.id} : membre {self.membre_id}, "
                f"{self.debut:%Y-%m-%d %H:%M}, "
                f"{self.demi_heures} emplacement(s)")


def montrer_sql(executer, sql, params, many, contexte):
    print("   SQL :", sql.split()[0], "…")
    return executer(sql, params, many, contexte)


def du_jour():
    return list(Reservation.objects.filter(
        membre_id=27, debut__date=datetime(2023, 9, 14).date()))


with connection.execute_wrapper(montrer_sql):
    r = Reservation(id=9001, activite_id=3, membre_id=27,
                    debut=datetime(2023, 9, 14, 18, 0), demi_heures=2)
    print("1. r.save()")
    r.save(force_insert=True)
    print("2. filter()")
    for x in du_jour():
        print("  ", x)
    print("3. modification, puis r.save()")
    r.demi_heures = 1
    r.save()
    print("  ", du_jour()[0])
    print("4. r.delete()")
    r.delete()
    print("   reste :", du_jour())
