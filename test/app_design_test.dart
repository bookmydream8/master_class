import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_footer.dart';
import 'package:master_class_mc/app_surfaces.dart';
import 'package:master_class_mc/app_theme.dart';

class _DialogAction extends StatelessWidget {
  const _DialogAction();
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Existing confirmation'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
    child: const Text('Dialog'),
  );
}

void main() {
  testWidgets('restyled header actions and popup menus remain usable', (
    tester,
  ) async {
    var saved = 0;
    String? selection;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          appBar: AppPageBar(
            title: const Text('Academy'),
            actions: [
              TextButton(onPressed: () => saved++, child: const Text('Save')),
              const _DialogAction(),
              PopupMenuButton<String>(
                onSelected: (value) => selection = value,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Update branch')),
                ],
              ),
            ],
          ),
          body: const Text('Existing page content'),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    expect(saved, 1);
    final headerIcon = IconTheme.of(
      tester.element(find.byIcon(Icons.more_vert)),
    ).color!;
    expect(
      (AppDesign.cream.computeLuminance() + .05) /
          (headerIcon.computeLuminance() + .05),
      greaterThan(4.5),
    );
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    final itemContext = tester.element(find.text('Update branch'));
    final color = DefaultTextStyle.of(itemContext).style.color!;
    final contrast =
        (AppPalette.light.card.computeLuminance() + .05) /
        (color.computeLuminance() + .05);
    expect(contrast, greaterThan(4.5));
    await tester.tap(find.text('Update branch'));
    await tester.pumpAndSettle();
    expect(selection, 'edit');
    await tester.tap(find.text('Dialog'));
    await tester.pumpAndSettle();
    final cancelColor = DefaultTextStyle.of(tester.element(find.text('Cancel')))
        .style
        .color!;
    expect(
      (AppPalette.light.card.computeLuminance() + .05) /
          (cancelColor.computeLuminance() + .05),
      greaterThan(4.5),
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'patterned sections and pill buttons preserve form interactions at 320px',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final name = TextEditingController();
      addTearDown(name.dispose);
      var submitted = 0;
      String mode = 'Online';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            appBar: const AppPageBar(title: Text('Post a class')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AppSectionSurface(
                tint: AppDesign.peach,
                child: Column(
                  children: [
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Class name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: mode,
                      items: const [
                        DropdownMenuItem(
                          value: 'Online',
                          child: Text('Online'),
                        ),
                        DropdownMenuItem(
                          value: 'Physical',
                          child: Text('Physical'),
                        ),
                      ],
                      onChanged: (value) => mode = value!,
                      decoration: const InputDecoration(
                        labelText: 'Class type',
                      ),
                    ),
                    FilledButton(
                      onPressed: () => submitted++,
                      child: const Text('Publish'),
                    ),
                    const FilledButton(
                      onPressed: null,
                      child: Text('Disabled action'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Music class');
      await tester.tap(find.text('Online'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Physical').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish'));
      await tester.tap(find.text('Disabled action'));
      expect(name.text, 'Music class');
      expect(mode, 'Physical');
      expect(submitted, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'rounded footer keeps destination order and navigation callbacks',
    (tester) async {
      int? selected;
      AppTabs.go = (value) => selected = value;
      addTearDown(() => AppTabs.go = null);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(bottomNavigationBar: AppFooter()),
        ),
      );
      final items = tester.widgetList<NavigationDestination>(
        find.byType(NavigationDestination),
      );
      expect(items.map((item) => item.label), [
        'Home',
        'Classes',
        'Masters',
        'Profile',
      ]);
      await tester.tap(find.text('Classes'));
      expect(selected, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
