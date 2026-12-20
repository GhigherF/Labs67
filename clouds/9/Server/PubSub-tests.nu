# Pub/Sub Testing Script for Nushell (correct syntax)
# Usage: source PubSub-tests.nu  (then run individual commands)
# Or copy-paste individual lines into nushell terminal

$env.SERVER = "http://localhost:5230"

# =============================================================================
# HELPER FUNCTIONS
# =============================================================================

def curl_get [url: string] {
  http get $url --headers {Accept: application/json}
}

def curl_post [url: string, body: any] {
  http post $url --content-type application/json $body
}

def curl_put [url: string, body: any] {
  http put $url --content-type application/json $body
}

def curl_delete [url: string] {
  http delete $url --headers {Accept: application/json}
}

# Pretty print JSON response
def jprint [value: any] {
  $value | to json --pretty
}

# =============================================================================
# 1. HEALTH CHECKS & STATUS
# =============================================================================

# Check broker cluster status
def check_brokers [] {
  curl_get ($env.SERVER + "/api/brokers") | jprint
}

# Check all subscribers (default + runtime)
def check_subscribers [] {
  curl_get ($env.SERVER + "/api/subscribers") | jprint
}

# Check current subscriptions (which subscriber subscribed to what)
def check_subscriptions [] {
  curl_get ($env.SERVER + "/api/events/subscriptions") | jprint
}

# Check all delivery reports
def check_deliveries [] {
  curl_get ($env.SERVER + "/api/events/deliveries") | jprint
}

# Check events received by subscribers
def check_received [] {
  curl_get ($env.SERVER + "/api/events/received") | jprint
}

# Check analytics statistics
def check_analytics [] {
  curl_get ($env.SERVER + "/api/analytics") | jprint
}

# Check business state (booking states, reserved rooms)
def check_business [] {
  curl_get ($env.SERVER + "/api/business/booking-states") | jprint
  curl_get ($env.SERVER + "/api/business/reserved-rooms") | jprint
}

# Check notifications
def check_notifications [] {
  curl_get ($env.SERVER + "/api/notifications") | jprint
}

# =============================================================================
# 2. SUBSCRIBER MANAGEMENT
# =============================================================================

# Register new runtime subscriber
def register_subscriber [name: string, event_types: list<string>] {
  curl_post ($env.SERVER + "/api/subscribers") {
    name: $name
    eventTypes: $event_types
  } | jprint
}

# Toggle subscriber availability (simulate failure/recovery)
def set_subscriber_availability [name: string, available: bool] {
  curl_put ($env.SERVER + "/api/subscribers/" + $name + "/availability") {
    available: $available
  } | jprint
}

# Make subscriber fail next N deliveries (for testing retries)
def fail_next_deliveries [name: string, attempts: int] {
  curl_post ($env.SERVER + "/api/subscribers/" + $name + "/fail-next") {
    attempts: $attempts
  } | jprint
}

# =============================================================================
# 3. BROKER MANAGEMENT (FAILOVER TESTING)
# =============================================================================

# Toggle broker availability
def set_broker_availability [broker_id: string, available: bool] {
  curl_put ($env.SERVER + "/api/brokers/" + $broker_id + "/availability") {
    available: $available
  } | jprint
}

# =============================================================================
# 4. BUSINESS OPERATIONS (TRIGGER EVENTS)
# =============================================================================

# Create guest -> triggers GuestCreated event
def create_guest [full_name: string, email: string = ""] {
  curl_post ($env.SERVER + "/api/guests") {
    fullName: $full_name
    email: $email
  } | jprint
}

# Create booking -> triggers BookingCreated + RoomReserved events
def create_booking [guest_id: string, room_id: string, check_in: string, check_out: string] {
  curl_post ($env.SERVER + "/api/bookings") {
    guestId: $guest_id
    roomId: $room_id
    checkInDate: $check_in
    checkOutDate: $check_out
  } | jprint
}

# Pay booking -> triggers PaymentCompleted event
def pay_booking [booking_id: string, amount: float] {
  curl_post ($env.SERVER + "/api/bookings/" + $booking_id + "/pay") {
    amount: $amount
  } | jprint
}

# Cancel booking -> triggers BookingCancelled event
def cancel_booking [booking_id: string, reason: string = "Cancelled by user"] {
  curl_post ($env.SERVER + "/api/bookings/" + $booking_id + "/cancel") {
    reason: $reason
  } | jprint
}

# Get rooms (to find room IDs)
def get_rooms [] {
  curl_get ($env.SERVER + "/api/rooms") | jprint
}

# Get guests (to find guest IDs)
def get_guests [] {
  curl_get ($env.SERVER + "/api/guests") | jprint
}

# Get bookings
def get_bookings [] {
  curl_get ($env.SERVER + "/api/bookings") | jprint
}

# =============================================================================
# 5. COMPLETE TEST SCENARIOS
# =============================================================================

# SCENARIO 1: Basic Pub/Sub flow
def test_basic_flow [] {
  echo "=== SCENARIO 1: Basic Pub/Sub Flow ==="
  
  echo "1. Check initial state"
  check_subscribers
  check_subscriptions
  
  echo "2. Create guest (triggers GuestCreated)"
  create_guest "Test Guest 1" "test1@example.com"
  
  echo "3. Check delivery report"
  check_deliveries
  
  echo "4. Check received events"
  check_received
  
  echo "5. Check analytics"
  check_analytics
}

# SCENARIO 2: Multiple events from booking
def test_booking_events [] {
  echo "=== SCENARIO 2: Booking Events (BookingCreated + RoomReserved) ==="
  
  echo "1. Get available rooms and guests"
  get_rooms
  get_guests
  
  echo "2. Create booking (replace IDs with actual ones from above)"
  # create_booking "GUEST_ID" "ROOM_ID" "2026-12-20" "2026-12-25"
  
  echo "3. Check deliveries - should show 2 events"
  check_deliveries
  
  echo "4. Check business state"
  check_business
}

