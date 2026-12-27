# warket: App Store release

> State file for the `app-store-release` skill. Claude reads it first and updates it at the end of every session.
> ✅ done · ⏳ in progress · 👉 your turn · ⬜ to do
>
> This is audit plan Session 9. The plan (`.claude/plans/audit-plan.md`, local only) adds Session 8b, a new
> logo and Icon Composer icon, between phase 3 and phase 4 here.

## Next session (saved 2026-12-27): waiting for App Review

1.0.0 (1) was sent for review on 2026-12-27, from commit `38e6b20`. The release is manual: once approved, it goes out when
you say. To see how it's going: `asc versions view --version-id 06462626-b774-4560-a00e-e8a13f49e4fe`.

1. ✅ **Screenshots and Spanish.** Texts and seven pictures in en-US, es-ES and es-MX, all in the listing (2026-12-27, your OK).
2. ✅ **`main`.** Merged and the website published, with privacy and support pages (2026-12-27, your OK).
3. ✅ **App Privacy.** Checked and published by Claude in Chrome, at your request (2026-12-27).
4. ✅ `store/publish.sh review --go`: contact, notes and manual release, sent (2026-12-27, your OK).
5. ✅ `store/publish.sh shots --go`: done with step 1
6. ✅ `store/publish.sh build --go`: 1.0.0 (1) uploaded and valid. Without TestFlight, your decision: the robot and you had tested it.
7. ✅ `store/publish.sh check`: 0 errors. `store/publish.sh submit --go`: sent.
8. ⬜ Approved: you say when, and `asc versions release --version-id 06462626-b774-4560-a00e-e8a13f49e4fe --confirm`.

## Quick reference

| | |
|---|---|
| Store name | `warket: Private Watchlist` (your pick, 2026-11-13). No other app is called warket (`asc apps public search`, US) |
| Home-screen name | `warket` (`CFBundleDisplayName`) |
| Bundle ID | `com.blhdes.warket` (permanent), registered 2026-11-13 (id `3U5J3HJ9AT`) |
| Apple ID (App Store Connect) | `6834424963` · store version `1.0.0` id `06462626-b774-4560-a00e-e8a13f49e4fe` |
| SKU | `warket-ios` |
| Team | `56BK7T2JG7` (same as VILLE) |
| `asc` profile | `Ale` (the team key VILLE uses, `asc auth status --validate` → works) |
| Primary language | English (U.S.). The app is English only (no String Catalog) |
| Listing locales | en-US, plus es-ES and es-MX (your pick, 2026-12-27) |
| Devices / orientation | iPhone only, portrait |
| Minimum iOS | 26.0 |
| Version (build) | 1.0.0 (1) |
| Price | Free (set 2026-11-13, your OK) |
| Category | Productivity, secondary Finance (set 2026-11-13, your OK; Risks 1) |
| Privacy label | proposed: Other User Content, not linked to you, App Functionality (matches `PrivacyInfo.xcprivacy`). Check in phase 3 |
| Privacy policy URL | https://asset-cafe.vercel.app/privacy (built into the app, `Core/AppLinks.swift`). Page written (`public/privacy.html`), not live yet |
| Support URL | https://asset-cafe.vercel.app/support (built into the app). Page written (`public/support.html`), not live yet |
| Server | `https://warket-api.alee-b44.workers.dev` (Cloudflare Worker, D1 database in the EU), built into the app |
| Pages | `public/privacy.html`, `public/support.html`, `public/pages.css`: plain HTML, system fonts, no outside requests. `vercel.json` rewrites `/privacy` and `/support` to them; the service worker leaves them alone. They go live when `main` is pushed |

## Decisions

