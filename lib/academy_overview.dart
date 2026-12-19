import 'app_icons.dart';

import 'package:flutter/material.dart';

import 'academy_fees.dart';

class AcademyBranchSummary {
  const AcademyBranchSummary({
    required this.id,
    required this.name,
    this.city = '',
  });
  final String id, name, city;
}

class AcademyBranchFinance {
  num feesBilled = 0, feesPaid = 0, feesPending = 0;
  num salariesBilled = 0, salariesPaid = 0, salariesPending = 0;
}

AcademyBranchFinance academyFinanceTotal(
  Iterable<AcademyBranchFinance> branches,
) {
  final total = AcademyBranchFinance();
  for (final branch in branches) {
    total.feesBilled += branch.feesBilled;
    total.feesPaid += branch.feesPaid;
    total.feesPending += branch.feesPending;
    total.salariesBilled += branch.salariesBilled;
    total.salariesPaid += branch.salariesPaid;
    total.salariesPending += branch.salariesPending;
  }
  return total;
}

/// Attribute history only from the branch saved on each finance record.
Map<String, AcademyBranchFinance> academyFinanceByBranch(
  Iterable<Map<String, dynamic>> fees,
  Iterable<Map<String, dynamic>> salaries,
) {
  final totals = <String, AcademyBranchFinance>{};
  num amount(Map<String, dynamic> row, String field) =>
      (row[field] as num?) ?? 0;
  for (final row in fees) {
    final branch = (row['branchId'] ?? '').toString();
    final total = totals.putIfAbsent(branch, AcademyBranchFinance.new);
    total.feesBilled += amount(row, 'billed');
    total.feesPaid += amount(row, 'paid');
    total.feesPending += (amount(row, 'billed') - amount(row, 'paid')).clamp(
      0,
      double.infinity,
    );
  }
  for (final row in salaries) {
    final branch = (row['branchId'] ?? '').toString();
    final total = totals.putIfAbsent(branch, AcademyBranchFinance.new);
    total.salariesBilled += amount(row, 'total');
    total.salariesPaid += amount(row, 'paid');
    total.salariesPending += (amount(row, 'total') - amount(row, 'paid')).clamp(
      0,
      double.infinity,
    );
  }
  return totals;
}

class AcademyOverviewCard extends StatefulWidget {
  const AcademyOverviewCard({
    super.key,
    required this.name,
    required this.branches,
    required this.finance,
    required this.month,
    required this.onUpdate,
    required this.onOpenBranch,
    required this.onCreateBranch,
    required this.onOpenAcademy,
    required this.onChooseMonth,
    this.branchesLoading = false,
    this.branchError = false,
    this.financeLoading = false,
    this.financeError = false,
    this.exportButton,
    this.summaryButton,
  });
  final String name;
  final List<AcademyBranchSummary> branches;
  final Map<String, AcademyBranchFinance> finance;
  final DateTime month;
  final Future<void> Function(String name) onUpdate;
  final ValueChanged<AcademyBranchSummary> onOpenBranch;
  final VoidCallback onCreateBranch, onOpenAcademy, onChooseMonth;
  final bool branchesLoading, branchError, financeLoading, financeError;
  final Widget? exportButton;
  final Widget? summaryButton;
  @override
  State<AcademyOverviewCard> createState() => _AcademyOverviewCardState();
}

class _AcademyOverviewCardState extends State<AcademyOverviewCard> {
  late final name = TextEditingController(text: widget.name);
  late String displayName = widget.name;
  bool editing = false, saving = false;
  String? error;

