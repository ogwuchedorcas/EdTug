# EdTug handoff: finishing the "big 3" in Claude Code

Written 28 Dec 2026 at the end of a long chat session. Read this whole file
before changing anything. The full to-do list lives in the claude.ai project
doc `claude/edtug_todo.md`; this note covers only the three features below.

The big 3:

1. Google sign-in (guest -> Google account, and returning players)
2. Online multiplayer (two phones, Firebase Realtime Database)
3. AI quiz from uploaded notes (Cloud Function + Gemini)

---

## 1. How to work with me (the developer)

I'm the solo developer, early in computer science, and I want to understand
every change.

- Explain the design and each decision in plain language first, with
  analogies, before the code. Longer, more detailed explanations are better
  than short ones. If I say "I don't understand", re-explain with an analogy
  before writing more code.
- Don't ask me "check yourself" questions. I'll ask if I'm lost.
- Don't guess file names or contents: open the file. When you edit, show
  exactly what changed.
- After every edit, list every file you created or changed.
- Say plainly what you could not test or verify. Verify anything that
  changes over time (package versions, Firebase pricing, Play policies)
  before relying on it. Read the real error in a log before guessing.
- Every "refused" test needs an "accepted" sibling test.
- Never ask me to paste secrets (API keys, passwords, tokens).
- Sample notes used with the free-tier Gemini key must be non-personal.
- I decide child-safety matters. Don't decide them for me.
- Don't pay twice, and never create a second Firebase or Google Cloud
  billing account.
- I get tired in long debugging sessions. When a problem drags on, suggest
  a stopping point and what can wait.

## 2. Environment

- Windows, PowerShell, Android Studio; testing on an Android emulator
  (`sdk gphone64 x86 64`). The app is slow and choppy on the emulator in
  debug mode. Judge smoothness on a real phone with `flutter run --profile`.
- Flutter 3.47.6 (stable), Dart 3.13.5.
- Build problem, possibly fixed already: on 28 Dec Gradle 8.14 refused
  Java 25. Android Studio's bundled Java (`jbr`) is broken (missing
  `lib\jvm.cfg`). The fix was to install Temurin JDK 21 and run
  `flutter config --jdk-dir="C:\Program Files\Eclipse Adoptium\jdk-21..."`.
  If `flutter run` still fails with a Java/Gradle message, that's the cause.
  Android Studio also needs a repair or reinstall for builds from the IDE.
- Firebase project: `edtug-f46f0`. Services in use:
  - Auth: anonymous accounts, plus Google
  - Firestore: content, packs, `users/{uid}`, notes sets, usage
  - Realtime Database: online rooms
  - Cloud Functions v2: Node 24
- Emulators (`firebase.json`): Auth 9099, Functions 5001, Firestore 8080,
  Database 9000, UI on. `singleProjectMode` is on.
- **The app is currently pointed at the emulators.** In
  `lib/debug/emulator_setup.dart`, `_wantEmulators = true`. This only applies
  to debug builds; the Android emulator reaches the PC at `10.0.2.2`. Set it
  to `false` to test against the real project.
- State: Riverpod 3 (`ref.watch` in build, `ref.read` in handlers).
  Game: Flame. Animations: Rive 0.14 (`rive: ^0.14.11`; call
  `RiveNative.init()` in main).

## 3. App shape, so you can find things

- `lib/main.dart`: Rive init, Firebase init, emulator hook,
  `ProviderScope` with `SharedPreferences`, then `AuthRetry(RootGate())`.
- `lib/screens/root_gate.dart` -> onboarding (`onboarding_flow.dart`:
  welcome, sign-in, player setup) or `main_shell.dart` (tabs: Home, Study,
  Profile; Profile is still a "coming soon" placeholder).
- Every player gets an **anonymous Firebase account** at first launch
  (`ensureSignedIn`). Google sign-in *links* to it, so the uid normally
  stays the same.
- Design: Figma file `zDRKU7WQXJt6QBKYpuzBti`, page "EdTug v3" (node
  431:4436). Frame numbers below (13–18, 30–40) refer to it. Theme tokens
  are in `lib/theme/` (`AppColors`, `AppText`, `AppRadius`, `AppShadows`,
  `AppMotion`). Use them; don't hard-code colours or text styles.

---

## 4. Feature 1: Google sign-in

**Where it lives**

- `lib/core/services/auth_service.dart`: the `AuthService` interface and the
  `GoogleAuthResult` enum (`linked`, `signedInToExisting`, `cancelled`).
- `lib/data/firebase_auth_service.dart`: the real implementation.
  Uses `google_sign_in ^7.2.0`: `GoogleSignIn.instance.initialize()`, then
  `authenticate()`, then an ID token, then `GoogleAuthProvider.credential`.
  It tries `linkWithCredential` first (guest becomes Google, same uid).
  On `credential-already-in-use` it asks "Switch accounts?", deletes the
  anonymous user and signs in to the existing one.
