-- Secure developer control and administrative RPCs. Apply after migrations 001-012.
BEGIN;
DROP POLICY IF EXISTS "Allow authenticated access to site_control" ON public.site_control;
DROP POLICY IF EXISTS "Allow anon access to site_control" ON public.site_control;
DROP POLICY IF EXISTS "Allow authenticated access to payment_history" ON public.payment_history;
DROP POLICY IF EXISTS "Allow anon access to payment_history" ON public.payment_history;
-- These names are present in the connected Medtech production database.
DROP POLICY IF EXISTS "Allow all access to site_control" ON public.site_control;
DROP POLICY IF EXISTS "Allow all access to payment_history" ON public.payment_history;
ALTER TABLE public.site_control ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_history ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public.site_control FROM PUBLIC, anon, authenticated;
REVOKE ALL PRIVILEGES ON TABLE public.payment_history FROM PUBLIC, anon, authenticated;

-- The browser needs only an authenticated user's own membership row.
-- Admin writes and cross-admin listing stay inside guarded RPC functions.
REVOKE ALL PRIVILEGES ON TABLE public.admins FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.admins TO authenticated;

-- The live database has older versions of these tables. Add columns used by
-- the current secured control-panel RPCs without dropping existing data.
ALTER TABLE public.site_control
  ADD COLUMN IF NOT EXISTS auto_disable_on_overdue BOOLEAN NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS grace_period_days INTEGER NOT NULL DEFAULT 3,
  ADD COLUMN IF NOT EXISTS next_payment_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS last_payment_date TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS last_payment_amount NUMERIC(10,2) NOT NULL DEFAULT 0;

ALTER TABLE public.payment_history
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'received';


DROP FUNCTION IF EXISTS public.get_site_status();
CREATE OR REPLACE FUNCTION public.get_site_status()
RETURNS TABLE (is_active BOOLEAN, customer_message TEXT, days_until_due INTEGER, is_overdue BOOLEAN)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE c public.site_control%ROWTYPE;
BEGIN
  PERFORM public.check_auto_disable();
  SELECT * INTO c FROM public.site_control WHERE id=1;
  IF NOT FOUND THEN RETURN QUERY SELECT false, 'Our store is temporarily unavailable. Please check back soon.'::TEXT, 999, false; RETURN; END IF;
  RETURN QUERY SELECT c.is_active, c.customer_message,
    CASE WHEN c.payment_due_date IS NULL THEN 999 ELSE
      GREATEST(-999, LEAST(999, FLOOR(EXTRACT(EPOCH FROM (c.payment_due_date-NOW()))/86400)::INTEGER)) END,
    (c.payment_due_date IS NOT NULL AND NOW()>c.payment_due_date);
END; $$;

CREATE OR REPLACE FUNCTION public.check_auto_disable()
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE c public.site_control%ROWTYPE; should_disable BOOLEAN;
BEGIN
  SELECT * INTO c FROM public.site_control WHERE id=1;
  IF NOT FOUND OR NOT c.auto_disable_on_overdue OR c.payment_due_date IS NULL THEN RETURN false; END IF;
  should_disable := NOW() > (c.payment_due_date + (c.grace_period_days || ' days')::INTERVAL);
  IF should_disable AND c.is_active THEN
    UPDATE public.site_control SET is_active=false, updated_at=NOW() WHERE id=1;
    RETURN true;
  END IF;
  RETURN false;
END; $$;

CREATE OR REPLACE FUNCTION public.get_developer_control_data()
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admins WHERE user_id=auth.uid() AND is_super_admin=true) THEN
    RAISE EXCEPTION 'Super-admin access required' USING ERRCODE='42501';
  END IF;
  RETURN jsonb_build_object(
    'control',(SELECT to_jsonb(s) FROM public.site_control s WHERE id=1),
    'payments',COALESCE((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.payment_date DESC)
      FROM (SELECT id,amount,payment_date,status,notes FROM public.payment_history ORDER BY payment_date DESC LIMIT 50) p),'[]'::jsonb)
  );
