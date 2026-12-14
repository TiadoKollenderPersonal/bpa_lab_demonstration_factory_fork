# Evidence: Data architecture tests (14 Dec 2026)

Proof for the statements in [`../team-update.md`](../team-update.md). All data is synthetic test data.
Local stack built from `main` @ `0d8c094` with the FakeFactory, three test orders. Not tested with the real factory.

| Folder | Content |
|---|---|
| `00_environment/` | versions, commit, running containers |
| `01_inputs/` | test messages and order data sent into the system |
| `02_outputs/` | answers from Camunda, MongoDB and Trino (the proof) |
| `03_screenshots/` | screenshots of the running tools |
| `04_code/` | code excerpts and queries behind the findings |

## Test results
| No. | Question | Result | Proof |
|---|---|---|---|
| T0 | Does the stack start from the clone? | **Not on the first try.** Camunda starts before MySQL is ready, so dependent apps do not start. A second `up -d` works. | `02_outputs/T0_first_start_failure.txt` |
| T1 | Does one order get from Camunda through MQTT and MongoDB to Trino? | **Only the way back.** The factory reply is in MongoDB and Trino. The order sent to the factory (`f/o/order`) is not stored. | `02_outputs/T1_reference_in_mongodb.txt`, `02_outputs/T6_topics.txt` |
| T2 | Is a faulty factory message lost? | **Yes.** One unknown extra field, or cut-off JSON, and the message is stored nowhere, not even as raw data. | `02_outputs/T2_faulty_messages.txt` |
| T3 | Can Trino query source time and receive time? | **Yes, through the raw collection** (`json_extract_scalar(payload,'$.ts')`). The typed tables hold only the receive time. | `02_outputs/T3_times_in_trino.txt` |
| T4 | Two identical blue bikes are produced at the same time: what happens? | **The second order gets stuck with an incident.** The factory is busy, the worker throws `factoryOrderOtherError`, the process only catches `factoryOrderError`. Separately: a reply naming production order 00000002-1 completed 00000001-1, so the reference in the reply is ignored and only the colour is matched. | `02_outputs/T4_correlation.txt`, `02_outputs/T4_incident.txt` |
| T5 | Can order, production and bike be linked in SQL? | **Order to production order: yes. Bike to production order: no.** The event log query from `main` misses manufacturing completely (0 of 19 elements); a proposed query includes it (61 rows instead of 40). | `02_outputs/T5_*`, `04_code/eventlog_query_proposed.sql` |
| T6 | Is a new sensor topic stored? | **No**, only subscribed topics. | `02_outputs/T6_topics.txt` |
| T7 | Is a new MySQL table visible in Trino without configuration? | **Yes**, created directly in MySQL (test table removed again). | `02_outputs/T7_new_mysql_table.txt` |
| T8 | Orders per day and lead time for the dashboard? | Orders: yes. Lead time: the query works (2 of 3 orders shipped; the value includes waiting for manual clicks during testing). | `02_outputs/T8_kpi_orders.csv`, `04_code/kpi_examples.sql` |
| T9 | When was an order shipped? | The end of the step `ServShipBikeInstances` in the Camunda tables (UTC). Both test orders completed. A delivery address more than 6,000 km away fails with `Bad Request`, code 2004. | `02_outputs/T9_shipped_at.csv` |

Note: `mqtteventvgr` and `mqtteventldr` can only be queried in Trino after their first message.

Screenshots: `01` stuck second order (incident), `02` instance with the other order's reference, `03` Operate overview, `04` Tasklist, `05`/`05b` FakeFactory, `06` Trino.
Helpers to repeat the tests: `camunda.sh` and `run_order.sh` (they use the local default demo login from the repository configuration).

Reading T4 correctly: order 2 never reached the factory, it failed while sending. So T4 does **not** show that two orders at the factory get swapped. It shows two separate things: a second order cannot wait, and the reply is not checked against the order it names.
