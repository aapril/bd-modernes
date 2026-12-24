import org.apache.kafka.common.serialization.Serde;

public record Passage(int membre, String site, String sens) {
  public static Serde<Passage> serde() { return SerdeJson.de(Passage.class); }
}
