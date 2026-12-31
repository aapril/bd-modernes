# Chapitre 12 : exemples de code du livre

Ce fichier reprend, dans l’ordre du chapitre, les blocs de code du livre « Les bases de données modernes ». Copiez-les plutôt que de les retaper. Le titre de section et la phrase qui précède chaque bloc vous aident à les situer.


## 12.3 Installer Kafka et premiers pas

> L’image Docker officielle démarre un courtier unique en mode KRaft, suffisant pour les exercices. Le fichier compose.yaml du dossier ch12-kafka démarre le courtier, nommé kafka, sur le port 9092 :

```
% cd bd-modernes/ch12-kafka
% docker compose up -d
```

> Sans le dépôt, la commande suivante démarre le même courtier :

```
% docker run -d --name kafka -p 9092:9092 apache/kafka:4.4.0
```

> La commande suivante liste les sujets du courtier ; sur un courtier neuf, la liste est vide et la commande se termine sans erreur :

```
% docker exec -it kafka /opt/kafka/bin/kafka-topics.sh \
       --bootstrap-server localhost:9092 --list
```

> Les sujets et les messages des sections 12.3 à 12.5 sont créés par les commandes et les programmes du chapitre. Le travail pratique de la section 12.8 utilise sa propre base de code, dans le dossier ch12-kafka/tp du dépôt : un projet Maven de départ et un fichier docker-compose.yml qui démarre un au…

```
% cd java && mvn -q compile
```

> Lorsque vous aurez terminé les exemples du chapitre, les commandes suivantes libèrent les ressources :

```
% docker compose -f compose.yaml -f cdc/compose.cdc.yaml \
       -f avro/compose.registre.yaml down -v
```

> Le travail pratique se nettoie de la même façon avec son propre fichier docker-compose.yml (section 12.8.4).

```
% docker exec -it kafka bash
$ cd /opt/kafka/bin
```

> Les scripts fournis avec Kafka permettent de créer un sujet, d’y écrire et de le lire. Créons un sujet de six partitions pour les passages aux tourniquets du Club Sportif (chapitre 9) :

```
$ ./kafka-topics.sh --bootstrap-server localhost:9092 \
      --create --topic passages --partitions 6 \
      --replication-factor 1
$ ./kafka-topics.sh --bootstrap-server localhost:9092 \
      --describe --topic passages
```

> Dans un deuxième terminal, démarrez un consommateur qui affiche les clés ; puis, dans le premier, publiez quelques messages en séparant la clé de la valeur par un deux-points :

```
$ ./kafka-console-consumer.sh --bootstrap-server localhost:9092 \
      --topic passages --group tableau-de-bord \
      --from-beginning --formatter-property print.key=true

$ ./kafka-console-producer.sh --bootstrap-server localhost:9092 \
      --topic passages --reader-property parse.key=true \
      --reader-property key.separator=:
> 27:{"membre":27,"site":"Centre-ville","sens":"ENTREE"}
> 44:{"membre":44,"site":"Plateau","sens":"ENTREE"}
```

> La commande suivante montre, pour chaque partition, le décalage atteint par le groupe et son retard :

```
$ ./kafka-consumer-groups.sh --bootstrap-server localhost:9092 \
      --describe --group tableau-de-bord
```


## 12.4 Produire et consommer en Java

> La bibliothèque cliente officielle de Kafka est écrite en Java ; des clients existent pour la plupart des langages. Un producteur se configure avec l’adresse de la grappe et des sérialiseurs pour la clé et la valeur. L’envoi est asynchrone : la fonction de rappel est appelée lorsque le courtier a co…

