# Medtech Solutions — Admin User Guide

## Logging in

Visit `/admin/login`, enter your email and password, and sign in. Creating an account does not grant administrative access. An authorized Super Admin must add an existing user through **Manage Admins**.

### First Super Admin

The initial Super Admin is provisioned by a trusted database owner, not by the first person who registers or signs in. Create the intended account, verify it, then run the one-time SQL in the root `README.md` using its exact email address.

## Dashboard and administration

The dashboard provides product, repair-service, order, review and administrator management. The `admins` table controls dashboard access. The database RPCs independently check caller membership; frontend route guards are only a convenience.

## Developer control

The `/dev/control` panel is restricted to an authenticated Super Admin. It uses database-checked RPCs to read settings, change site availability, save settings and record payments. Do not configure a browser URL key or `VITE_DEV_CONTROL_KEY`.

Apply `supabase/migrations/013_security_hardening.sql` after migration 012. Direct browser read/write access to `site_control` and `payment_history` is intentionally revoked.

## Admin management

Only Super Admins can add or remove admin accounts. The new admin must first register and verify their email. The database RPC verifies Super Admin membership even if a caller bypasses the UI.


### Existing Admin Access During Migration

Migration 013 promotes the sole existing admin to Super Admin only when exactly one admin exists and no Super Admin is already configured. It does not choose between multiple admin accounts. If multiple admins exist with no Super Admin, ask the trusted database owner to select the correct account and follow the one-time SQL in the repository README.
