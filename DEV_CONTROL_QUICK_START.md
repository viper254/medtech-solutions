# Developer Control Panel (secured)

The developer-control panel no longer uses a URL key. Do not configure `VITE_DEV_CONTROL_KEY`: Vite variables are bundled into browser assets and are not secrets.

1. Apply `supabase/migrations/013_security_hardening.sql` after migration 012.
2. Provision the initial Super Admin using the trusted SQL instructions in `README.md`.
3. Sign in with that administrator at `/admin/login`.
4. Open `/dev/control`.

All private reads and writes use database RPCs that independently check Super Admin membership. The browser has no direct table privileges for `site_control` or `payment_history`.
