# Master Class

Home has an Upcoming events link (next 10 days, plus the last few completed events). Online, physical, event, and competition posts default their expiry to the start date. Online posts stay within 31 days; the others have no cap and expire at the end of the chosen day. The master can extend from Manage or Profile, and the phone reminds them one day before. Academy and branch classes have no start or expiry. Physical posts can be an Academy with teachers, batches, student fees, and teacher salaries.

Share a class or master poster from the detail screen (image, link, and QR). Follow a master to see their new posts in your inbox and on Home. Class materials, a student gallery, messages, coupons, and cancel or reschedule requests stay inside the class. Verified badges are approved by an admin. My Schedule exports an `.ics` file through the share sheet. None of this needs Cloud Functions while the project is on Spark. An optional `inboxPush` function is in `functions/index.js` for later. Deploy rules before using the new collections:

```bash
firebase deploy --only firestore:rules,storage
```

Cloud Functions for expiry reminders are in `functions/` and are ready to deploy later. They are not required while the project is off the Blaze plan, because the app schedules the reminder on the device. See `functions/README.md` before the first deploy:

```bash
firebase deploy --only functions,firestore:rules
```

# master_class_mc

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
# master_class
