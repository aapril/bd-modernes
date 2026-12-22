import java.sql.*;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import javax.sql.DataSource;

/** Le DAO de la section 3.3.3, complété (exercice 3.2). */
public class JdbcReservationDao implements ReservationDao {
  private static final String INSERT =
      "INSERT INTO réservations (numéro_réservation, "
    + "numéro_activité, numéro_membre, temps_de_début, "
    + "emplacement) VALUES (?, ?, ?, ?, ?)";
  private static final String PAR_MEMBRE =
      "SELECT numéro_réservation, numéro_activité, numéro_membre, "
    + "temps_de_début, emplacement FROM réservations "
    + "WHERE numéro_membre = ? ORDER BY temps_de_début";
  private final DataSource ds;

  public JdbcReservationDao(DataSource ds) { this.ds = ds; }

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
      throw new AccesDonneesException("Réservation non enregistrée", e);
    }
  }

  @Override
  public List<Reservation> parMembre(int membre) {
    try (Connection cn = ds.getConnection();
         PreparedStatement ps = cn.prepareStatement(PAR_MEMBRE)) {
      ps.setInt(1, membre);
      var liste = new ArrayList<Reservation>();
      try (ResultSet rs = ps.executeQuery()) {
        while (rs.next()) {
          liste.add(new Reservation(rs.getInt(1), rs.getInt(2),
              rs.getInt(3), rs.getObject(4, LocalDateTime.class),
              rs.getInt(5)));
        }
      }
      return liste;
    } catch (SQLException e) {
      throw new AccesDonneesException("Lecture impossible", e);
    }
  }
}
