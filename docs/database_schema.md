# OneDistrict - Database Schema

```sql
-- Service Categories
CREATE TABLE service_categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  illustration_url TEXT,
  description TEXT,
  keywords TEXT[],
  sort_order INT DEFAULT 0,
  is_enabled BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Services / Sub-Services
CREATE TABLE services (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  category_id UUID REFERENCES service_categories(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  starting_price NUMERIC(10,2) NOT NULL,
  pricing_type TEXT DEFAULT 'starting',
  unit_label TEXT DEFAULT 'per visit',
  duration TEXT DEFAULT '45 mins',
  is_enabled BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Service Bookings
CREATE TABLE service_bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_reference TEXT UNIQUE,
  customer_id UUID REFERENCES auth.users(id),
  service_id UUID REFERENCES services(id),
  address JSONB,
  preferred_date DATE,
  preferred_time TEXT,
  customer_description TEXT,
  status TEXT DEFAULT 'awaiting_approval',
  price_snapshot NUMERIC(10,2),
  procurement_choice TEXT,
  payment_status TEXT DEFAULT 'verified',
  professional_id UUID,
  customer_photos TEXT[],
  admin_notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Account Deletion Requests
CREATE TABLE account_deletion_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id TEXT NOT NULL UNIQUE,
  user_id UUID REFERENCES auth.users(id),
  user_email TEXT NOT NULL,
  status TEXT DEFAULT 'Submitted',
  created_at TIMESTAMPTZ DEFAULT now()
);

-- User Analytics Events
CREATE TABLE user_analytics_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id TEXT NOT NULL,
  event_name TEXT NOT NULL,
  screen_name TEXT NOT NULL,
  category_name TEXT,
  service_name TEXT,
  element_id TEXT,
  x_ratio NUMERIC(5,3),
  y_ratio NUMERIC(5,3),
  value NUMERIC(10,2),
  timestamp TIMESTAMPTZ DEFAULT now()
);
```