- `lib/widgets/google_sign_in_flow.dart`: shared UI flow. It shows the
  switch-confirm dialog, then invalidates `uidProvider` and `setsProvider`.
  After a switch it restores the profile from the cloud, or uploads this
  phone's profile.
- Screens: `sign_in_screen.dart` (frame 02; Google, Facebook and email
  buttons; Facebook and email are not built), the Home "Save my progress"
  card, and the sign-in card in `upload_notes_screen.dart` (frame 14).
- Profile storage: `local_profile_repository.dart`,
  `firestore_profile_uploader.dart`, `profile_providers.dart`
  (`profileSyncProvider`, `restoreFromCloud`).

**Known gaps (from the to-do list)**

- Retrying sign-in mid-session; `auth_retry.dart` exists, so check what it
  covers.
- Orphaned `users/{uid}` docs: when the anonymous user is deleted on a
  switch, its Firestore data stays behind.
- Progress (streak, goals, Continue studying) lives **only on the phone**
  (`lib/providers/progress_provider.dart`, shared_preferences key
  `study_progress_v1`). It should sync to the account for signed-in players
  and survive an account switch.
- Google branding on the button, and the footnote wording.
- The Auth emulator has no real Google sign-in.
  `signInAsTestUser()` (email/password, emulator only) stands in for it.
  Real Google sign-in must be tested against the real project, with the
  SHA-1/SHA-256 fingerprints registered in Firebase.
- Before release: an account settings screen with account deletion (Play
  requires this; verify the current policy), and a COPPA / Play Families
  review. The Under-13 note on the sign-in screen is a placeholder for
  that decision, which is mine to make.

**Done means**

- A guest links Google and keeps their uid, profile, notes sets and
  progress.
- A returning player on a new phone gets their profile back, after a clear
  "switch accounts?" choice.
- Cancelling at any point leaves everything unchanged.
- Each of these paths has a refused/accepted test pair where it can be
  unit-tested.

---

## 5. Feature 2: Online multiplayer

**How it works**

- Realtime Database, with paths `rooms`, `keys`, `decks` and `answers`; see
  `database.rules.json`.
- Each player gets their own private questions. A player's deck is
  committed to `decks/{code}/{roundId}/{uid}`, and answers go to
  `answers/...`.
- Points are claimed under `rooms/{code}/points/...`. Presence and
  "connection lost" are tracked under `rooms/{code}/presence/{uid}`.
- The opponent's question must never be shown on the other phone.

**Where it lives**

- `lib/core/online/`:
  - `online_room.dart`, `room_parser.dart`: room data
  - `online_deck.dart`, `answer_encoder.dart`: decks and answers
  - `online_ids.dart`: room codes (6 characters)
  - `online_round_view.dart`, `online_match_state.dart`: what the screens show
  - `online_constants.dart`: timings
- `online_constants.dart` **must match `database.rules.json`**: 600 ms
  answer gap, 2 s answer grace, 4 s claim grace, 45 s "whistle" when the
  opponent is lost. Change both together.
- `lib/data/firebase_online_room_service.dart` (all database reads and
  writes) and `lib/data/realtime_database.dart`.
- `lib/providers/online_match_provider.dart`: `OnlineMatchNotifier`, with
  `hostRoom`, `joinRoom`, `readyUp`, `hostStart`, `leave`, the round driver
  and the whistle.
- Screens (all restyled to v3, frames 30–40): `online_hub_screen`,
  `online_create_screen`, `online_join_screen`, `online_waiting_room`,
  `online_match_screen`, `online_results_screen`.
- Tools: `tools/rtdb_lab` (includes the guest script, `guest.js`),
  `tools/rules_test`. Tests: `test/online_core_test.dart`,
  `test/online_ids_test.dart`, `test/room_parser_test.dart`.

**What's left (from the to-do list)**

- A1: test the whistle with the real screens. A2: remove the TEMPORARY
  `probeRealtimeDatabase()` in `lib/debug/emulator_setup.dart`. Then play a
  normal full match against the guest script.
- Key drift: one upload should write content and keys with the same
  version. Not applied yet. The emulator currently uses bundled content.
- Small fixes:
  - a readable error when committing a deck fails
  - leaving the seat before round 1
  - a clean-up script for old rooms and keys
  - a check that the rules refuse changes they should
  - tune the placeholder timings (600 ms, 2 s / 4 s, 5 s, 45 s)
- Left out of the v3 restyle:
  - a Share button for the room code (needs the `share_plus` package; Copy
    works now)
  - Accuracy and combo stats on the online result (not recorded yet)
  - Rematch
- Online matches don't count towards the streak or goals yet.
- Local matches pause 1.8 s on the rope (winner cheers, loser slumps)
  before the result; online doesn't do this yet.
- Before release:
  - deploy the database rules
  - real keys
  - a smoke test on the real database
  - App Check
  - watch the free (Spark) plan's connection limit
- Later: playing "My notes" sets online, and matchmaking.

**Done means**

- Two real phones can create, join, ready up, play, lose connection,
  reconnect, have the whistle blown, and see results.
- Rules refuse cheating writes (each refusal test with an accepted sibling).
- No stuck rooms are left behind.

