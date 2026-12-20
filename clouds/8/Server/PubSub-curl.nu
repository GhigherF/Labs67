# Nushell helpers and Pub/Sub test scenarios for the Server API.
# Load with: source C:\labs67\labs67\clouds\5\1\Server\PubSub-curl.nu
# Loading this file only defines helpers; call a test_* command to send requests.

$env.PUBSUB_URL = "http://localhost:5230"

def api_get [path: string] {
  http get ($env.PUBSUB_URL + $path) --headers {Accept: application/json}
}

def api_post [path: string, body: any] {
  http post ($env.PUBSUB_URL + $path) --content-type application/json $body
}

def api_post_allow_error [path: string, body: any] {
  http post --allow-errors --full ($env.PUBSUB_URL + $path) --content-type application/json $body
}

def api_put [path: string, body: any] {
  http put ($env.PUBSUB_URL + $path) --content-type application/json $body
}

def create_guest [name: string, email: string] {
  api_post "/api/guests" {fullName: $name email: $email}
}

def create_test_booking [] {
  let suffix = (random uuid)
  let guest = (create_guest $"PubSub Test ($suffix)" $"pubsub-($suffix)@example.test")
  let check_in = "2099-12-20"
  let check_out = "2099-12-25"
  let rooms = (api_get "/api/rooms")
  let available_rooms = ($rooms | each {|room|
    let response = (api_get ("/api/check-availability?roomId=" + $room.id + "&checkIn=" + $check_in + "&checkOut=" + $check_out))
    if $response.isAvailable { $room } else { null }
  } | compact)

  if ($available_rooms | is-empty) {
    error make {msg: "No rooms are available for the test dates 2099-12-20 through 2099-12-25."}
  }

  let room = ($available_rooms | first)

  api_post "/api/bookings" {
    guestId: $guest.id
    roomId: $room.id
    checkInDate: "2099-12-20T00:00:00"
    checkOutDate: "2099-12-25T00:00:00"
  }
}

def show_status [] {
  api_get "/api/brokers" | to json --indent 2
  api_get "/api/subscribers" | to json --indent 2
  api_get "/api/events/subscriptions" | to json --indent 2
  api_get "/api/events/deliveries" | to json --indent 2
  api_get "/api/analytics" | to json --indent 2
}

def test_guest_event [] {
  let suffix = (random uuid)
  let guest = (create_guest $"Event Test ($suffix)" $"event-($suffix)@example.test")
  sleep 1sec
  {
    guest: $guest
    deliveries: (api_get "/api/events/deliveries")
    received: (api_get "/api/events/received")
  }
}

def test_booking_cancellation [] {
  let created = (create_test_booking)
  let booking_id = $created.booking.id
  let cancelled = (api_post ("/api/bookings/" + $booking_id + "/cancel") {reason: "Pub/Sub cancellation test"})
  sleep 1sec
  {
    booking: $created.booking
    cancellation: $cancelled
    deliveries: (api_get "/api/events/deliveries")
    booking_states: (api_get "/api/business/booking-states")
  }
}

def test_payment_failure [] {
  let created = (create_test_booking)
  let booking_id = $created.booking.id
  let amount = $created.booking.totalPrice
  let payment = (api_post_allow_error ("/api/bookings/" + $booking_id + "/pay") {amount: $amount})
  let cancellation = (api_post ("/api/bookings/" + $booking_id + "/cancel") {reason: "Cleanup after injected payment failure"})
  {
    expected_payment_error: $payment
    cleanup_cancellation: $cancellation
  }
}

def set_subscriber_availability [name: string, available: bool] {
  api_put ("/api/subscribers/" + $name + "/availability") {available: $available}
}

def test_subscriber_retry [] {
  api_post "/api/subscribers/Logger/fail-next" {attempts: 2}
  let suffix = (random uuid)
  let guest = (create_guest $"Retry Test ($suffix)" $"retry-($suffix)@example.test")
  sleep 11sec
  {
    guest: $guest
    deliveries: (api_get "/api/events/deliveries")
  }
}

def test_subscriber_unavailable [] {
  let disabled = (set_subscriber_availability "NotificationService" false)
  let suffix = (random uuid)
  let guest = (create_guest $"Unavailable Subscriber Test ($suffix)" $"unavailable-($suffix)@example.test")
  sleep 11sec
  let deliveries = (api_get "/api/events/deliveries")
  let restored = (set_subscriber_availability "NotificationService" true)
  {
    disabled: $disabled
    guest: $guest
    deliveries: $deliveries
    restored: $restored
  }
}

def set_broker_availability [broker_id: string, available: bool] {
  api_post ("/api/brokers/" + $broker_id + "/availability") {available: $available}
}

def test_broker_failover [] {
  let disabled = (set_broker_availability "broker-1" false)
  let suffix = (random uuid)
  let guest = (create_guest $"Failover Test ($suffix)" $"failover-($suffix)@example.test")
  sleep 1sec
  let deliveries = (api_get "/api/events/deliveries")
  let restored = (set_broker_availability "broker-1" true)
  {
    disabled: $disabled
    guest: $guest
    deliveries: $deliveries
    restored: $restored
    brokers: (api_get "/api/brokers")
  }
}