  @override
  void didUpdateWidget(covariant AcademyOverviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.name != oldWidget.name) {
      displayName = widget.name;
      if (!editing) name.text = widget.name;
    }
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final value = name.text.trim();
    if (value.isEmpty || value.length > 120) {
      setState(() => error = 'Enter an academy name (1–120 characters).');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onUpdate(value);
      if (mounted) {
        setState(() {
          displayName = value;
          editing = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not update academy. Check your connection and owner access.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _finance(AcademyBranchFinance value) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _FinanceLine(
        label: 'Learner fees',
        billed: value.feesBilled,
        paid: value.feesPaid,
        pending: value.feesPending,
        color: const Color(0xFFFFF0D4),
      ),
      const SizedBox(height: 6),
      _FinanceLine(
        label: 'Recorded salaries',
        billed: value.salariesBilled,
        paid: value.salariesPaid,
        pending: value.salariesPending,
        color: const Color(0xFFE1EEF9),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final knownBranches = widget.branches.map((branch) => branch.id).toSet();
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const AppIconBadge(
                  icon: AppIcons.academy,
                  tone: AppIconTone.orange,
                  size: 40,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    displayName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (editing) ...[
              TextField(
                controller: name,
                enabled: !saving,
                maxLength: 120,
                decoration: const InputDecoration(
                  prefixIcon: Icon(AppIcons.academy),
                  labelText: 'Academy name',
                ),
                onSubmitted: saving ? null : (_) => save(),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: saving ? null : save,
                    child: Text(saving ? 'Saving…' : 'Save academy'),
                  ),
                  TextButton(
                    onPressed: saving
                        ? null
                        : () => setState(() {
                            editing = false;
                            error = null;
                          }),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ] else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => setState(() {
                      name.text = displayName;
                      editing = true;
                      error = null;
                    }),
                    icon: const Icon(AppIcons.edit),
                    label: const Text('Update academy'),
                  ),
                  TextButton.icon(
                    onPressed: widget.onOpenAcademy,
                    icon: const Icon(AppIcons.settings),
                    label: const Text('Manage academy'),
                  ),
                  if (widget.exportButton != null) widget.exportButton!,
                  if (widget.summaryButton != null) widget.summaryButton!,
                ],
              ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Branches & finance',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.onChooseMonth,
                  icon: const Icon(AppIcons.schedule, size: 18),
                  label: Text(learnerFeeMonth(widget.month)),
                ),
              ],
            ),
            const Text(
              'Recorded amounts for the selected month. Missing records do not mean no fees or salary were due.',
            ),
            const SizedBox(height: 12),
            if (widget.branchesLoading) const LinearProgressIndicator(),
            if (widget.branchError)
              const Text('Could not load branches. Pull down to retry.'),
            if (widget.financeLoading)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(),
              ),
            if (widget.financeError)
              const Text(
                'Finance unavailable. Check your connection and owner access.',
              ),
            if (!widget.financeLoading && !widget.financeError) ...[
              const Text(
                'Academy total',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              _finance(academyFinanceTotal(widget.finance.values)),
              const Divider(height: 24),
            ],
            if (!widget.branchesLoading &&
                !widget.branchError &&
                widget.branches.isEmpty)
              const Text('No branches yet.'),
            for (final branch in widget.branches)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const AppIconBadge(
                        icon: AppIcons.branch,
                        size: 36,
                      ),
                      title: Text(
                        branch.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: branch.city.isEmpty ? null : Text(branch.city),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => widget.onOpenBranch(branch),
                    ),
                    if (!widget.financeLoading && !widget.financeError)
                      _finance(
                        widget.finance[branch.id] ?? AcademyBranchFinance(),
                      ),
                  ],
                ),
              ),
            if (!widget.financeLoading && !widget.financeError) ...[
              for (final entry in widget.finance.entries.where(
                (entry) => !knownBranches.contains(entry.key),
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        entry.key.isEmpty
                            ? 'Unassigned / branch not recorded'
                            : 'Former branch · ${entry.key}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      _finance(entry.value),
                    ],
                  ),
                ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: widget.onCreateBranch,
                icon: const Icon(Icons.add),
                label: const Text('Create branch'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FinanceLine extends StatelessWidget {
  const _FinanceLine({
    required this.label,
    required this.billed,
    required this.paid,
    required this.pending,
    required this.color,
  });
  final String label;
  final num billed, paid, pending;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              label == 'Learner fees' ? AppIcons.fees : AppIcons.salary,
              color: const Color(0xFF17324D),
              size: 18,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF17324D),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final item in [
              ('Billed', billed),
              ('Paid', paid),
              ('Pending', pending),
            ])
              Text(
                '${item.$1} ₹${item.$2}',
                style: const TextStyle(color: Color(0xFF17324D)),
              ),
          ],
        ),
      ],
    ),
  );
}
