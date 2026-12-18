# Medtech Solutions — Developer Guide

## Overview

Medtech Solutions is a full-stack ecommerce web application built with React, TypeScript, Vite, and Supabase. It serves as an online store for tech accessories and medical equipment, with WhatsApp-first ordering, order tracking, customer accounts, and a full admin panel.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Frontend | React 18, TypeScript, Vite |
| Backend / DB | Supabase (PostgreSQL + Auth + Storage) |
| Deployment | Vercel |
| Testing | Vitest, fast-check (property-based) |
| Styling | Inline React styles + CSS modules |

---

## Prerequisites

- Node.js 20+
- npm
- A Supabase project (free tier works)

---

## Local Setup

### 1. Clone the repo

```bash
git clone https://github.com/viper254/medtech-solutions.git
cd medtech-solutions
```

### 2. Install dependencies

```bash
npm install
```

### 3. Configure environment variables

Copy the example file and fill in your Supabase credentials:

```bash
cp .env.example .env
```

Edit `.env`:

```env
VITE_SUPABASE_URL=https://your-project.supabase.co
VITE_SUPABASE_ANON_KEY=your-anon-key
```

Find these in your Supabase project under **Settings → API**.

### 4. Run database migrations

Go to your Supabase project → **SQL Editor** and run each file in `supabase/migrations/` in order:

```
001_initial_schema.sql
002_add_medical_equipment_category.sql
003_admin_management.sql
004_bootstrap_super_admin.sql
005_fix_function_search_paths.sql
006_featured_products.sql
007_orders.sql
008_reviews_and_order_lookup.sql
009_customer_accounts.sql
010_add_others_category.sql
011_repair_service_media.sql
012_developer_control_system.sql
012_fix_rls_policies.sql
013_security_hardening.sql
```

### 5. Start the dev server

```bash
npm run dev
```

The app runs at `http://localhost:5173`.

---

## Project Structure

```
src/
├── components/       # Shared UI components
│   ├── Navbar.tsx
│   ├── ProductCard.tsx
│   ├── ProductReviews.tsx
│   ├── ProtectedRoute.tsx
│   ├── DeliveryStrip.tsx
│   ├── MediaGallery.tsx
│   ├── LoadingSpinner.tsx
│   └── WhatsAppFAB.tsx
├── pages/            # Route-level pages
│   ├── HomePage.tsx
│   ├── CatalogPage.tsx
│   ├── ProductDetailPage.tsx
│   ├── CartPage.tsx
│   ├── SearchResultsPage.tsx
│   ├── RepairServicesPage.tsx
│   ├── ContactPage.tsx
│   ├── DeliveryInfoPage.tsx
│   ├── OrderTrackingPage.tsx
│   ├── CustomerAuthPage.tsx
│   ├── AccountPage.tsx
│   ├── AdminLoginPage.tsx
│   ├── AdminDashboardPage.tsx
│   ├── AdminProductFormPage.tsx
│   ├── AdminRepairServicesPage.tsx
│   ├── AdminOrdersPage.tsx
│   ├── AdminReviewsPage.tsx
│   └── AdminManagePage.tsx
├── store/            # State management
│   ├── cartReducer.ts
│   └── customerAuth.ts
├── lib/
│   └── supabaseClient.ts
├── types/
│   └── index.ts
└── utils/
    ├── whatsapp.ts
    ├── search.ts
    ├── adminFormValidation.ts
    └── usePageTitle.ts
```

---

## Available Scripts

| Command | Description |
|---|---|
| `npm run dev` | Start development server |
| `npm run build` | TypeScript check + Vite production build |
| `npm run preview` | Preview production build locally |
| `npm run test` | Run all tests once |
| `npm run lint` | ESLint check |

---

## Deployment

The app deploys automatically to Vercel on every push to `main`.

**Required Vercel environment variables:**
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY`

Set these in Vercel → Project → Settings → Environment Variables.

**Production branch:** `main`

---

## First-Time Admin Setup

1. Create the initial account using Supabase Authentication (Dashboard → Authentication → Users) or the admin sign-up page.
2. Verify the account email.
3. In the Supabase SQL Editor, run this once, replacing the email with the intended administrator's email:

   ```sql
   INSERT INTO public.admins (user_id, email, is_super_admin)
   SELECT id, lower(email), true
   FROM auth.users
   WHERE lower(email) = lower('admin@example.com')
   ON CONFLICT (user_id) DO UPDATE
     SET email = EXCLUDED.email, is_super_admin = true;
   ```

4. Sign in at `/admin/login`. Registration and sign-in do not grant administrator privileges.
5. The "Manage Admins" feature is available to the provisioned Super Admin.

---

## Testing

Tests use Vitest with property-based testing via fast-check.

```bash
npm run test          # run all tests once
npm run test:watch    # watch mode
```

Test files follow the pattern:
- `*.test.ts` — unit tests
- `*.property.test.ts` — property-based tests


Security note: apply `013_security_hardening.sql` after `012_fix_rls_policies.sql`. Do not restore anonymous access to developer-control tables or configure a `VITE_DEV_CONTROL_KEY`; Vite browser variables are public.


### Existing admin accounts during security migration 013

Migration 013 preserves access safely: if the database has exactly one existing admin and no Super Admin, it promotes that sole existing admin to Super Admin. It does not guess when multiple admins exist. If there are multiple admins and no Super Admin, a trusted database owner must select the intended account and run the one-time provisioning SQL above before admin-management and developer-control features can be used.
