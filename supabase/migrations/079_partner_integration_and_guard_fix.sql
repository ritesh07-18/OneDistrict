-- Migration 079: Partner Integration & Admin Approval Security Fix
-- Establishes public.service_partners as the canonical partner model, consolidates RPCs,
-- syncs delivery_partners, and enforces backend approval guards for availability.

-- 1. Ensure service_partners table exists and carries all partner fields
CREATE TABLE IF NOT EXISTS public.service_partners (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL DEFAULT '',
    phone TEXT NOT NULL DEFAULT '',
    email TEXT DEFAULT '',
    profile_photo_url TEXT DEFAULT '',
    address TEXT DEFAULT '',
    district TEXT DEFAULT '',
    city TEXT DEFAULT '',
    category TEXT NOT NULL DEFAULT 'electrician',
    additional_categories TEXT[] DEFAULT '{}',
    skills TEXT[] DEFAULT '{}',
    experience_years INT DEFAULT 1,
    bank_details JSONB DEFAULT '{}'::jsonb,
    service_area JSONB DEFAULT '{}'::jsonb,
    schedule JSONB DEFAULT '{}'::jsonb,
    verification_status TEXT NOT NULL DEFAULT 'incomplete', -- incomplete, draft, pending_review, changes_requested, approved, rejected, suspended
    is_verified BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    rejection_reason TEXT DEFAULT '',
    application_no TEXT DEFAULT '',
    availability TEXT NOT NULL DEFAULT 'offline', -- online, offline, busy
    current_lat DOUBLE PRECISION,
    current_lng DOUBLE PRECISION,
    rating DOUBLE PRECISION DEFAULT 5.0,
    submitted_at TIMESTAMPTZ,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Ensure partner documents table exists
CREATE TABLE IF NOT EXISTS public.partner_documents (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    doc_type TEXT NOT NULL,
    doc_number TEXT NOT NULL DEFAULT '',
    file_url TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'pending', -- pending, approved, rejected
    rejection_reason TEXT DEFAULT '',
    uploaded_at TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Sequence for Application Numbers
CREATE SEQUENCE IF NOT EXISTS public.partner_app_no_seq START WITH 1001;

-- 2. Partner Applications Table
CREATE TABLE IF NOT EXISTS public.partner_applications (
    id SERIAL PRIMARY KEY,
    application_no TEXT NOT NULL UNIQUE,
    partner_id INT NOT NULL REFERENCES public.service_partners(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    submitted_profile JSONB NOT NULL DEFAULT '{}'::jsonb,
    status TEXT NOT NULL DEFAULT 'pending_review', -- pending_review, approved, rejected, changes_requested, suspended
    reviewer_id UUID REFERENCES auth.users(id),
    review_notes TEXT DEFAULT '',
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Application Review History Audit Table
CREATE TABLE IF NOT EXISTS public.partner_application_history (
    id SERIAL PRIMARY KEY,
    application_id INT NOT NULL REFERENCES public.partner_applications(id) ON DELETE CASCADE,
    previous_status TEXT,
    new_status TEXT NOT NULL,
    reviewer_id UUID REFERENCES auth.users(id),
    notes TEXT DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- RLS Policies on service_partners
ALTER TABLE public.service_partners ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Partners read own profile" ON public.service_partners;
CREATE POLICY "Partners read own profile" ON public.service_partners
  FOR SELECT USING (user_id = auth.uid() OR public.event_is_admin());

DROP POLICY IF EXISTS "Partners insert own profile" ON public.service_partners;
CREATE POLICY "Partners insert own profile" ON public.service_partners
  FOR INSERT WITH CHECK (user_id = auth.uid() OR public.event_is_admin());

DROP POLICY IF EXISTS "Partners update own profile" ON public.service_partners;
CREATE POLICY "Partners update own profile" ON public.service_partners
  FOR UPDATE USING (user_id = auth.uid() OR public.event_is_admin());

-- Guard Trigger on service_partners to prevent non-admins from self-verifying or going online without approval
CREATE OR REPLACE FUNCTION public.service_partners_guard()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  -- Admins can update any field
  IF auth.uid() IS NULL OR public.event_is_admin() THEN
    RETURN NEW;
  END IF;

  -- Non-admins cannot alter verification flags
  NEW.is_verified := OLD.is_verified;
  NEW.is_active := OLD.is_active;

  -- Non-admins cannot switch to online or busy if not approved
  IF NEW.availability IN ('online', 'busy') AND (OLD.is_verified IS FALSE OR OLD.verification_status <> 'approved') THEN
    RAISE EXCEPTION 'PARTNER_NOT_VERIFIED';
  END IF;

  IF NEW.availability IN ('online', 'busy') AND OLD.is_active IS FALSE THEN
    RAISE EXCEPTION 'PARTNER_INACTIVE';
  END IF;

  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_service_partners_guard ON public.service_partners;
CREATE TRIGGER trg_service_partners_guard
  BEFORE UPDATE ON public.service_partners
  FOR EACH ROW EXECUTE FUNCTION public.service_partners_guard();

-- 4. RPC: Fetch Partner Profile for Current User
CREATE OR REPLACE FUNCTION public.service_fetch_partner(p_user_id UUID DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := COALESCE(p_user_id, auth.uid());
  v_partner JSONB;
  v_docs JSONB;
BEGIN
  IF v_uid IS NULL THEN RETURN NULL; END IF;

  SELECT to_jsonb(sp.*) INTO v_partner
  FROM public.service_partners sp
  WHERE sp.user_id = v_uid;

  IF v_partner IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT COALESCE(jsonb_agg(to_jsonb(pd.*) ORDER BY pd.created_at DESC), '[]'::jsonb)
  INTO v_docs
  FROM public.partner_documents pd
  WHERE pd.user_id = v_uid;

  v_partner := jsonb_set(v_partner, '{documents}', v_docs);
  RETURN v_partner;
END;
$$;

GRANT EXECUTE ON FUNCTION public.service_fetch_partner(UUID) TO authenticated;

-- 5. RPC: Submit Partner Application (Client Partner App)
CREATE OR REPLACE FUNCTION public.service_submit_partner_application(
    p_full_name TEXT,
    p_phone TEXT,
    p_category TEXT,
    p_additional_categories TEXT[] DEFAULT '{}',
    p_skills TEXT[] DEFAULT '{}',
    p_experience_years INT DEFAULT 1,
    p_address TEXT DEFAULT '',
    p_district TEXT DEFAULT '',
    p_city TEXT DEFAULT '',
    p_bank_details JSONB DEFAULT '{}'::jsonb,
    p_service_area JSONB DEFAULT '{}'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_partner_id INT;
    v_app_id INT;
    v_app_no TEXT;
    v_submitted_at TIMESTAMPTZ := NOW();
    v_profile_snapshot JSONB;
    v_res public.service_partners;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'LOGIN_REQUIRED';
    END IF;

    IF COALESCE(TRIM(p_full_name), '') = '' THEN
        RAISE EXCEPTION 'NAME_REQUIRED';
    END IF;

    -- Upsert profile into service_partners
    INSERT INTO public.service_partners (
        user_id, full_name, phone, category, additional_categories, skills,
        experience_years, address, district, city, bank_details, service_area,
        verification_status, is_verified, availability, submitted_at, updated_at
    ) VALUES (
        v_user_id, p_full_name, p_phone, p_category, COALESCE(p_additional_categories, '{}'),
        COALESCE(p_skills, '{}'), COALESCE(p_experience_years, 1), p_address,
        p_district, p_city, COALESCE(p_bank_details, '{}'::jsonb), COALESCE(p_service_area, '{}'::jsonb),
        'pending_review', FALSE, 'offline', v_submitted_at, v_submitted_at
    )
    ON CONFLICT (user_id) DO UPDATE SET
        full_name = EXCLUDED.full_name,
        phone = EXCLUDED.phone,
        category = EXCLUDED.category,
        additional_categories = EXCLUDED.additional_categories,
        skills = EXCLUDED.skills,
        experience_years = EXCLUDED.experience_years,
        address = EXCLUDED.address,
        district = EXCLUDED.district,
        city = EXCLUDED.city,
        bank_details = COALESCE(EXCLUDED.bank_details, service_partners.bank_details),
        service_area = COALESCE(EXCLUDED.service_area, service_partners.service_area),
        verification_status = 'pending_review',
        submitted_at = v_submitted_at,
        updated_at = v_submitted_at
    RETURNING * INTO v_res;

    v_partner_id := v_res.id;
    v_app_no := v_res.application_no;

    -- Generate Application Number if not already set
    IF COALESCE(v_app_no, '') = '' THEN
        v_app_no := '#APP-' || nextval('public.partner_app_no_seq')::text;
        UPDATE public.service_partners SET application_no = v_app_no WHERE id = v_partner_id;
        v_res.application_no := v_app_no;
    END IF;

    -- Build JSON snapshot of submitted profile
    v_profile_snapshot := jsonb_build_object(
        'full_name', p_full_name,
        'phone', p_phone,
        'category', p_category,
        'additional_categories', p_additional_categories,
        'skills', p_skills,
        'experience_years', p_experience_years,
        'address', p_address,
        'district', p_district,
        'city', p_city,
        'bank_details', p_bank_details,
        'service_area', p_service_area
    );

    -- Create or update partner_applications record
    INSERT INTO public.partner_applications (
        application_no, partner_id, user_id, submitted_profile, status, submitted_at
    ) VALUES (
        v_app_no, v_partner_id, v_user_id, v_profile_snapshot, 'pending_review', v_submitted_at
    )
    ON CONFLICT (application_no) DO UPDATE SET
        submitted_profile = v_profile_snapshot,
        status = 'pending_review',
        submitted_at = v_submitted_at
    RETURNING id INTO v_app_id;

    -- Also sync delivery_partners table for compatibility with delivery order flows
    INSERT INTO public.delivery_partners (
        user_id, full_name, phone, is_verified, is_active, availability, updated_at
    ) VALUES (
        v_user_id, p_full_name, p_phone, FALSE, TRUE, 'offline', NOW()
    )
    ON CONFLICT (user_id) DO UPDATE SET
        full_name = EXCLUDED.full_name,
        phone = EXCLUDED.phone,
        updated_at = NOW();

    RETURN to_jsonb(v_res);
END;
$$;

GRANT EXECUTE ON FUNCTION public.service_submit_partner_application(text, text, text, text[], text[], int, text, text, text, jsonb, jsonb) TO authenticated;

-- 6. RPC: Register Partner (Draft/Initial step)
CREATE OR REPLACE FUNCTION public.service_register_partner(
    p_full_name TEXT,
    p_phone TEXT,
    p_category TEXT,
    p_additional_categories TEXT[] DEFAULT '{}',
    p_skills TEXT[] DEFAULT '{}',
    p_experience_years INT DEFAULT 1,
    p_address TEXT DEFAULT '',
    p_district TEXT DEFAULT '',
    p_city TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_res public.service_partners;
BEGIN
    IF v_uid IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
    IF COALESCE(TRIM(p_full_name), '') = '' THEN RAISE EXCEPTION 'NAME_REQUIRED'; END IF;

    INSERT INTO public.service_partners (
        user_id, full_name, phone, category, additional_categories, skills,
        experience_years, address, district, city, verification_status,
        is_verified, is_active, availability, updated_at
    ) VALUES (
        v_uid, p_full_name, p_phone, p_category, COALESCE(p_additional_categories, '{}'),
        COALESCE(p_skills, '{}'), COALESCE(p_experience_years, 1), p_address,
        p_district, p_city, 'pending_review', FALSE, TRUE, 'offline', NOW()
    )
    ON CONFLICT (user_id) DO UPDATE SET
        full_name = EXCLUDED.full_name,
        phone = EXCLUDED.phone,
        category = EXCLUDED.category,
        additional_categories = EXCLUDED.additional_categories,
        skills = EXCLUDED.skills,
        experience_years = EXCLUDED.experience_years,
        address = EXCLUDED.address,
        district = EXCLUDED.district,
        city = EXCLUDED.city,
        updated_at = NOW()
    RETURNING * INTO v_res;

    -- Sync delivery_partners
    INSERT INTO public.delivery_partners (user_id, full_name, phone, is_verified, is_active, availability, updated_at)
    VALUES (v_uid, p_full_name, p_phone, FALSE, TRUE, 'offline', NOW())
    ON CONFLICT (user_id) DO UPDATE SET full_name = EXCLUDED.full_name, phone = EXCLUDED.phone, updated_at = NOW();

    RETURN to_jsonb(v_res);
END;
$$;

GRANT EXECUTE ON FUNCTION public.service_register_partner(text, text, text, text[], text[], int, text, text, text) TO authenticated;

-- 7. RPC: Set Partner Availability (WITH STRICT BACKEND VERIFICATION ENFORCEMENT)
CREATE OR REPLACE FUNCTION public.service_set_availability(p_status TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_partner public.service_partners;
BEGIN
    IF v_uid IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
    IF p_status NOT IN ('online', 'offline', 'busy') THEN RAISE EXCEPTION 'INVALID_STATUS'; END IF;

    SELECT * INTO v_partner FROM public.service_partners WHERE user_id = v_uid;
    IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

    -- Backend verification check: cannot go online or busy unless admin-approved!
    IF p_status IN ('online', 'busy') THEN
        IF v_partner.is_verified IS FALSE OR v_partner.verification_status <> 'approved' THEN
            RAISE EXCEPTION 'PARTNER_NOT_VERIFIED';
        END IF;
        IF v_partner.is_active IS FALSE THEN
            RAISE EXCEPTION 'PARTNER_INACTIVE';
        END IF;
    END IF;

    UPDATE public.service_partners
       SET availability = p_status, updated_at = NOW()
     WHERE id = v_partner.id
     RETURNING * INTO v_partner;

    -- Sync delivery_partners availability
    UPDATE public.delivery_partners
       SET availability = p_status, updated_at = NOW()
     WHERE user_id = v_uid;

    RETURN to_jsonb(v_partner);
END;
$$;

GRANT EXECUTE ON FUNCTION public.service_set_availability(text) TO authenticated;

-- Also harden delivery_set_availability
CREATE OR REPLACE FUNCTION public.delivery_set_availability(p_status TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_partner public.delivery_partners;
BEGIN
    IF auth.uid() IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
    IF p_status NOT IN ('online', 'offline', 'busy') THEN RAISE EXCEPTION 'INVALID_STATUS'; END IF;

    SELECT * INTO v_partner FROM public.delivery_partners WHERE user_id = auth.uid();
    IF v_partner.id IS NULL THEN RAISE EXCEPTION 'PARTNER_NOT_FOUND'; END IF;

    IF p_status IN ('online', 'busy') AND v_partner.is_active IS FALSE THEN
        RAISE EXCEPTION 'PARTNER_INACTIVE';
    END IF;
    IF p_status IN ('online', 'busy') AND v_partner.is_verified IS FALSE THEN
        RAISE EXCEPTION 'PARTNER_NOT_VERIFIED';
    END IF;

    UPDATE public.delivery_partners
       SET availability = p_status, updated_at = NOW()
     WHERE id = v_partner.id
     RETURNING * INTO v_partner;

    -- Sync service_partners
    UPDATE public.service_partners
       SET availability = p_status, updated_at = NOW()
     WHERE user_id = auth.uid();

    RETURN to_jsonb(v_partner);
END;
$$;

GRANT EXECUTE ON FUNCTION public.delivery_set_availability(text) TO authenticated;

-- 8. RPC: Upload Partner Document
CREATE OR REPLACE FUNCTION public.service_upload_document(
    p_doc_type TEXT,
    p_doc_number TEXT,
    p_file_url TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_doc public.partner_documents;
BEGIN
    IF v_uid IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;

    INSERT INTO public.partner_documents (
        user_id, doc_type, doc_number, file_url, status, uploaded_at
    ) VALUES (
        v_uid, p_doc_type, COALESCE(p_doc_number, ''), COALESCE(p_file_url, ''), 'pending', NOW()
    )
    RETURNING * INTO v_doc;

    RETURN to_jsonb(v_doc);
END;
$$;

GRANT EXECUTE ON FUNCTION public.service_upload_document(text, text, text) TO authenticated;

-- 9. RPC: Admin List Service Partner Applications (For Admin Dashboard)
CREATE OR REPLACE FUNCTION public.admin_list_service_partner_applications(
    p_filter TEXT DEFAULT 'all'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_res JSONB;
BEGIN
    WITH combined_partners AS (
        -- 1. Canonical Service Partners (with optional partner_applications LEFT JOIN)
        SELECT
            COALESCE(pa.id, sp.id) AS id,
            COALESCE(pa.application_no, sp.application_no, '#APP-' || sp.id::text) AS application_no,
            sp.id AS partner_id,
            sp.user_id AS user_id,
            COALESCE(sp.full_name, '') AS full_name,
            COALESCE(sp.phone, '') AS phone,
            COALESCE(sp.email, '') AS email,
            COALESCE(sp.profile_photo_url, '') AS profile_photo_url,
            COALESCE(sp.category, 'electrician') AS category,
            COALESCE(sp.additional_categories, '{}') AS additional_categories,
            COALESCE(sp.skills, '{}') AS skills,
            COALESCE(sp.experience_years, 1) AS experience_years,
            COALESCE(sp.address, '') AS address,
            COALESCE(sp.district, '') AS district,
            COALESCE(sp.city, '') AS city,
            COALESCE(sp.bank_details, '{}'::jsonb) AS bank_details,
            COALESCE(sp.service_area, '{}'::jsonb) AS service_area,
            COALESCE(pa.submitted_profile, '{}'::jsonb) AS submitted_profile,
            COALESCE(sp.verification_status, 'pending_review') AS verification_status,
            COALESCE(sp.is_verified, FALSE) AS is_verified,
            COALESCE(sp.is_active, TRUE) AS is_active,
            COALESCE(sp.rejection_reason, '') AS rejection_reason,
            COALESCE(pa.submitted_at, sp.submitted_at, sp.created_at) AS submitted_at,
            COALESCE(pa.reviewed_at, sp.reviewed_at) AS reviewed_at
        FROM public.service_partners sp
        LEFT JOIN public.partner_applications pa ON pa.partner_id = sp.id

        UNION ALL

        -- 2. Delivery Partners (fallback for delivery_partners inserts)
        SELECT
            (200000 + dp.id) AS id,
            '#DEL-' || dp.id::text AS application_no,
            dp.id AS partner_id,
            dp.user_id AS user_id,
            COALESCE(dp.full_name, '') AS full_name,
            COALESCE(dp.phone, '') AS phone,
            '' AS email,
            '' AS profile_photo_url,
            'delivery_partner' AS category,
            '{}'::text[] AS additional_categories,
            ARRAY[dp.vehicle_type] AS skills,
            1 AS experience_years,
            '' AS address,
            '' AS district,
            '' AS city,
            '{}'::jsonb AS bank_details,
            '{}'::jsonb AS service_area,
            '{}'::jsonb AS submitted_profile,
            CASE WHEN dp.is_verified THEN 'approved' ELSE 'pending_review' END AS verification_status,
            COALESCE(dp.is_verified, FALSE) AS is_verified,
            COALESCE(dp.is_active, TRUE) AS is_active,
            '' AS rejection_reason,
            COALESCE(dp.created_at, NOW()) AS submitted_at,
            dp.updated_at AS reviewed_at
        FROM public.delivery_partners dp
        WHERE NOT EXISTS (
            SELECT 1 FROM public.service_partners sp3 WHERE sp3.phone = dp.phone OR sp3.user_id = dp.user_id
        )
    )
    SELECT jsonb_agg(
        jsonb_build_object(
            'id', cp.id,
            'application_no', cp.application_no,
            'partner_id', cp.partner_id,
            'user_id', cp.user_id,
            'full_name', cp.full_name,
            'phone', cp.phone,
            'email', cp.email,
            'profile_photo_url', cp.profile_photo_url,
            'category', cp.category,
            'additional_categories', cp.additional_categories,
            'skills', cp.skills,
            'experience_years', cp.experience_years,
            'address', cp.address,
            'district', cp.district,
            'city', cp.city,
            'bank_details', cp.bank_details,
            'service_area', cp.service_area,
            'submitted_profile', cp.submitted_profile,
            'verification_status', cp.verification_status,
            'is_verified', cp.is_verified,
            'is_active', cp.is_active,
            'rejection_reason', cp.rejection_reason,
            'submitted_at', cp.submitted_at,
            'reviewed_at', cp.reviewed_at
        ) ORDER BY cp.submitted_at DESC
    ) INTO v_res
    FROM combined_partners cp
    WHERE (
        p_filter = 'all' OR
        (p_filter = 'pending_review' AND cp.verification_status IN ('pending_review', 'submitted', 'incomplete')) OR
        (p_filter = 'approved' AND cp.verification_status = 'approved') OR
        (p_filter = 'rejected' AND cp.verification_status = 'rejected') OR
        (p_filter = 'changes_requested' AND cp.verification_status = 'changes_requested')
    );

    RETURN COALESCE(v_res, '[]'::jsonb);
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_list_service_partner_applications(text) TO authenticated, service_role;

-- 10. RPC: Admin Review Partner Application (Approve / Reject / Request Changes / Suspend)
CREATE OR REPLACE FUNCTION public.admin_review_service_partner_application(
    p_application_id INT,
    p_action TEXT, -- 'approve', 'reject', 'request_changes', 'suspend'
    p_notes TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_admin_id UUID := auth.uid();
    v_partner_id INT;
    v_partner_user_id UUID;
    v_old_status TEXT;
    v_new_status TEXT;
    v_notif_title TEXT;
    v_notif_body TEXT;
BEGIN
    -- Resolve partner ID from partner_applications OR service_partners directly
    SELECT pa.partner_id, pa.user_id, pa.status
      INTO v_partner_id, v_partner_user_id, v_old_status
      FROM public.partner_applications pa
     WHERE pa.id = p_application_id;

    IF v_partner_id IS NULL THEN
        SELECT id, user_id, verification_status
          INTO v_partner_id, v_partner_user_id, v_old_status
          FROM public.service_partners
         WHERE id = p_application_id;
    END IF;

    IF v_partner_id IS NULL THEN
        RAISE EXCEPTION 'APPLICATION_NOT_FOUND';
    END IF;

    IF p_action = 'approve' THEN
        v_new_status := 'approved';
        v_notif_title := 'Partner Application Approved!';
        v_notif_body := 'Congratulations! Your partner registration has been verified and approved. You can now go online to accept job assignments.';

        UPDATE public.service_partners SET
            verification_status = 'approved',
            is_verified = TRUE,
            is_active = TRUE,
            rejection_reason = '',
            reviewed_at = NOW()
        WHERE id = v_partner_id;

        -- Sync delivery_partners
        UPDATE public.delivery_partners SET
            is_verified = TRUE,
            is_active = TRUE
        WHERE user_id = v_partner_user_id;

    ELSIF p_action = 'reject' THEN
        v_new_status := 'rejected';
        v_notif_title := 'Partner Application Update';
        v_notif_body := COALESCE(NULLIF(p_notes, ''), 'Your partner registration application was rejected by admin.');

        UPDATE public.service_partners SET
            verification_status = 'rejected',
            is_verified = FALSE,
            availability = 'offline',
            rejection_reason = COALESCE(p_notes, 'Application rejected by admin.'),
            reviewed_at = NOW()
        WHERE id = v_partner_id;

        UPDATE public.delivery_partners SET
            is_verified = FALSE,
            availability = 'offline'
        WHERE user_id = v_partner_user_id;

    ELSIF p_action = 'request_changes' THEN
        v_new_status := 'changes_requested';
        v_notif_title := 'Corrections Requested for Partner Profile';
        v_notif_body := COALESCE(NULLIF(p_notes, ''), 'Admin requested updates to your partner application profile.');

        UPDATE public.service_partners SET
            verification_status = 'changes_requested',
            is_verified = FALSE,
            availability = 'offline',
            rejection_reason = COALESCE(p_notes, 'Admin requested profile updates.'),
            reviewed_at = NOW()
        WHERE id = v_partner_id;

        UPDATE public.delivery_partners SET
            is_verified = FALSE,
            availability = 'offline'
        WHERE user_id = v_partner_user_id;

    ELSIF p_action = 'suspend' THEN
        v_new_status := 'suspended';
        v_notif_title := 'Partner Account Suspended';
        v_notif_body := COALESCE(NULLIF(p_notes, ''), 'Your partner account has been suspended by admin.');

        UPDATE public.service_partners SET
            verification_status = 'suspended',
            is_active = FALSE,
            availability = 'offline',
            rejection_reason = COALESCE(p_notes, 'Account suspended by admin.'),
            reviewed_at = NOW()
        WHERE id = v_partner_id;

        UPDATE public.delivery_partners SET
            is_active = FALSE,
            availability = 'offline'
        WHERE user_id = v_partner_user_id;

    ELSE
        RAISE EXCEPTION 'INVALID_ACTION';
    END IF;

    -- Update application row if present
    UPDATE public.partner_applications SET
        status = v_new_status,
        reviewer_id = v_admin_id,
        review_notes = p_notes,
        reviewed_at = NOW()
    WHERE partner_id = v_partner_id;

    -- Insert audit log into history if application exists
    INSERT INTO public.partner_application_history (
        application_id, previous_status, new_status, reviewer_id, notes
    )
    SELECT pa.id, v_old_status, v_new_status, v_admin_id, p_notes
      FROM public.partner_applications pa
     WHERE pa.partner_id = v_partner_id;

    -- Insert targeted notification for partner user
    IF v_partner_user_id IS NOT NULL AND v_notif_title IS NOT NULL THEN
        INSERT INTO public.notifications (
            title, body, notification_type, recipient_user_id, sent_by
        ) VALUES (
            v_notif_title, v_notif_body, 'partner_verification', v_partner_user_id, 'Admin Verification System'
        );
    END IF;

    RETURN jsonb_build_object(
        'partner_id', v_partner_id,
        'status', v_new_status
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_review_service_partner_application(int, text, text) TO authenticated, service_role;

-- Realtime Publication Registration
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.service_partners;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.partner_applications;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;