```
Properties p = new Properties();
p.put(ProducerConfig.BOOTSTRAP_SERVERS_CONFIG, "localhost:9092");
p.put(ProducerConfig.KEY_SERIALIZER_CLASS_CONFIG,
      StringSerializer.class);
p.put(ProducerConfig.VALUE_SERIALIZER_CLASS_CONFIG,
      StringSerializer.class);
p.put(ProducerConfig.ACKS_CONFIG, "all");
p.put(ProducerConfig.ENABLE_IDEMPOTENCE_CONFIG, true);

try (KafkaProducer<String, String> prod = new KafkaProducer<>(p)) {
  String json =
      "{\"membre\":27,\"site\":\"Centre-ville\",\"sens\":\"ENTREE\"}";
  prod.send(new ProducerRecord<>("passages", "27", json),
      (meta, err) -> {
        if (err != null) err.printStackTrace();
        else System.out.printf("partition %d, décalage %d%n",
                               meta.partition(), meta.offset());
      });
}
```

> Un consommateur s’abonne à un ou plusieurs sujets et appelle poll en boucle. Dans l’exemple suivant, la validation automatique est désactivée : le décalage est validé seulement après le traitement du lot, ce qui donne la garantie « au moins une fois » :

```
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
```


## 12.5.4 Exemple : l’occupation des sites du Club Sportif

> Le Club Sportif veut afficher en temps réel le nombre d’entrées par site, par tranche de cinq minutes, à partir du sujet passages alimenté par les tourniquets. La topologie suivante filtre les entrées, regroupe les passages par site, compte par fenêtre fixe de cinq minutes et publie le résultat dans…

```
public record Passage(int membre, String site, String sens) {
  public static Serde<Passage> serde() { return SerdeJson.de(Passage.class); }
}
```

> La topologie elle-même s’écrit ainsi :

```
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
```


## 12.5.5 Jointures

> flux-flux : deux événements qui ont la même clé sont associés s’ils se produisent dans une même fenêtre de temps, par exemple une demande de prix et la réponse correspondante reçue dans les deux minutes.

> La jointure lit la catégorie dans le sujet membres. Deux autres records décrivent les données :

```
public record Membre(int membre, String categorie) {
  public static Serde<Membre> serde() { return SerdeJson.de(Membre.class); }
}

public record PassageEnrichi(Passage passage, String categorie) {}
```

```
KTable<String, Membre> membres = sb.table("membres",
    Consumed.with(Serdes.String(), Membre.serde()));

KStream<String, PassageEnrichi> enrichis = passages
    .selectKey((cle, p) -> String.valueOf(p.membre()))
    .join(membres,
          (p, m) -> new PassageEnrichi(p, m.categorie()),
          Joined.with(Serdes.String(), Passage.serde(),
                      Membre.serde()));
```


## 12.6 Kafka Connect et la capture des données modifiées

> La source la plus importante est la capture des données modifiées (Change Data Capture, CDC), mentionnée au chapitre 10. Le connecteur Debezium lit le journal de transactions de PostgreSQL (le WAL) et publie chaque insertion, modification et suppression comme un événement, sans aucune modification d…

```
{
  "name": "club-postgres",
  "config": {
    "connector.class":
        "io.debezium.connector.postgresql.PostgresConnector",
    "database.hostname": "postgres",
    "database.port": "5432",
    "database.user": "debezium",
    "database.password": "${file:/secrets/pg.properties:mdp}",
    "database.dbname": "club",
    "plugin.name": "pgoutput",
    "publication.name": "dbz_publication",
    "publication.autocreate.mode": "disabled",
    "topic.prefix": "club",
    "table.include.list": "public.réservations,public.membres",
    "transforms": "renommer",
    "transforms.renommer.type":
        "org.apache.kafka.connect.transforms.RegexRouter",
    "transforms.renommer.regex": "club\\.public\\.r.+servations",
    "transforms.renommer.replacement": "club.public.reservations"
  }
}
```

> Les commandes suivantes démarrent PostgreSQL et Kafka Connect, puis enregistrent le connecteur :

```
% docker compose -f compose.yaml -f cdc/compose.cdc.yaml up -d
% curl -X POST -H "Content-Type: application/json" \
       --data-binary @cdc/connecteur-club.json \
       http://localhost:8083/connectors
```


## 12.6.1 Avro et le registre de schémas

> Le programme avro/demo_avro.py du dossier ch12-kafka reprend une version simplifiée de l’événement de commande du travail pratique (section 12.8). La première version du schéma, V1, est suivie de V2, qui ajoute le champ canal avec une valeur par défaut, et de V3, qui ajoute code_promo sans valeur …

