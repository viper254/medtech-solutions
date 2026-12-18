# Developer control security status

The developer-control feature uses Supabase Auth and database-verified Super Admin RPCs. The old URL query-key mechanism and `VITE_DEV_CONTROL_KEY` are deprecated.

Apply `supabase/migrations/013_security_hardening.sql`. It revokes direct browser access to the control and payment-history tables and limits the public status RPC to non-sensitive fields. Initial Super Admin provisioning is a trusted, manual database operation documented in `README.md`.
