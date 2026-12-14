# Data architecture team: update for the status meeting, 15 Dec 2026

Facts come from a local test run on 14 Dec 2026 (`main` @ `0d8c094`, FakeFactory, not the real factory). Proof: [`evidence/`](evidence/README.md).

## Diagrams: before and after

BEFORE is the state we tested on 14 December. AFTER is the target state if all open Jira tickets are done; it is not built yet.

![Before: current state](diagrams/BPA_before.svg)

![After: target state](diagrams/BPA_after.svg)

PDF: [before](diagrams/BPA_before.pdf), [after](diagrams/BPA_after.pdf). Editable source (Excalidraw): [BPA_before_after.excalidraw](diagrams/BPA_before_after.excalidraw)

## 1. Decisions

| Status | Decision |
|---|---|
| Decided (10 Nov) | We work on our own branches and open pull requests against `main`. |
| Decided (10 Nov) | We model the current and the target data, and other teams should get a stable interface instead of depending on raw columns. |
| Decided (14 Dec) | Our work is tracked as BLI-92 to BLI-95 under BLI-28; older tickets of ours were replaced. |
| Agreed with the dashboard team (14 Dec) | We add planning tables in MySQL (`model_plan`, `target_output`, `lab_session`). `min_stock` counts component kits. For `model_plan`, the newest `valid_from` on or before the order date applies. The team delivers the values as CSV after its test runs. |
| Decided (14 Dec) | Not planned for now: matching factory replies by order reference (first find out whether the real factory sends it back), tracking station steps, Grafana provisioning (dashboard team). |
| Proposal, to be confirmed | Trino stays the access layer. |
| Proposal, to be confirmed (BLI-83) | Do not store event logs twice: compute them through Trino from the Camunda tables. Only IoT events get their own table. Check first how long Camunda keeps history. |

## 2. What we implement independently of the other teams

| Ticket | Owner | Task | Done when | Depends on others? |
|---|---|---|---|---|
| BLI-92 | Süleyman | Fix blockers found in the test run | a second order no longer ends in an incident and one `up -d` starts the whole stack | no |
| BLI-93 | Süleyman | Keep MQTT messages complete and time fields usable in Trino | a faulty message is still stored; source and receive time can be queried without parsing JSON by hand | no |
| BLI-94 | Süleyman | Document the data model and link order, production and bike | the model is documented and a query returns order, production order and bike for a test order | no |
| BLI-95 | Süleyman | Agreed Trino queries for dashboard and process mining | both queries run on the local stack and are handed over | yes: final KPI specification (BLI-44) |
| BLI-83 | Tiado | Decide where to store event logs | to be defined | no |

## 3. What the other teams need from us

| Team | Need | Where we stand |
|---|---|---|
| Dashboard (BLI-39, 44, 51) | Orders plan/actual per day, week, month; by product and colour | Actual: works. Plan: needs the planning tables. |
| Dashboard | Lead time, on-time delivery, backlog | Actual lead time: works from the Camunda tables. Targets: need the planning tables. |
| Dashboard | Availability, disruptions, downtime by station and reason, MTTR, MTBF | Only `station`, `code`, `active`. Meaning of `code` and a reason are missing. |
| Dashboard | Scrap rate, orders per operating hour, revenue | No scrap field. Operating hours and sales price come with `lab_session` and `model_plan`. |
| Dashboard (BLI-49, 42) | Table with planned values; data catalogue | Tables not created yet. Catalogue: columns and variables exported (`evidence/02_outputs/`), descriptions missing. |
| Process mining (BLI-76, 82) | Activity and instance IDs, separate production runs, a time filter that does not cut histories | Query proposal tested: `evidence/04_code/eventlog_query_proposed.sql` (quantity above 1 not tested). |
| Process mining (BLI-31, 32, 84) | Objects and IDs for OCEL, including bike to production order | That link does not exist yet (BLI-94). |
| Process mining / IoT (BLI-26, 34) | IoT data in the architecture, live analysis | Subscribed topics reach Trino. A new topic needs code. Sensor messages carry no order ID. |
| IoT (BLI-87, 88, 90) | Event table, sensor source time, maintenance start and end | A new MySQL table is visible in Trino without configuration. Source time is only in `mqttEventRaw`. |

Still open even after all current tickets: the factory reply is matched by colour only; the meaning of the station `code` is undefined; outgoing orders and stock messages are not stored; there is no shipping date column; scrap and disruption reason have no data source; loading the dashboards automatically has no ticket.

