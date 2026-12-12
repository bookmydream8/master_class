import 'package:flutter/material.dart';

import 'expertise.dart';

/// Searchable expertise picker. Unknown text can be saved with Add "text".
class ExpertiseField extends StatefulWidget {
  const ExpertiseField({
    super.key,
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  final List<String> choices;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  State<ExpertiseField> createState() => _ExpertiseFieldState();
}

class _ExpertiseFieldState extends State<ExpertiseField> {
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void _add(String value) {
    final next = normalizeExpertise(value);
    if (next.isEmpty || widget.selected.contains(next)) return;
    if (widget.selected.length >= maxExpertiseSelections) return;
    widget.onChanged({...widget.selected, next});
    query.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final options = expertiseOptions(
      choices: widget.choices,
      query: query.text,
      selected: widget.selected,
    );
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: query,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Area of expertise',
            hintText: 'Search Music, Yoga, Guitar…',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (options.isNotEmpty)
          Material(
            color: colors.surface,
            elevation: 1,
            child: Column(
              children: [
                for (final option in options)
                  ListTile(
                    dense: true,
                    title: Text(option),
                    onTap: () {
                      final value = expertiseValueFromOption(option);
                      if (value != null) _add(value);
                    },
                  ),
              ],
            ),
          ),
        if (widget.selected.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in widget.selected)
                InputChip(
                  label: Text(name),
                  onDeleted: () {
                    final next = {...widget.selected}..remove(name);
                    widget.onChanged(next);
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}
