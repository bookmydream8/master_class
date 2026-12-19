import 'package:flutter/material.dart';

/// One semantic icon vocabulary for navigation, people, records and actions.
abstract final class AppIcons {
  static const academy = Icons.account_balance_rounded;
  static const branch = Icons.apartment_rounded;
  static const addBranch = Icons.add_location_alt_rounded;
  static const classes = Icons.menu_book_rounded;
  static const teacher = Icons.school_rounded;
  static const learners = Icons.groups_rounded;
  static const supervisor = Icons.manage_accounts_rounded;
  static const helper = Icons.handyman_rounded;
  static const profile = Icons.person_rounded;
  static const home = Icons.home_rounded;
  static const masters = Icons.workspace_premium_rounded;
  static const online = Icons.video_camera_front_rounded;
  static const physical = Icons.location_on_rounded;
  static const demo = Icons.play_circle_rounded;
  static const request = Icons.volunteer_activism_rounded;
  static const requirement = Icons.assignment_rounded;
  static const summerCamp = Icons.wb_sunny_rounded;
  static const events = Icons.event_available_rounded;
  static const competitions = Icons.emoji_events_rounded;
  static const schedule = Icons.calendar_month_rounded;
  static const messages = Icons.forum_rounded;
  static const notifications = Icons.notifications_rounded;
  static const finance = Icons.account_balance_wallet_rounded;
  static const fees = Icons.receipt_long_rounded;
  static const salary = Icons.payments_rounded;
  static const attendance = Icons.fact_check_rounded;
  static const table = Icons.table_chart_rounded;
  static const batches = Icons.view_module_rounded;
  static const summary = Icons.insights_rounded;
  static const invite = Icons.forward_to_inbox_rounded;
  static const broadcast = Icons.campaign_rounded;
  static const magic = Icons.auto_awesome_rounded;
  static const edit = Icons.edit_rounded;
  static const save = Icons.check_circle_rounded;
  static const approve = Icons.verified_rounded;
  static const delete = Icons.delete_outline_rounded;
  static const removePerson = Icons.person_remove_rounded;
  static const addPerson = Icons.person_add_alt_1_rounded;
  static const camera = Icons.add_a_photo_rounded;
  static const email = Icons.mail_rounded;
  static const phone = Icons.call_rounded;
  static const city = Icons.location_city_rounded;
  static const filter = Icons.tune_rounded;
  static const settings = Icons.settings_rounded;
  static const download = Icons.file_download_rounded;
  static const share = Icons.ios_share_rounded;
  static const language = Icons.translate_rounded;
  static const certificate = Icons.workspace_premium_rounded;
  static const logout = Icons.logout_rounded;
  static const login = Icons.login_rounded;
  static const admin = Icons.admin_panel_settings_rounded;
  static const forward = Icons.arrow_forward_rounded;
  static const memberId = Icons.badge_rounded;

  static AppIconTone toneFor(IconData icon) {
    if ({
      finance,
      fees,
      salary,
      certificate,
      competitions,
      helper,
    }.contains(icon)) {
      return AppIconTone.gold;
    }
    if ({academy, learners, edit, camera}.contains(icon)) {
      return AppIconTone.orange;
    }
    if ({online, supervisor, messages, table}.contains(icon)) {
      return AppIconTone.blue;
    }
    if ({events, notifications, request}.contains(icon)) {
      return AppIconTone.rose;
    }
    return AppIconTone.teal;
  }

  static IconData? forPageTitle(String title) => switch (title
      .trim()
      .toLowerCase()) {
    'my academies' || 'create new academy' => academy,
    'create academy' => academy,
    'magic create' => magic,
    'add teacher' => teacher,
    'add student' => learners,
    'add supervisor' => supervisor,
    'add helper' => helper,
    'academy summary' || 'summary' => summary,
    'classes' || 'post a class' || 'all classes' => classes,
    'masters' || 'teacher table' || 'teachers' => teacher,
    'learners table' || 'learners' || 'class learners' || 'enrol' => learners,
    'profile' || 'complete your profile' => profile,
    'messages' => messages,
    'notifications' => notifications,
    'my schedule' => schedule,
    'monthly learner fees' ||
    'fees summary' ||
    'your fees' ||
    'all class fees' => fees,
    'invite to branch' => invite,
    'requirements' => requirement,
    'summer camps' => summerCamp,
    'events' => events,
    'competitions' || 'upcoming competitions' => competitions,
    'attendance' => attendance,
    'class materials' => classes,
    'verification requests' => approve,
    'nearby classes' => physical,
    'saved classes' => Icons.favorite_rounded,
    'demo classes this week' => demo,
    'student work' => Icons.palette_rounded,
    _ => null,
  };
}

enum AppIconTone { teal, orange, blue, gold, rose }

(Color, Color) _toneColors(AppIconTone tone) => switch (tone) {
  AppIconTone.teal => (const Color(0xFFDFF2E9), const Color(0xFF0B6258)),
  AppIconTone.orange => (const Color(0xFFFFE5CD), const Color(0xFFA84613)),
  AppIconTone.blue => (const Color(0xFFE0EFFA), const Color(0xFF245B86)),
  AppIconTone.gold => (const Color(0xFFFFEDB5), const Color(0xFF7C5611)),
  AppIconTone.rose => (const Color(0xFFFBE1E6), const Color(0xFF963F59)),
};

/// Decorative, two-tone icon well. Actions retain their own label and hit area.
class AppIconBadge extends StatelessWidget {
  const AppIconBadge({
    super.key,
    required this.icon,
    this.tone = AppIconTone.teal,
    this.size = 40,
    this.iconSize,
  });
  final IconData icon;
  final AppIconTone tone;
  final double size;
  final double? iconSize;
  @override
  Widget build(BuildContext context) {
    final colors = _toneColors(tone);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .32),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(colors.$1, Colors.white, .5)!, colors.$1],
          ),
          border: Border.all(color: colors.$2.withValues(alpha: .18)),
          boxShadow: [
            BoxShadow(
              color: colors.$2.withValues(alpha: .08),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, color: colors.$2, size: iconSize ?? size * .53),
      ),
    );
  }
}

/// Labelled actions keep their full text and wrap naturally on narrow screens.
class AppActionLabel extends StatelessWidget {
  const AppActionLabel({super.key, required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(child: Icon(icon, size: 18)),
      const SizedBox(width: 7),
      Flexible(child: Text(label)),
    ],
  );
}

class AppCountPill extends StatelessWidget {
  const AppCountPill({
    super.key,
    required this.icon,
    required this.label,
    required this.tone,
  });
  final IconData icon;
  final String label;
  final AppIconTone tone;
  @override
  Widget build(BuildContext context) {
    final colors = _toneColors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: colors.$2.withValues(alpha: .16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Icon(icon, color: colors.$2, size: 18)),
          const SizedBox(width: 7),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: colors.$2),
          ),
        ],
      ),
    );
  }
}
