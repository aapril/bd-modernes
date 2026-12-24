import org.apache.kafka.common.serialization.Serde;

public record Membre(int membre, String categorie) {
  public static Serde<Membre> serde() { return SerdeJson.de(Membre.class); }
}
