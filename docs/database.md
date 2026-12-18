# Medtech Solutions — Database and API Security

The application uses Supabase PostgreSQL and Supabase Auth. The React frontend uses the public project URL and anon/publishable key; all exposed tables must be protected by explicit grants and RLS.

## Customer accounts

- `customer_profiles` stores profile information linked to `auth.users`.
- Customers can read and update only their own profile.
- Customers can read only orders and order items associated with their authenticated user ID.
- The `admins` table determines admin membership.

## Admin management RPCs

- `get_admins()` returns the admin list to an authenticated Super Admin only.
- `add_admin_by_email(target_email)` is restricted to Super Admins.
- `remove_admin(target_uid)` is restricted to Super Admins and prevents self-removal.

The former `bootstrap_super_admin(user_email)` function is removed by migration 013. Initial Super Admin provisioning is performed once by a trusted database owner using the SQL in the root README.

## Developer-control RPCs

- `get_site_status()` is a sanitized public read returning site availability, customer message, days until due and overdue status. It does not expose private admin notes.
- `get_developer_control_data()` returns control settings and recent payment history to a Super Admin.
- `set_site_active(p_is_active)` changes site availability for a Super Admin.
- `update_site_control(...)` updates settings for a Super Admin.
- `record_developer_payment(p_amount, p_notes)` records a payment and extends the due date for a Super Admin.

Migration `013_security_hardening.sql` revokes direct `anon` and `authenticated` table privileges on `site_control` and `payment_history`. Each privileged `SECURITY DEFINER` routine checks `auth.uid()` and Super Admin membership internally; EXECUTE permissions are explicitly granted only to the intended roles.

## Security requirements

1. Keep RLS enabled on exposed tables and grant only the operations required by each client.
2. Do not create unrestricted `anon` or `authenticated` policies on developer-control tables.
3. Never put secrets in `VITE_*` environment variables; these are included in the browser bundle.
4. Keep security-definer functions on a fixed search path, check caller authorization inside the function, and revoke default PUBLIC execution.
5. Test allowed and denied operations with anonymous, regular authenticated, admin and Super Admin users in a non-production project.
