package demo;

import jakarta.persistence.*;

@Entity
@Table(name = "membres")
public class Membre {
  @Id @Column(name = "numéro_membre")
  private Integer id;

  protected Membre() {}
  public Membre(Integer id) { this.id = id; }
  public Integer getId() { return id; }
}
