import java.sql.*;
import java.time.LocalDateTime;

/** Section 3.4 : insertion par lots dans une seule transaction. */
public class LotReservations {
  record Reservation(int id, int activite, int membre,
                     LocalDateTime debut, int demiHeures) {}
  static final String INSERT =
      "INSERT INTO réservations (numéro_réservation, "
    + "numéro_activité, numéro_membre, temps_de_début, "
    + "emplacement) VALUES (?, ?, ?, ?, ?)";

  static void inserer(Connection cn, Reservation... nouvelles)
      throws SQLException {
    cn.setAutoCommit(false);
    try (PreparedStatement ps = cn.prepareStatement(INSERT)) {
      for (Reservation r : nouvelles) {
        ps.setInt(1, r.id());
        ps.setInt(2, r.activite());
        ps.setInt(3, r.membre());
        ps.setObject(4, r.debut());
        ps.setInt(5, r.demiHeures());
        ps.addBatch();
      }
      ps.executeBatch();
      cn.commit();
    } catch (SQLException e) {
      cn.rollback();
      throw e;
    } finally {
      cn.setAutoCommit(true);
    }
  }

  static int compter(Connection cn) throws SQLException {
    try (Statement st = cn.createStatement();
         ResultSet rs = st.executeQuery("SELECT count(*) FROM "
             + "réservations WHERE numéro_réservation >= 9000")) {
      rs.next();
      return rs.getInt(1);
    }
  }

  public static void main(String[] args) throws SQLException {
    String url = System.getenv().getOrDefault("CLUB_URL",
        "jdbc:postgresql://localhost:5432/club");
    var t = LocalDateTime.of(2023, 9, 20, 18, 0);
    try (Connection cn = DriverManager.getConnection(
             url, "postgres", "MotDePasse123")) {
      inserer(cn, new Reservation(9001, 2, 27, t, 2),
                  new Reservation(9002, 2, 28, t.plusHours(1), 2));
      System.out.println("Lot 1 validé : " + compter(cn) + " lignes");
      try {                        // 9002 existe déjà
        inserer(cn, new Reservation(9003, 2, 29, t.plusHours(2), 2),
                    new Reservation(9002, 2, 30, t.plusHours(3), 2));
      } catch (SQLException e) {
        System.out.println("Lot 2 annulé (SQLSTATE "
            + e.getSQLState() + ") : " + compter(cn) + " lignes");
      }
      try (Statement st = cn.createStatement()) {  // nettoyage
        st.executeUpdate("DELETE FROM réservations "
            + "WHERE numéro_réservation >= 9000");
      }
    }
  }
}
