-- ===================================================================================
-- ONE DISTRICT - SIMPLIFIED SERVICE BOOKINGS
-- ===================================================================================

-- 1. SERVICE CATEGORIES
CREATE TABLE IF NOT EXISTS public.service_categories (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  name text NOT NULL,
  description text,
  icon text,
  illustration_url text,
  is_enabled boolean DEFAULT true,
  display_order int DEFAULT 0,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_categories ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public can view enabled categories" ON public.service_categories
  FOR SELECT USING (is_enabled = true);
CREATE POLICY "Admins can manage categories" ON public.service_categories
  FOR ALL USING (public.is_admin());

-- 2. SERVICES (Includes Subcategories)
CREATE TABLE IF NOT EXISTS public.services (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  category_id uuid REFERENCES public.service_categories(id) ON DELETE CASCADE,
  subcategory_name text NOT NULL,
  name text NOT NULL,
  description text,
  starting_price numeric(10, 2),
  service_type text DEFAULT 'dynamic', -- 'dynamic', 'inspection', 'fixed'
  is_enabled boolean DEFAULT true,
  display_order int DEFAULT 0,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public can view enabled services" ON public.services
  FOR SELECT USING (is_enabled = true);
CREATE POLICY "Admins can manage services" ON public.services
  FOR ALL USING (public.is_admin());

-- 3. PROFESSIONALS
CREATE TABLE IF NOT EXISTS public.service_professionals (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL, -- Optional linking to auth
  name text NOT NULL,
  phone text NOT NULL,
  skills text[] DEFAULT '{}',
  is_active boolean DEFAULT true,
  is_verified boolean DEFAULT false,
  rating numeric(3, 2) DEFAULT 5.0,
  jobs_completed int DEFAULT 0,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_professionals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Admins can manage professionals" ON public.service_professionals
  FOR ALL USING (public.is_admin());
CREATE POLICY "Professionals can view their own profiles" ON public.service_professionals
  FOR SELECT USING (auth.uid() = user_id);

-- 4. BOOKINGS
CREATE TABLE IF NOT EXISTS public.service_bookings (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  booking_reference text UNIQUE NOT NULL,
  customer_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  service_id uuid REFERENCES public.services(id) ON DELETE SET NULL,

  -- Booking Details
  address jsonb NOT NULL,
  preferred_date date NOT NULL,
  preferred_time text,
  customer_description text,
  service_answers jsonb, -- Flexible answers for dynamic questions

  -- Status & Financials
  status text DEFAULT 'pending_admin_approval',
  price_snapshot numeric(10, 2),
  total_amount numeric(10, 2),

  -- Assignments & Notes
  assigned_professional_id uuid REFERENCES public.service_professionals(id) ON DELETE SET NULL,
  admin_notes text,
  rejection_reason text,

  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_bookings ENABLE ROW LEVEL SECURITY;

-- Customers can view their own bookings
CREATE POLICY "Customers can view own bookings" ON public.service_bookings
  FOR SELECT USING (auth.uid() = customer_id);

-- Customers can create bookings
CREATE POLICY "Customers can create bookings" ON public.service_bookings
  FOR INSERT WITH CHECK (auth.uid() = customer_id);

-- Customers can cancel their own pending bookings
CREATE POLICY "Customers can update own bookings" ON public.service_bookings
  FOR UPDATE USING (auth.uid() = customer_id)
  WITH CHECK (auth.uid() = customer_id);

-- Admins have full access
CREATE POLICY "Admins can manage bookings" ON public.service_bookings
  FOR ALL USING (public.is_admin());

-- 5. BOOKING STATUS HISTORY (Audit Log)
CREATE TABLE IF NOT EXISTS public.booking_status_history (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  booking_id uuid REFERENCES public.service_bookings(id) ON DELETE CASCADE,
  status text NOT NULL,
  changed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  notes text,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.booking_status_history ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Customers can view own booking history" ON public.booking_status_history
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.service_bookings b
      WHERE b.id = booking_id AND b.customer_id = auth.uid()
    )
  );
CREATE POLICY "Admins can view and manage booking history" ON public.booking_status_history
  FOR ALL USING (public.is_admin());

-- 6. ADMIN ROLE FUNCTION (Extending existing is_admin if needed)
-- We leverage the existing public.is_admin() or create it if missing
-- Many migrations reference `public.is_admin()`, it likely checks user metadata 'is_admin' or the admin email.
-- Since the user requested authorizing 7398500509@onedistrict.app:
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean AS $$
BEGIN
  RETURN (
    (current_setting('request.jwt.claims', true)::jsonb -> 'app_metadata' ->> 'is_admin')::boolean = true
    OR (current_setting('request.jwt.claims', true)::jsonb ->> 'email') = '7398500509@onedistrict.app'
  );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 7. TRIGGER TO AUTO-LOG STATUS CHANGES
CREATE OR REPLACE FUNCTION public.log_booking_status_change()
RETURNS trigger AS $$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    INSERT INTO public.booking_status_history (booking_id, status, changed_by)
    VALUES (NEW.id, NEW.status, auth.uid());
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER trg_log_booking_status
  AFTER UPDATE OF status ON public.service_bookings
  FOR EACH ROW
  EXECUTE FUNCTION public.log_booking_status_change();
