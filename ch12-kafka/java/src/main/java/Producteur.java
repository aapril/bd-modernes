import java.util.Properties;
import org.apache.kafka.clients.producer.*;
import org.apache.kafka.common.serialization.StringSerializer;

/** Section 12.4 : producteur. */
public class Producteur {
  public static void main(String[] args) {
    Properties p = new Properties();
    p.put(ProducerConfig.BOOTSTRAP_SERVERS_CONFIG, "localhost:9092");
    p.put(ProducerConfig.KEY_SERIALIZER_CLASS_CONFIG,
          StringSerializer.class);
    p.put(ProducerConfig.VALUE_SERIALIZER_CLASS_CONFIG,
          StringSerializer.class);
    p.put(ProducerConfig.ACKS_CONFIG, "all");
    p.put(ProducerConfig.ENABLE_IDEMPOTENCE_CONFIG, true);

    try (KafkaProducer<String, String> prod = new KafkaProducer<>(p)) {
      String json = "{\"membre\":27,\"site\":\"Centre-ville\",\"sens\":\"ENTREE\"}";
      prod.send(new ProducerRecord<>("passages", "27", json),
          (meta, err) -> {
            if (err != null) err.printStackTrace();
            else System.out.printf("partition %d, décalage %d%n",
                                   meta.partition(), meta.offset());
          });
    }
  }
}
