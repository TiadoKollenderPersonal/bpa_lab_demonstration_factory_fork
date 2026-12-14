# Code excerpts behind the findings
Repository: TiadoKollenderPersonal/bpa_lab_demonstration_factory_fork, commit 0d8c094

## Raw message is saved only after the typed event
`bpalab_mqtt_2_mongodb/src/main/kotlin/de/thkoeln/inf/bpalab/bpalab_mqtt_2_mongodb/mqtt/MqttListener.kt` lines 67-82

```kotlin
        if (topic == null || message == null) return
        val msgPayload = message.payload.toString(StandardCharsets.UTF_8)
        try {
            val mqttEventOrderPayload = ObjectMapper().readValue<MqttEventOrderPayload>(msgPayload)
            val mqttEvent = MqttEventOrder(
                topic = topic, payload = mqttEventOrderPayload
            )
            val event = mqttEventRepository.save(mqttEvent)
            log.info("Order $topic received message: ${event.payload.type}, ${event.payload.state}, ${event.payload.processOrderReference}")
            val mqttEventRaw = MqttEventRaw(topic = topic, payload = msgPayload)
            mqttEventRawRepository.save(mqttEventRaw)
            log.info("Raw $topic received message: ${msgPayload}")
        } catch (e: Exception) {
            log.info("Exception: $e")
        }
    }
```

## Source time ts is not stored in typed events
`bpalab_mqtt_2_mongodb/src/main/kotlin/de/thkoeln/inf/bpalab/bpalab_mqtt_2_mongodb/domain/MqttEvent.kt` lines 47-64

```kotlin
//------------ Order ------------------------------------

class MqttEventOrderPayload(
    @Transient
    var ts: String = "",
    var state: String = "",
    var type: String = "",
    var processOrderReference: String = ""
)

class MqttEventOrder(
    var topic: String,
    var timestamp: LocalDateTime = LocalDateTime.now(),
    @Id
    var id: String? = null,
    @Unwrapped(onEmpty = Unwrapped.OnEmpty.USE_NULL)
    val payload: MqttEventOrderPayload
    )
```

## Factory reply is matched by bike type (colour)
`bpa_lab_manufacturing_process/src/main/java/de/thkoeln/inf/bpalab/demofactory/bpalabmanufacturing/mqtt/subscriber/FtfactorySubOrder.java` lines 68-96

```java
	public void initTypeCorrelationValue(String type, String processOrderReference) {
		orderShippedMessage.setReplyMessageCorrelationValue(type);
		this.ordered = true;
		this.type = type;
        this.processOrderReference = processOrderReference;
	}

	@Override
	public void messageArrived(String topic, MqttMessage message) throws Exception {
// 		Sample Topic: baplab/ftfactory/f/i/order
//		PayLoad(JSON):
/*		{"ts":"2023-06-22T12:12:12.123", "state":"SHIPPED", "type":"RED"}
*/
		ObjectMapper om = new ObjectMapper();
		FtfactorySubOrder fH = null;
		try {
			log.info(
					"\nmessageArrived>>> [topic: {}, message: {}]",
				      topic,
				      new String(message.getPayload(), StandardCharsets.UTF_8));

			fH = om.readValue(new String(message.getPayload()), FtfactorySubOrder.class);
			if (this.orderShippedMessage != null && fH.type.equals(orderShippedMessage.getReplyMessageCorrelationValue())) {
				log.info("\norderShippedMessage>>> {}", orderShippedMessage.getReplyMessageName());
				if (fH.getState().equals("SHIPPED")) {
					this.copyFtfactoryOrder(fH);
					this.sendOrderShippedMessage();
					clearFtfactoryOrder();
				}
```

## Application tables: no planned values, no delivery date
`sql/initdb.sql` lines 24-68

```sql
create table if not exists bike_instance
(
    serial_number         char(36)     not null
    primary key,
    customer_order_number varchar(255) null,
    shipped               Bit(1)   not null,
    bike_model_id         varchar(255) not null,
    constraint FK4v35au35wmk25thne2tawciyp
    foreign key (bike_model_id) references bike_model (title)
    );

create table if not exists customer_order
(
    customer_order_number varchar(255) not null
    primary key,
    creation_date         varchar(255) null,
    customer_adress       varchar(255) null,
    customer_email        varchar(255) null,
    customer_name         varchar(255) null
    );

create table if not exists customer_order_item
(
    id            bigint auto_increment
    primary key,
    quantity      int          null,
    bike_model_id varchar(255) not null,
    order_id      varchar(255) null,
    constraint FK8vxv2sd234ll98c4qf09lhpn3
    foreign key (order_id) references customer_order (customer_order_number),
    constraint FKig8jyjsep7tc42iscu799b6il
    foreign key (bike_model_id) references bike_model (title)
    );

create table if not exists production_order
(
    production_order_number varchar(255) not null
    primary key,
    customer_order_number   varchar(255) null,
    quantity                int          null,
    bike_model_id           varchar(255) not null,
    constraint FKkjyebbajb353vru4rki08j7av
    foreign key (bike_model_id) references bike_model (title)
    );

```

## Grafana mounts a provision folder
`docker-dataarch.yml` lines 42-54

```yaml
  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    ports:
      - "3008:3000"
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana_dashboards:/var/lib/grafana/dashboards
      - ./provision:/etc/grafana/provisioning
    depends_on:
      - trino
    networks:
      - secondary-storage
```
