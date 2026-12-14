-- Orders per day and product, with end-to-end time once the shipment process has ended (tested 14 Dec 2026).
WITH v AS (
    SELECT process_instance_key, TRIM(BOTH '"' FROM var_value) AS order_number
    FROM mysql.camunda_secondary."variable" WHERE var_name = 'orderNumber'
),
times AS (
    SELECT v.order_number,
        min(p.start_date) AS ordered_at,
        max(CASE WHEN p.process_definition_id = 'BPALabBikeFactoryShipment' THEN p.end_date END) AS shipped_at
    FROM mysql.camunda_secondary.process_instance p
    JOIN v ON v.process_instance_key = p.process_instance_key
    GROUP BY v.order_number
)
SELECT CAST(t.ordered_at AS DATE) AS day, i.bike_model_id AS product, m.color,
    count(*) AS orders, count(t.shipped_at) AS shipped,
    avg(date_diff('second', t.ordered_at, t.shipped_at)) AS avg_lead_time_seconds
FROM times t
JOIN mysql.bpa_lab_demonstration_factory.customer_order_item i ON i.order_id = t.order_number
JOIN mysql.bpa_lab_demonstration_factory.bike_model m ON m.title = i.bike_model_id
GROUP BY 1, 2, 3