```
def schema(*ajouts):
    """Schéma d'une commande, avec d'éventuels champs ajoutés."""
    champs = [
        {"name": "uuid", "type": "string"},
        {"name": "date", "type": "string"},
        {"name": "statut", "type": "string"},
        {"name": "articles", "type": {"type": "array", "items": {
            "type": "record", "name": "Article", "fields": [
                {"name": "nom", "type": "string"},
                {"name": "quantite", "type": "int"},
                {"name": "prix", "type": "double"}]}}},
    ]
    return {"type": "record", "name": "Commande",
            "fields": champs + list(ajouts)}
 
 
V1 = schema()
V2 = schema({"name": "canal", "type": "string", "default": "web"})
V3 = schema({"name": "code_promo", "type": "string"})   # sans défaut
 
commande = {
    "uuid": "55b33d0f-20e5-4901-b9d6-70730a868785",
    "date": "2025-09-08 21:05:41",
    "statut": "created",
    "articles": [{"nom": "Eau minérale 500 ml",
                  "quantite": 3, "prix": 2.5}],
}
 
# 1. Encoder : le binaire Avro ne contient pas les noms des champs
tampon = io.BytesIO()
schemaless_writer(tampon, parse_schema(V1), commande)
octets = tampon.getvalue()
texte = json.dumps(commande, ensure_ascii=False,
                   separators=(",", ":")).encode()
print(f"JSON : {len(texte)} octets | Avro : {len(octets)} octets")
 
# 2. Relire un ancien message (écrit avec V1) avec un nouveau schéma
for nom, lecteur in (("V2", V2), ("V3", V3)):
    try:
        lu = schemaless_reader(io.BytesIO(octets), parse_schema(V1),
                               parse_schema(lecteur))
        print(f"lecture avec {nom} : réussie, canal =", lu["canal"])
    except SchemaResolutionError:
        print(f"lecture avec {nom} : refusée, champ sans défaut")
```

> Le registre applique ces règles avant qu’un producteur publie une nouvelle version. Le registre de Confluent utilise par défaut la compatibilité BACKWARD : un consommateur qui utilise le nouveau schéma doit pouvoir lire les données écrites avec la dernière version enregistrée (Confluent s.d.). Avec …

```
def registre(methode, chemin, corps):
    requete = urllib.request.Request(
        "http://localhost:8081" + chemin, method=methode,
        data=json.dumps(corps).encode(),
        headers={"Content-Type":
                 "application/vnd.schemaregistry.v1+json"})
    with urllib.request.urlopen(requete) as reponse:
        return json.load(reponse)
 
 
if "--registre" in sys.argv:
    sujet = "commandes-avro-value"
    registre("PUT", f"/config/{sujet}", {"compatibility": "BACKWARD"})
    numero = registre("POST", f"/subjects/{sujet}/versions",
                      {"schema": json.dumps(V1)})["id"]
    print("V1 enregistré, identifiant", numero)
    for nom, nouveau in (("V2", V2), ("V3", V3)):
        ok = registre(
            "POST", f"/compatibility/subjects/{sujet}/versions/latest",
            {"schema": json.dumps(nouveau)})["is_compatible"]
        print(f"{nom} compatible : {ok}")
```

> Le registre s’ajoute au courtier du chapitre avec le fichier avro/compose.registre.yaml :

```
% docker compose -f compose.yaml -f avro/compose.registre.yaml up -d
% python avro/demo_avro.py --registre
```


## Nouvelle commande

> Message :

