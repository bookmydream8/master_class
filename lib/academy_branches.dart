import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'academy_staff.dart';
import 'academy_broadcast.dart';
import 'firestore_database.dart';
import 'image_store.dart';
import 'photo_field.dart';

class FieldPrompt {
  const FieldPrompt(this.label, {this.initial = '', this.maxLength = 120});

  final String label;
  final String initial;
  final int maxLength;
}

/// Owns its text fields so they are disposed with the dialog, not while the
/// route is still closing.
class FieldPromptDialog extends StatefulWidget {
  const FieldPromptDialog({
    super.key,
    required this.title,
    required this.fields,
    this.confirm = 'Save',
  });

  final String title;
  final List<FieldPrompt> fields;
  final String confirm;

  @override
  State<FieldPromptDialog> createState() => _FieldPromptDialogState();
}

class _FieldPromptDialogState extends State<FieldPromptDialog> {
  late final controllers = [
    for (final field in widget.fields)
      TextEditingController(text: field.initial),
  ];

  @override
  void dispose() {
    for (final controller in controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.fields.length; i++)
              TextField(
                controller: controllers[i],
                maxLength: widget.fields[i].maxLength,
                decoration: InputDecoration(labelText: widget.fields[i].label),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            [for (final controller in controllers) controller.text.trim()],
          ),
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

class AcademyCreateResult {
  const AcademyCreateResult({required this.name, this.photo});

  final String name;
  final Uint8List? photo;
}

/// The dialog owns its text field and disposes it only after the field is
/// unmounted. Disposing the controller as soon as the route pops leaves the
/// closing field attached and trips a framework assertion.
class CreateAcademyDialog extends StatefulWidget {
  const CreateAcademyDialog({super.key});

  @override
  State<CreateAcademyDialog> createState() => _CreateAcademyDialogState();
}

class _CreateAcademyDialogState extends State<CreateAcademyDialog> {
  final name = TextEditingController();
  Uint8List? photo;
  String? error;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _submit() {
    final value = name.text.trim();
    if (value.isEmpty) {
      setState(() => error = 'Enter an academy name.');
      return;
    }
    Navigator.pop(
      context,
      AcademyCreateResult(name: value, photo: photo),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create academy'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Academy name'),
              onSubmitted: (_) => _submit(),
            ),
            PhotoPickerField(onChanged: (bytes) => photo = bytes),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Create')),
      ],
    );
  }
}

String friendlyAcademyError(Object error) {
  final text = error.toString();
  if (text.contains('permission-denied') || text.contains('PERMISSION_DENIED')) {
    return 'You do not have permission to create this academy.';
  }
  return 'Could not create the academy. Check your connection and try again.';
}

Future<String?> createIndependentAcademy(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.isAnonymous) return null;
  final result = await showDialog<AcademyCreateResult>(
    context: context,
    builder: (_) => const CreateAcademyDialog(),
  );
  if (result == null) return null;
  try {
    final doc = await firestore.collection('academies').add({
      'name': result.name,
      'ownerId': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (result.photo != null) {
      final stored = await imageStore.saveWithThumbnail(
        jpeg: result.photo!,
        ownerUid: user.uid,
      );
      await doc.update({
        'image_ref': stored.imageId,
        'thumb_ref': stored.thumbId,
      });
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Academy created. Add a branch next.')),
      );
    }
    return doc.id;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyAcademyError(error))),
      );
    }
    return null;
  }
}

