```

docker compose -p lab8 up -d --build --remove-orphans
docker compose ps
docker compose logs --tail=100 hotel-api

curl.exe http://localhost:8080/
curl.exe http://localhost:8080/api/config
curl.exe http://localhost:8080/api/rooms
curl.exe http://localhost:8080/api/guests
curl.exe http://localhost:8080/api/bookings
curl.exe http://localhost:8080/api/database/status

curl.exe http://localhost:8080/api/nodes
curl.exe http://localhost:8080/api/nodes/leader
curl.exe -i -X POST http://localhost:8080/api/nodes/elect
curl.exe -i -X POST http://localhost:8080/api/nodes/5/heartbeat

curl.exe http://localhost:8080/api/brokers
curl.exe http://localhost:8080/api/subscribers
curl.exe http://localhost:8080/api/events/subscriptions
curl.exe http://localhost:8080/api/events/received
curl.exe http://localhost:8080/api/events/deliveries
curl.exe http://localhost:8080/api/analytics
curl.exe http://localhost:8080/api/business/booking-states
curl.exe http://localhost:8080/api/business/reserved-rooms
curl.exe http://localhost:8080/api/notifications

docker compose -p lab8 stop hotel-nodes
docker compose -p lab8 ps hotel-nodes
curl.exe -i --fail-with-body --max-time 15 http://localhost:8080/api/nodes
docker compose -p lab8 start hotel-nodes
curl.exe http://localhost:8080/api/nodes


docker compose -p lab8 stop hotel-brokers
docker compose -p lab8 ps hotel-brokers
curl.exe -i --fail-with-body --max-time 15 http://localhost:8080/api/brokers
docker compose -p lab8 start hotel-brokers
curl.exe http://localhost:8080/api/brokers


docker compose -p lab8 stop hotel-api
curl.exe -i --max-time 10 http://localhost:8080/
docker compose -p lab8 start hotel-api
Start-Sleep -Seconds 2
curl.exe http://localhost:8080/

docker compose -p lab8 logs --tail=100 hotel-api
docker compose -p lab8 logs --tail=100 hotel-nodes
docker compose -p lab8 logs --tail=100 hotel-brokers
```
