# Nalog

A weekly journaling iOS app built with SwiftUI and Supabase.

Nalog treats the week as the natural unit of reflection. Each day you write a short log; at the end of the week the seven days roll up into a single Nalog that can be published to friends' feeds.

## Features

- Weekly journaling with a block-based editor for each day, plus a weekly title and note
- Streaks and daily completion tracking
- Aspires — goals pinned to your profile
- Social feed of friends' published Nalogs, grouped by week
- Search for people and published Nalogs
- Email auth with auto-provisioned profiles

## Tech Stack

- **SwiftUI** — custom floating tab bar, material-based card design system
- **MVVM** — `@MainActor` view models, static service layer, `async/await` throughout
- **Supabase** — Postgres, Auth, Row Level Security

## Architecture

```
Nalog_iosApp
└── ContentView            auth gate + floating tab bar
    ├── SignInView         sign in / sign up
    ├── HomeView           streak banner, weekly tracker, friend feed
    ├── SearchView         people and Nalog search
    ├── ProfileView        profile, published Nalogs, follow counts
    └── WriteView          full-screen weekly editor (draft → publish)
```

- **Services** — one static struct per domain (`ProfileService`, `FeedService`, `WriteService`, `FollowService`, `SearchService`), all `async throws`, sharing a single Supabase client.
- **ViewModels** — own screen state and bucket raw rows into display models; parallel fetches via `async let`.
- **Database** — `profiles`, `follows`, and `week_published` tables. `(user_id, year, week_number)` is the natural key for a week, so saving a draft is one idempotent upsert. A Postgres trigger creates a profile row on sign-up, and all tables are protected by Row Level Security.

Supabase credentials live in a gitignored `Config.swift` (see `Config.template`) and never touch version control.

## Repository layout

- `Nalog ios/` — the SwiftUI app (active)
- `supabase/migrations/` — database schema
- `legacy-web/` — the earlier Expo web version, archived for reference