Future<void> editAcademyPhoto(BuildContext context, String academyId) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.isAnonymous) return;
  Uint8List? photo;
  var touched = false;
  final accepted = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Academy photo'),
      content: SingleChildScrollView(
        child: PhotoPickerField(
          onChanged: (bytes) {
            photo = bytes;
            touched = true;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (accepted != true || !touched) return;
  try {
    final doc = firestore.collection('academies').doc(academyId);
    final data = (await doc.get()).data();
    final existing = (data?['image_ref'] ?? '').toString();
    final existingThumb = (data?['thumb_ref'] ?? '').toString();
    if (existing.isNotEmpty && !existing.startsWith('asset:')) {
      await imageStore.delete(existing);
    }
    if (existingThumb.isNotEmpty && !existingThumb.startsWith('asset:')) {
      await imageStore.delete(existingThumb);
    }
    if (photo == null) {
      await doc.update({
        'image_ref': FieldValue.delete(),
        'thumb_ref': FieldValue.delete(),
      });
    } else {
      final stored = await imageStore.saveWithThumbnail(
        jpeg: photo!,
        ownerUid: user.uid,
      );
      await doc.update({
        'image_ref': stored.imageId,
        'thumb_ref': stored.thumbId,
      });
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Academy photo updated.')));
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update the photo: $error')),
      );
    }
  }
}

class AcademyBranchesTab extends StatelessWidget {
  const AcademyBranchesTab({
    super.key,
    required this.academyId,
    required this.owner,
  });

  final String academyId;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final branches = firestore
        .collection('academies')
        .doc(academyId)
        .collection('branches');
    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: branches.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load branches: ${snapshot.error}'),
            );
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('No branches yet.'),
                  if (owner) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () =>
                          openBranchEditor(context, academyId: academyId),
                      icon: const Icon(Icons.add),
                      label: const Text('Add branch'),
                    ),
                  ],
                ],
              ),
            );
          }
          return ListView(
            children: [
              for (final doc in docs)
                ListTile(
                  leading: const Icon(Icons.location_city_outlined),
                  title: Text((doc.data()['name'] ?? 'Branch').toString()),
                  subtitle: Text(branchSubtitle(doc.data())),
                  trailing: owner
                      ? IconButton(
                          tooltip: 'Delete branch',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => doc.reference.delete(),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AcademyBranchPage(
                        academyId: academyId,
                        branchId: doc.id,
                        owner: owner,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: owner
          ? FloatingActionButton.extended(
              onPressed: () => openBranchEditor(context, academyId: academyId),
              icon: const Icon(Icons.add),
              label: const Text('Add branch'),
            )
          : null,
    );
  }
}

class AcademyBranchPage extends StatelessWidget {
  const AcademyBranchPage({
    super.key,
    required this.academyId,
    required this.branchId,
    this.owner = false,
  });

  final String academyId;
  final String branchId;
  final bool owner;

  CollectionReference<Map<String, dynamic>> get members => firestore
      .collection('academies')
      .doc(academyId)
      .collection('branches')
      .doc(branchId)
      .collection('members');
  CollectionReference<Map<String, dynamic>> get classes => firestore
      .collection('academies')
      .doc(academyId)
      .collection('branches')
      .doc(branchId)
      .collection('classes');

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to open this branch.')),
      );
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .doc(branchId)
          .snapshots(),
      builder: (context, branch) =>
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: members.doc(user.uid).snapshots(),
            builder: (context, membership) {
              final admin =
                  owner || membership.data?.data()?['role'] == 'admin';
              return DefaultTabController(
                length: 3,
                child: Scaffold(
                  appBar: AppBar(
                    title: Text(
                      (branch.data?.data()?['name'] ?? 'Branch').toString(),
                    ),
                    actions: [
                      if (admin)
                        IconButton(
                          tooltip: 'Broadcast to learners',
                          icon: const Icon(Icons.campaign_outlined),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AcademyBroadcastPage(
                                academyId: academyId,
                                academyName:
                                    (branch.data?.data()?['academyName'] ??
                                            'Academy')
                                        .toString(),
                                branchId: branchId,
                                branchName:
                                    (branch.data?.data()?['name'] ?? 'Branch')
                                        .toString(),
                              ),
                            ),
                          ),
                        ),
                      if (admin)
                        IconButton(
                          tooltip: 'Edit branch',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => owner
                              ? openBranchEditor(
                                  context,
                                  academyId: academyId,
                                  branchId: branchId,
                                  initial: branchDraftFrom(branch.data?.data()),
                                  canDelete: true,
                                )
                              : _editBranch(context, branch.data!),
                        ),
                    ],
                    bottom: const TabBar(
                      tabs: [
                        Tab(text: 'Classes'),
                        Tab(text: 'Masters'),
                        Tab(text: 'Admins'),
                      ],
                    ),
                  ),
                  body: TabBarView(
                    children: [
                      _BranchClasses(classes: classes, canManage: admin),
                      _BranchMembers(
                        members: members,
                        role: 'master',
                        canManage: admin,
                        academyId: academyId,
                        branchId: branchId,
                      ),
                      _BranchMembers(
                        members: members,
                        role: 'admin',
                        canManage: owner,
                        academyId: academyId,
                        branchId: branchId,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }

  Future<void> _editBranch(
    BuildContext context,
    DocumentSnapshot<Map<String, dynamic>> branch,
  ) async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => FieldPromptDialog(
        title: 'Edit branch',
        fields: [
          FieldPrompt(
            'Branch name',
            initial: (branch.data()?['name'] ?? '').toString(),
          ),
          FieldPrompt(
            'Address',
            initial: (branch.data()?['address'] ?? '').toString(),
            maxLength: 200,
          ),
        ],
      ),
    );
    if (values == null || values.first.isEmpty) return;
    final branchName = values.first;
    final branchAddress = values.length > 1 ? values[1] : '';
    try {
      await branch.reference.update({
        'name': branchName,
        'address': branchAddress,
      });
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update branch: $error')),
        );
      }
    }
  }
}

