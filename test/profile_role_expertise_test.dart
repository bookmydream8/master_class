import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/expertise.dart';
import 'package:master_class_mc/master_role_switch.dart';
import 'package:master_class_mc/masters_page.dart';
import 'package:master_class_mc/profile_role.dart';

void main() {
  test('learner is the default and master is an added flag', () {
    expect(profileIsMaster(''), isFalse);
    expect(profileIsMaster('Learner'), isFalse);
    expect(profileIsMaster('Master'), isTrue);
    expect(profileIsMaster('Both'), isTrue);
    expect(profileRoleLabel('Both'), 'Discoverable as a teacher');
    expect(profileRoleLabel('Learner'), 'Not listed as a teacher');
    expect(
      roleAfterMasterToggle(current: 'Learner', master: false),
      'Learner',
    );
    expect(
      roleAfterMasterToggle(current: 'Learner', master: true),
      'Master',
    );
    expect(roleAfterMasterToggle(current: 'Both', master: true), 'Both');
    expect(roleAfterMasterToggle(current: 'Master', master: false), 'Learner');
    expect(roleAfterMasterToggle(current: 'Both', master: false), 'Learner');
  });

  testWidgets('teacher discovery uses compatible storage without restricting features', (tester) async {
    var role = 'Learner';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => MasterRoleSwitch(
              role: role,
              onChanged: (value) => setState(() => role = value),
            ),
          ),
        ),
      ),
    );
    expect(
      find.text('Select this if you teach and want users to find and contact you, for example for online classes. You can still join and post classes either way.'),
      findsOneWidget,
    );
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(role, 'Master');
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(role, 'Learner');
  });

  test('expertise search offers a custom add row', () {
    const categories = {
      'Music': ['Guitar', 'Vocal'],
      'Yoga': ['Hatha Yoga'],
    };
    final choices = expertiseChoices(categories);
    expect(choices, contains('Music'));
    expect(choices, contains('Music · Guitar'));
    final guitar = expertiseOptions(
      choices: choices,
      query: 'gui',
      selected: const {},
    );
    expect(guitar, contains('Music · Guitar'));
    expect(guitar, contains('Add "gui"'));
    final custom = expertiseOptions(
      choices: choices,
      query: 'Pottery',
      selected: const {},
    );
    expect(custom.first, 'Add "Pottery"');
    expect(expertiseValueFromOption(custom.first), 'Pottery');
    expect(
      expertiseOptions(choices: choices, query: 'Pottery', selected: {'Pottery'}),
      isEmpty,
    );
  });

  test('custom expertise is saved onto the public master and its filters', () {
    const skills = ['Music · Guitar', 'Pottery'];
    expect(categoryIdForSkills(skills, masterCategoryNames), 'music');
    expect(categoryIdForSkills(const ['Pottery'], masterCategoryNames), 'pottery');
    final masters = [
      PublicMaster(
        id: 'ada',
        name: 'Ada',
        categoryId: 'pottery',
        skills: skills,
        city: 'Pune',
        rating: 4,
      ),
    ];
    expect(
      customExpertiseFilters(
        masters.map((master) => master.skills),
        masterCategoryNames,
      ),
      ['Pottery'],
    );
    expect(
      masterMatchesFilter(
        filter: 'Pottery',
        categoryId: 'pottery',
        skills: skills,
        categoryNames: masterCategoryNames,
      ),
      isTrue,
    );
    expect(
      masterMatchesFilter(
        filter: 'music',
        categoryId: 'pottery',
        skills: skills,
        categoryNames: masterCategoryNames,
      ),
      isTrue,
    );
    expect(
      filterMasters(masters, categoryId: 'Pottery').map((master) => master.id),
      ['ada'],
    );
  });
}
