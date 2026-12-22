import java.time.LocalDateTime;

public record Reservation(int id, int activite, int membre,
                          LocalDateTime debut, int demiHeures) {}
