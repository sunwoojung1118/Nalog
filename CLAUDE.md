# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

This is a SwiftUI iOS app with one Swift Package dependency (`Supabase`). Build and run exclusively through Xcode — open `Nalog ios.xcodeproj`.

**New `.swift` files are auto-included in the build.** The project uses `PBXFileSystemSynchronizedRootGroup`, so any `.swift` file dropped into `Nalog ios/` (or a subdirectory) compiles automatically — no edits to `project.pbxproj` needed.

**Type-checking a single file without Xcode** (useful for quick syntax validation):
```bash
swiftc -typecheck "Nalog ios/Views/WriteView.swift"
```
`swiftc` standalone cannot resolve cross-module types (`AuthViewModel`, `ProfileViewModel`, `WeekPublished`, `Color.nalog`, etc.) or the Supabase SDK. These show as errors but compile fine in Xcode. Use this only to catch local syntax mistakes.

There are no runnable test commands from CLI — `Nalog_iosTests` and `Nalog_iosUITests` contain only Xcode template stubs.

---

## Backend — Supabase

**Config:** `Config.swift` holds the project URL and anon key. `SupabaseManager.swift` exposes a single global `let supabase = SupabaseClient(...)` used everywhere.

### Database schema

| Table | Key columns |
|---|---|
| `profiles` | `id` (UUID, FK → auth.users), `display_name`, `handle` (unique), `bio`, `avatar_url`, `aspires text[]`, `streak int` |
| `follows` | `follower_id`, `followed_id` |
| `week_published` | `user_id`, `year`, `week_number`, `title`, `weekly_note`, `day_1_title…day_7_title`, `day_1_body…day_7_body`, `published_at`, `updated_at` |

`week_published` uses `(user_id, year, week_number)` as the natural unique key for upsert conflict resolution.

A trigger `on_auth_user_created` auto-inserts a `profiles` row (using the email prefix as initial `handle` and `display_name`) when a new auth user is created.

### RLS gotcha

Supabase upsert requires **both** an `INSERT` policy **and** an `UPDATE` policy. A missing `INSERT` policy silently swallows the upsert without error. Always create both when adding a write path.

### Services (`Nalog ios/Services/`)

Static structs — one per domain. All methods are `async throws`.

| Service | Responsibility |
|---|---|
| `ProfileService` | `fetchProfile(userId:)`, `upsertProfile(userId:displayName:handle:bio:aspires:)` |
| `FeedService` | `fetchFriendNalogs(userId:)`, `fetchOwnNalogs(userId:)` |
| `SearchService` | `searchProfiles(query:)`, `searchNalogs(query:)` |
| `FollowService` | `follow`, `unfollow`, `isFollowing`, `followerCount`, `followingCount` |
| `WriteService` | `loadDraft(userId:year:weekNumber:)`, `saveDraft(_:)`, `publish(entryId:)`. Owns `WeekDraft: Encodable` (the upsert payload struct). |

---

## Architecture

**Entry point:** `Nalog_iosApp` → `ContentView` (auth gate) → tab views or `SignInView`.

### Auth gate (`ContentView`)

`ContentView` owns auth routing:
- `authVM.isLoading` → `ProgressView`
- `authVM.session == nil` → `SignInView` (sign in + sign up on same screen, toggled)
- session present → `mainTabView` (floating tab bar + `fullScreenCover` WriteView)

`AuthViewModel` (global `@EnvironmentObject` injected at app root) wraps Supabase auth state via `authStateChanges` async stream. It also has `pendingSignUpMode: Bool` — set to `true` by the dev tool "Sign in as New Account" to force the next `SignInView` appearance into sign-up mode.

### ViewModels (`Nalog ios/ViewModels/`)

All are `@MainActor class … : ObservableObject` with `@Published` state. Views create them as `@StateObject`. Use `async let` for parallel service fetches.

| ViewModel | Feeds | Key computed |
|---|---|---|
| `HomeViewModel` | `HomeView` | Buckets friend nalogs into `friendNalogs` (last week, published), `recentFriendEntries` (this week), `olderFriendNalogs`. Exposes `weeklyDone: [Bool]`, `weekLabel(for:)`, `weekRange(for:)`. |
| `SearchViewModel` | `SearchView` | Owns `enum SearchMode: String, CaseIterable` (not in SearchView). Calls search services on `.onChange`. |
| `ProfileViewModel` | `ProfileView` | Loads profile + published nalogs + follow counts. |

### Navigation

