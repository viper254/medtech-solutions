-- Enforce MedTech site suspension at the public Supabase Data API as well
-- as in the React storefront. Run after 013_security_hardening.sql.
BEGIN;

CREATE OR REPLACE FUNCTION public.is_site_active()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  current_state BOOLEAN;
BEGIN
  PERFORM public.check_auto_disable();

  SELECT s.is_active
  INTO current_state
  FROM public.site_control AS s
  WHERE s.id = 1;

  RETURN COALESCE(current_state, TRUE);
END;
$$;

REVOKE EXECUTE ON FUNCTION public.is_site_active() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_site_active() TO anon, authenticated;

-- Public catalog reads stop when the site is suspended. Existing admin
-- FOR ALL policies remain in place, so authorized admins retain access.
DROP POLICY IF EXISTS "public read products" ON public.products;
CREATE POLICY "public read products"
  ON public.products
  FOR SELECT
  TO anon, authenticated
  USING (public.is_site_active());

DROP POLICY IF EXISTS "public read product_media" ON public.product_media;
CREATE POLICY "public read product_media"
  ON public.product_media
  FOR SELECT
  TO anon, authenticated
  USING (public.is_site_active());

DROP POLICY IF EXISTS "public read repair_services" ON public.repair_services;
CREATE POLICY "public read repair_services"
  ON public.repair_services
  FOR SELECT
  TO anon, authenticated
  USING (public.is_site_active());

-- Public order lookup and checkout endpoints are also disabled while the
-- site is suspended. Separate admin/customer policies continue to apply.
DROP POLICY IF EXISTS "public insert orders" ON public.orders;
CREATE POLICY "public insert orders"
  ON public.orders
  FOR INSERT
  TO anon, authenticated
  WITH CHECK (
    public.is_site_active()
    OR EXISTS (SELECT 1 FROM public.admins a WHERE a.user_id = auth.uid())
  );

DROP POLICY IF EXISTS "public insert order_items" ON public.order_items;
CREATE POLICY "public insert order_items"
  ON public.order_items
  FOR INSERT
  TO anon, authenticated
  WITH CHECK (
    public.is_site_active()
    OR EXISTS (SELECT 1 FROM public.admins a WHERE a.user_id = auth.uid())
  );

DROP POLICY IF EXISTS "public lookup order by reference" ON public.orders;
CREATE POLICY "public lookup order by reference"
  ON public.orders
  FOR SELECT
  TO anon, authenticated
  USING (public.is_site_active());

DROP POLICY IF EXISTS "public lookup order_items by order" ON public.order_items;
CREATE POLICY "public lookup order_items by order"
  ON public.order_items
  FOR SELECT
  TO anon, authenticated
  USING (public.is_site_active());

DROP POLICY IF EXISTS "public read approved reviews" ON public.product_reviews;
CREATE POLICY "public read approved reviews"
  ON public.product_reviews
  FOR SELECT
  TO anon, authenticated
  USING (is_approved = TRUE AND public.is_site_active());

DROP POLICY IF EXISTS "public insert reviews" ON public.product_reviews;
CREATE POLICY "public insert reviews"
  ON public.product_reviews
  FOR INSERT
  TO anon, authenticated
  WITH CHECK (public.is_site_active());

-- The Central Control backend uses a server-only key after independently
-- authenticating the allowlisted platform operator in the Safian project.
-- Grant only the columns' table-level operations required by that backend.
GRANT SELECT, UPDATE ON TABLE public.site_control TO service_role;
GRANT SELECT ON TABLE public.payment_history TO service_role;

COMMIT;