class _BranchClasses extends StatelessWidget {
  const _BranchClasses({required this.classes, required this.canManage});
  final CollectionReference<Map<String, dynamic>> classes;
  final bool canManage;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: classes.snapshots(),
      builder: (context, snapshot) => ListView(
        children: [
          for (final doc in snapshot.data?.docs ?? [])
            ListTile(
              title: Text((doc.data()['name'] ?? 'Class').toString()),
              subtitle: Text((doc.data()['schedule'] ?? '').toString()),
              trailing: canManage
                  ? IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: 'Edit class',
                      onPressed: () => _editClass(context, doc),
                    )
                  : const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _BranchLearners(
                    classRef: doc.reference,
                    canManage: canManage,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
    floatingActionButton: canManage
        ? FloatingActionButton.extended(
            onPressed: () async {
              final values = await showDialog<List<String>>(
                context: context,
                builder: (_) => const FieldPromptDialog(
                  title: 'New class',
                  confirm: 'Create',
                  fields: [
                    FieldPrompt('Class name'),
                    FieldPrompt('Schedule', maxLength: 200),
                  ],
                ),
              );
              if (values == null || values.first.isEmpty) return;
              try {
                await classes.add({
                  'name': values[0],
                  'schedule': values.length > 1 ? values[1] : '',
                  'createdAt': FieldValue.serverTimestamp(),
                });
                final listed = await classes.get();
                await classes.parent?.update({
                  'classCount': listed.docs.length,
                });
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not create class: $error')),
                  );
                }
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Class'),
          )
        : null,
  );

  Future<void> _editClass(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => FieldPromptDialog(
        title: 'Edit class',
        fields: [
          FieldPrompt(
            'Class name',
            initial: (doc.data()['name'] ?? '').toString(),
          ),
          FieldPrompt(
            'Schedule',
            initial: (doc.data()['schedule'] ?? '').toString(),
            maxLength: 200,
          ),
        ],
      ),
    );
    if (values == null || values.first.isEmpty) return;
    final className = values.first;
    final classSchedule = values.length > 1 ? values[1] : '';
    try {
      await doc.reference.update({
        'name': className,
        'schedule': classSchedule,
      });
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update class: $error')),
        );
      }
    }
  }
}

class _BranchLearners extends StatelessWidget {
  const _BranchLearners({required this.classRef, required this.canManage});
  final DocumentReference<Map<String, dynamic>> classRef;
  final bool canManage;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Class learners')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: classRef.collection('learners').snapshots(),
      builder: (context, snapshot) => ListView(
        children: [
          for (final doc in snapshot.data?.docs ?? [])
            ListTile(
              title: Text((doc.data()['name'] ?? 'Learner').toString()),
              subtitle: Text((doc.data()['mcId'] ?? '').toString()),
              trailing: canManage
                  ? IconButton(
                      tooltip: 'Remove learner',
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialog) => AlertDialog(
                            title: const Text('Remove learner?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialog, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(dialog, true),
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) await doc.reference.delete();
                      },
                    )
                  : null,
            ),
        ],
      ),
    ),
    floatingActionButton: canManage
        ? FloatingActionButton.extended(
            onPressed: () async {
              final name = TextEditingController();
              final mcId = TextEditingController();
              final accepted = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text('Add learner'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: name,
                        maxLength: 120,
                        decoration: const InputDecoration(labelText: 'Name'),
                      ),
                      TextField(
                        controller: mcId,
                        maxLength: 30,
                        decoration: const InputDecoration(
                          labelText: 'MC ID (optional)',
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Add'),
                    ),
                  ],
                ),
              );
              final learnerName = name.text.trim();
              final learnerMcId = mcId.text.trim();
              name.dispose();
              mcId.dispose();
              if (accepted != true || learnerName.isEmpty) return;
              try {
                await classRef.collection('learners').add({
                  'name': learnerName,
                  'mcId': learnerMcId,
                  'createdAt': FieldValue.serverTimestamp(),
                });
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not add learner: $error')),
                  );
                }
              }
            },
            icon: const Icon(Icons.person_add),
            label: const Text('Learner'),
          )
        : null,
  );
}

