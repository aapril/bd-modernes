import java.time.Duration;
import java.util.List;
import java.util.Properties;
import org.apache.kafka.clients.consumer.*;
import org.apache.kafka.common.serialization.StringDeserializer;

/** Section 12.4 : consommateur « au moins une fois ». Arrêtez-le avec Ctrl+C. */
public class Consommateur {
  static void traiter(String cle, String valeur) {
    System.out.println(cle + " -> " + valeur);
  }

  public static void main(String[] args) {
    Properties c = new Properties();
    c.put(ConsumerConfig.BOOTSTRAP_SERVERS_CONFIG, "localhost:9092");
    c.put(ConsumerConfig.GROUP_ID_CONFIG, "facturation");
    c.put(ConsumerConfig.ENABLE_AUTO_COMMIT_CONFIG, false);
    c.put(ConsumerConfig.AUTO_OFFSET_RESET_CONFIG, "earliest");
    c.put(ConsumerConfig.KEY_DESERIALIZER_CLASS_CONFIG,
          StringDeserializer.class);
    c.put(ConsumerConfig.VALUE_DESERIALIZER_CLASS_CONFIG,
          StringDeserializer.class);

    try (KafkaConsumer<String, String> cons = new KafkaConsumer<>(c)) {
      cons.subscribe(List.of("passages"));
      while (true) {
        ConsumerRecords<String, String> lot =
            cons.poll(Duration.ofMillis(500));
        for (ConsumerRecord<String, String> r : lot) {
          traiter(r.key(), r.value());      // doit être idempotent
        }
        cons.commitSync();
      }
    }
  }
}
