import 'package:flutter/material.dart';

import 'profile_role.dart';

class MasterRoleSwitch extends StatelessWidget {
  const MasterRoleSwitch({
    super.key,
    required this.role,
    required this.onChanged,
  });

  final String role;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Master'),
    subtitle: const Text(
      'Turn on to be discoverable by learners and academies.',
    ),
    value: profileIsMaster(role),
    onChanged: (master) => onChanged(
      roleAfterMasterToggle(current: role, master: master),
    ),
  );
}
