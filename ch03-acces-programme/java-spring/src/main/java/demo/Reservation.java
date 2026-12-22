package demo;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/** Le mappeur de données (Hibernate) suit ces annotations. */
@Entity
@Table(name = "réservations")
public class Reservation {
  @Id
  @GeneratedValue(strategy = GenerationType.SEQUENCE, generator = "res")
  @SequenceGenerator(name = "res",
      sequenceName = "demo_reservation_seq", allocationSize = 1)
  @Column(name = "numéro_réservation")
  private Integer id;

  @ManyToOne(fetch = FetchType.LAZY)
  @JoinColumn(name = "numéro_membre")
  private Membre membre;

  @ManyToOne(fetch = FetchType.LAZY)
  @JoinColumn(name = "numéro_activité")
  private Activite activite;

  @Column(name = "temps_de_début")
  private LocalDateTime debut;

  @Column(name = "emplacement")
  private int demiHeures;

  protected Reservation() {}

  public Reservation(Membre membre, Activite activite,
                     LocalDateTime debut, int demiHeures) {
    this.membre = membre;
    this.activite = activite;
    this.debut = debut;
    this.demiHeures = demiHeures;
  }

  public Integer getId() { return id; }
  public LocalDateTime getDebut() { return debut; }
  public int getDemiHeures() { return demiHeures; }
}
