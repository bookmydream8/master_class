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
    title: const Text('Discoverable as a Teacher'),
    subtitle: const Text(
      'Select this if you teach and want users to find and contact you, for example for online classes. You can still join and post classes either way.',
    ),
    value: profileIsMaster(role),
    onChanged: (master) => onChanged(
      roleAfterMasterToggle(current: role, master: master),
    ),
  );
}
