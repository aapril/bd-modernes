import java.util.Properties;
import org.apache.kafka.common.serialization.Serdes;
import org.apache.kafka.streams.*;
import org.apache.kafka.streams.kstream.*;

/** Section 12.5.5 : jointure flux-table. Le sujet membres doit exister. */
public class Jointure {
  public static void main(String[] args) {
    Properties props = new Properties();
    props.put(StreamsConfig.APPLICATION_ID_CONFIG, "jointure-passages");
    props.put(StreamsConfig.BOOTSTRAP_SERVERS_CONFIG, "localhost:9092");

    StreamsBuilder sb = new StreamsBuilder();
    KStream<String, Passage> passages = sb.stream("passages",
        Consumed.with(Serdes.String(), Passage.serde()));

    KTable<String, Membre> membres = sb.table("membres",
        Consumed.with(Serdes.String(), Membre.serde()));

    KStream<String, PassageEnrichi> enrichis = passages
        .selectKey((cle, p) -> String.valueOf(p.membre()))
        .join(membres,
              (p, m) -> new PassageEnrichi(p, m.categorie()),
              Joined.with(Serdes.String(), Passage.serde(),
                          Membre.serde()));

    enrichis.foreach((cle, e) -> System.out.println("enrichi : " + e));

    KafkaStreams app = new KafkaStreams(sb.build(), props);
    Runtime.getRuntime().addShutdownHook(new Thread(app::close));
    app.start();
  }
}
