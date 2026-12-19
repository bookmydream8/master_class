import 'app_icons.dart';
import 'app_surfaces.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'firestore_database.dart';
import 'academy.dart' show AcademyPage;

class AcademyBroadcastPage extends StatefulWidget {
  const AcademyBroadcastPage({
    super.key,
    required this.academyId,
    required this.academyName,
    this.branchId = '',
    this.branchName = '',
    this.owner = false,
  });

  final String academyId;
  final String academyName;
  final String branchId;
  final String branchName;
  final bool owner;

  @override
  State<AcademyBroadcastPage> createState() => _AcademyBroadcastPageState();
}

class _AcademyBroadcastPageState extends State<AcademyBroadcastPage> {
  final title = TextEditingController();
  final body = TextEditingController();
  String audience = 'learners';
  String branchId = '';
  String classId = '';
  bool sending = false;
  String? error;

  @override
  void initState() {
    super.initState();
    branchId = widget.branchId;
  }

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || title.text.trim().isEmpty || body.text.trim().isEmpty) {
      setState(() => error = 'Add a title and message.');
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('broadcasts')
          .add({
            'authorId': user.uid,
            'audience': audience,
            'branchId': branchId,
            'classId': widget.owner ? '' : classId,
            'title': title.text.trim(),
            'body': body.text.trim(),
            'createdAt': FieldValue.serverTimestamp(),
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Broadcast queued for delivery.')),
        );
        Navigator.of(context).pop();
      }
    } on FirebaseException catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not queue the broadcast. Check your connection and try again.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Could not queue the broadcast.');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final branches = firestore
        .collection('academies')
        .doc(widget.academyId)
        .collection('branches');
    return Scaffold(
      appBar: AppPageBar(title: const Text('Broadcast message')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            widget.academyName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            widget.owner
                ? 'Choose teachers, learners, or both.'
                : 'Message learners in ${widget.branchName}.',
          ),
          const SizedBox(height: 18),
          if (widget.owner) ...[
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'teachers', label: Text('Teachers')),
                ButtonSegment(value: 'learners', label: Text('Learners')),
                ButtonSegment(value: 'both', label: Text('Both')),
              ],
              selected: {audience},
              onSelectionChanged: (value) =>
                  setState(() => audience = value.first),
            ),
            const SizedBox(height: 14),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: branches.snapshots(),
              builder: (context, snapshot) => DropdownButtonFormField<String>(
                key: ValueKey(branchId),
                initialValue: branchId,
                decoration: const InputDecoration(labelText: 'Branches'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('All branches'),
                  ),
                  for (final branch
                      in snapshot.data?.docs ??
                          <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                    DropdownMenuItem(
                      value: branch.id,
                      child: Text(
                        (branch.data()['name'] ?? 'Branch').toString(),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => branchId = value ?? ''),
              ),
            ),
          ] else ...[
            Text(
              'Branch: ${widget.branchName}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: branches.doc(branchId).collection('classes').snapshots(),
              builder: (context, snapshot) => DropdownButtonFormField<String>(
                key: ValueKey(classId),
                initialValue: classId,
                decoration: const InputDecoration(labelText: 'Learners'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('All classes')),
                  for (final item
                      in snapshot.data?.docs ??
                          <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                    DropdownMenuItem(
                      value: item.id,
                      child: Text((item.data()['name'] ?? 'Class').toString()),
                    ),
                ],
                onChanged: (value) => setState(() => classId = value ?? ''),
              ),
            ),
          ],
          const SizedBox(height: 18),
          TextField(
            controller: title,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Notification title'),
          ),
          TextField(
            controller: body,
            maxLines: 4,
            maxLength: 1000,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          const Text(
            'Learners need a linked account or MC ID to receive this notification.',
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: sending ? null : send,
            icon: const Icon(AppIcons.broadcast),
            label: Text(sending ? 'Queuing…' : 'Send broadcast'),
          ),
        ],
      ),
    );
  }
}

class AcademyOwnersPage extends StatelessWidget {
  const AcademyOwnersPage({
    super.key,
    required this.academyId,
    required this.academyName,
    required this.founderId,
  });
  final String academyId;
  final String academyName;
  final String founderId;

