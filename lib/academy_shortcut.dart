import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'academy_branches.dart';
import 'auth_profile.dart' show requireLogin;
import 'firestore_database.dart';

/// Signed-out people sign in. No academy means create. One academy opens it.
/// Several academies ask which one, and that list can start a new academy.
enum AcademyShortcut { signIn, create, open, choose }

const academyCreateChoice = '__create_academy__';

AcademyShortcut academyShortcutFor({
  required bool signedIn,
  required int owned,
}) {
  if (!signedIn) return AcademyShortcut.signIn;
  if (owned <= 0) return AcademyShortcut.create;
  if (owned == 1) return AcademyShortcut.open;
  return AcademyShortcut.choose;
}

class ManagedAcademy {
  const ManagedAcademy({required this.id, required this.name});

  final String id;
  final String name;
}

class AcademyPickerDialog extends StatelessWidget {
  const AcademyPickerDialog({super.key, required this.academies});

  final List<ManagedAcademy> academies;

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      title: const Text('Your academies'),
      children: [
        for (final academy in academies)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, academy.id),
            child: Text(academy.name),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, academyCreateChoice),
          child: const Text('Create new academy'),
        ),
      ],
    );
  }
}

Future<void> openAcademyShortcut(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  final signedIn = user != null && !user.isAnonymous;
  if (!signedIn) {
    await requireLogin(context);
    return;
  }
  try {
    final owned = await loadManagedAcademies(user.uid);
    if (!context.mounted) return;
    final plan = academyShortcutFor(signedIn: true, owned: owned.length);
    if (plan == AcademyShortcut.create) {
      await _openCreatedAcademy(context);
      return;
    }
    if (plan == AcademyShortcut.open) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AcademyPage(academyId: owned.first.id)),
      );
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (_) => AcademyPickerDialog(academies: owned),
    );
    if (choice == null || !context.mounted) return;
    if (choice == academyCreateChoice) {
      await _openCreatedAcademy(context);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AcademyPage(academyId: choice)),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open your academy. Check your connection and try again.',
          ),
        ),
      );
    }
  }
}

Future<void> _openCreatedAcademy(BuildContext context) async {
  final id = await createIndependentAcademy(context);
  if (id != null && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AcademyPage(academyId: id, startOnBranches: true),
      ),
    );
  }
}

Future<List<ManagedAcademy>> loadManagedAcademies(String uid) async {
  final names = <String, String>{};
  final owned = await firestore
      .collection('academies')
      .where('ownerId', isEqualTo: uid)
      .limit(20)
      .get();
  for (final doc in owned.docs) {
    names[doc.id] = (doc.data()['name'] ?? 'Academy').toString();
  }
  try {
    final coOwned = await firestore
        .collectionGroup('owners')
        .where('userId', isEqualTo: uid)
        .limit(20)
        .get();
    for (final doc in coOwned.docs) {
      final id = doc.reference.parent.parent?.id ?? '';
      if (id.isEmpty || names.containsKey(id)) continue;
      final academy = await firestore.collection('academies').doc(id).get();
      names[id] = (academy.data()?['name'] ?? 'Academy').toString();
    }
  } catch (_) {}
  final list = [
    for (final entry in names.entries)
      ManagedAcademy(id: entry.key, name: entry.value),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return list;
}