END; $$;

CREATE OR REPLACE FUNCTION public.set_site_active(p_is_active BOOLEAN)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admins WHERE user_id=auth.uid() AND is_super_admin=true) THEN
    RAISE EXCEPTION 'Super-admin access required' USING ERRCODE='42501';
  END IF;
  UPDATE public.site_control SET is_active=p_is_active,updated_at=NOW() WHERE id=1;
END; $$;

CREATE OR REPLACE FUNCTION public.update_site_control(
  p_is_active BOOLEAN,p_auto_disable_on_overdue BOOLEAN,p_payment_due_date TIMESTAMPTZ,
  p_grace_period_days INTEGER,p_next_payment_amount NUMERIC,p_customer_message TEXT,p_admin_message TEXT
)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admins WHERE user_id=auth.uid() AND is_super_admin=true) THEN
    RAISE EXCEPTION 'Super-admin access required' USING ERRCODE='42501';
  END IF;
  IF p_grace_period_days IS NULL OR p_grace_period_days NOT BETWEEN 0 AND 90 THEN
    RAISE EXCEPTION 'Grace period must be between 0 and 90 days';
  END IF;
  IF p_next_payment_amount IS NULL OR p_next_payment_amount<0 THEN RAISE EXCEPTION 'Invalid next payment amount'; END IF;
  IF length(COALESCE(p_customer_message,''))>1000 OR length(COALESCE(p_admin_message,''))>1000 THEN
    RAISE EXCEPTION 'Messages must be 1000 characters or fewer';
  END IF;
  UPDATE public.site_control SET is_active=p_is_active,auto_disable_on_overdue=p_auto_disable_on_overdue,
    payment_due_date=p_payment_due_date,grace_period_days=p_grace_period_days,next_payment_amount=p_next_payment_amount,
    customer_message=COALESCE(p_customer_message,''),admin_message=COALESCE(p_admin_message,''),updated_at=NOW()
  WHERE id=1;
END; $$;

CREATE OR REPLACE FUNCTION public.record_developer_payment(p_amount NUMERIC,p_notes TEXT DEFAULT NULL)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admins WHERE user_id=auth.uid() AND is_super_admin=true) THEN
    RAISE EXCEPTION 'Super-admin access required' USING ERRCODE='42501';
  END IF;
  IF p_amount IS NULL OR p_amount<=0 OR p_amount>100000000 THEN RAISE EXCEPTION 'Invalid payment amount'; END IF;
  IF length(COALESCE(p_notes,''))>1000 THEN RAISE EXCEPTION 'Notes must be 1000 characters or fewer'; END IF;
  INSERT INTO public.payment_history(amount,notes,status) VALUES(p_amount,NULLIF(p_notes,''),'received');
  UPDATE public.site_control
  SET payment_due_date=NOW()+INTERVAL '30 days',
      last_payment_date=NOW(),
      last_payment_amount=p_amount,
      is_active=true,
      updated_at=NOW()
  WHERE id=1;
END; $$;

CREATE OR REPLACE FUNCTION public.get_admins()
RETURNS TABLE(user_id UUID,email TEXT,is_super_admin BOOLEAN,added_at TIMESTAMPTZ)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admins WHERE user_id=auth.uid() AND is_super_admin=true) THEN
    RAISE EXCEPTION 'Super-admin access required' USING ERRCODE='42501';
  END IF;
  RETURN QUERY SELECT a.user_id,a.email,a.is_super_admin,a.added_at FROM public.admins a ORDER BY a.added_at;
END; $$;

