import static org.junit.jupiter.api.Assertions.assertEquals;

import java.time.LocalDateTime;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.postgresql.ds.PGSimpleDataSource;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.postgresql.PostgreSQLContainer;

@Testcontainers
class JdbcReservationDaoTest {
  @Container
  static PostgreSQLContainer pg =
      new PostgreSQLContainer("postgres:18");

  @Test
  void enregistreEtRelit() {
    PGSimpleDataSource ds = new PGSimpleDataSource();
    ds.setUrl(pg.getJdbcUrl());
    ds.setUser(pg.getUsername());
    ds.setPassword(pg.getPassword());
    Flyway.configure().dataSource(ds).load().migrate();

    ReservationDao dao = new JdbcReservationDao(ds);
    dao.enregistrer(new Reservation(1, 3, 27,
        LocalDateTime.parse("2023-09-14T18:00"), 2));
    assertEquals(1, dao.parMembre(27).size());
  }
}