`ContentView` owns a custom floating tab bar (liquid-glass capsule + `+` circle button). Tabs switch between `HomeView`, `CommunityView`, `SearchView`, `ProfileView` via a `switch` on `@State selectedTab`. The write flow is a `fullScreenCover` over all tabs.

---

## Views

### `HomeView`

Wired to `HomeViewModel`. Three sections: profile banner (streak, weekly dot tracker, aspire pills), "Last Week's Nalog" `LazyVGrid`, vertical feed ("New Logs & Old Nalogs"). Feeds `NalogDetailView` via `NavigationLink`. Has a `timeAgo(from:)` helper for relative timestamps.

### `WriteView` (~900 lines)

Core journaling screen. Owns all state for the current week's draft (today text, per-day arrays, habit arrays). On appear loads via `WriteService.loadDraft`; saves via `WriteService.saveDraft`. Publish sets `published_at` via `WriteService.publish`. Five separate `@FocusState` vars; `anyKeyboardUp` (their union) collapses the habit widget.

`Color.nalog` and `Color.nalogDark` are defined as `extension Color` at the top of this file and are visible across the entire module.

### `ProfileView`

Uses `ProfileViewModel`. Contains two embedded private structs at the bottom of the file:
- `NalogWeekDetailView` — read-only nalog week detail (also used from nalog history cards)
- `EditProfileSheet` — mirrors the profile header layout with editable fields. Handle field enforces lowercase + alphanumeric/underscore only via `.onChange`. Shows save errors in an alert (unique constraint → "handle already taken" message). `#if DEBUG` toolbar item exposes dev tools (sign in as User 1, sign in as new account, sign out).

### `SearchView`

`SearchMode` enum lives in `SearchViewModel.swift`, not here. Mode pills drive the query type. Converters `toPerson(_:)`, `toSearchNalog(_:)`, `toSearchLog(_:)` bridge Supabase models to local display structs.

### `CommunityView`

UI-complete but not yet wired to a backend model. No Supabase tables for communities yet.

### `SignInView`

Single screen for both sign in and sign up (toggled). On sign-up success, calls `ProfileService.upsertProfile` with the display name and an auto-derived handle (lowercased, alphanumeric only, from the name field).

### `NalogDetailView`, `ExploreView`, `NotificationsView`

Stub views; not yet wired to real data.

---

## Theme

```swift
Color.nalog     // #FE7743 — primary orange accent
Color.nalogDark // #CD501C — darker orange
```

Both defined in `WriteView.swift`, visible across the entire module. SourceKit on macOS falsely reports `Type 'Color' has no member 'nalog'` in all other files — safe to ignore.

**Card design system** (used throughout):
- Background: `.ultraThinMaterial` (+ `Color.nalog.opacity(0.04)` tint for Nalog cards)
- Corners: `RoundedRectangle(cornerRadius: X, style: .continuous)` — always use `.continuous`
- Shadow: `.shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 3)`
- Border: `.strokeBorder(Color.secondary.opacity(0.07), lineWidth: 0.5)`

---

## iOS-only APIs & SourceKit false positives

SourceKit on macOS flags cross-file extensions and iOS-only APIs. Known safe-to-ignore errors:

- `Cannot find type 'AuthViewModel'`, `'ProfileViewModel'`, `'HomeViewModel'`, `'SearchViewModel'` — cross-file types, fine in Xcode
- `Type 'Color' has no member 'nalog'` / `'nalogDark'` — cross-file extension, fine in Xcode
- `No such module 'Supabase'` — SDK only resolves inside Xcode

Avoid these patterns to prevent real iOS-only API errors:
- Use `.toolbar(.hidden, for: .navigationBar)` — not `navigationBarHidden(_:)`
- Use `Color.secondary.opacity(...)` — not `UIColor`
- Use `.containerRelativeFrame` — not `UIScreen`
- Use `Color.white`, `Color.primary`, `Color.secondary` in ternary `foregroundStyle` — bare `.white` / `.primary` resolve to `HierarchicalShapeStyle` and cause build errors in ternary expressions

**Vocabulary:** the app uses **"aspire"** everywhere, not "goal".

---

## Repository layout

- `Nalog ios/` — the active SwiftUI app (this is Nalog).
- `supabase/migrations/` — the live schema the iOS app uses (exported from the Supabase project). Add new schema changes here.
- `legacy-web/` — archived Expo web app that used to live at the root of this repo. Reference only; don't edit or build it.
  Its `supabase/migrations` describe the old web schema and must not be run against the production project.