  Future<void> invite(BuildContext context) async {
    final address = await showDialog<String>(
      context: context,
      builder: (_) => const _OwnerEmailDialog(),
    );
    if (address == null || !address.contains('@') || !context.mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await firestore
          .collection('academyOwnerInvitesByEmail')
          .doc(address)
          .collection('items')
          .doc(academyId)
          .set({
            'academyId': academyId,
            'academyName': academyName,
            'email': address,
            'status': 'invited',
            'invitedBy': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Owner invitation sent.')));
      }
    } on FirebaseException catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not send the invitation. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('Academy owners')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .doc(academyId)
          .collection('owners')
          .snapshots(),
      builder: (context, snapshot) => ListView(
        children: [
          ListTile(
            leading: const Icon(AppIcons.admin),
            title: const Text('Founding owner'),
            subtitle: Text(founderId),
          ),
          for (final owner
              in snapshot.data?.docs ??
                  <QueryDocumentSnapshot<Map<String, dynamic>>>[])
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text((owner.data()['email'] ?? owner.id).toString()),
              subtitle: const Text('Co-owner'),
              trailing: IconButton(
                tooltip: 'Remove owner',
                icon: const Icon(AppIcons.removePerson),
                onPressed: () => owner.reference.delete(),
              ),
            ),
        ],
      ),
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => invite(context),
      icon: const Icon(AppIcons.addPerson),
      label: const Text('Invite owner'),
    ),
  );
}

class AcademyOwnerInvitesSection extends StatelessWidget {
  const AcademyOwnerInvitesSection({super.key, required this.email});
  final String email;

  @override
  Widget build(BuildContext context) {
    if (email.isEmpty) return const SizedBox.shrink();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academyOwnerInvitesByEmail')
          .doc(email)
          .collection('items')
          .snapshots(),
      builder: (context, snapshot) => Column(
        children: [
          for (final invite
              in snapshot.data?.docs ??
                  <QueryDocumentSnapshot<Map<String, dynamic>>>[])
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: firestore
                  .collection('academies')
                  .doc(invite.id)
                  .collection('owners')
                  .doc(FirebaseAuth.instance.currentUser?.uid ?? '')
                  .snapshots(),
              builder: (context, ownership) => ListTile(
                title: Text(
                  (invite.data()['academyName'] ?? 'Academy').toString(),
                ),
                subtitle: const Text('Academy owner invitation'),
                trailing: ownership.data?.exists == true
                    ? TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AcademyPage(academyId: invite.id),
                          ),
                        ),
                        child: const Text('Open'),
                      )
                    : FilledButton(
                        onPressed: () async {
                          final user = FirebaseAuth.instance.currentUser;
                          if (user == null) return;
                          try {
                            if (invite.data()['status'] != 'accepted') {
                              await invite.reference.update({
                                'status': 'accepted',
                              });
                            }
                            await firestore
                                .collection('academies')
                                .doc(invite.id)
                                .collection('owners')
                                .doc(user.uid)
                                .set({
                                  'userId': user.uid,
                                  'email': user.email ?? '',
                                  'joinedAt': FieldValue.serverTimestamp(),
                                });
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'You can now manage this academy.',
                                  ),
                                ),
                              );
                            }
                          } on FirebaseException catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not join this academy. Check your connection and try again.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: Text(
                          invite.data()['status'] == 'accepted'
                              ? 'Finish joining'
                              : 'Accept',
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OwnerEmailDialog extends StatefulWidget {
  const _OwnerEmailDialog();

  @override
  State<_OwnerEmailDialog> createState() => _OwnerEmailDialogState();
}

class _OwnerEmailDialogState extends State<_OwnerEmailDialog> {
  final email = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Invite academy owner'),
      content: TextField(
        controller: email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email address'),
        onSubmitted: (value) =>
            Navigator.pop(context, value.trim().toLowerCase()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, email.text.trim().toLowerCase()),
          child: const Text('Invite'),
        ),
      ],
    );
  }
}
