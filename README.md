# Barber Shop Booking MVP

Cross-platform Flutter MVP for barber shop booking with:

- Arabic-first RTL UI with English toggle
- Supabase Auth, Postgres, and Realtime
- Riverpod state management
- Multi-barber scheduling
- Single super admin management for all barbers
- Database-level double-booking prevention

## Project Structure

```text
.
├── lib
│   ├── main.dart
│   └── src
│       ├── app.dart
│       ├── core
│       │   ├── app_theme.dart
│       │   └── localization
│       │       └── app_localizations.dart
│       ├── data
│       │   ├── models.dart
│       │   └── repositories.dart
│       ├── features
│       │   ├── admin
│       │   │   └── admin_shell.dart
│       │   ├── auth
│       │   │   └── auth_screen.dart
│       │   └── user
│       │       └── user_shell.dart
│       ├── state
│       │   └── providers.dart
│       └── ui
│           └── common.dart
├── supabase
│   ├── config.toml
│   ├── functions
│   │   └── manage-barbers
│   │       └── index.ts
│   └── migrations
│       └── 0001_initial_schema.sql … 0008_my_booking_feed.sql (run in order)
├── .env
├── .env.example
├── analysis_options.yaml
└── pubspec.yaml
```

## Features Included

### User

- Sign up / login
- Select barber
- Select date
- View live available slots
- Confirm booking
- View and cancel own bookings

### Barber

- Exists as a bookable staff profile
- Owns slots and bookings in the data model
- Does not manage schedules directly in this version

### Super Admin

- The only admin in the system
- Switch between barber profiles
- Set working hours for any barber
- Generate and manage slots for any barber
- Create barber accounts through an Edge Function
- Deactivate barber accounts
- View bookings filtered by barber profile

## Supabase Setup

This app is configured for project ref **`bxvpvlbljarbrmxzskgg`** (`https://bxvpvlbljarbrmxzskgg.supabase.co`). The Flutter client reads **`SUPABASE_URL`** and **`SUPABASE_ANON_KEY`** from `.env` (see `.env.example`).

### 1. Database schema

In the Supabase SQL editor (or via `psql` using your database password in place of `[YOUR-PASSWORD]` in the direct connection string), run **every** migration in numeric order:

`0001_initial_schema.sql` through `0008_my_booking_feed.sql` under `supabase/migrations/`.

Alternatively, with the [Supabase CLI](https://supabase.com/docs/guides/cli):

```bash
npx supabase login
npx supabase link --project-ref bxvpvlbljarbrmxzskgg
npx supabase db push
```

Use the **database password** from the Supabase dashboard when `link` or `db push` prompts for it.

### 2. Edge Function deploy

Hosted Edge Functions already receive **`SUPABASE_URL`**, **`SUPABASE_ANON_KEY`**, and **`SUPABASE_SERVICE_ROLE_KEY`** from the platform. The CLI will **not** let you set custom secrets whose names start with `SUPABASE_` (they are reserved), so you do **not** need to run `secrets set` for those.

Deploy the function (from the project root; use `cmd /c "…"` on Windows if PowerShell blocks `npx`):

```bash
npx supabase functions deploy manage-barbers --project-ref bxvpvlbljarbrmxzskgg
```

A warning that Docker is not running is normal; the CLI can still upload the bundle to your project.

### 3. Flutter `.env`

Copy `.env.example` to `.env` if needed; it should contain:

```env
SUPABASE_URL=https://bxvpvlbljarbrmxzskgg.supabase.co
SUPABASE_ANON_KEY=<publishable_or_anon_key_from_dashboard>
```

If you ever paste **service_role** or **secret** keys in chat or commit them to git, rotate them immediately in the Supabase dashboard.

### Smoke-test Auth users (optional)

Tests and `tool/repository_smoke.dart` expect a **super admin** `a@admin.com` / `admin1234` and a customer `emad@test.com` / `emad1234`. After migrations, create them once (requires **service role** JWT — never embed it in the shipped app):

```bash
dart run tool/bootstrap_smoke_accounts.dart
```

Provide `SUPABASE_SERVICE_ROLE_KEY` via environment variable, an optional line in your **gitignored** `.env`, or a one-line **gitignored** `.secrets_local` file containing only the JWT.

Then run:

```bash
flutter test test/repository_smoke_test.dart
dart run tool/repository_smoke.dart
```

`integration_test/app_smoke_test.dart` needs a device target that supports integration tests (for example an Android emulator); **Chrome** and **Windows desktop** targets are not supported for that harness on many Flutter versions.

## Database Notes

### Double-booking protection

- Partial unique index on `bookings(slot_id)` for active states
- Partial unique index on `bookings(user_id, booking_date)` for one active booking per user per day
- `book_slot()` locks the slot row with `FOR UPDATE`
- `book_slot()` rejects a second active booking on the same day for the same user
- Slot availability is flipped immediately after successful insert
- `cancel_booking()` releases the slot back only when cancellation succeeds

### Working hours and slot generation

- `working_hours` defines weekly availability per barber
- `generate_time_slots(barber_id, start_date, end_date)` creates non-overlapping slots
- `time_slots` are unique on `(barber_id, start_at, end_at)`

## Example Supabase Queries

### Read active barbers

```sql
select id, full_name, email
from public.users
where role = 'BARBER' and is_active = true
order by full_name;
```

### Read slots for one barber on one day

```sql
select *
from public.time_slots
where barber_id = :barber_id
  and slot_date = :slot_date
  and is_enabled = true
order by start_at;
```

### Book a slot safely

```sql
select * from public.book_slot(:slot_id);
```

### Cancel a booking

```sql
select * from public.cancel_booking(:booking_id);
```

### Generate slots from working hours

```sql
select public.generate_time_slots(:barber_id, :start_date, :end_date);
```

## Flutter Run Instructions

1. Install Flutter and add it to `PATH`.
2. From the project root:

```bash
flutter pub get
flutter run
```

If this repository started as an empty folder on your machine, generate the native wrappers once before the first run:

```bash
flutter create .
```

Run that command only before adding your own platform-specific customizations.

## Deployment

### Android APK

```bash
flutter build apk --release
```

### Android App Bundle

```bash
flutter build appbundle --release
```

### iOS

```bash
flutter build ios --release
```

Then open `ios/Runner.xcworkspace` in Xcode for signing and archive upload.

## UX / Design Direction Applied

- Dark premium barber theme
- Gold accent system
- Rounded cards and action surfaces
- Simple 3-step booking flow
- Arabic default with full RTL support
- Fast feedback for loading and booking state

## Important Production Notes

- Only the super admin should create or deactivate barber accounts
- Only the super admin should manage working hours and slots for barber profiles
- Never expose the service role key in the mobile app
- Realtime is used for `time_slots`, `bookings`, and barber availability updates
- RLS policies and SQL functions are the main enforcement layer, not the UI
