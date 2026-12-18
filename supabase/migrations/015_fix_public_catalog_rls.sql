-- Fix public catalog visibility without exposing admin membership.
-- The previous FOR ALL policies were granted to PUBLIC. PostgreSQL evaluated
-- their admins-table predicate during anonymous SELECTs, breaking catalog reads.
BEGIN;

DROP POLICY IF EXISTS "admin write products" ON public.products;
CREATE POLICY "admin write products"
  ON public.products
  FOR ALL
  TO authenticated
  USING (EXISTS (SELECT 1 FROM public.admins a WHERE a.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM public.admins a WHERE a.user_id = auth.uid()));

DROP POLICY IF EXISTS "admin write product_media" ON public.product_media;
CREATE POLICY "admin write product_media"
  ON public.product_media
  FOR ALL
  TO authenticated
  USING (EXISTS (SELECT 1 FROM public.admins a WHERE a.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM public.admins a WHERE a.user_id = auth.uid()));

COMMIT;
