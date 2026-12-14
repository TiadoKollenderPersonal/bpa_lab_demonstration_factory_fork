# Usage: bash run_order.sh  (from evidence/) - starts one order and completes "choose Bikes" via the Camunda REST API
A="-s -u demo:demo -H Content-Type:application/json"   # local demo user from configuration/application-h2.yaml
curl $A -X POST localhost:8080/v2/process-instances -d '{"processDefinitionId":"BPALabBikeFactoryOrderManagement"}'; echo
