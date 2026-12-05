# legacy-web (archived)

Former Expo/React Native web app, originally at the root of this repo
(moved here when the SwiftUI app became the main codebase). Nalog moved to the native SwiftUI app at the repo root.

Kept for reference only — it is not built or deployed.

**Warning:** `legacy-web/supabase/migrations` describe the *old web* database schema
(`day_N_subtitle`, `day_N_blocks`, composite primary key, …). They do **not** match
the schema the iOS app uses. Do not run them against the production Supabase project.
