# EdTug to-do list

Last updated: 30 December 2026.
Rebuilt from `HANDOFF_BIG3.md`, the app's code and the Figma page "EdTug v3".
The older list (`claude/edtug_todo.md`, in the claude.ai project) could not be
opened when this was written, so anything that was only there may be missing.

## Done

- [x] Google sign-in, returning players, progress sync
- [x] Online matches: rooms, reconnecting, leaving, database rules deployed
- [x] Tug again (rematch) online, and playing your own notes online
- [x] AI quizzes from notes, live on Vercel with Claude Haiku 5.5
- [x] Local and vs Tugsy matches, Rive animations, 5 topics (101 questions)

## 1. Profile (Figma section "9 · Profile")

### Built on 30 December 2026, not tried on a phone yet

- [x] 41 / 41b / 41d / 41e Profile: signed in, guest, new player, quizzes used up
- [x] 42 Edit profile, with the Tug+ avatars locked
- [x] 43 / 43b Account, 43e Sign out, 43c / 43d Delete account
- [x] 44 Sound & motion: the switches are saved, "Reduce motion" works
- [x] 46 Help & about
- [x] Server: `functions/api/delete-account.js`. It works in the real app only
      after a push to `main` (Vercel deploys from there)

### Still to do

- [ ] Try it on a phone: edit, sign out, sign back in, delete a TEST account
- [ ] Sounds: add the audio files, then the code that plays them
- [ ] Contact address, and the privacy policy and terms web page. Both buttons
      say "Coming soon" until then
- [ ] Open-source licences page (Flutter has one built in)
- [ ] Guests: a way to delete a guest's data too
- [ ] Deleting an account also resets its 3 monthly AI quizzes. The limit of 50
      AI calls a day for everyone still holds
- [ ] Old online rooms can keep a deleted player's nickname until they are
      cleaned up (`tools/content_uploader/clean_rooms.js`)

### Tug+ (paid plan): later. Every upgrade button says "coming soon"

Decided: 30 AI quizzes a month on Tug+.

- [ ] 41c Profile: Tug+ member, and 48 to 48f Tug+ plans
- [ ] Google Play Billing, and the server checking who has paid
- [ ] Locked avatars and themes
      - New avatars also need adding to `database.rules.json` (both seats) and
        deploying BEFORE the app update, or online matches refuse them
- [ ] Ads on the free plan (strict rules if children are in the audience)
- [ ] Move the quiz server off Vercel's free plan (non-commercial use only)
- [ ] Bigger files: the server takes 4 MB today, the design says 5 and 20 MB

## 2. Decisions only Dorcas makes

- [ ] Under 13: is the 7-11 group in the audience? This affects the age
      question, the sign-in note, a parent step, nicknames, shared notes and ads
- [ ] Tug+ and ads: at launch, later, or never

## 3. Must do before publishing

- [ ] Web page for asking to delete an account (Google Play requires it)
- [ ] Privacy policy and terms, online and linked in the app
- [ ] App icon (still Flutter's default) and the name "EdTug" (now "edtug")
- [ ] Release signing key, backed up somewhere safe (now the debug key)
- [ ] App Check
- [ ] Two real phones: a full online match on different networks
- [ ] Google Play developer account
- [ ] Closed test: 12 testers for 14 days in a row (new personal accounts)
- [ ] Report or block a player, if the user-content rules apply

## 4. Should do

- [ ] More questions: the maths topics have 16, 15 and 10
- [ ] Smoothness check on a real phone (`flutter run --profile`)
- [ ] Remove TEMPORARY test code: `upload_notes_screen.dart`,
      `emulator_setup.dart`
- [ ] Replace `test/widget_test.dart` (Flutter's sample, always fails)
- [ ] Harden uploads: garbled PDFs, booby-trapped Word files, real subject ids
- [ ] Stop tracking `tools/rtdb_lab/node_modules` in git
- [ ] Crash reporting
- [ ] Clean up old inactive guest accounts
- [ ] Watch the free Firebase plan's limit on players online at once

## 5. Later

- [ ] Share button for the room code (Copy works)
- [ ] Online matches count towards the streak and goals
- [ ] Accuracy on online results, once accuracy is recorded
- [ ] 1.8 second rope pause before the online result
- [ ] Running score across Tug again
- [ ] Tune the online timings
- [ ] More subjects
- [ ] Matchmaking with strangers
- [ ] Rewrite README.md (still Flutter's default)