```
{
  "uuid": "55b33d0f-20e5-4901-b9d6-70730a868785",
  "date": "2025-09-08 21:05:41",
  "status": "created",
  "customer": {
    "uniqueId": "0028a7d8db7b0247652509358ad8d755",
    "firstname": "Theo",
    "lastname": "Ramos",
    "phone": "5538-1201",
    "address": "5072 Estrada Vasconcelos",
    "zipcode": "13273",
    "city": "valinhos",
    "state": "SP",
    "location": {
      "latitude": 43.47597956,
      "longitude": 55.0717908
    }
  },
  "items": [
    {
      "qty": 3,
      "product": {
        "category": "alimentos_bebidas",
        "name": "Água Mineral Minalba 500ml",
        "description": "Água mineral natural com sais balanceados.",
        "weight": 1.5,
        "width": 8,
        "height": 30,
        "depth": 8,
        "price": 998.12
      },
      "seller": {
        "uuid": "f3041c2e75ec683697a6a5ea82192210",
        "location": {
          "latitude": -19.89795577,
          "longitude": -46.88598614
        }
      }
    },
    … //Plusieurs éléments
  ]
}
```


## Nouvelle évaluation

> Message :

```
{
  "orderId": "a05fc37f43df506f00a32f1507e4d360",
  "reviewId": "48be8c0d-f5c5-4cfb-8247-ddf6692b8262",
  "title": "Uso básico já",
  "description": "Pouco barulhento: entrega dentro do prazo apenas razoável.",
  "score": 3
}
```


## Localisation des transporteurs

> Message :

```
{
  "id": "58008193fe344e519134311a0e554d5d",
  "state": "SC",
  "city": "abdon batista",
  "location": {
    "latitude": -29.481364540084318,
    "longitude": -69.49404780033086
  }
}
```


## Livraison d’une commande

> Pour chaque nouvelle commande, vous devez trouver le livreur le plus proche à l’aide du flux transporterLocation (constante config.TRANSPORTER_LOCATION_TOPIC). Une fois ce livreur trouvé, demandez-lui une soumission pour connaître le prix de la livraison, en envoyant un message dans le sujet shippin…

```
{
  "orderId": "order’s uuid (32 hex char)",
  "transporterId": "transporter’s uuid (32 hex char)",
  "deliverySpecs": {
    "totalWeight": 99.99,
    "maxDepth": 99.99,
    "maxWidth": 99.99,
    "maxHeight": 99.99
  }
}
```

> Le conteneur shipping_listener lit votre demande et y répond dans le sujet shippingQuoteResponse (constante config.SHIPPING_QUOTE_RESPONSE_TOPIC). Les messages de ce sujet ont la structure suivante :

```
{
  "orderId": "order’s uuid (32 hex char)",
  "transporterId": "transporter’s uuid (32 hex char)",
  "quotePrice": 99.99
}
```

> Pour répondre à la soumission, envoyez un message dans le sujet shippingQuoteConfirmation (constante config.SHIPPING_QUOTE_CONFIRMATION_TOPIC). Le message doit avoir la structure suivante :

```
{
  "orderId": "order’s uuid (32 hex char)",
  "transporterId": "transporter’s uuid (32 hex char)",
  "quotePrice": 99.99,
  "quoteStatus": "ACCEPT|REJECT"
}
```


## Modèle de données de la plateforme (MongoDB)

> La base plateforme contient une collection commandes, avec un document par commande :

```
{
  "_id": "55b33d0f-20e5-4901-b9d6-70730a868785",
  "dateCommande": ISODate("2025-09-08T21:05:41Z"),
  "statut": "created",
  "dateLivraison": null,
  "client": {
    "idClient": "0028a7d8db7b0247652509358ad8d755",
    "prenom": "Theo",
    "nom": "Ramos",
    "telephone": "5538-1201",
    "adresse": "5072 Estrada Vasconcelos",
    "codePostal": "13273",
    "ville": "valinhos",
    "etat": "SP",
    "position": { "latitude": 43.47597956, "longitude": 55.0717908 }
  },
  "elements": [
    {
      "produit": {
        "categorie": "alimentos_bebidas",
        "nom": "Água Mineral Minalba 500ml",
        "description": "Água mineral natural com sais balanceados.",
        "poids": 1.5, "largeur": 8, "hauteur": 30, "profondeur": 8
      },
      "total": 2994.36,
      "vendeur": {
        "idVendeur": "f3041c2e75ec683697a6a5ea82192210",
        "position": { "latitude": -19.89795577, "longitude": -46.88598614 }
      }
    }
  ]
}
```
