import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.apache.kafka.common.errors.SerializationException;
import org.apache.kafka.common.serialization.Serde;
import org.apache.kafka.common.serialization.Serdes;

/** Serde JSON générique, utilisé par les records des sections 12.5.4 et 12.5.5. */
public final class SerdeJson {
  private static final ObjectMapper JSON = new ObjectMapper()
      .configure(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES, false);

  public static <T> Serde<T> de(Class<T> type) {
    return Serdes.serdeFrom(
        (sujet, objet) -> {
          try { return objet == null ? null : JSON.writeValueAsBytes(objet); }
          catch (Exception e) { throw new SerializationException(e); }
        },
        (sujet, octets) -> {
          try { return octets == null ? null : JSON.readValue(octets, type); }
          catch (Exception e) { throw new SerializationException(e); }
        });
  }
}
