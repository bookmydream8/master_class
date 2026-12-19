import 'app_icons.dart';
import 'app_surfaces.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'academy_staff.dart' show openBranchEditor;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'academy_overview.dart';
import 'academy_export.dart';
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
          child: const AppActionLabel(
            icon: AppIcons.academy,
            label: 'Create new academy',
          ),
        ),
      ],
    );
  }
}

Future<void> openAcademyShortcut(BuildContext context) async {
  if (!await requireLogin(context) || !context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const MyAcademiesPage()));
}

class MyAcademiesPage extends StatefulWidget {
  const MyAcademiesPage({super.key});
  @override
  State<MyAcademiesPage> createState() => _MyAcademiesPageState();
}

class _MyAcademiesPageState extends State<MyAcademiesPage> {
  late Future<List<ManagedAcademy>> academies = _load();
  bool creating = false;

  Future<void> _refresh() async {
    final next = _load();
    setState(() => academies = next);
    await next;
  }

  Future<List<ManagedAcademy>> _load() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return Future.value([]);
    return loadManagedAcademies(user.uid);
  }

  Future<void> create() async {
    if (creating) return;
    setState(() => creating = true);
    await createIndependentAcademy(context);
    if (mounted) {
      setState(() {
        creating = false;
        academies = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('My Academies')),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: creating ? null : create,
          icon: const Icon(Icons.add),
          label: const Text('Create new academy'),
        ),
      ),
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<ManagedAcademy>>(
        future: academies,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => academies = _load()),
                child: const Text('Could not load academies. Tap to retry.'),
              ),
            );
          }
          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return const Center(
              child: Text('No academies yet. Create your first academy below.'),
            );
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              for (final academy in items)
                _ManagedAcademyBranches(
                  key: ValueKey(academy.id),
                  academy: academy,
                ),
            ],
          );
        },
      ),
    ),
  );
}

Future<List<ManagedAcademy>> loadManagedAcademies(String uid) async {
  final names = <String, String>{};
  final owned = await firestore
      .collection('academies')
      .where('ownerId', isEqualTo: uid)
      .get();
  for (final doc in owned.docs) {
    names[doc.id] = (doc.data()['name'] ?? 'Academy').toString();
  }
  try {
    final coOwned = await firestore
        .collectionGroup('owners')
        .where('userId', isEqualTo: uid)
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

class _ManagedAcademyBranches extends StatefulWidget {
  const _ManagedAcademyBranches({super.key, required this.academy});
  final ManagedAcademy academy;
  @override
  State<_ManagedAcademyBranches> createState() =>
      _ManagedAcademyBranchesState();
}

class _ManagedAcademyBranchesState extends State<_ManagedAcademyBranches> {
  late final root = firestore.collection('academies').doc(widget.academy.id);
  late final academyStream = root.snapshots();
  late final branchesStream = root.collection('branches').snapshots();
  DateTime month = DateTime.now();
  late Stream<QuerySnapshot<Map<String, dynamic>>> feesStream = _monthStream(
    'learnerFees',
  );
  late Stream<QuerySnapshot<Map<String, dynamic>>> salaryStream = _monthStream(
    'salaries',
  );

  Stream<QuerySnapshot<Map<String, dynamic>>> _monthStream(String group) => root
      .collection(group)
      .where(
        'month',
        isEqualTo: '${month.year}-${month.month.toString().padLeft(2, '0')}',
      )
      .snapshots();

  Future<void> _chooseMonth() async {
    final date = await showDatePicker(
      context: context,
      initialDate: month,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
    );
    if (date == null || !mounted) return;
    setState(() {
      month = date;
      feesStream = _monthStream('learnerFees');
      salaryStream = _monthStream('salaries');
    });
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: academyStream,
        builder: (context, academy) =>
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: branchesStream,
              builder: (context, branches) =>
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: feesStream,
                    builder: (context, fees) =>
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: salaryStream,
                          builder: (context, salaries) => AcademyOverviewCard(
                            name:
                                (academy.data?.data()?['name'] ??
                                        widget.academy.name)
                                    .toString(),
                            branches:
                                [
                                  for (final branch
                                      in branches.data?.docs ??
                                          <
                                            QueryDocumentSnapshot<
                                              Map<String, dynamic>
                                            >
                                          >[])
                                    AcademyBranchSummary(
                                      id: branch.id,
                                      name: (branch.data()['name'] ?? 'Branch')
                                          .toString(),
                                      city: (branch.data()['city'] ?? '')
                                          .toString(),
                                    ),
                                ]..sort(
                                  (a, b) => a.name.toLowerCase().compareTo(
                                    b.name.toLowerCase(),
                                  ),
                                ),
                            branchesLoading:
                                !branches.hasData && !branches.hasError,
                            branchError: branches.hasError,
                            financeLoading:
                                !fees.hasError &&
                                !salaries.hasError &&
                                (fees.connectionState !=
                                        ConnectionState.active ||
                                    salaries.connectionState !=
                                        ConnectionState.active),
                            financeError: fees.hasError || salaries.hasError,
                            finance: academyFinanceByBranch(
                              [
                                for (final doc
                                    in fees.data?.docs ??
                                        <
                                          QueryDocumentSnapshot<
                                            Map<String, dynamic>
                                          >
                                        >[])
                                  doc.data(),
                              ],
                              [
                                for (final doc
                                    in salaries.data?.docs ??
                                        <
                                          QueryDocumentSnapshot<
                                            Map<String, dynamic>
                                          >
                                        >[])
                                  doc.data(),
                              ],
                            ),
                            month: month,
                            onChooseMonth: _chooseMonth,
                            onUpdate: (name) => root.update({'name': name}),
                            onOpenBranch: (branch) =>
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AcademyBranchManagementPage(
                                      academyId: widget.academy.id,
                                      branchId: branch.id,
                                      branchName: branch.name,
                                    ),
                                  ),
                                ),
                            onCreateBranch: () => openBranchEditor(
                              context,
                              academyId: widget.academy.id,
                            ),
                            onOpenAcademy: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AcademyPage(academyId: widget.academy.id),
                              ),
                            ),
                            exportButton: AcademyExportButton(
                              academyId: widget.academy.id,
                            ),
                            summaryButton: TextButton.icon(
                              icon: const Icon(AppIcons.learners),
                              label: const Text('Summary'),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AcademySummaryPage(
                                    academyId: widget.academy.id,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                  ),
            ),
      );
}
