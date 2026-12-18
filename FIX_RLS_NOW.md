# Developer-control security update

The previous SQL in this document is obsolete and unsafe. Never grant `anon` or all `authenticated` users unrestricted access to `site_control` or `payment_history`.

Apply `supabase/migrations/013_security_hardening.sql` after migration 012. It revokes direct browser table access, exposes only a sanitized public site-status RPC, and moves private developer-control operations behind RPCs that verify the caller is a signed-in Super Admin.

Do not restore broad policies such as `USING (true) WITH CHECK (true)` on these tables.
