/// Everyone is a learner. Master is an extra flag stored in the existing role.
bool profileIsMaster(String role) => role == 'Master' || role == 'Both';

/// Label shown in profile. Both stays a master in the interface.
String profileRoleLabel(String role) => profileIsMaster(role) ? 'Master' : 'Learner';

/// Turning Master off stores Learner. Turning it on keeps Both when that was
/// already saved, and otherwise stores Master.
String roleAfterMasterToggle({required String current, required bool master}) {
  if (!master) return 'Learner';
  if (current == 'Both') return 'Both';
  return 'Master';
}
