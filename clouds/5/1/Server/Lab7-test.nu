curl http://localhost:5230/api/nodes
curl -X POST http://localhost:5230/api/nodes/elect
curl -X POST "http://localhost:5230/api/nodes/propose?proposerId=5&proposalValue=ConfigurationVersion%3D10"

curl -X POST http://localhost:5230/api/nodes/5/fail
curl -X POST http://localhost:5230/api/nodes/2/heartbeat/5
curl -X POST "http://localhost:5230/api/nodes/propose?proposerId=4&proposalValue=ConfigurationVersion%3D11"

curl -X POST http://localhost:5230/api/nodes/4/fail
curl -X POST http://localhost:5230/api/nodes/2/heartbeat/4
curl -X POST "http://localhost:5230/api/nodes/propose?proposerId=3&proposalValue=ConfigurationVersion%3D12"

curl -X POST http://localhost:5230/api/nodes/3/fail
curl -X POST http://localhost:5230/api/nodes/2/heartbeat/3
curl -X POST "http://localhost:5230/api/nodes/propose?proposerId=2&proposalValue=ConfigurationVersion%3D13"

curl http://localhost:5230/api/nodes
curl http://localhost:5230/api/nodes/leader
curl http://localhost:5230/api/nodes/consensus
curl -X POST http://localhost:5230/api/nodes/message -H "Content-Type: application/json" -d "{\"senderId\":1,\"targetId\":2,\"message\":\"hello\"}"
