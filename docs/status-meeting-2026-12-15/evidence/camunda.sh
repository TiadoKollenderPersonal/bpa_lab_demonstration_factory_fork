# source this file. Local demo user from configuration/application-h2.yaml.
cam(){ curl -s -u demo:demo -H 'Content-Type: application/json' -X POST "localhost:8080/v2/$1" -d "$2"; }
tasks(){ cam user-tasks/search '{"filter":{"state":"CREATED"},"page":{"limit":50}}' | node -e 'for(const t of JSON.parse(require("fs").readFileSync(0)).items)console.log(t.userTaskKey,t.elementId,t.processDefinitionId,t.processInstanceKey)'; }
done_task(){ cam "user-tasks/$1/completion" "${2:-{\}}"; }
