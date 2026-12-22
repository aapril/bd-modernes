package demo;

import java.time.LocalDateTime;
import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.JdbcTemplate;

/** Section 3.3.5 : le dépôt et l'unité de travail avec Spring Data. */
@SpringBootApplication
public class DemoApplication {
  public static void main(String[] args) {
    SpringApplication.run(DemoApplication.class, args).close();
  }

  @Bean
  CommandLineRunner demo(ServiceReservation service,
                         ReservationRepository depot, JdbcTemplate sql) {
    return args -> {
      sql.execute("CREATE SEQUENCE IF NOT EXISTS "
                  + "demo_reservation_seq START 9001");
      var membre = new Membre(27);
      var activite = new Activite(3);
      var matin = LocalDateTime.of(2023, 10, 5, 10, 0);
      try {
        var r = service.reserver(membre, activite, matin, 2);
        System.out.println("1. Réservation " + r.getId()
            + " enregistrée : " + r.getDemiHeures() + " demi-heures");
        try {
          service.reserver(membre, activite, matin.plusHours(4), 3);
        } catch (IllegalStateException e) {
          System.out.println("2. Refus : " + e.getMessage());
        }
        var liste = depot.findByMembreIdAndDebutAfter(
            27, matin.toLocalDate().atStartOfDay());
        System.out.println("3. Réservations du membre 27 "
            + "ce jour-là : " + liste.size());
        depot.deleteAll(liste);            // nettoyage
      } finally {
        sql.execute("DROP SEQUENCE demo_reservation_seq");
      }
    };
  }
}
