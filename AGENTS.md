# Master Class Flutter project

- The active app starts in `lib/main.dart`, uses `MasterClassApp` from `lib/master_class_app.dart`, and displays `MasterClassBoard` from `lib/madhura_board.dart`.
- Keep listing categories and category IDs together in `lib/madhura_board.dart`; the post form in `lib/madhura_post.dart` reads those lists. Add new categories to both maps so posting and browsing agree.
- Signed-in user's city preferences are stored in their Firestore `profiles/{uid}` document. Physical/competition and Events use separate fields; online browsing shows all cities.
- New photos on a class (online, physical, or demo), an event, or an academy are compressed on the device (about 800px on the long side, 150KB or less, JPEG) and stored in `images/{imageId}` with `data`, `ownerUid`, and `createdAt`. The item keeps a small `image_ref`. Request and competition forms do not collect a photo. A branch shows its own photo when it already has one, and otherwise the academy photo. Older listings may still carry `image_base64`; keep showing that and leave it in place when a post is edited without a new photo. `ImageStore` in `lib/image_store.dart` is the only writer. Firebase Storage needs the Blaze plan, so it is not used; swapping `FirestoreImageStore` for a Storage implementation later is a one-class change.
- Preserve existing Firestore schema compatibility (`type`, `listing_type`, and category IDs) and do not change production security rules implicitly.
- Verify Dart changes with `flutter analyze` and Android integration changes with a debug APK build. The user runs the app on their device from Android Studio.
- Do not overwrite unrelated working-tree changes or commit/push unless explicitly requested.

## Agreed Home behavior

### Branding and header

- Use `logo_jna.png` in the Android launch screen, Home header, login/profile, and page headers. Keep the Android launcher icon in sync. Do not reintroduce `logo.png` or `assets/images/master-class.png` in code or `pubspec.yaml`.
- Keep the Home logo about 20% smaller than its former 104 × 96 layout (currently 83 × 77). Place the Learners count to its left and the Masters count to its right, with notifications accessible.
- A full screen, 2 px pink divider goes immediately below the logo header. Keep the Home search row close below it.

### Search, actions, and filters