# SCENARIO 3: Subscriber failure and retry
def test_subscriber_failure [] {
  echo "=== SCENARIO 3: Subscriber Failure & Retry ==="
  
  echo "1. Make Logger fail next 2 deliveries"
  fail_next_deliveries "Logger" 2
  
  echo "2. Create guest (Logger will fail 2x then succeed on 3rd attempt)"
  create_guest "Retry Test Guest" "retry@example.com"
  
  echo "3. Check delivery report - Logger should show 3 attempts"
  check_deliveries
}

# SCENARIO 4: Permanent subscriber failure
def test_permanent_failure [] {
  echo "=== SCENARIO 4: Permanent Subscriber Failure (PARTIAL delivery) ==="
  
  echo "1. Disable NotificationService"
  set_subscriber_availability "NotificationService" false
  
  echo "2. Create guest"
  create_guest "Permanent Fail Test" "permfail@example.com"
  
  echo "3. Check deliveries - should show PARTIAL status"
  check_deliveries
  
  echo "4. Re-enable NotificationService"
  set_subscriber_availability "NotificationService" true
}

# SCENARIO 5: Broker failover
def test_broker_failover [] {
  echo "=== SCENARIO 5: Broker Failover ==="
  
  echo "1. Check both brokers available"
  check_brokers
  
  echo "2. Disable broker-1"
  set_broker_availability "broker-1" false
  
  echo "3. Create guest - should go through broker-2"
  create_guest "Failover Test" "failover@example.com"
  
  echo "4. Check deliveries - BrokerId should be broker-2"
  check_deliveries
  
  echo "5. Re-enable broker-1"
  set_broker_availability "broker-1" true
  
  echo "6. Verify both available again"
  check_brokers
}

# SCENARIO 6: Runtime subscriber registration
def test_runtime_subscriber [] {
  echo "=== SCENARIO 6: Runtime Subscriber Registration ==="
  
  echo "1. Register new subscriber for BookingCreated + PaymentCompleted"
  register_subscriber "AuditService" ["BookingCreated" "PaymentCompleted"]
  
  echo "2. Verify it appears in subscribers list"
  check_subscribers
  
  echo "3. Create booking to trigger events"
  # create_booking "GUEST_ID" "ROOM_ID" "2026-12-20" "2026-12-25"
  
  echo "4. Check new subscriber received events"
  check_received
}

# SCENARIO 7: Payment flow
def test_payment_flow [] {
  echo "=== SCENARIO 7: Payment Flow (PaymentCompleted event) ==="
  
  echo "1. Get bookings with Created status"
  get_bookings
  
  echo "2. Pay booking (replace ID)"
  # pay_booking "BOOKING_ID" 5000.0
  
  echo "3. Check deliveries for PaymentCompleted"
  check_deliveries
  
  echo "4. Check analytics for PaymentCompleted count"
  check_analytics
}

# SCENARIO 8: Cancellation flow
def test_cancellation_flow [] {
  echo "=== SCENARIO 8: Cancellation Flow (BookingCancelled event) ==="
  
  echo "1. Get bookings"
  get_bookings
  
  echo "2. Cancel booking (replace ID)"
  # cancel_booking "BOOKING_ID" "Test cancellation"
  
  echo "3. Check deliveries for BookingCancelled"
  check_deliveries
  
  echo "4. Check business state - booking should be Cancelled"
  check_business
}

# SCENARIO 9: Comprehensive end-to-end test
def test_full_cycle [] {
  echo "=== SCENARIO 9: Full Cycle Test ==="
  
  echo "Step 1: Initial state"
  check_subscribers
  check_analytics
  
  echo "Step 2: Create guest -> GuestCreated"
  create_guest "Full Cycle Guest" "fullcycle@example.com"
  check_deliveries
  check_analytics
  
  echo "Step 3: Create booking -> BookingCreated + RoomReserved"
  get_rooms
  get_guests
  # create_booking "GUEST_ID" "ROOM_ID" "2026-12-20" "2026-12-25"
  check_deliveries
  check_business
  check_analytics
  
  echo "Step 4: Pay booking -> PaymentCompleted"
  # pay_booking "BOOKING_ID" 10000.0
  check_deliveries
  check_analytics
  
  echo "Step 5: Cancel booking -> BookingCancelled"
  # cancel_booking "BOOKING_ID" "End of test"
  check_deliveries
  check_business
  check_analytics
  
  echo "Step 6: Verify all subscribers received events"
  check_received
}

# =============================================================================
# QUICK COMMANDS (copy-paste ready)
# =============================================================================

# Uncomment and run individual commands:

# check_brokers
# check_subscribers
# check_subscriptions
# check_deliveries
# check_received
# check_analytics
# check_business
# check_notifications

# register_subscriber "MyService" ["BookingCreated" "PaymentCompleted"]
# set_subscriber_availability "NotificationService" false
# set_subscriber_availability "NotificationService" true
# fail_next_deliveries "Logger" 2

# set_broker_availability "broker-1" false
# set_broker_availability "broker-1" true

# get_rooms
# get_guests
# get_bookings

# create_guest "Test User" "test@example.com"
# create_booking "GUEST_ID" "ROOM_ID" "2026-12-20" "2026-12-25"
# pay_booking "BOOKING_ID" 5000.0
# cancel_booking "BOOKING_ID" "Test reason"

# test_basic_flow
# test_booking_events
# test_subscriber_failure
# test_permanent_failure
# test_broker_failover
# test_runtime_subscriber
# test_payment_flow
# test_cancellation_flow
# test_full_cycle