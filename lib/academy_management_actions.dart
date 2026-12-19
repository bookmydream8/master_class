import 'app_icons.dart';

import 'package:flutter/material.dart';

import 'academy_branches.dart' show FieldPrompt, FieldPromptDialog;
import 'firestore_database.dart';

Future<void> updateAcademy(BuildContext context, String id, String name) async {
  final values = await showDialog<List<String>>(
    context: context,
    builder: (_) => FieldPromptDialog(
      title: 'Update academy',
      fields: [FieldPrompt('Academy name', initial: name)],
    ),
  );
  if (values == null || values.first.trim().isEmpty) return;
  try {
    await firestore.collection('academies').doc(id).update({
      'name': values.first.trim(),
    });
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update academy: $error')),
      );
    }
  }
}

Future<bool> _confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const AppActionLabel(icon: AppIcons.delete, label: 'Delete'),
          ),
        ],
      ),
    ) ==
    true;

Future<void> deleteAcademyFromSchedule(BuildContext context, String id) async {
  if (!await _confirm(
    context,
    'Delete academy?',
    'Delete all branches first. This permanently removes the academy.',
  )) {
    return;
  }
  try {
    final academy = firestore.collection('academies').doc(id);
    if ((await academy.collection('branches').limit(1).get()).docs.isNotEmpty) {
      throw StateError('Delete the branches first.');
    }
    for (final group in [
      'teachers',
      'students',
      'teacherRows',
      'branchStaff',
    ]) {
      if ((await academy.collection(group).limit(1).get()).docs.isNotEmpty) {
        throw StateError(
          'Remove unassigned teachers, learners and support staff first.',
        );
      }
    }
    await academy.delete();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete academy: $error')),
      );
    }
  }
}

Future<void> deleteAcademyBranch(
  BuildContext context,
  String academyId,
  String branchId,
) async {
  if (!await _confirm(
    context,
    'Delete branch?',
    'Move or remove its teachers, learners and classes first.',
  )) {
    return;
  }
  try {
    final academy = firestore.collection('academies').doc(academyId);
    for (final group in [
      'teachers',
      'students',
      'teacherRows',
      'branchStaff',
    ]) {
      if ((await academy
              .collection(group)
              .where('branchId', isEqualTo: branchId)
              .limit(1)
              .get())
          .docs
          .isNotEmpty) {
        throw StateError(
          'Move or remove the branch teachers, learners and support staff first.',
        );
      }
    }
    final branch = academy.collection('branches').doc(branchId);
    if ((await branch.collection('classes').limit(1).get()).docs.isNotEmpty) {
      throw StateError('Remove the branch classes first.');
    }
    if ((await branch.collection('members').limit(1).get()).docs.isNotEmpty) {
      throw StateError('Remove branch admin and teacher memberships first.');
    }
    await branch.delete();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete branch: $error')),
      );
    }
  }
}
