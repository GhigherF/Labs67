$env.SERVER = "http://localhost:5230"

def curl_get [url: string] {
  http get $url --headers {Accept: application/json}
}

def curl_post [url: string, body: any] {
  http post $url --content-type application/json $body
}

def jprint [value: any] {
  $value | to json --pretty
}

def step [msg: string] {
  echo ""
  echo "=== $msg ==="
  echo ""
}

step "INITIAL STATE"
curl_get ($env.SERVER + "/api/brokers") | jprint
curl_get ($env.SERVER + "/api/subscribers") | jprint
curl_get ($env.SERVER + "/api/events/subscriptions") | jprint
curl_get ($env.SERVER + "/api/events/deliveries") | jprint
curl_get ($env.SERVER + "/api/analytics") | jprint

step "CREATE GUEST 1 -> GuestCreated"
curl_post ($env.SERVER + "/api/guests") {fullName: "Test Guest 1" email: "guest1@test.com"} | jprint

step "CREATE GUEST 2 -> GuestCreated"
curl_post ($env.SERVER + "/api/guests") {fullName: "Test Guest 2" email: "guest2@test.com"} | jprint

step "GET ROOMS AND GUESTS FOR BOOKING"
curl_get ($env.SERVER + "/api/rooms") | jprint
curl_get ($env.SERVER + "/api/guests") | jprint

step "CREATE BOOKING -> BookingCreated + RoomReserved"
$guest_id = "22222222-2222-2222-2222-222222222222"
$room_id = "a1b2c3d4-0001-4000-8000-000000000101"
curl_post ($env.SERVER + "/api/bookings") {guestId: $guest_id roomId: $room_id checkInDate: "2026-12-20T00:00:00" checkOutDate: "2026-12-25T00:00:00"} | jprint

step "CHECK DELIVERIES AFTER BOOKING"
curl_get ($env.SERVER + "/api/events/deliveries") | jprint
curl_get ($env.SERVER + "/api/events/received") | jprint
curl_get ($env.SERVER + "/api/analytics") | jprint
curl_get ($env.SERVER + "/api/business/booking-states") | jprint
curl_get ($env.SERVER + "/api/business/reserved-rooms") | jprint

step "PAY BOOKING -> PaymentCompleted"
$booking_id = "733d8865-55a6-4cb8-83af-cd716bd6634b"
curl_post ($env.SERVER + "/api/bookings/" + $booking_id + "/pay") {amount: 7000.0} | jprint

step "CHECK DELIVERIES AFTER PAYMENT"
curl_get ($env.SERVER + "/api/events/deliveries") | jprint
curl_get ($env.SERVER + "/api/analytics") | jprint

step "CANCEL BOOKING -> BookingCancelled"
$booking_id2 = "b7ea8b82-1df1-43b6-8d81-bb7246aa83cb"
curl_post ($env.SERVER + "/api/bookings/" + $booking_id2 + "/cancel") {reason: "Test cancellation"} | jprint

step "CHECK DELIVERIES AFTER CANCELLATION"
curl_get ($env.SERVER + "/api/events/deliveries") | jprint
curl_get ($env.SERVER + "/api/events/received") | jprint
curl_get ($env.SERVER + "/api/analytics") | jprint
curl_get ($env.SERVER + "/api/business/booking-states") | jprint

step "TEST SUBSCRIBER FAILURE (Logger retry)"
curl_post ($env.SERVER + "/api/subscribers/Logger/fail-next") {attempts: 2} | jprint
curl_post ($env.SERVER + "/api/guests") {fullName: "Retry Test" email: "retry@test.com"} | jprint
curl_get ($env.SERVER + "/api/events/deliveries") | jprint

step "TEST PERMANENT SUBSCRIBER FAILURE (PARTIAL)"
curl_post ($env.SERVER + "/api/subscribers/NotificationService/availability") {available: false} | jprint
curl_post ($env.SERVER + "/api/guests") {fullName: "Perm Fail Test" email: "permfail@test.com"} | jprint
curl_get ($env.SERVER + "/api/events/deliveries") | jprint
curl_post ($env.SERVER + "/api/subscribers/NotificationService/availability") {available: true} | jprint

step "TEST BROKER FAILOVER"
curl_get ($env.SERVER + "/api/brokers") | jprint
curl_post ($env.SERVER + "/api/brokers/broker-1/availability") {available: false} | jprint
curl_get ($env.SERVER + "/api/brokers") | jprint
curl_post ($env.SERVER + "/api/guests") {fullName: "Failover Test" email: "failover@test.com"} | jprint
curl_get ($env.SERVER + "/api/events/deliveries") | jprint
curl_post ($env.SERVER + "/api/brokers/broker-1/availability") {available: true} | jprint
curl_get ($env.SERVER + "/api/brokers") | jprint

step "TEST RUNTIME SUBSCRIBER"
curl_post ($env.SERVER + "/api/subscribers") {name: "RuntimeAudit" eventTypes: ["BookingCreated" "PaymentCompleted"]} | jprint
curl_get ($env.SERVER + "/api/subscribers") | jprint
curl_post ($env.SERVER + "/api/guests") {fullName: "Runtime Sub Test" email: "runtime@test.com"} | jprint
curl_get ($env.SERVER + "/api/events/received") | jprint

step "FINAL STATE"
curl_get ($env.SERVER + "/api/events/deliveries") | jprint
curl_get ($env.SERVER + "/api/events/received") | jprint
curl_get ($env.SERVER + "/api/analytics") | jprint
curl_get ($env.SERVER + "/api/business/booking-states") | jprint
curl_get ($env.SERVER + "/api/notifications") | jprint