- The Home search row opens a separate search page. Keep the search field at the top of that page and show matching classes, competitions, and events below it as the user types. Do not navigate to the Classes filter page or add compact `C` or `M` shortcuts.
- Home discovery is a horizontally scrolling tab bar in this order: Academy, Online, Physical, Demo, Request, Events. Underline the selected tab. Academy is selected on a fresh Home visit; preserve a user's selection when Home rebuilds or scrolls offscreen. Do not restore random tab selection or a 15-day selector. There is no Competition, Classes, or Masters Home tab.
- Academy and Events use simple list rows. Online uses image-led class cards; Demo uses its own compact class cards. Request uses learner request cards with interest actions; Physical uses upcoming physical ticket cards. Keep those layouts distinct. Online includes all cities; Physical and Events use their respective saved city preferences. Each tab has an informative empty state.
- The Request tab explains that classes are requested by learners, other learners can show interest, and Masters can start a requested class. Show this explanation even when no requests are listed.
- The Academy tab shows each branch of an academy separately, with its branch name, city, class count, and linked public class posts. Do not deduplicate branches by academy ID. Load academies without waiting for device location and fetch branch documents concurrently. Use device location for distance when available and the Home city as fallback. Keep the academy load future and selected tab stable while scrolling. Branch-managed class records are private to academy members under the current Firestore rules; public Home cards use linked public listings and branch class counts.
- Home header counts must represent registered people, not totals inferred from a sample of listings. Masters can be counted from public `master_profiles`. The current rules prohibit listing `profiles`, so show an unavailable learner count until a supported aggregate exists; do not change production rules implicitly.
- Class, demo, physical, competition, and event cards and their details show the photo stored on the post. Academy cards show the academy photo or the branch photo when present. Request cards use a linked class or academy photo when stored, then a bundled category photo. Prefer uploaded `image_ref`, then a real `image_url`, then a bundled photo from `assets/images/`. Do not use Firebase Storage on the Spark plan.
- A bar-line separator sits between the tabs and Upcoming competitions. Upcoming competitions remains a separate Home section with a centered bold heading, supporting line, a circular View all button about 59 px wide, and competition rows. View all opens the full competitions list. Keep a bar-line separator after the section.
- The Home Post + floating action button opens a Create sheet. Its Demo Class choice says "Master propose a demo class" and opens the ordinary class post form with Demo preselected. New demo classes are `is_demo` listings, not vote polls. The class request choice remains available.
- The footer has Home, Classes, Masters, and Profile, in that order. Masters opens master search and Profile stays last. Do not add Communities back to the footer.
- Direct messages between learners and Masters use `direct_chats/{sortedUidPair}`. Updating an existing chat must leave its `members` array untouched; changing its order fails the Firestore update rule. The Messages inbox is shared by both roles and opens from the Home header and Profile. Inbox queries filter `members` with `arrayContains` for the signed-in user. Keep the matching member-only `direct_chats` list rule in `firestore.rules`; deploy rules separately with explicit authorization. Sample `demo_` Masters are not real message recipients.
- Academies keep `ownerId` for their founding owner and store invited co-owners in `academies/{academyId}/owners/{uid}`. Accepted email invitations grant co-owners the same academy management access. Branches already support multiple admin members. Academy owners can queue broadcasts to teachers, learners, or both across one branch or all branches; branch admins can queue learner broadcasts for one class or all classes in their own branch. The `academyBroadcast` Cloud Function resolves private recipients from branch memberships and learner rosters and writes deduplicated inbox notices. Unlinked learner rows without a UID or a matching profile MC ID cannot receive a notice. The broadcast UI requires the matching Firestore rules and deployed function; do not deploy either implicitly.
- Nearby academies and upcoming physical sessions live inside the Academy and Physical Home tabs, respectively; do not add duplicate standalone sections. Physical sessions are vertical ticket cards for upcoming in-person classes, excluding online classes, demos, events, and competitions. Preserve the separate nearby academy and physical view-all pages where linked elsewhere. Distances are computed on the device; do not add a paid maps SDK.
- All Classes exposes Class type (All, Online, Physical), City, category, and applicable subcategory filters.
- Place My Schedule after Upcoming competitions, then followed Masters and language learning. Draw the divider for followed Masters only when that section has content, so My Schedule is not followed by two lines when it is empty. Do not show separate weekly class rails, Requested Classes, New This Month, or Top 10 Most Joined Classes on Home.
- Use the same Plus Jakarta Sans font family throughout Home. Center the Home section headings and supporting text, and keep a bar-line separator after each visible section.
- Learn to Speak Languages displays a two-column, three-row grid by default. Each tile shows the language name and available class count, with a distinct icon well. Show the remaining languages through More filters / Fewer filters. Do not use a horizontal language rail or generic Beginner labels on every tile.
- Physical Classes, Online Classes, and Online Demo Classes this week are not separate Home rails. Online and Demo are Home tabs. The Demo View all page still filters demos by All, Online, and Physical when that page is opened.
- Upcoming events are the Events tab, using the Events city. Upcoming competitions are the section described above, outside the tabs, with a bar-line separator before and after it.
- Keep Home sections visually separated with simple lines and spacing. Preserve the distinct tab card layouts.

### Listings and posting

- The Home pop-up is intended to show Upcoming classes/competitions/events and What's New posts from the previous seven days; hide What's New when empty. Do not replace it with Today/Yesterday tabs.
- Preserve compatibility with existing `demo_poll` records, but do not create a new demo poll from the Post + sheet; that choice now creates a standard demo class listing.
- Language learning filters should cover the major Indian languages (the 22 scheduled languages), with English available. Preserve separate spoken-language metadata used for teaching language.
- The post form supports custom category/filter and optional subcategory/sub-filter. Valid custom values must appear in browse filters from listings while retaining `category` and `subcategory` schema compatibility. Preserve custom values when editing a post.
- Online browsing includes all cities. Physical/competition and Events use their separate profile city preferences. Do not silently change these rules while adjusting Home selectors.

### Verification and diagnostics

- Run `flutter analyze` for Dart changes and `flutter build apk --debug` for Android integration or asset changes unless the user explicitly asks to skip verification while using Hot Reload. If a Flutter process holds the tool lock, use the bundled Dart analyzer and report that the Flutter build was not verified.
- Hot Reload can preserve broken layout state after structural changes; use Hot Restart or a fresh run to verify on the user's device. Do not claim a device-visible change solely from a source edit.
- Keep full-width dividers at a finite height inside scrolling lists. The prior unconstrained divider caused a blank Home body; category grid tiles also produced a 2 px bottom overflow. Treat new layout warnings as actionable.
- A vote-listener `PERMISSION_DENIED` may reflect deployed Firestore rules or authentication; inspect both before proposing a rule change. Never deploy or alter production rules implicitly.