class _BranchMembers extends StatelessWidget {
  const _BranchMembers({
    required this.members,
    required this.role,
    required this.canManage,
    required this.academyId,
    required this.branchId,
  });
  final CollectionReference<Map<String, dynamic>> members;
  final String role;
  final bool canManage;
  final String academyId;
  final String branchId;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: members.where('role', isEqualTo: role).snapshots(),
      builder: (context, snapshot) => ListView(
        children: [
          if (role == 'master')
            const ListTile(
              title: Text('Masters belong to the branch'),
              subtitle: Text('Class assignment is optional.'),
            ),
          for (final doc in snapshot.data?.docs ?? [])
            ListTile(
              title: Text((doc.data()['name'] ?? doc.id).toString()),
              subtitle: Text(
                (doc.data()['email'] ?? doc.data()['mcId'] ?? '').toString(),
              ),
              trailing: canManage
                  ? IconButton(
                      tooltip: 'Remove from branch',
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialog) => AlertDialog(
                            title: const Text('Remove from branch?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialog, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(dialog, true),
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) await doc.reference.delete();
                      },
                    )
                  : null,
            ),
        ],
      ),
    ),
    floatingActionButton: canManage
        ? FloatingActionButton.extended(
            onPressed: () => _inviteBranchMember(context),
            icon: const Icon(Icons.person_add_alt),
            label: Text(role == 'admin' ? 'Invite admin' : 'Invite master'),
          )
        : null,
  );

  Future<void> _inviteBranchMember(BuildContext context) async {
    final identifier = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(role == 'admin' ? 'Invite branch admin' : 'Invite master'),
        content: TextField(
          controller: identifier,
          decoration: const InputDecoration(labelText: 'Email or MC ID'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Invite'),
          ),
        ],
      ),
    );
    final key = identifier.text.trim();
    identifier.dispose();
    if (accepted != true || key.isEmpty) return;
    final byEmail = key.contains('@');
    final invite = firestore
        .collection(byEmail ? 'branchInvitesByEmail' : 'branchInvitesByMc')
        .doc(byEmail ? key.toLowerCase() : key)
        .collection('items')
        .doc('${academyId}_$branchId');
    try {
      final branch = await firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .doc(branchId)
          .get();
      await invite.set({
        'academyId': academyId,
        'branchId': branchId,
        'academyName': branch.data()?['academyName'] ?? 'Academy',
        'branchName': branch.data()?['name'] ?? 'Branch',
        'role': role,
        'status': 'invited',
        'invitedBy': FirebaseAuth.instance.currentUser!.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invitation ready in the member’s profile.'),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not invite member: $error')),
        );
      }
    }
  }
}

class BranchInvitesSection extends StatelessWidget {
  const BranchInvitesSection({
    super.key,
    required this.email,
    required this.mcId,
  });
  final String email;
  final String mcId;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (email.isNotEmpty)
        _BranchInviteInbox(
          stream: firestore
              .collection('branchInvitesByEmail')
              .doc(email.toLowerCase())
              .collection('items')
              .snapshots(),
        ),
      if (mcId.isNotEmpty)
        _BranchInviteInbox(
          stream: firestore
              .collection('branchInvitesByMc')
              .doc(mcId)
              .collection('items')
              .snapshots(),
        ),
    ],
  );
}

class _BranchInviteInbox extends StatelessWidget {
  const _BranchInviteInbox({required this.stream});
  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: stream,
    builder: (context, snapshot) => Column(
      children: [
        for (final doc in snapshot.data?.docs ?? [])
          ListTile(
            title: Text(
              '${doc.data()['academyName']} · ${doc.data()['branchName']}',
            ),
            subtitle: Text(
              doc.data()['role'] == 'admin' ? 'Branch admin' : 'Branch master',
            ),
            trailing: doc.data()['status'] == 'accepted'
                ? TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AcademyBranchPage(
                          academyId: doc.data()['academyId'].toString(),
                          branchId: doc.data()['branchId'].toString(),
                        ),
                      ),
                    ),
                    child: const Text('Open'),
                  )
                : FilledButton(
                    onPressed: () async {
                      final user = FirebaseAuth.instance.currentUser;
                      if (user == null) return;
                      final data = doc.data();
                      final member = firestore
                          .collection('academies')
                          .doc(data['academyId'].toString())
                          .collection('branches')
                          .doc(data['branchId'].toString())
                          .collection('members')
                          .doc(user.uid);
                      try {
                        await member.set({
                          'userId': user.uid,
                          'role': data['role'],
                          'name': user.displayName ?? user.email ?? 'Member',
                          'email': user.email ?? '',
                          'joinedAt': FieldValue.serverTimestamp(),
                        });
                        await doc.reference.update({
                          'status': 'accepted',
                          'memberUid': user.uid,
                        });
                      } catch (error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Could not accept invitation: $error',
                              ),
                            ),
                          );
                        }
                      }
                    },
                    child: const Text('Accept'),
                  ),
          ),
      ],
    ),
  );
}
