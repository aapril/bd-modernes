import java.time.Duration;
import java.util.Properties;
import org.apache.kafka.common.serialization.Serdes;
import org.apache.kafka.streams.*;
import org.apache.kafka.streams.kstream.*;

/** Section 12.5.4 : entrées par site et par tranche de cinq minutes. */
public class Occupation {
  public static void main(String[] args) {
    Properties props = new Properties();
    props.put(StreamsConfig.APPLICATION_ID_CONFIG, "occupation-sites");
    props.put(StreamsConfig.BOOTSTRAP_SERVERS_CONFIG, "localhost:9092");
    props.put(StreamsConfig.PROCESSING_GUARANTEE_CONFIG,
              StreamsConfig.EXACTLY_ONCE_V2);

    StreamsBuilder sb = new StreamsBuilder();
    KStream<String, Passage> passages = sb.stream("passages",
        Consumed.with(Serdes.String(), Passage.serde()));

    KTable<Windowed<String>, Long> entrées = passages
        .filter((cle, p) -> "ENTREE".equals(p.sens()))
        .groupBy((cle, p) -> p.site(),
                 Grouped.with(Serdes.String(), Passage.serde()))
        .windowedBy(TimeWindows.ofSizeAndGrace(
                 Duration.ofMinutes(5), Duration.ofMinutes(1)))
        .count(Materialized.as("entrees-par-site"));

    entrées.toStream()
        .map((w, n) -> KeyValue.pair(
                 w.key() + "@" + w.window().startTime(), n))
        .to("occupation-5min",
            Produced.with(Serdes.String(), Serdes.Long()));

    KafkaStreams app = new KafkaStreams(sb.build(), props);
    Runtime.getRuntime().addShutdownHook(new Thread(app::close));
    app.start();
  }
}
