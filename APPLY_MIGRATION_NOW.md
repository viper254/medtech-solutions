# Apply the security migration

After migrations 001–012 have been applied, run `supabase/migrations/013_security_hardening.sql` in the Supabase SQL Editor.

The public `get_site_status()` RPC returns only `is_active`, `customer_message`, `days_until_due`, and `is_overdue`. It does not return `admin_message`. The private developer-control RPCs require an authenticated Super Admin.

Provision the initial Super Admin through the trusted SQL procedure in `README.md`. Do not use the retired first-login bootstrap function or the former URL query-key mechanism.

Run the frontend test suite and verify denied as well as allowed database operations in a test project before deploying to production.
