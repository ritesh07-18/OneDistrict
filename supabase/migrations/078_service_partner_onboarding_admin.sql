-- Migration 078: Service Partner Onboarding & Admin Verification System
-- Centralizes partner profiles, application submissions, and admin review workflows.

-- 1. Ensure service_partners table exists and carries onboarding columns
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
    verification_status TEXT NOT NULL DEFAULT 'incomplete', -- incomplete, submitted, pending_review, changes_requested, approved, rejected, suspended
    is_verified BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    rejection_reason TEXT DEFAULT '',
    application_no TEXT DEFAULT '',
    availability TEXT NOT NULL DEFAULT 'offline',
    current_lat DOUBLE PRECISION,
    current_lng DOUBLE PRECISION,
    rating DOUBLE PRECISION DEFAULT 5.0,
    submitted_at TIMESTAMPTZ,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Sequence for Application Numbers
CREATE SEQUENCE IF NOT EXISTS public.partner_app_no_seq START WITH 1001;

-- 2. Applications Table
CREATE TABLE IF NOT EXISTS public.partner_applications (
    id SERIAL PRIMARY KEY,
    application_no TEXT NOT NULL UNIQUE,
    partner_id INT NOT NULL REFERENCES public.service_partners(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    submitted_profile JSONB NOT NULL DEFAULT '{}'::jsonb,
    status TEXT NOT NULL DEFAULT 'pending_review', -- pending_review, approved, rejected, changes_requested
    reviewer_id UUID REFERENCES auth.users(id),
    review_notes TEXT DEFAULT '',
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Application Review Audit History
CREATE TABLE IF NOT EXISTS public.partner_application_history (
    id SERIAL PRIMARY KEY,
    application_id INT NOT NULL REFERENCES public.partner_applications(id) ON DELETE CASCADE,
    previous_status TEXT,
    new_status TEXT NOT NULL,
    reviewer_id UUID REFERENCES auth.users(id),
    notes TEXT DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexing for fast search and listing
CREATE INDEX IF NOT EXISTS idx_service_partners_user_id ON public.service_partners(user_id);
CREATE INDEX IF NOT EXISTS idx_service_partners_verification_status ON public.service_partners(verification_status);
CREATE INDEX IF NOT EXISTS idx_partner_applications_status ON public.partner_applications(status);

-- 4. RPC: Submit Partner Application (Client Partner App)
CREATE OR REPLACE FUNCTION public.service_submit_partner_application(
    p_full_name TEXT,
    p_phone TEXT,
    p_category TEXT,
    p_additional_categories TEXT[],
    p_skills TEXT[],
    p_experience_years INT,
    p_address TEXT,
    p_district TEXT,
    p_city TEXT,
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
        verification_status, submitted_at, updated_at
    ) VALUES (
        v_user_id, p_full_name, p_phone, p_category, COALESCE(p_additional_categories, '{}'),
        COALESCE(p_skills, '{}'), COALESCE(p_experience_years, 1), p_address,
        p_district, p_city, COALESCE(p_bank_details, '{}'::jsonb), COALESCE(p_service_area, '{}'::jsonb),
        'pending_review', v_submitted_at, v_submitted_at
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
    RETURNING id, application_no INTO v_partner_id, v_app_no;

    -- Generate Application Number if not already set
    IF COALESCE(v_app_no, '') = '' THEN
        v_app_no := '#APP-' || nextval('public.partner_app_no_seq')::text;
        UPDATE public.service_partners SET application_no = v_app_no WHERE id = v_partner_id;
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

    RETURN jsonb_build_object(
        'partner_id', v_partner_id,
        'application_id', v_app_id,
        'application_no', v_app_no,
        'verification_status', 'pending_review',
        'submitted_at', v_submitted_at
    );
END;
$$;

-- 5. RPC: Admin List Partner Applications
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
    SELECT jsonb_agg(
        jsonb_build_object(
            'id', pa.id,
            'application_no', pa.application_no,
            'partner_id', sp.id,
            'user_id', sp.user_id,
            'full_name', sp.full_name,
            'phone', sp.phone,
            'email', sp.email,
            'profile_photo_url', sp.profile_photo_url,
            'category', sp.category,
            'additional_categories', sp.additional_categories,
            'skills', sp.skills,
            'experience_years', sp.experience_years,
            'address', sp.address,
            'district', sp.district,
            'city', sp.city,
            'bank_details', sp.bank_details,
            'service_area', sp.service_area,
            'submitted_profile', pa.submitted_profile,
            'verification_status', sp.verification_status,
            'is_verified', sp.is_verified,
            'is_active', sp.is_active,
            'rejection_reason', sp.rejection_reason,
            'submitted_at', pa.submitted_at,
            'reviewed_at', pa.reviewed_at
        ) ORDER BY pa.submitted_at DESC
    ) INTO v_res
    FROM public.partner_applications pa
    JOIN public.service_partners sp ON sp.id = pa.partner_id
    WHERE (
        p_filter = 'all' OR
        (p_filter = 'pending_review' AND sp.verification_status IN ('pending_review', 'submitted')) OR
        (p_filter = 'approved' AND sp.verification_status = 'approved') OR
        (p_filter = 'rejected' AND sp.verification_status = 'rejected') OR
        (p_filter = 'changes_requested' AND sp.verification_status = 'changes_requested')
    );

    RETURN COALESCE(v_res, '[]'::jsonb);
END;
$$;

-- 6. RPC: Admin Review Partner Application
CREATE OR REPLACE FUNCTION public.admin_review_service_partner_application(
    p_application_id INT,
    p_action TEXT, -- 'approve', 'reject', 'request_changes', 'save_for_later'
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
    SELECT partner_id, user_id, status INTO v_partner_id, v_partner_user_id, v_old_status
    FROM public.partner_applications pa
    JOIN public.service_partners sp ON sp.id = pa.partner_id
    WHERE pa.id = p_application_id;

    IF v_partner_id IS NULL THEN
        RAISE EXCEPTION 'APPLICATION_NOT_FOUND';
    END IF;

    IF p_action = 'approve' THEN
        v_new_status := 'approved';
        v_notif_title := 'Partner Application Approved!';
        v_notif_body := 'Congratulations! Your partner registration has been verified and approved. You are now eligible to receive job assignments.';
        UPDATE public.service_partners SET
            verification_status = 'approved',
            is_verified = TRUE,
            is_active = TRUE,
            rejection_reason = '',
            reviewed_at = NOW()
        WHERE id = v_partner_id;

    ELSIF p_action = 'reject' THEN
        v_new_status := 'rejected';
        v_notif_title := 'Partner Application Update';
        v_notif_body := COALESCE(NULLIF(p_notes, ''), 'Your partner registration application was rejected by admin.');
        UPDATE public.service_partners SET
            verification_status = 'rejected',
            is_verified = FALSE,
            rejection_reason = COALESCE(p_notes, 'Application rejected by admin.'),
            reviewed_at = NOW()
        WHERE id = v_partner_id;

    ELSIF p_action = 'request_changes' THEN
        v_new_status := 'changes_requested';
        v_notif_title := 'Corrections Requested for Partner Profile';
        v_notif_body := COALESCE(NULLIF(p_notes, ''), 'Admin requested updates to your partner application profile.');
        UPDATE public.service_partners SET
            verification_status = 'changes_requested',
            is_verified = FALSE,
            rejection_reason = COALESCE(p_notes, 'Admin requested profile updates.'),
            reviewed_at = NOW()
        WHERE id = v_partner_id;

    ELSIF p_action = 'save_for_later' THEN
        v_new_status := v_old_status;
    ELSE
        RAISE EXCEPTION 'INVALID_ACTION';
    END IF;

    -- Update application row
    UPDATE public.partner_applications SET
        status = v_new_status,
        reviewer_id = v_admin_id,
        review_notes = p_notes,
        reviewed_at = NOW()
    WHERE id = p_application_id;

    -- Insert audit log into history
    INSERT INTO public.partner_application_history (
        application_id, previous_status, new_status, reviewer_id, notes
    ) VALUES (
        p_application_id, v_old_status, v_new_status, v_admin_id, p_notes
    );

    -- Insert targeted notification for partner user
    IF v_partner_user_id IS NOT NULL AND v_notif_title IS NOT NULL THEN
        INSERT INTO public.notifications (
            title, body, notification_type, recipient_user_id, sent_by
        ) VALUES (
            v_notif_title, v_notif_body, 'partner_verification', v_partner_user_id, 'Admin Verification System'
        );
    END IF;

    RETURN jsonb_build_object(
        'application_id', p_application_id,
        'partner_id', v_partner_id,
        'status', v_new_status
    );
END;
$$;