CREATE OR REPLACE FUNCTION public.add_admin_by_email(target_email TEXT)
RETURNS JSON LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE target_uid UUID;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admins WHERE user_id=auth.uid() AND is_super_admin=true) THEN
    RAISE EXCEPTION 'Super-admin access required' USING ERRCODE='42501';
  END IF;
  SELECT id INTO target_uid FROM auth.users WHERE lower(email)=lower(trim(target_email)) LIMIT 1;
  IF target_uid IS NULL THEN RETURN json_build_object('error','No user found with that email. They must sign up first.'); END IF;
  INSERT INTO public.admins(user_id,email,is_super_admin) VALUES(target_uid,lower(trim(target_email)),false)
    ON CONFLICT(user_id) DO NOTHING;
  RETURN json_build_object('success',true,'user_id',target_uid);
END; $$;

CREATE OR REPLACE FUNCTION public.remove_admin(target_uid UUID)
RETURNS JSON LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admins WHERE user_id=auth.uid() AND is_super_admin=true) THEN
    RAISE EXCEPTION 'Super-admin access required' USING ERRCODE='42501';
  END IF;
  IF target_uid=auth.uid() THEN RETURN json_build_object('error','You cannot remove yourself.'); END IF;
  DELETE FROM public.admins WHERE user_id=target_uid AND is_super_admin=false;
  RETURN json_build_object('success',true);
END; $$;


-- Preserve administrative access during rollout without selecting an arbitrary
-- user: when exactly one existing admin exists and no Super Admin exists,
-- promote that sole existing admin. Multiple-admin databases require an
-- explicit trusted-owner choice documented below.
DO $$
DECLARE
  admin_total BIGINT;
  super_admin_total BIGINT;
BEGIN
  SELECT count(*), count(*) FILTER (WHERE is_super_admin = true)
    INTO admin_total, super_admin_total
  FROM public.admins;

  IF super_admin_total = 0 AND admin_total = 1 THEN
    UPDATE public.admins
      SET is_super_admin = true
      WHERE user_id = (SELECT user_id FROM public.admins LIMIT 1);
  ELSIF super_admin_total = 0 AND admin_total > 1 THEN
    RAISE NOTICE 'No Super Admin selected: multiple admins exist. A trusted database owner must choose and promote the intended Super Admin before using admin-management features.';
  END IF;
END $$;

DROP FUNCTION IF EXISTS public.bootstrap_super_admin(TEXT);
REVOKE EXECUTE ON FUNCTION public.check_auto_disable() FROM PUBLIC,anon,authenticated;
REVOKE EXECUTE ON FUNCTION public.get_site_status() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.get_site_status() TO anon,authenticated;
GRANT EXECUTE ON FUNCTION public.get_site_status() TO service_role;
REVOKE EXECUTE ON FUNCTION public.get_developer_control_data() FROM PUBLIC,anon,authenticated;
REVOKE EXECUTE ON FUNCTION public.set_site_active(BOOLEAN) FROM PUBLIC,anon,authenticated;
REVOKE EXECUTE ON FUNCTION public.update_site_control(BOOLEAN,BOOLEAN,TIMESTAMPTZ,INTEGER,NUMERIC,TEXT,TEXT) FROM PUBLIC,anon,authenticated;
REVOKE EXECUTE ON FUNCTION public.record_developer_payment(NUMERIC,TEXT) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.get_developer_control_data() TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_site_active(BOOLEAN) TO authenticated;
GRANT EXECUTE ON FUNCTION public.update_site_control(BOOLEAN,BOOLEAN,TIMESTAMPTZ,INTEGER,NUMERIC,TEXT,TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.record_developer_payment(NUMERIC,TEXT) TO authenticated;
REVOKE EXECUTE ON FUNCTION public.get_admins() FROM PUBLIC,anon,authenticated;
REVOKE EXECUTE ON FUNCTION public.add_admin_by_email(TEXT) FROM PUBLIC,anon,authenticated;
REVOKE EXECUTE ON FUNCTION public.remove_admin(UUID) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.get_admins() TO authenticated;
GRANT EXECUTE ON FUNCTION public.add_admin_by_email(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remove_admin(UUID) TO authenticated;

-- Trigger/event-trigger functions must not be callable as browser RPC endpoints.
REVOKE EXECUTE ON FUNCTION public.handle_new_customer() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.update_orders_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;

COMMIT;
