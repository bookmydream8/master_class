# Master Class Flutter project

- The active app starts in `lib/main.dart`, uses `MasterClassApp` from `lib/master_class_app.dart`, and displays `MasterClassBoard` from `lib/madhura_board.dart`.
- Keep listing categories and category IDs together in `lib/madhura_board.dart`; the post form in `lib/madhura_post.dart` reads those lists. Add new categories to both maps so posting and browsing agree.
- Signed-in user's city preferences are stored in their Firestore `profiles/{uid}` document. Physical/competition and Events use separate fields; online browsing shows all cities.
- Class images are cropped and stored as compact base64 in listing documents. Respect Firestore's document-size limit and preserve existing images when editing.
- Preserve existing Firestore schema compatibility (`type`, `listing_type`, and category IDs) and do not change production security rules implicitly.
- Verify Dart changes with `flutter analyze` and Android integration changes with a debug APK build. The user runs the app on their device from Android Studio.
- Do not overwrite unrelated working-tree changes or commit/push unless explicitly requested.

## Agreed Home behavior

### Branding and header

- Use `logo_jna.png` in the Android launch screen, Home header, login/profile, and page headers. Keep the Android launcher icon in sync. Do not reintroduce `logo.png` or `assets/images/master-class.png` in code or `pubspec.yaml`.
- Keep the Home logo about 20% smaller than its former 104 × 96 layout (currently 83 × 77). Place the Learners count to its left and the Masters count to its right, with notifications accessible.
- A full screen, 2 px pink divider goes immediately below the logo header. Keep the Home search row close below it.

### Search, actions, and filters

