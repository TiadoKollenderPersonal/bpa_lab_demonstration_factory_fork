WITH variable AS (
    SELECT DISTINCT
        process_instance_key,
        TRIM(BOTH '"' FROM CAST(var_value AS VARCHAR)) AS orderNumber
    FROM mysql.camunda_secondary."variable" AS v
    WHERE v."var_name" = 'orderNumber'
),
order_products AS (
    SELECT
        coi.order_id,
        array_join(array_agg(CAST(coi.quantity AS VARCHAR) || 'x ' || coi.bike_model_id), ', ') AS products
    FROM mysql.bpa_lab_demonstration_factory.customer_order_item AS coi
    GROUP BY coi.order_id
)
SELECT
    variable.orderNumber AS case_id,
    flownode.flow_node_id AS activity,
    flownode.start_date AS start_timestamp,
    flownode.end_date AS end_timestamp,
    flownode.state AS activity_state,
    flownode.incident_key AS incident_occured,
    orders.customer_name,
    order_products.products
FROM mysql.camunda_secondary."flow_node_instance" AS flownode
LEFT JOIN variable
    ON flownode.process_instance_key = variable.process_instance_key
LEFT JOIN mysql.bpa_lab_demonstration_factory.customer_order AS orders
    ON variable.orderNumber = orders.customer_order_number
LEFT JOIN order_products
    ON orders.customer_order_number = order_products.order_id
WHERE flownode.type NOT IN ('EXCLUSIVE_GATEWAY', 'RECEIVE_TASK')
    AND variable.orderNumber IS NOT NULL
    AND flownode.flow_node_id IS NOT NULL
    AND flownode.start_date IS NOT NULL
    AND flownode.end_date IS NOT NULL
    AND flownode.start_date BETWEEN TIMESTAMP '2026-01-01 00:00:00' AND TIMESTAMP '2027-01-01 00:00:00'
ORDER BY flownode.start_date
