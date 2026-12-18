# Test database setup

Use a disposable Supabase project for testing. Apply the numbered migrations in `supabase/migrations/` in order, including `013_security_hardening.sql`.

Provision a test Super Admin using the one-time SQL in the repository README. Sign in through `/admin/login`, then open `/dev/control`.

Do not run the former anonymous-access SQL snippets. Do not expose developer-control access through a URL query parameter or a `VITE_*` environment variable.
