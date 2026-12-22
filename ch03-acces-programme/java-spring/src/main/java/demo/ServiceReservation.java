package demo;

import java.time.LocalDateTime;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ServiceReservation {
  private final ReservationRepository depot;
  public ServiceReservation(ReservationRepository depot) {
    this.depot = depot;
  }

  @Transactional                   // une unité de travail
  public Reservation reserver(Membre m, Activite a,
                 LocalDateTime debut, int demiHeures) {
    verifierLimiteQuotidienne(m, debut, demiHeures);
    return depot.save(
        new Reservation(m, a, debut, demiHeures));
  }

  /** Au plus deux heures (quatre demi-heures) par jour. */
  private void verifierLimiteQuotidienne(Membre m,
                 LocalDateTime debut, int demiHeures) {
    var jour = debut.toLocalDate();
    int total = depot
        .findByMembreIdAndDebutAfter(m.getId(), jour.atStartOfDay())
        .stream()
        .filter(r -> r.getDebut().toLocalDate().equals(jour))
        .mapToInt(Reservation::getDemiHeures)
        .sum();
    if (total + demiHeures > 4) {
      throw new IllegalStateException("Le membre " + m.getId()
          + " dépasse deux heures le " + jour);
    }
  }
}
