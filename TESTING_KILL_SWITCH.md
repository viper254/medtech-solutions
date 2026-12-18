# Testing site availability controls

Test in a non-production Supabase project first.

1. Apply the migrations in order, including `013_security_hardening.sql`.
2. Provision a test Super Admin using the SQL in `README.md`.
3. Sign in through `/admin/login`.
4. Open `/dev/control` and test status changes, settings updates, and payment records.
5. Verify that anonymous users and ordinary authenticated customers cannot read or modify `site_control` or `payment_history`.

Do not use a URL query key or `VITE_DEV_CONTROL_KEY`; browser-visible values are not credentials. Do not restore anonymous table policies.
