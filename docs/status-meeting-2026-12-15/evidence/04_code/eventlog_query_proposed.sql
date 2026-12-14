-- Proposal (tested on the local stack 14 Dec 2026, not in the repo).
-- Changes to main: (1) manufacturing instances get their order via productionOrderNumber,
-- (2) process_instance_key, activity instance id and production_run as columns, (3) open activities and incidents stay visible,
-- (4) the time filter selects whole cases, so no history is cut. $__timeFrom()/$__timeTo() are Grafana macros.
WITH v AS (
    SELECT process_instance_key,
        max(CASE WHEN var_name = 'orderNumber' THEN TRIM(BOTH '"' FROM var_value) END) AS order_number,
        max(CASE WHEN var_name = 'productionOrderNumber' THEN TRIM(BOTH '"' FROM var_value) END) AS production_order_number,
        max(CASE WHEN var_name = 'manufactureOrderCorrelation' THEN TRIM(BOTH '"' FROM var_value) END) AS production_run
    FROM mysql.camunda_secondary."variable"
    GROUP BY process_instance_key
),
products AS (
    SELECT order_id, array_join(array_agg(CAST(quantity AS VARCHAR) || 'x ' || bike_model_id), ', ') AS products
    FROM mysql.bpa_lab_demonstration_factory.customer_order_item
    GROUP BY order_id
),
events AS (
SELECT
    COALESCE(v.order_number, po.customer_order_number) AS case_id,
    f.process_definition_id AS process,
    f.process_instance_key AS process_id,
    f.flow_node_instance_key AS activity_instance_id,
    v.production_order_number,
    v.production_run,
    f.flow_node_id AS activity,
    f.start_date AS start_timestamp,
    f.end_date AS end_timestamp,
    f.state AS activity_state,
    f.incident_key,
    p.products
FROM mysql.camunda_secondary.flow_node_instance f
JOIN v ON v.process_instance_key = f.process_instance_key
LEFT JOIN mysql.bpa_lab_demonstration_factory.production_order po
    ON po.production_order_number = v.production_order_number
LEFT JOIN products p ON p.order_id = COALESCE(v.order_number, po.customer_order_number)
WHERE (f.type NOT IN ('EXCLUSIVE_GATEWAY', 'RECEIVE_TASK') OR f.flow_node_id = 'MsgRecMqttOrderShipped')  -- factory time
    AND COALESCE(v.order_number, po.customer_order_number) IS NOT NULL
)
SELECT *
FROM events
WHERE case_id IN (
    SELECT case_id FROM events GROUP BY case_id
    HAVING min(start_timestamp) BETWEEN $__timeFrom() AND $__timeTo()
)
ORDER BY case_id, start_timestamp