- 2026-11-13: Keep bundle ID `com.blhdes.warket`. It is already in the project, and the Keychain service of the saved vault key uses the same name. The account mixes `agu.*` and `app.*`, so there is no single convention to follow.
- 2026-11-13: iPhone only, portrait, iOS 17+, for 1.0.
- 2026-11-26: Minimum iOS raised to 26.0 (purism plan S1, decision DP1). 1.0 is not out yet, so no one who has the app is left behind. iOS 26 runs on iPhone 11 and later (leaves out XS and XR).
- 2026-11-13: Encryption exempt (`ITSAppUsesNonExemptEncryption = NO`): the app only uses HTTPS.
- 2026-11-13: Privacy and support pages at `asset-cafe.vercel.app/privacy` and `/support` (plan D9, no own domain, D16). Changing them later needs an app update.
- 2026-11-13: Never write "encrypted" in store text, pages or review notes. The server stores vault content as plain text, kept apart per vault. Safe wording: "no account, no email, your 12 words never leave your phone".
- 2026-11-13: New logo and Icon Composer icon (plan Session 8b) before the screenshots and the build.
- 2026-11-13: Content rights "does not use third-party content": everything shown is what the user types. Site icons and page titles are fetched only for links the user adds, the way a browser would.
- 2026-11-13: Age rating 4+, user-generated content "no": a vault is seen only by people its owner gives a key to. No public feed, no strangers, no messaging.
- 2026-11-13: China mainland left out (ICP filing), as for VILLE.
- 2026-11-13: Store version `1.0.0`, the same as `MARKETING_VERSION` (Apple created it as 1.0; renamed with your OK).
- 2026-11-13: Store name `warket: Private Watchlist`, English listing only (the app is English only). Your picks.
- 2026-11-13: Public contact on the support and privacy pages: your personal Gmail, as for VILLE (your choice, knowing it's public). App Review contact copied from VILLE into `store/contact.env` (gitignored).
- 2026-12-27: The listing in Spanish too (your ask). The app is still in English, and the Spanish description says so. es-MX is also read by the U.S. store's search.
- 2026-12-27: Real logos in the screenshots, few and small, and real links (your pick, knowing Apple may refuse them). See "4. Screenshots".
- 2026-12-27: 38 unpleasant words taken out of the generator of the 12 words (abuse, bastard, beheaded…), in the app and the website: 496 are left (107 bits). Vaults that exist aren't affected: any 12 words still open theirs.
- 2026-11-13: The pages load no web fonts and no scripts, so opening the privacy policy contacts nobody but Vercel.

## 1. Foundations

- ✅ Agreements: no banners in App Store Connect (checked 2026-11-13)
- ✅ Explicit App ID `com.blhdes.warket` registered with `asc bundle-ids create` (id `3U5J3HJ9AT`, 2026-11-13, your OK)
- ✅ App record created in Chrome (your OK): `warket: Private Watchlist`, English (U.S.), SKU `warket-ios`, full access, Apple ID `6834424963` (2026-11-13)
- ✅ API key: the team key from VILLE, `asc auth status --validate` → works (2026-11-13)

## 2. Project readiness

- ✅ `audit.sh` has no ❌ (2026-11-13)
- ✅ Privacy manifest `warket-ios/warket/PrivacyInfo.xcprivacy`: UserDefaults `CA92.1`, Other User Content (not linked, App Functionality), no tracking
- ✅ Export compliance key
- ✅ iPhone only (`TARGETED_DEVICE_FAMILY = 1`), portrait
- ✅ Release build compiles (generic iOS, unsigned, 2026-11-13)
- ⬜ Third-party content: basis for the rights answer written under Risks

## 3. Product page

- ✅ Copy written in `store/metadata/` (en-US), validated and approved (2026-11-13)
- ✅ Privacy policy and support pages live (2026-11-18): https://asset-cafe.vercel.app/privacy and /support answer 200 with their own titles
- ✅ Metadata pushed with `asc metadata apply` (your OK, 2026-11-13): subtitle, description, keywords, promotional text, support and privacy URLs. A dry run afterwards shows 0 changes. To change: edit `store/metadata/`, then the same command
- ✅ Category Productivity + Finance, price Free (your OK, 2026-11-13)
- ✅ Availability: every country except China mainland (ICP filing), copyright `2026 Alejandro Gómez Urrea`, content rights "does not use third-party content", age rating all none (4+). Sent with `asc`, your OK (2026-11-13)
- ✅ App Privacy published (2026-12-27): Other User Content, not linked to you, App Functionality, no tracking
- ✅ App Review details sent 2026-12-27 (contact from `store/contact.env`, notes in `store/review-notes.txt`, demo vault). Demo vault created 2026-11-18 on the live server from `warket-seed-data.json` (11 lists, 62 assets), with your OK; its 12 words and share key are in `store/demo-vault.env` (gitignored). Viewer checked: read works, writes answer 403

## 4. Screenshots

Session 8b done 2026-11-18 (Dial, commit `f205709`). Logo workshop (8b.1): https://claude.ai/artifact/TFD8q1ZfsXZp5Epb1wBUcK
Simpler since 2026-12-26: a ring and one teal notch, on white. Workshop: https://claude.ai/artifact/Gdw356rtbfMavWDdoafoH8

Plan (your yes, 2026-12-27): seven pictures, English only, 1206 × 2622, as if after months of research. The order sells: the
first three are what's seen in search. The captions are proposals until the workshop.

| # | Capture | Screen | Look | Caption |
|---|---|---|---|---|
| 1 | `core` | A list with real logos | light | one watchlist / for everything |
| 2 | `gold` | Gold: photo, notes with titles, bold, lists | light | remember why / you picked it |
| 3 | `links` | Eight real pages: report, PDF, article, video, chart, data | light | every source, / one tap away |
| 4 | `lists` | Ten lists with tags | light | your research, / in order |
| 5 | `words` | The 12 words | dark | no account, / just 12 words |
| 6 | `writing` | Notes being written, with the format bar | light | write it while / it's fresh |
| 7 | `grid` | Lists as a grid | dark | your market / at a glance |

The robot also takes `gold-notes`, `lists-dark` and `links-dark`, to choose from. «watchlist», «research» and «market» are in the
captions on purpose: people search for them. Several ASO guides say Apple reads that text for search. Apple hasn't said so.

Rights, for if App Review asks (Guidelines 2.3.9 and 5.2.1):

- Logos: Microsoft, Coca-Cola, Sony, Visa, ASML, Bitcoin, Ethereum. Wikimedia Commons lists all seven files as public domain
  for copyright. They're still trademarks: used small, unchanged, only beside the name of what they identify, never in a caption.
- Gold photo: public domain, «Gold Ingots on white background», by Szaaman (Commons).
- iPhone frame: Apple's own (iPhone 17, black), whole and as it is, as its marketing guidelines ask. You accepted its licence. It's in `~/Pictures/Recursos/Marcos iPhone/`, never in the repo.
- Links: real pages with their real titles and icons, read on 2026-12-27. No posts of people.
- Left out: Apple's logo, YouTube's (it asks for approval) and NASA's.
- Bitcoin only as one small row: beside the 12 words the app would look like a wallet (Risks 2).
- If they're rejected: take the images out of `SandboxStore.core` (the app shows letters instead), take them again, send again.

The pictures and where each one comes from: `~/Pictures/Warket capturas/` (`originales/LICENCIAS.md`), never in the repo.

- ✅ Demo content: recipe `store` (`SandboxStore.swift`), checked on the Mac
- ✅ `StoreShots.swift`: compiles, safety check passed
- ✅ Run on the iPhone 13, twice (2026-12-27): ten captures. The first run showed a real bug, now fixed (see Log)
- ✅ Composition: `store/screenshots/compose/` (HyperFrames). Tried with two lines, seven pictures of 1206 × 2622 each time
- ✅ Workshop: https://claude.ai/artifact/FguHZuT1Nc98bBSWkprEja (it shows a plain frame: Apple's can't be passed on)
- ✅ Format (your pick, 2026-12-27): first one on teal, the rest on white, Outfit, centred, logos first, captions of two short lines (`/` marks the second). It's `DEFAULTS` in `shots.js`, so `compose.sh` alone draws it
- ✅ Two more runs on the iPhone 13: without the status bar, and with a cleaner gold photo (your ask)
- ✅ Final: seven, 1206 × 2622, no transparency
- ✅ Uploaded in en-US: 7 of 7 (2026-12-27, your OK)
- ✅ Spanish: same screens (the app is in English), captions in Spanish. Uploaded in es-ES and es-MX, 7 of 7 each (2026-12-27, your OK)

## 5. Build and submit

- ✅ Tested on the iPhone 13, by the robot and by you: `TESTS.md`, 123 of 123 (2026-12-27)
- ✅ Archive and upload: `store/publish.sh build` (1.0.0 (1), 2026-12-27)
- ✅ TestFlight: skipped, your decision (2026-12-27)
- ⏳ Review notes: read again against the app on 2026-12-27, all true. Sent the same day
- ✅ Submitted: 2026-12-27, waiting for review, manual release
- ⬜ Released

## Risks and open questions

1. **"Finance" and Guideline 5.1.1(ix).** Apps that provide financial services must come from a company, not a person. warket gives no financial service: it holds no money, places no trades, shows no prices and gives no advice. It is a private notebook of assets. Proposal: primary category Productivity (secondary Finance), and the description says so plainly.
2. **"12 words" looks like a crypto wallet (Guideline 3.1.5).** Wallets must come from an organization. Reviewers know the 12-word pattern from wallets. The review notes and the description must say clearly: warket is not a wallet. The 12 words are only the key to your notes. No coins, no blockchain, no private keys of any wallet. Avoid "seed phrase" in store text, say "12 words" or "a 12-word key".
3. **Data deletion (Guideline 5.1.1(v)).** Covered by "Delete vault" in the app (plan S8). There is no account, so there is nothing else to delete.
4. **Content shared by key (Guideline 1.2).** Sharing is private: only someone with the key can read, nobody can write. No public feed, no discovery. Say so in the review notes.
5. **Third-party services the app talks to.** Site names go to Google for small site icons (`google.com/s2/favicons`). Images load from addresses the user types in. The privacy page must name both. Page titles come from the link's own site: since 2026-12-25 the app doesn't use `api.microlink.io` any more (the website does).
6. **Review needs content.** No login: the reviewer taps "Generate new phrase". Offer a share key to a demo vault filled from `warket-seed-data.json`, so they see a full app.
7. **Share keys can't be changed.** A share key is computed from the vault key, so the same 12 words always give the same share key, and only deleting the vault stops it. The pages say so. The iPhone app has no "Stop sharing" yet (plan 6.8), and even with one, sharing again would bring back the same key.
8. **Public repo.** Contact details go in `store/contact.env` (gitignored). No UDIDs or keys in git.
9. **iPhone Duo.** Screenshots required from April 2027 for iOS 27.1+ SDK builds.

## Log

- 2026-11-13: Started. `asc` already logged in (VILLE's team key), Apple Distribution certificate present, `audit.sh` all green. Bundle ID not registered, no app record yet. README fixed (sharing, HTTPS and notes wording, no long dashes). `store/` rules added to `.gitignore`.
- 2026-11-13: Bundle ID registered (your OK). Privacy and support pages written (`public/`, Vercel rewrites, service worker skips them), built and checked locally, not live. English store copy written and validated, not sent. App record waits for your sign-in to App Store Connect in Chrome. Plan Session 8b (new logo) added before phase 4.
- 2026-11-13: You signed in. No agreement banners. App record created (Apple ID `6834424963`). `asc validate`: 35 blocking items, the usual list for a new record (copy, review details, category, content rights, price, availability, screenshots, build).
- 2026-11-13: Sent with your OK: store version renamed 1.0 → 1.0.0 (matches `MARKETING_VERSION`), English copy (`asc metadata apply`, dry run first, then 0 changes left), categories Productivity + Finance, price Free. `asc validate`: 35 → 30 blocking (24 age-rating questions, review details, content rights, availability, copyright, screenshots, build).
- 2026-11-13: Sent with your OK: availability without China, copyright, content rights, age rating 4+. App Privacy answered and saved in Chrome, not published (the publish confirmation is yours). `asc validate`: 3 blocking left (review details, screenshots, build). Logo workshop published for plan Session 8b. Commits pushed on `fix/audit-session-9`, `main` untouched.
- 2026-11-18: New logo (Session 8b, Dial) committed `f205709`. With your OK: `fix/audit-session-9` fast-forwarded into `main` and pushed (deploys the website with /privacy, /support and the new favicons). Demo vault created for App Review, keys in `store/demo-vault.env`.
- 2026-12-25: `asc validate`: the same 3 blocking (review details, screenshots, build). Test list, test app with invented data and robot (skill `swift-device-test`), run on the iPhone 13: all of the robot's 103 boxes ticked, the other 9 are by hand. Link titles take two lines, and the ✕ of an editor asks before losing changes. Fixed on the way: a tag typed without pressing Add was lost on save, a swipe closed a sheet with unsaved changes, links kept their address instead of the page's title, names cut with the largest text, and a filter that didn't show on its button. No spinners and no pull to refresh any more. Schemes now live in `project.yml`: the App Store build no longer carries test-coverage code (3.3 → 2.6 MB).
- 2026-12-26: The real app (1.0.0, build 1) is on the iPhone 13 since 2026-12-25, installed only, not opened yet. Fixed: after importing a single list it said "1 lists, 1 assets" (the installed one still does, and so does the website, `src/pages/VaultPage.tsx`). The robot let it through and now reads the whole sentence: its box is open until section 6 runs again.
- 2026-12-27: Test list finished. The website also says "1 list, 1 asset" now, after an export too (`34bfe36`). Store copy, review notes and support page read again against the app: all true. The demo vault answers with its 11 lists. `store/publish.sh` written: every step rehearses unless it gets `--go`. Nothing sent to Apple, `main` untouched.
- 2026-12-27: Screenshots prepared: the vault of months of research, real logos and links, and the robot's walk. Mac checks all green, the test app builds and passes the safety check, and nothing of it is in the App Store build. The iPhone wasn't touched. Not committed yet.
- 2026-12-27: Captures taken on the iPhone 13. They showed that a long list item in the notes was cut with «…» on an asset's page, in the real app too: fixed in `MarkdownText.swift` and seen right in the second run. New box 3.29 for it, passed by the robot the same day. Mac checks green after the fix. The App Store build compiles, with nothing of the test app in it. Workshop made, format chosen, Apple's iPhone 17 frame added and the seven final pictures drawn. Not committed yet.
- 2026-12-27: Committed and pushed (`78da1ab`, `bc4c4a6`, `548c2bd`). English pictures uploaded, 7 of 7 complete. Spanish texts and pictures made for es-ES and es-MX, not sent. The texts are rehearsed. The pictures can't be until the texts create each language.
- 2026-12-27: Sent with your OK: Spanish texts (es-ES and es-MX, no changes left) and their 14 pictures, all complete. `asc validate`: 2 blocking left, the App Review details and the build.
- 2026-12-27: Merged into `main` with your OK and the website published: privacy (27 December 2026), support, new logo and the 496-word generator, checked live. README: how to write lists as JSON and import them. An import only adds: it doesn't update what's there.
- 2026-12-27: App Review details sent with your OK, manual release on. Apple asked for a demo user and password: `demoAccountRequired` is false now (warket has no accounts; the share key is in the notes), and `publish.sh` sends it. `asc validate`: 1 blocking left, the build.
- 2026-12-27: App Privacy published, 1.0.0 (1) uploaded and **sent for review** with your OK, without TestFlight. State: waiting for review. If Apple turns it down over the logos in the screenshots, the plan is in "4. Screenshots".
