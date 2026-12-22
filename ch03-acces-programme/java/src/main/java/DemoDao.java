import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.List;
import javax.sql.DataSource;
import org.postgresql.ds.PGSimpleDataSource;

/** Section 3.3.3 : utilise le DAO pour enregistrer une réservation. */
public class DemoDao {
    record Reservation(int id, int activite, int membre,
                       LocalDateTime debut, int demiHeures) {}

    static class AccesDonneesException extends RuntimeException {
        AccesDonneesException(String message, Throwable cause) {
            super(message, cause);
        }
    }

    interface ReservationDao {
        void enregistrer(Reservation r);
        List<Reservation> parMembre(int membre);
    }

    static class JdbcReservationDao implements ReservationDao {
        private static final String INSERT =
            "INSERT INTO réservations (numéro_réservation, "
          + "numéro_activité, numéro_membre, temps_de_début, "
          + "emplacement) VALUES (?, ?, ?, ?, ?)";
        private final DataSource ds;
        JdbcReservationDao(DataSource ds) { this.ds = ds; }

        @Override
        public void enregistrer(Reservation r) {
            try (Connection cn = ds.getConnection();
                 PreparedStatement ps = cn.prepareStatement(INSERT)) {
                ps.setInt(1, r.id());
                ps.setInt(2, r.activite());
                ps.setInt(3, r.membre());
                ps.setObject(4, r.debut());
                ps.setInt(5, r.demiHeures());
                ps.executeUpdate();
            } catch (SQLException e) {
                throw new AccesDonneesException(
                    "Réservation non enregistrée", e);
            }
        }

        @Override
        public List<Reservation> parMembre(int membre) {
            throw new UnsupportedOperationException("exercice 3.2");
        }
    }

    public static void main(String[] args) throws SQLException {
        var ds = new PGSimpleDataSource();
        ds.setUrl(System.getenv().getOrDefault("CLUB_URL",
                  "jdbc:postgresql://localhost:5432/club"));
        ds.setUser("postgres");
        ds.setPassword("MotDePasse123");

        ReservationDao dao = new JdbcReservationDao(ds);
        var r = new Reservation(9001, 3, 27,
                LocalDateTime.of(2023, 9, 14, 18, 0), 2);

        dao.enregistrer(r);
        System.out.println("1. Enregistrée :\n   " + r);
        System.out.println("2. Dans la table : " + lire(ds, r.id()));
        try {
            dao.enregistrer(r);                 // même clé primaire
        } catch (AccesDonneesException e) {
            var cause = (SQLException) e.getCause();
            System.out.println("3. Refus : " + e.getMessage()
                    + " (SQLSTATE " + cause.getSQLState() + ")");
        }
        supprimer(ds, r.id());                  // la base reste intacte
        System.out.println("4. Après nettoyage : " + lire(ds, r.id()));
    }

    static String lire(DataSource ds, int id) throws SQLException {
        String sql = "SELECT numéro_membre, temps_de_début, emplacement "
                   + "FROM réservations WHERE numéro_réservation = ?";
        try (Connection cn = ds.getConnection();
             PreparedStatement ps = cn.prepareStatement(sql)) {
            ps.setInt(1, id);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return "aucune ligne";
                return "membre " + rs.getInt(1) + ", "
                     + rs.getTimestamp(2) + ", "
                     + rs.getInt(3) + " emplacements";
            }
        }
    }

    static void supprimer(DataSource ds, int id) throws SQLException {
        try (Connection cn = ds.getConnection();
             PreparedStatement ps = cn.prepareStatement(
                 "DELETE FROM réservations WHERE numéro_réservation = ?")) {
            ps.setInt(1, id);
            ps.executeUpdate();
        }
    }
}
