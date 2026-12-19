import 'app_icons.dart';
import 'app_surfaces.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'add_teacher.dart';
import 'firestore_database.dart';
import 'roster_import.dart';

Map<String, dynamic> branchInvitationPayload({
  required String academyId,
  required String branchId,
  required String academyName,
  required String branchName,
  required String role,
  required String invitedBy,
}) {
  if (!['master', 'admin'].contains(role) ||
      academyId.isEmpty ||
      branchId.isEmpty ||
      invitedBy.isEmpty) {
    throw ArgumentError('Invalid branch invitation');
  }
  return {
    'academyId': academyId,
    'branchId': branchId,
    'academyName': academyName,
    'branchName': branchName,
    'role': role,
    'status': 'invited',
    'invitedBy': invitedBy,
    'createdAt': FieldValue.serverTimestamp(),
  };
}

Future<void> openBranchInvitations(
  BuildContext context, {
  required String academyId,
  required String branchId,
  String branchName = '',
  String initialRole = 'master',
  bool allowAdmins = false,
}) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => BranchInvitationsPage(
      academyId: academyId,
      branchId: branchId,
      branchName: branchName,
      initialRole: initialRole,
      allowAdmins: allowAdmins,
    ),
  ),
);

class BranchInvitationsPage extends StatefulWidget {
  const BranchInvitationsPage({
    super.key,
    required this.academyId,
    required this.branchId,
    this.branchName = '',
    this.initialRole = 'master',
    this.allowAdmins = false,
  });
  final String academyId, branchId, branchName, initialRole;
  final bool allowAdmins;
  @override
  State<BranchInvitationsPage> createState() => _BranchInvitationsPageState();
}

class _BranchInvitationsPageState extends State<BranchInvitationsPage> {
  final ids = TextEditingController();
  late String role = widget.allowAdmins && widget.initialRole == 'admin'
      ? 'admin'
      : 'master';
  List<McIdSlot> preview = const [];
  bool looking = false, sending = false;
  String? message;
  @override
  void dispose() {
    ids.dispose();
    super.dispose();
  }

  Future<void> lookup() async {
    final codes = uniqueValidMcIds(ids.text);
    if (codes.isEmpty || codes.length > rosterLookupLimit) {
      setState(() => message = 'Enter 1–$rosterLookupLimit valid MC IDs.');
      return;
    }
    setState(() {
      looking = true;
      message = null;
      preview = const [];
    });
    try {
      final people = await Future.wait(
        codes.map((code) async {
          final person = await masterByMemberId(code);
          return person == null
              ? null
              : MapEntry(code, MemberHit(name: person.name, uid: person.id));
        }),
      );
      final members = await firestore
          .collection('academies')
          .doc(widget.academyId)
          .collection('branches')
          .doc(widget.branchId)
          .collection('members')
          .get(const GetOptions(source: Source.server));
      if (!mounted) return;
      setState(
        () => preview = classifyMcIdInput(
          ids.text,
          directory: {
            for (final person in people)
              if (person != null) person.key: person.value,
          },
          academyMcIds: {
            for (final member in members.docs)
              (member.data()['mcId'] ?? '').toString(),
          }..remove(''),
          academyUids: {
            for (final member in members.docs)
              (member.data()['userId'] ?? member.id).toString(),
          },
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Could not look up members. Check branch access and connection.',
        );
      }
    } finally {
      if (mounted) setState(() => looking = false);
    }
  }

  Future<void> send() async {
    final people = preview
        .where((row) => row.status == McIdStatus.found)
        .toList();
    if (people.isEmpty || sending) return;
    setState(() {
      sending = true;
      message = null;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw StateError('Sign in first');
      final root = firestore.collection('academies').doc(widget.academyId);
      final academy = await root.get(const GetOptions(source: Source.server));
      final branch = await root
          .collection('branches')
          .doc(widget.branchId)
          .get(const GetOptions(source: Source.server));
      if (!branch.exists) throw StateError('Branch no longer exists');
      final payload = branchInvitationPayload(
        academyId: widget.academyId,
        branchId: widget.branchId,
        academyName: (academy.data()?['name'] ?? 'Academy').toString(),
        branchName: (branch.data()?['name'] ?? 'Branch').toString(),
        role: role,
        invitedBy: user.uid,
      );
      final batch = firestore.batch();
      for (final person in people) {
        batch.set(
          firestore
              .collection('branchInvitesByMc')
              .doc(person.code)
              .collection('items')
              .doc('${widget.academyId}_${widget.branchId}'),
          payload,
        );
      }
      await batch.commit();
      if (!mounted) return;
      setState(() {
        preview = const [];
        message =
            'Sent ${people.length} invitations. Members can accept from Profile.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Could not send invitations. Check branch access and connection.',
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('Invite to branch')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(widget.branchName, style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'Paste multiple MC IDs separated by commas, spaces, or new lines. Invitees accept from their Profile before joining the branch.',
        ),
        if (widget.allowAdmins)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'master', label: Text('Teachers')),
                ButtonSegment(value: 'admin', label: Text('Branch admins')),
              ],
              selected: {role},
              onSelectionChanged: sending || looking
                  ? null
                  : (value) => setState(() => role = value.first),
            ),
          ),
        TextField(
          controller: ids,
          enabled: !looking && !sending,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            prefixIcon: Icon(AppIcons.memberId),
            labelText: 'MC IDs',
          ),
          onChanged: (_) => setState(() {
            preview = const [];
            message = null;
          }),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: looking || sending ? null : lookup,
          icon: const Icon(Icons.person_search_outlined),
          label: Text(looking ? 'Looking up…' : 'Preview members'),
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(message!),
          ),
        if (preview.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('MC ID')),
                DataColumn(label: Text('Name')),
                DataColumn(label: Text('Status')),
              ],
              rows: [
                for (final row in preview)
                  DataRow(
                    cells: [
                      DataCell(Text(row.code)),
                      DataCell(Text(row.name)),
                      DataCell(
                        Text(switch (row.status) {
                          McIdStatus.found => 'Ready to invite',
                          McIdStatus.notFound => 'Not found / invalid',
                          McIdStatus.duplicate => 'Duplicate',
                          McIdStatus.alreadyInAcademy => 'Already in branch',
                        }),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          FilledButton(
            onPressed:
                sending ||
                    preview.every((row) => row.status != McIdStatus.found)
                ? null
                : send,
            child: Text(sending ? 'Sending…' : 'Send invitations'),
          ),
        ],
      ],
    ),
  );
}
