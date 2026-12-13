import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'academy_branches.dart';
import 'auth_profile.dart' show requireLogin;
import 'firestore_database.dart';

/// Signed-out people sign in. An owner opens their academy. Everyone else creates one.
enum AcademyShortcut { signIn, create, open }

AcademyShortcut academyShortcutFor({
  required bool signedIn,
  required int owned,
}) {
  if (!signedIn) return AcademyShortcut.signIn;
  if (owned <= 0) return AcademyShortcut.create;
  return AcademyShortcut.open;
}

Future<void> openAcademyShortcut(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  final signedIn = user != null && !user.isAnonymous;
  if (!signedIn) {
    await requireLogin(context);
    return;
  }
  try {
    final owned = await firestore
        .collection('academies')
        .where('ownerId', isEqualTo: user.uid)
        .limit(8)
        .get();
    if (!context.mounted) return;
    final plan = academyShortcutFor(signedIn: true, owned: owned.docs.length);
    if (plan == AcademyShortcut.create) {
      final id = await createIndependentAcademy(context);
      if (id != null && context.mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AcademyPage(academyId: id, startOnBranches: true),
          ),
        );
      }
      return;
    }
    if (owned.docs.length == 1) {
      final id = owned.docs.first.id;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AcademyPage(academyId: id)),
      );
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Your academies'),
        children: [
          for (final doc in owned.docs)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, doc.id),
              child: Text((doc.data()['name'] ?? 'Academy').toString()),
            ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AcademyPage(academyId: choice)),
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open your academy: $error')),
      );
    }
  }
}
