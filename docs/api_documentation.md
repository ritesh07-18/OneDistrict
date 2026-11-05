# OneDistrict - API Documentation

OneDistrict connects directly to Supabase PostgreSQL endpoints with Row Level Security (RLS) policies.

## Primary Supabase Tables

### 1. `service_bookings`
- **Fields:** `id`, `booking_reference`, `customer_id`, `service_id`, `address` (JSONB), `preferred_date`, `preferred_time`, `status`, `price_snapshot`, `payment_status`, `professional_id`, `customer_photos`, `admin_notes`.
- **Status Enum:** `awaiting_approval`, `approved`, `professional_assigned`, `in_progress`, `quotation_submitted`, `completed`, `cancelled`, `rejected`.

### 2. `service_categories`
- **Fields:** `id`, `name`, `illustration_url`, `description`, `keywords`, `sort_order`, `is_enabled`.

### 3. `services`
- **Fields:** `id`, `category_id`, `name`, `starting_price`, `pricing_type`, `unit_label`, `duration`, `is_enabled`.

### 4. `user_analytics_events`
- **Fields:** `id`, `session_id`, `event_name`, `screen_name`, `category_name`, `service_name`, `element_id`, `x_ratio`, `y_ratio`, `value`, `timestamp`.

### 5. `account_deletion_requests`
- **Fields:** `id`, `request_id`, `user_id`, `user_email`, `status`, `created_at`.