## 4. New data model (draft)

Starts from the live MySQL schema (9 tables, 8 foreign keys). Relationship labels show the status. Personal data columns of `customer_order` are omitted.

```mermaid
erDiagram
    BIKE_MODEL ||..o{ BIKE_COMPONENT : "existing"
    BIKE_MODEL ||..o{ BIKE_INSTANCE : "existing"
    BIKE_MODEL ||..o{ PRODUCTION_ORDER : "existing"
    BIKE_MODEL ||..o{ CUSTOMER_ORDER_ITEM : "existing"
    CUSTOMER_ORDER o|..o{ CUSTOMER_ORDER_ITEM : "existing"
    BIKE_COMPONENT ||..o{ PURCHASE_ORDER : "existing"
    BIKE_COMPONENT ||--o{ VENDOR_BIKE_COMPONENT : "existing"
    VENDOR ||--o{ VENDOR_BIKE_COMPONENT : "existing"

    CUSTOMER_ORDER o|..o{ BIKE_INSTANCE : "PROPOSED FK (BLI-94)"
    CUSTOMER_ORDER o|..o{ PRODUCTION_ORDER : "PROPOSED FK (BLI-94)"
    PRODUCTION_ORDER o|..o{ PURCHASE_ORDER : "PROPOSED FK (BLI-94)"
    PRODUCTION_ORDER o|..o{ BIKE_INSTANCE : "PROPOSED new column (BLI-94)"

    BIKE_MODEL ||--o{ MODEL_PLAN : "NEW"
    BIKE_MODEL ||--o{ TARGET_OUTPUT : "NEW"

    BIKE_INSTANCE {
        char36 serial_number PK
        varchar bike_model_id FK
        varchar customer_order_number "no FK today"
        varchar production_order_number "PROPOSED new column"
        bit shipped
    }
    CUSTOMER_ORDER {
        varchar customer_order_number PK
        varchar creation_date "text, date only"
    }
    CUSTOMER_ORDER_ITEM {
        bigint id PK
        varchar order_id FK
        varchar bike_model_id FK
        int quantity
    }
    PRODUCTION_ORDER {
        varchar production_order_number PK
        varchar customer_order_number "no FK today"
        varchar bike_model_id FK
        int quantity
    }
    PURCHASE_ORDER {
        bigint id PK
        varchar production_order_number "no FK today"
        varchar bike_component_id FK
        varchar vendor_name
        int quantity
    }
    BIKE_MODEL {
        varchar title PK
        varchar color
        double weight
    }
    BIKE_COMPONENT {
        varchar title PK
        varchar bike_model_id FK
        varchar color
        int quantity "stock in kits"
    }
    VENDOR {
        varchar vendor_name PK
        varchar vendor_contact
    }
    VENDOR_BIKE_COMPONENT {
        varchar vendor_name PK
        varchar bikecomponent_title PK
        double price "purchase price"
    }
    MODEL_PLAN {
        varchar bike_model_id PK
        date valid_from PK
        decimal sales_price "EUR"
        int min_stock "component kits"
        int target_lead_time_minutes
    }
    TARGET_OUTPUT {
        tinyint weekday PK "1 = Monday"
        varchar bike_model_id PK
        date valid_from PK
        int planned_quantity
    }
    LAB_SESSION {
        tinyint weekday PK "1 = Monday"
        time start_time PK "local time"
        time end_time
        date valid_from PK
    }
    IOT_EVENT {
        bigint id PK
        varchar equipment
        varchar event_type
        datetime source_ts
        datetime received_at
        varchar trigger_status
        bigint process_instance_key
    }
```

Notes:
- `model_plan` is agreed. The weekly layout of `target_output` and `lab_session` is a change proposed by the dashboard team; our reply is still pending. Primary keys of the new tables are our suggestion.
- `IOT_EVENT` belongs to the IoT team (BLI-87). Name and columns are our suggestion.
- Before adding the proposed foreign keys, check that the process apps do not write empty strings or orders that do not exist yet.
- Camunda stores times in UTC; `lab_session` times are meant as local time (to be confirmed), so queries have to convert.
- MongoDB collections stay as they are. BLI-93 changes how messages are stored (raw first), not the model of the sources.
- Camunda history (`camunda_secondary`) is read only; we do not change its schema.
