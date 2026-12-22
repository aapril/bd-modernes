package demo;

import jakarta.persistence.*;

@Entity
@Table(name = "activités")
public class Activite {
  @Id @Column(name = "numéro_activité")
  private Integer id;

  protected Activite() {}
  public Activite(Integer id) { this.id = id; }
}
