-- ===================================================================================
-- ONE DISTRICT - ELECTRICIAN FLOW & MANAGED SERVICE BOOKING EXPANSION
-- ===================================================================================

-- 1. TIME SLOTS TABLE
CREATE TABLE IF NOT EXISTS public.service_time_slots (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  slot_name text NOT NULL, -- e.g. "10:00 AM - 12:00 PM"
  is_enabled boolean DEFAULT true,
  max_capacity int DEFAULT 10,
  display_order int DEFAULT 0,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_time_slots ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public can view active time slots" ON public.service_time_slots
  FOR SELECT USING (is_enabled = true);
CREATE POLICY "Admins can manage time slots" ON public.service_time_slots
  FOR ALL USING (public.is_admin());

-- Insert default time slots if table is empty
INSERT INTO public.service_time_slots (slot_name, display_order)
SELECT slot, ord FROM (VALUES
  ('10:00 AM - 12:00 PM', 1),
  ('12:00 PM - 02:00 PM', 2),
  ('02:00 PM - 04:00 PM', 3),
  ('04:00 PM - 06:00 PM', 4)
) AS v(slot, ord)
WHERE NOT EXISTS (SELECT 1 FROM public.service_time_slots);

-- 2. SERVICE QUESTIONS TABLE
CREATE TABLE IF NOT EXISTS public.service_questions (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  category_name text NOT NULL,
  service_id uuid REFERENCES public.services(id) ON DELETE CASCADE,
  question_text text NOT NULL,
  question_type text DEFAULT 'single_choice', -- 'single_choice', 'multi_choice', 'text', 'number'
  options jsonb DEFAULT '[]'::jsonb,
  is_required boolean DEFAULT true,
  display_order int DEFAULT 0,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_questions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public can view service questions" ON public.service_questions
  FOR SELECT USING (true);
CREATE POLICY "Admins can manage service questions" ON public.service_questions
  FOR ALL USING (public.is_admin());

-- 3. ENHANCE SERVICE_BOOKINGS TABLE WITH NEW FIELDS
ALTER TABLE public.service_bookings
  ADD COLUMN IF NOT EXISTS procurement_choice text DEFAULT 'electrician_provided',
  ADD COLUMN IF NOT EXISTS inspection_fee numeric(10,2) DEFAULT 99.0,
  ADD COLUMN IF NOT EXISTS payment_status text DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS gateway_order_id text,
  ADD COLUMN IF NOT EXISTS gateway_payment_id text,
  ADD COLUMN IF NOT EXISTS gateway_signature text,
  ADD COLUMN IF NOT EXISTS confirmed_slot text,
  ADD COLUMN IF NOT EXISTS completion_photos text[] DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS customer_photos text[] DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS otp_code text;

-- 4. SERVICE QUOTATIONS & ITEMS
CREATE TABLE IF NOT EXISTS public.service_quotations (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  booking_id uuid REFERENCES public.service_bookings(id) ON DELETE CASCADE,
  problem_identified text,
  labour_charges numeric(10,2) DEFAULT 0.0,
  material_charges numeric(10,2) DEFAULT 0.0,
  additional_charges numeric(10,2) DEFAULT 0.0,
  grand_total numeric(10,2) DEFAULT 0.0,
  expected_completion_time text DEFAULT '45 mins',
  status text DEFAULT 'pending_approval', -- 'pending_approval', 'approved', 'rejected'
  notes text,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_quotations ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Customers can view own quotation" ON public.service_quotations
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.service_bookings b WHERE b.id = booking_id AND b.customer_id = auth.uid())
  );
CREATE POLICY "Assigned professional can create quotation" ON public.service_quotations
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.service_bookings b WHERE b.id = booking_id AND (b.assigned_professional_id IS NOT NULL OR public.is_admin()))
  );
CREATE POLICY "Admins can manage quotations" ON public.service_quotations
  FOR ALL USING (public.is_admin());

CREATE TABLE IF NOT EXISTS public.service_quotation_items (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  quotation_id uuid REFERENCES public.service_quotations(id) ON DELETE CASCADE,
  title text NOT NULL,
  cost numeric(10,2) NOT NULL,
  is_material boolean DEFAULT false,
  quantity int DEFAULT 1
);

ALTER TABLE public.service_quotation_items ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Quotation items readable by customer & staff" ON public.service_quotation_items
  FOR SELECT USING (true);
CREATE POLICY "Quotation items editable by staff" ON public.service_quotation_items
  FOR ALL USING (true);

-- 5. MATERIAL ESTIMATES TABLE
CREATE TABLE IF NOT EXISTS public.service_booking_materials (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  booking_id uuid REFERENCES public.service_bookings(id) ON DELETE CASCADE,
  item_name text NOT NULL,
  estimated_cost numeric(10,2) NOT NULL,
  quantity int DEFAULT 1,
  provider_type text DEFAULT 'electrician', -- 'customer' | 'electrician'
  status text DEFAULT 'pending', -- 'pending' | 'approved' | 'rejected'
  notes text,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_booking_materials ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Materials visible to customer & partner" ON public.service_booking_materials
  FOR SELECT USING (true);
CREATE POLICY "Materials editable by staff & customer" ON public.service_booking_materials
  FOR ALL USING (true);

-- 6. SERVICE REVIEWS TABLE
CREATE TABLE IF NOT EXISTS public.service_reviews (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  booking_id uuid UNIQUE REFERENCES public.service_bookings(id) ON DELETE CASCADE,
  customer_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  professional_id uuid REFERENCES public.service_professionals(id) ON DELETE SET NULL,
  rating int CHECK (rating >= 1 AND rating <= 5),
  review_text text,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.service_reviews ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Reviews readable by all" ON public.service_reviews FOR SELECT USING (true);
CREATE POLICY "Customer can create review for own booking" ON public.service_reviews
  FOR INSERT WITH CHECK (auth.uid() = customer_id);

-- 7. STORAGE BUCKET FOR BOOKING PHOTOS
INSERT INTO storage.buckets (id, name, public)
VALUES ('booking-photos', 'booking-photos', true)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Booking photos public read" ON storage.objects
  FOR SELECT USING (bucket_id = 'booking-photos');
CREATE POLICY "Authenticated users upload booking photos" ON storage.objects
  FOR INSERT WITH CHECK (bucket_id = 'booking-photos' AND auth.role() = 'authenticated');
