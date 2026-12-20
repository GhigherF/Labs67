```

kubectl config current-context
kubectl cluster-info
kubectl get nodes -o wide

kubectl apply -f configmap.yaml
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml

kubectl rollout status deployment/hotel-server-deployment --timeout=120s
kubectl rollout status deployment/hotel-nodes-deployment --timeout=120s
kubectl rollout status deployment/hotel-brokers-deployment --timeout=120s
kubectl get deployments,pods,services -o wide

kubectl describe deployment hotel-server-deployment
kubectl describe service hotel-server-service
kubectl get pods --show-labels
kubectl logs deployment/hotel-server-deployment --tail=100

kubectl get pods --show-labels
kubectl get service hotel-server-service -o wide
kubectl describe service hotel-server-service
kubectl get endpointslice -l kubernetes.io/service-name=hotel-server-service -o wide

kubectl port-forward service/hotel-server-service 8081:80

curl.exe http://localhost:8081/
curl.exe http://localhost:8081/api/rooms
curl.exe http://localhost:8081/api/guests
curl.exe http://localhost:8081/api/bookings
curl.exe http://localhost:8081/api/database/status

curl.exe http://localhost:8081/api/nodes
curl.exe http://localhost:8081/api/nodes/leader
curl.exe -i -X POST http://localhost:8081/api/nodes/elect
curl.exe -i -X POST http://localhost:8081/api/nodes/5/heartbeat
curl.exe http://localhost:8081/api/brokers
curl.exe http://localhost:8081/api/subscribers
curl.exe http://localhost:8081/api/events/subscriptions
curl.exe http://localhost:8081/api/events/received
curl.exe http://localhost:8081/api/events/deliveries
curl.exe http://localhost:8081/api/analytics
curl.exe http://localhost:8081/api/business/booking-states
curl.exe http://localhost:8081/api/business/reserved-rooms
curl.exe http://localhost:8081/api/notifications

curl.exe <http://localhost:8081/api/bookings>
curl.exe <http://localhost:8081/api/events/received>

```

kubectl scale deployment/hotel-server-deployment --replicas=3
kubectl rollout status deployment/hotel-server-deployment --timeout=120s
kubectl get pods -l app=hotel-server -o wide

kubectl scale deployment/hotel-server-deployment --replicas=1
kubectl rollout status deployment/hotel-server-deployment --timeout=120s
kubectl get pods -l app=hotel-server -o wide

```

kubectl get pods -l app=hotel-server -o wide
kubectl delete pod "hotel-server-deployment-69685c4b5-lpgnj"
kubectl get pods -l app=hotel-server -w

kubectl get configmap hotel-server-config -o yaml
kubectl exec deployment/hotel-server-deployment -- printenv HOTEL_APP_NAME

```