- The Home search row contains a wide editable text field only. Typing searches classes, competitions, and events and displays matching listings directly on Home; it must not navigate to the Classes filter page. Do not add compact `C` or `M` search shortcuts.
- Post, Request, and Manage are embossed circular actions, with Post and Request on the first row and Manage centered beneath them. Use a softened logo blue for Post, clear yellow for Request, and the established green for Manage; keep their destinations intact. Add the same full screen pink divider after these actions.
- Center the Explore Categories heading above the class type and city selectors. Selectors show their chosen values on one line without `Type:` or `City:` prefixes or a shared background card. Keep them above the category grid.
- The category grid has enough height for two-line labels and must not overflow at the bottom. Category tiles use their SVG pictograms; dynamic/custom categories must rotate through distinct existing pictograms rather than all showing the generic icon.
- Place the Classes and Masters links below the category grid, then a full screen pink divider. Classes uses the logo blue; Masters uses a stronger light-golden accent. Classes opens All Classes and Masters opens master search.
- Home discovery is a horizontally scrolling row of tabs: Online, Demo, Request, Physical, Academy, and Events. On each cold start the app opens a random tab, preferring one that already has items, and scrolls that tab into view. There is no Competition tab and no Classes tab. Do not show a 15-day selector or a "Next 15 days" control. Online lists online classes, Demo lists listings marked `is_demo`, Request lists learner class requests, and Physical reuses the upcoming physical ticket cards. Academy lists nearby academies with a saved location, sorted by distance, and opens the academy. Events lists upcoming events in the Events city. Each tab has a pastel empty state. Every card in these tabs, and the competition cards, shows the listing or academy image when one is stored (`image_url` or a cover, poster, logo, or photo field). When there is no image, show a pastel category tile with its icon or bundled illustration. Do not use a paid image service or Firebase Storage.
- A bar-line separator sits between the tabs and Upcoming competitions. Upcoming competitions is its own section outside those tabs. Use a centered heading at the same size as other Home headings, a short supporting line, a circular View all button in the same embossed style as Post, Request, and Manage, then a few competition rows, then a bar-line separator. View all opens the full competitions list. Do not put competitions only inside a tab.
- Nearby academies comes next: a centered heading, a location strip with the current area and Change, then a page-snapping horizontal row of tall poster cards (about 160 by 200, with a peek of the next card) and a bar-line separator. Each card has a pastel gradient header, a circular initial overlapping the header, a distance pill, the academy name, nearest branch and city, a classes chip, and a rating chip when a rating is known. Cards use stored academy and branch coordinates. Device location sorts them; if location is denied or unavailable, fall back to the Home city. View all lists the same posters 20 at a time with a 5/10/25 km radius. Distance is computed on the device. Do not add a paid maps SDK.
- Upcoming sessions near you follows nearby academies as a vertical ticket list, not a horizontal rail. Show 3 or 4 tickets, then View all. Each ticket has a pastel date block (day, month, weekday) coloured by category, a perforated divider, the title, master initial and name, time, venue, distance, a price or Free tag, and a starts-in countdown chip. It lists physical class posts whose start date is within the next 15 days, including today, in the Home city or near the user, soonest first. Exclude online posts, events, and competitions. View all uses the same tickets and shows 20 at a time. Keep the centered heading and bar-line separator. On the current Home, those tickets are the Physical tab rather than a separate rail.
- The Home class type picker offers only Online and Physical. When Physical is selected, require a specific city and omit All cities from that Home city picker; leave the separate Classes and Events picker behavior intact.
- All Classes exposes Class type (All, Online, Physical), City, category, and applicable subcategory filters.
- Place My Schedule before the weekly class rails, with a bar-line separator after it. Do not show Requested Classes, New This Month, or Top 10 Most Joined Classes on Home.
- Center Home section headings and their supporting text, including My Schedule, Next Up, followed Masters, and language learning. Keep a bar-line separator after each visible Home section.
- Learn to Speak Languages displays a two-column, three-row filter grid by default; show the remaining languages through a More filters / Fewer filters dropdown. Do not use a horizontal language rail.
- Physical Classes, Online Classes, and Online Demo Classes this week are not separate Home rails. Online and Demo are Home tabs. The Demo View all page still filters demos by All, Online, and Physical when that page is opened.
- Upcoming events are the Events tab, using the Events city. Upcoming competitions are the section described above, outside the tabs, with a bar-line separator before and after it.
- Keep Home sections visually separated with simple lines and spacing, without adding card borders. Preserve distinct visual shapes for Online, Physical, Competition, and Event entry points where those tiles are shown.

### Listings and posting

- The Home pop-up is intended to show Upcoming classes/competitions/events and What's New posts from the previous seven days; hide What's New when empty. Do not replace it with Today/Yesterday tabs. The “Classes starting this week” section should show actual listing names, not generic format links.
- Language learning filters should cover the major Indian languages (the 22 scheduled languages), with English available. Preserve separate spoken-language metadata used for teaching language.
- The post form supports custom category/filter and optional subcategory/sub-filter. Valid custom values must appear in browse filters from listings while retaining `category` and `subcategory` schema compatibility. Preserve custom values when editing a post.
- Online browsing includes all cities. Physical/competition and Events use their separate profile city preferences. Do not silently change these rules while adjusting Home selectors.

### Verification and diagnostics

- Run `flutter analyze` for Dart changes and `flutter build apk --debug` for Android integration or asset changes unless the user explicitly asks to skip verification while using Hot Reload. If a Flutter process holds the tool lock, use the bundled Dart analyzer and report that the Flutter build was not verified.
- Hot Reload can preserve broken layout state after structural changes; use Hot Restart or a fresh run to verify on the user's device. Do not claim a device-visible change solely from a source edit.
- Keep full-width dividers at a finite height inside scrolling lists. The prior unconstrained divider caused a blank Home body; category grid tiles also produced a 2 px bottom overflow. Treat new layout warnings as actionable.
- A vote-listener `PERMISSION_DENIED` may reflect deployed Firestore rules or authentication; inspect both before proposing a rule change. Never deploy or alter production rules implicitly.
