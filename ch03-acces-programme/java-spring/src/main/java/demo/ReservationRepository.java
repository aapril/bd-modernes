package demo;

import java.time.LocalDateTime;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ReservationRepository
        extends JpaRepository<Reservation, Integer> {
  List<Reservation> findByMembreIdAndDebutAfter(
        int membreId, LocalDateTime debut);
}
