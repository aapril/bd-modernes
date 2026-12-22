import java.math.BigDecimal;
import java.sql.*;

/** Section 3.4 : une requête paramétrée avec JDBC. */
public class Activites {
  public static void main(String[] args)
      throws SQLException {
    String url = System.getenv().getOrDefault("CLUB_URL",
        "jdbc:postgresql://localhost:5432/club");
    String sql = "SELECT nom, coût_pour_membre "
        + "FROM activités "
        + "WHERE coût_pour_membre < ? ORDER BY nom";
    try (Connection cn = DriverManager.getConnection(
             url, "postgres", "MotDePasse123");
         PreparedStatement ps = cn.prepareStatement(sql)) {
      ps.setBigDecimal(1, new BigDecimal("10"));
      try (ResultSet rs = ps.executeQuery()) {
        while (rs.next()) {
          System.out.printf("%-28s %8.2f%n",
              rs.getString("nom"),
              rs.getBigDecimal("coût_pour_membre"));
        }
      }
    }
  }
}
