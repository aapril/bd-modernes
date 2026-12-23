"""Chapitre 11 : une table Apache Iceberg sur MinIO, avec PyIceberg (section 11.6).

Le programme lit les fichiers Parquet de la zone argent, les inscrit dans une
table Iceberg, corrige une réservation, puis relit la table avant et après la
correction. Le catalogue est une base SQLite locale (catalogue_iceberg.db).
Lancer d'abord exporter_reservations.py.
"""
import pyarrow as pa
import pyarrow.dataset as ds
from pyarrow import fs
from pyiceberg.catalog import load_catalog
from pyiceberg.expressions import EqualTo

argent = fs.S3FileSystem(access_key="minioadmin", secret_key="minioadmin",
                         endpoint_override="localhost:9000", scheme="http",
                         region="us-east-1")

catalogue = load_catalog(
    "club", type="sql", uri="sqlite:///catalogue_iceberg.db",
    warehouse="s3://lac-club/iceberg",
    **{"s3.endpoint": "http://localhost:9000",
       "s3.access-key-id": "minioadmin",
       "s3.secret-access-key": "minioadmin",
       "s3.region": "us-east-1"})

reservations = ds.dataset("lac-club/argent/reservations",
                          filesystem=argent, format="parquet").to_table()
# Iceberg (format version 2) conserve les horodatages à la microseconde
i = reservations.schema.get_field_index("temps_de_debut")
reservations = reservations.set_column(
    i, "temps_de_debut",
    reservations["temps_de_debut"].cast(pa.timestamp("us")))

# On repart d'une table vide à chaque exécution
catalogue.create_namespace_if_not_exists("lac")
if catalogue.table_exists("lac.reservations"):
    catalogue.purge_table("lac.reservations")
table = catalogue.create_table("lac.reservations",
                               schema=reservations.schema)

table.append(reservations)
avant = table.current_snapshot().snapshot_id

# Correction : la première réservation dure une demi-heure de plus
# (la colonne emplacement compte les demi-heures réservées)
numero = min(reservations["numero_reservation"].to_pylist())
critere = EqualTo("numero_reservation", numero)
ligne = table.scan(row_filter=critere).to_arrow()
j = ligne.schema.get_field_index("emplacement")
corrigee = ligne.set_column(
    j, ligne.schema.field(j),
    pa.array([ligne["emplacement"][0].as_py() + 1], ligne.schema.field(j).type))
table.overwrite(corrigee, overwrite_filter=critere)


def emplacement(**instantane):
    lu = table.scan(row_filter=critere, **instantane).to_arrow()
    return lu["emplacement"][0].as_py()


print("lignes :", table.scan().to_arrow().num_rows)
print("réservation", numero)
print("  demi-heures avant la correction :", emplacement(snapshot_id=avant))
print("  demi-heures après la correction :", emplacement())
print("instantanés :",
      [s.summary.operation.value for s in table.metadata.snapshots])