---

## 6. Feature 3: AI quiz from uploaded notes

**How it works**

- The app sends the file as base64, plus subject and set name, to the
  callable function `generateQuiz` (`functions/index.js`).
- The function:
  - refuses anonymous users ("Sign in with Google to upload notes")
  - checks sizes: 5 MB file, 60,000 characters of notes, a minimum word
    count
  - extracts the text: PDF via `unpdf`, DOCX via `mammoth`
    (`functions/lib/extract_text.js`)
  - takes one allowance from 3 free sets per month, in a transaction on
    `users/{uid}/usage/{yyyy-mm}`
  - builds the prompt (`build_prompt.js`) and calls Gemini (`gemini_ai.js`,
    `@google/genai`, key in the secret `GEMINI_API_KEY`)
  - cleans and validates the questions (`sanitize_generated.js`,
    `validate_question.js`), and rejects repeated question openings
    (`check_repetition.js`)
  - fails and refunds below 5 good questions
  - saves to `users/{uid}/sets/{setId}`
- Notes are never stored or logged.
- App side:
  - `lib/data/cloud_quiz_service.dart` and `fake_quiz_service.dart`
  - `lib/providers/quiz_providers.dart`: `useFakeQuiz` is currently
    **false**, so the app calls the real function (the emulator, while
    `_wantEmulators` is true). `setsProvider` holds the "Your Notes" list.
- Screens:
  - `upload_notes_screen.dart` (frames 13–17; phases idle, signIn,
    generating, success, error)
  - `widgets/note_details_sheet.dart` (quiz settings)
  - `review_screen.dart` (frame 18; remove questions with Undo, Save & play,
    Save for later)
- Function tests and scripts: `functions/test_*.js` (`test_real_ai.js` calls
  the real model; use non-personal sample notes only).

**What's left (from the to-do list)**

- **Changed on 2026-12-28: the server moves to Vercel (free Hobby plan), not
  Blaze.** Blaze asked for a $30 prepayment. Only the quiz server moves;
  accounts and data stay in Firebase. "How it works" above is out of date here:
  - the recipe is `functions/lib/make_quiz.js`; `functions/api/` is the Vercel
    door and `functions/index.js` is a spare Firebase door
  - the app sends the raw file (4 MB limit) from `quiz_server_client.dart`
  - new limits: 50 AI calls a day in total (`DAILY_AI_LIMIT`), 10 tries a day
    per player
  - tests: emulators (auth, firestore), then `npm test` in `functions/`;
    `npm run local` runs the server with the pretend AI
- To go live:
  - (done) AI: Claude Haiku 5.5 (`functions/lib/claude_ai.js`), because Gemini's
    terms rule out apps under-18s are likely to use
  - create the Vercel project with `functions` as its root folder
  - set the secrets `FIREBASE_SERVICE_ACCOUNT` and `ANTHROPIC_API_KEY`
    in Vercel
  - put the address in `_liveQuizServer` (`cloud_quiz_service.dart`)
  - smoke test, including an anonymous token after linking
  - a clear "balance empty / limit reached" message in the app
- Remove the TEMPORARY `_DebugScenarioPicker` on the upload screen (it shows
  only when `useFakeQuiz` is true) and keep `useFakeQuiz = false`.
- Parked hardening:
  - garbled PDFs, password-protected PDFs, DOCX zip bombs
  - checking the subject id against real subjects
  - tuning `WORDS_PER_QUESTION`
  - choosing the function region
  - Firestore rules for editing sets
  - deleting sets and usage when an account is deleted

**Done means**

- A Google-signed-in player uploads a PDF, DOCX or pasted text. They get a
  set, review it, play it, and find it again under My Notes.
- Every failure shows a clear message and refunds the allowance:
  - too short or too long
  - unreadable file
  - limit reached
  - model failure
- Notes are never stored or logged.

---

## 7. Recent work that hasn't been checked on a device yet

So you know what's new if something looks off:

- Tugsy in Rive: `assets/rive/Tugsy.riv`, `lib/widgets/tugsy_rive.dart`.
- The two boys on the rope: `assets/rive/Tuggers.riv`,
  `lib/game/tug_stage.dart`.
- Page and screen animations: `lib/theme/app_motion.dart`,
  `lib/widgets/entrance.dart`, `lib/widgets/rotating_sunburst.dart`, and
  OpenContainer on Home (package `animations ^3.0.0`).
- Home extras: `lib/core/models/study_progress.dart`,
  `test/study_progress_test.dart`.
- Countdown: `test/match_countdown_test.dart`.

Design and animation polish is deliberately parked; the big 3 come first.

## 8. Suggested order

1. Make sure `flutter run` builds (the Java fix above).
2. Google sign-in on the real project (fingerprints, link, switch,
   restore), then progress sync to the account.
3. AI notes: once Blaze is on, deploy and smoke test, then the hardening
   list.
4. Online: the A1/A2 steps, a full match with the guest script, then two
   real phones, then the small fixes and the release items.
