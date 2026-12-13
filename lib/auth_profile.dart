import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_database.dart';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';

import 'academy.dart';
import 'academy_branches.dart';
import 'app_theme.dart';
import 'card_thumb.dart';
import 'city_areas.dart';
import 'class_reminders.dart';
import 'expertise.dart';
import 'expertise_field.dart';
import 'listing_expiry.dart';
import 'master_role_switch.dart';
import 'profile_role.dart';
import 'listing_visibility.dart';
import 'spark_logic.dart';
import 'spark_pages.dart';
import 'category_style.dart';
import 'class_reviews.dart';
import 'profile_photo.dart';
import 'class_roster_pages.dart';
import 'learner_badges.dart';
import 'notification_inbox.dart';
import 'upi_payment.dart';
import 'wishlist.dart';
import 'madhura_board.dart' as board;
import 'masters_page.dart';
import 'member_id.dart';
import 'madhura_detail.dart' show showMasterClassDetails;
import 'madhura_post.dart';

import 'package:url_launcher/url_launcher.dart';

Future<bool> requireLogin(BuildContext context) async {
  var user = FirebaseAuth.instance.currentUser;
  // Wait once for Android to restore a persisted Firebase session on launch.
  user ??= await FirebaseAuth.instance.authStateChanges().first;
  if (user != null && !user.isAnonymous) return true;
  if (!context.mounted) return false;
  final result = await Navigator.of(context)
      .push<bool>(MaterialPageRoute(builder: (_) => const LoginPage()));
  return result == true;
}

Future<void> openProfile(BuildContext context) async {
  if (!await requireLogin(context) || !context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const ProfilePage()));
}

final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: <String>['email']);

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool busy = false;
  String? error;

  Future<void> signInWithGoogle() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      // Clear the previous Google selection so another account can be chosen.
      await _googleSignIn.signOut();
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return;
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final signedIn = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      try {
        await ensureMemberId(signedIn.user!);
      } catch (e) {
        debugPrint('MC ID was not assigned: $e');
      }
      try {
        await adoptProviderPhoto(signedIn.user!);
      } catch (e) {
        debugPrint('Provider photo was not saved: $e');
      }
      if (mounted) await offerMissingProfilePhoto(context);
      final profile = await firestore
          .collection('profiles')
          .doc(signedIn.user!.uid)
          .get();
      if (mounted && _profileNeedsCompletion(profile.data())) {
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const RegistrationPage()));
      }
      if (mounted) Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(
          () => error = e.code == 'operation-not-allowed'
              ? 'Google Sign-In is not enabled in Firebase yet.'
              : e.message ??
                    'Google Sign-In did not complete. Please try again.',
        );
      }
    } catch (e) {
      debugPrint('Google Sign-In failed: $e');
      if (mounted) {
        setState(() => error = 'Google Sign-In error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Master Class')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'logo_jna.png',
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Welcome', style: text.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Sign in to view class details, publish a class, and manage your profile.',
                    style: text.bodyLarge?.copyWith(color: colors.muted),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        error!,
                        style: text.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: busy ? null : signInWithGoogle,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: CircleAvatar(
                      radius: 12,
                      backgroundColor: colors.card,
                      child: Text(
                        'G',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.accent,
                        ),
                      ),
                    ),
                    label: Text(
                      busy ? 'Opening Google…' : 'Continue with Google',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

bool _profileNeedsCompletion(Map<String, dynamic>? data) {
  if (data?['registrationCompleted'] != true) return true;
  if ((data?['role'] ?? '').toString().trim().isEmpty) return true;
  if ((data?['city'] ?? '').toString().trim().isEmpty) return true;
  final role = (data?['role'] ?? '').toString();
  if (!profileIsMaster(role)) return false;
  final details = (data?['expertDetails'] ?? '').toString().trim();
  final interests = data?['topicInterests'];
  final hasExpertise = interests is List &&
      interests.any((item) => item.toString().trim().isNotEmpty);
  return details.isEmpty && !hasExpertise;
}

class RegistrationPage extends StatefulWidget {
  const RegistrationPage({super.key});
  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  final expertDetails = TextEditingController();
  String city = '';
  final nearbyAreas = <String>{};
  final topicInterests = <String>{};
  String role = 'Learner';
  bool saving = false;
  String? error;
  XFile? selectedPhoto;
  User get user => FirebaseAuth.instance.currentUser!;

  @override
  void dispose() {
    expertDetails.dispose();
    super.dispose();
  }

  Future<void> choosePhoto() async {
    try {
      final photo = await pickAndCropProfilePhoto(context);
      if (photo != null && mounted) setState(() => selectedPhoto = photo);
    } catch (e) {
      if (mounted) setState(() => error = 'Could not open your photos: $e');
    }
  }

  Future<String> _savePhotoIfSelected() async {
    if (selectedPhoto == null) return user.photoURL ?? '';
    final ref = FirebaseStorage.instance.ref().child(
      'profile_photos/${user.uid}/avatar.jpg',
    );
    await ref.putFile(File(selectedPhoto!.path));
    final url = await ref.getDownloadURL();
    await user.updatePhotoURL(url);
    return url;
  }

  Future<void> save() async {
    final needsExpertise = profileIsMaster(role) &&
        topicInterests.isEmpty &&
        expertDetails.text.trim().isEmpty;
    if (city.isEmpty || needsExpertise) {
      setState(
        () => error = needsExpertise
            ? 'Select your city and add an area of expertise.'
            : 'Select your city.',
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final photoUrl = await _savePhotoIfSelected();
      await firestore.collection('profiles').doc(user.uid).set({
        'name': user.displayName ?? '',
        'email': user.email ?? '',
        'pictureUrl': photoUrl,
        'city': city,
        'preferredPhysicalCity': city,
        'areas': sortAreas(nearbyAreas),
        'area': firstArea(nearbyAreas),
        'nearbyAreas': sortAreas(nearbyAreas),
        'preferredPhysicalArea': firstArea(nearbyAreas),
        'role': role,
        'expertDetails': expertDetails.text.trim(),
        'topicInterests': topicInterests.toList(),
        'registrationCompleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (profileIsMaster(role)) await publishMasterProfile();
      unawaited(syncCityTopics(city: city, eventCity: city));
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (e) {
      if (mounted) setState(() => error = e.message ?? e.code);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Complete your profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Welcome to Master Class', style: text.headlineSmall),
            const SizedBox(height: 8),
            Text(
              (user.photoURL ?? '').isEmpty
                  ? 'Add a photo so people recognise you, then the details below.'
                  : 'Your Google name and photo are saved. You can change the photo, then add the details below.',
              style: text.bodyMedium?.copyWith(color: colors.muted),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: ProfileAvatar(
                url: user.photoURL ?? '',
                name: user.displayName ?? '',
                radius: 36,
                localPhoto: selectedPhoto == null
                    ? null
                    : File(selectedPhoto!.path),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: choosePhoto,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: Text(
                  selectedPhoto == null
                      ? 'Add or change photo'
                      : 'Photo selected',
                ),
              ),
            ),
            _RoleSelector(
              role: role,
              onChanged: (value) => setState(() => role = value),
            ),
            const SizedBox(height: 16),
            _ProfileLocationEditor(
              city: city,
              areas: nearbyAreas,
              onCityChanged: (value) => setState(() {
                city = value;
                nearbyAreas.clear();
              }),
              onAreasChanged: (values) => setState(() {
                nearbyAreas
                  ..clear()
                  ..addAll(values);
              }),
            ),
            if (profileIsMaster(role)) ...[
              const SizedBox(height: 16),
              ExpertiseField(
                choices: expertiseChoices(board.categories),
                selected: topicInterests,
                onChanged: (values) => setState(() {
                  topicInterests
                    ..clear()
                    ..addAll(values);
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: expertDetails,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'More about your teaching (optional)',
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: saving ? null : save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: Text(saving ? 'Saving…' : 'Continue'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleSelector extends StatelessWidget {
  const _RoleSelector({required this.role, required this.onChanged});
  final String role;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) =>
      MasterRoleSwitch(role: role, onChanged: onChanged);
}

class _ProfileLocationEditor extends StatefulWidget {
  const _ProfileLocationEditor({
    required this.city,
    required this.areas,
    required this.onCityChanged,
    required this.onAreasChanged,
  });
  final String city;
  final Set<String> areas;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<Set<String>> onAreasChanged;

  @override
  State<_ProfileLocationEditor> createState() => _ProfileLocationEditorState();
}

class _ProfileLocationEditorState extends State<_ProfileLocationEditor> {
  List<String> cityAreas = const [];
  bool loadingAreas = false;

  @override
  void initState() {
    super.initState();
    _loadAreas();
  }

  @override
  void didUpdateWidget(covariant _ProfileLocationEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city != widget.city) _loadAreas();
  }

  Future<void> _loadAreas() async {
    final city = widget.city;
    if (city.isEmpty) {
      if (mounted) setState(() => cityAreas = const []);
      return;
    }
    setState(() => loadingAreas = true);
    try {
      final values = await CityAreaDirectory().namesFor(city);
      if (mounted && widget.city == city) setState(() => cityAreas = values);
    } catch (_) {
      if (mounted && widget.city == city) setState(() => cityAreas = const []);
    } finally {
      if (mounted && widget.city == city) setState(() => loadingAreas = false);
    }
  }

  Future<void> _selectCity() async {
    final value = await _searchablePicker(
      context,
      title: 'Select city',
      values: board.cities,
      addLabel: 'Add city',
    );
    if (value != null) widget.onCityChanged(value);
  }

  Future<void> _selectAreas() async {
    if (widget.city.isEmpty) return;
    final selected = await _multiSearchablePicker(
      context,
      title: 'Areas in ${widget.city}',
      values: cityAreas,
      selected: widget.areas,
      addLabel: 'Add area',
    );
    if (selected == null) return;
    final directory = CityAreaDirectory();
    for (final name in selected) {
      if (!cityAreas.any((area) => area.toLowerCase() == name.toLowerCase())) {
        try {
          await directory.add(widget.city, name);
        } catch (_) {}
      }
    }
    widget.onAreasChanged(selected);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('City *'),
        subtitle: Text(widget.city.isEmpty ? 'Select your city' : widget.city),
        trailing: const Icon(Icons.search),
        onTap: _selectCity,
      ),
      const Divider(height: 1),
      ListTile(
        contentPadding: EdgeInsets.zero,
        enabled: widget.city.isNotEmpty,
        title: const Text('Discoverable areas within the city'),
        subtitle: Text(
          widget.areas.isEmpty
              ? (loadingAreas ? 'Loading areas…' : 'Select one or more areas')
              : widget.areas.join(', '),
        ),
        trailing: const Icon(Icons.search),
        onTap: _selectAreas,
      ),
    ],
  );
}

Future<String?> _searchablePicker(
  BuildContext context, {
  required String title,
  required List<String> values,
  required String addLabel,
}) async {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (context) =>
        AreaSearchSheet(title: title, values: values, addLabel: addLabel),
  );
}

Future<Set<String>?> _multiSearchablePicker(
  BuildContext context, {
  required String title,
  required List<String> values,
  required Set<String> selected,
  required String addLabel,
}) async {
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    builder: (context) => AreaSearchSheet(
      title: title,
      values: values,
      addLabel: addLabel,
      selected: selected,
    ),
  );
}

class AreaSearchSheet extends StatefulWidget {
  const AreaSearchSheet({
    super.key,
    required this.title,
    required this.values,
    required this.addLabel,
    this.selected,
  });
  final String title;
  final List<String> values;
  final String addLabel;
  final Set<String>? selected;
  @override
  State<AreaSearchSheet> createState() => _AreaSearchSheetState();
}

class _AreaSearchSheetState extends State<AreaSearchSheet> {
  final query = TextEditingController();
  late final Set<String> selected = {...?widget.selected};
  bool get multiple => widget.selected != null;
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final needle = query.text.trim().toLowerCase();
    final values = [...widget.values]..sort();
    final matches = values
        .where((value) => value.toLowerCase().contains(needle))
        .toList();
    final canAdd =
        needle.isNotEmpty &&
        !values.any((value) => value.toLowerCase() == needle);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: 480,
          child: Column(
            children: [
              Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
              TextField(
                controller: query,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search',
                ),
              ),
              if (canAdd)
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text('Add "${query.text.trim()}"'),
                  onTap: () {
                    final value = query.text.trim();
                    if (multiple) {
                      selected.add(value);
                      setState(() {});
                    } else {
                      Navigator.pop(context, value);
                    }
                  },
                ),
              Expanded(
                child: ListView(
                  children: matches
                      .map(
                        (value) => ListTile(
                          title: Text(value),
                          trailing: multiple
                              ? Checkbox(
                                  value: selected.contains(value),
                                  onChanged: (checked) => setState(
                                    () => checked == true
                                        ? selected.add(value)
                                        : selected.remove(value),
                                  ),
                                )
                              : null,
                          onTap: multiple
                              ? () => setState(
                                  () => selected.contains(value)
                                      ? selected.remove(value)
                                      : selected.add(value),
                                )
                              : () => Navigator.pop(context, value),
                        ),
                      )
                      .toList(),
                ),
              ),
              if (multiple)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, selected),
                    child: Text(
                      'Use ${selected.length == 1 ? '1 area' : '${selected.length} areas'}',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.previewMcId});

  /// Used by the screenshot preview when nobody is signed in.
  final String? previewMcId;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final expertDetails = TextEditingController();
  final certifications = TextEditingController();
  final achievements = TextEditingController();
  final phoneField = TextEditingController();
  final cityField = TextEditingController();
  final upiField = TextEditingController();
  final topicInterests = <String>{};
  final nearbyAreas = <String>{};
  String profileCity = '';
  String profilePhone = '';
  String mcId = '';
  String role = 'Learner';
  bool loading = true;
  bool saving = false;
  bool editing = false;
  String? error;
  String storedPhoto = '';
  XFile? selectedPhoto;
  User get user => FirebaseAuth.instance.currentUser!;

  bool get signedIn {
    final current = FirebaseAuth.instance.currentUser;
    return current != null && !current.isAnonymous;
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    expertDetails.dispose();
    certifications.dispose();
    achievements.dispose();
    phoneField.dispose();
    cityField.dispose();
    upiField.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final current = FirebaseAuth.instance.currentUser;
    if (current == null || current.isAnonymous) {
      mcId = widget.previewMcId ?? '';
      phoneField.text = '9845011122';
      cityField.text = 'Bangalore';
      profilePhone = phoneField.text;
      profileCity = cityField.text;
      expertDetails.text =
          'Hindustani vocals and small-group music classes in Bangalore.';
      topicInterests
        ..clear()
        ..addAll(['Music', 'Yoga']);
      role = 'Learner';
      upiField.text = 'anita.deshpande@oksbi';
      if (mounted) setState(() => loading = false);
      return;
    }
    try {
      try {
        mcId = await ensureMemberId(current);
      } catch (_) {}
      final data =
          (await firestore.collection('profiles').doc(current.uid).get())
              .data();
      expertDetails.text = (data?['expertDetails'] ?? '').toString();
      certifications.text = (data?['certifications'] ?? '').toString();
      achievements.text = (data?['achievements'] ?? '').toString();
      profileCity = (data?['city'] ?? '').toString();
      profilePhone = (data?['phoneNumber'] ?? '').toString();
      phoneField.text = profilePhone;
      cityField.text = profileCity;
      final stored = (data?['mcId'] ?? '').toString();
      if (stored.isNotEmpty) mcId = stored;
      final storedRole = (data?['role'] ?? '').toString();
      role = const ['Learner', 'Master', 'Both'].contains(storedRole)
          ? storedRole
          : 'Learner';
      nearbyAreas
        ..clear()
        ..addAll(readStoredAreas(data ?? const {}));
      upiField.text = (data?['upiId'] ?? '').toString();
      storedPhoto = (data?['pictureUrl'] ?? current.photoURL ?? '').toString();
      if (storedPhoto.isEmpty) {
        try {
          await adoptProviderPhoto(current);
          storedPhoto = (current.photoURL ?? '').trim();
        } catch (_) {}
      }
      final rawInterests = data?['topicInterests'];
      topicInterests
        ..clear()
        ..addAll(
          rawInterests is List
              ? rawInterests
                    .map((item) => item.toString())
                    .where((item) => item.isNotEmpty)
              : const [],
        );
    } catch (_) {
      // A profile document may not exist yet. The form remains usable.
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> choosePhoto() async {
    if (!signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to change your photo.')),
      );
      return;
    }
    try {
      final photo = await pickAndCropProfilePhoto(context);
      if (photo == null || !mounted) return;
      setState(() {
        selectedPhoto = photo;
        error = null;
      });
      final url = await uploadProfilePhoto(user, photo);
      if (mounted) {
        setState(() {
          storedPhoto = url;
          selectedPhoto = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = 'Could not update your photo: $e');
      }
    }
  }

  void save() {
    profilePhone = phoneField.text.trim();
    profileCity = cityField.text.trim();
    if (!signedIn) {
      setState(() {
        saving = false;
        editing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to save this profile.')),
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final profileRef = firestore.collection('profiles').doc(user.uid);
    final write = profileRef.set({
      'name': user.displayName ?? '',
      'pictureUrl': storedPhoto.isNotEmpty
          ? storedPhoto
          : (user.photoURL ?? ''),
      'expertDetails': expertDetails.text.trim(),
      'certifications': certifications.text.trim(),
      'achievements': achievements.text.trim(),
      'email': user.email,
      'phoneNumber': profilePhone,
      'city': profileCity,
      'preferredPhysicalCity': profileCity,
      'areas': sortAreas(nearbyAreas),
      'area': firstArea(nearbyAreas),
      'nearbyAreas': sortAreas(nearbyAreas),
      'preferredPhysicalArea': firstArea(nearbyAreas),
      'topicInterests': topicInterests.toList(),
      'role': role,
      'upiId': upiField.text.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    unawaited(
      write.catchError((Object e, StackTrace stackTrace) {
        debugPrint('Profile sync failed: $e\n$stackTrace');
        if (mounted) {
          setState(() => error = 'Could not sync profile: $e');
        }
      }),
    );
    unawaited(() async {
      try {
        await write;
        await publishMasterProfile();
        await syncCityTopics(city: profileCity);
      } catch (error) {
        debugPrint('City topic was not updated: $error');
      }
    }());
    setState(() {
      saving = false;
      editing = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile saved. Syncing in the background.'),
      ),
    );
  }

  String get displayName =>
      signedIn ? (user.displayName ?? 'Google account') : 'Demo Member';

  String get displayEmail => signedIn
      ? (user.email ?? 'No email available')
      : 'demo.member@masterclass.app';

  String get photoUrl {
    if (storedPhoto.trim().isNotEmpty) return storedPhoto.trim();
    return signedIn ? (user.photoURL ?? '') : '';
  }

  Future<void> signOutAccount() async {
    if (!signedIn || saving) return;
    try {
      await _googleSignIn.signOut();
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) setState(() => error = 'Could not sign out: $e');
    }
  }

  Widget _profileDetails(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Profile'),
      actions: [
        TextButton.icon(
          onPressed: saving
              ? null
              : () => setState(() {
                  editing = !editing;
                  error = null;
                }),
          icon: Icon(editing ? Icons.close : Icons.edit_outlined),
          label: Text(editing ? 'Cancel' : 'Edit'),
        ),
      ],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: ProfileAvatar(
                  url: photoUrl,
                  name: displayName,
                  radius: 46,
                  localPhoto: selectedPhoto == null
                      ? null
                      : File(selectedPhoto!.path),
                ),
              ),
              if (editing)
                Align(
                  alignment: Alignment.center,
                  child: TextButton.icon(
                    onPressed: choosePhoto,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: const Text('Change photo'),
                  ),
                ),
              const SizedBox(height: 18),
              _profileCard(
                context,
                'ROLE',
                editing
                    ? _RoleSelector(
                        role: role,
                        onChanged: (value) => setState(() => role = value),
                      )
                    : Text(
                        profileRoleLabel(role),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
              ),
              const SizedBox(height: 14),
              _profileCard(
                context,
                'LOCATION',
                editing
                    ? _ProfileLocationEditor(
                        city: profileCity,
                        areas: nearbyAreas,
                        onCityChanged: (value) => setState(() {
                          profileCity = value;
                          cityField.text = value;
                          nearbyAreas.clear();
                        }),
                        onAreasChanged: (values) => setState(() {
                          nearbyAreas
                            ..clear()
                            ..addAll(values);
                        }),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profileCity.isEmpty ? 'Not added yet' : profileCity,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (nearbyAreas.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: nearbyAreas
                                  .map(
                                    (area) => Chip(
                                      label: Text(area),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
              ),
              if (profileIsMaster(role)) ...[
                const SizedBox(height: 14),
                _profileCard(
                  context,
                  'AREA OF EXPERTISE',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (editing)
                        ExpertiseField(
                          choices: expertiseChoices(board.categories),
                          selected: topicInterests,
                          onChanged: (values) => setState(() {
                            topicInterests
                              ..clear()
                              ..addAll(values);
                          }),
                        )
                      else if (topicInterests.isEmpty)
                        Text(
                          'Not added yet',
                          style: TextStyle(color: AppPalette.of(context).muted),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final name in topicInterests)
                              Chip(
                                label: Text(name),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                      const SizedBox(height: 12),
                      if (editing)
                        TextField(
                          controller: expertDetails,
                          minLines: 3,
                          maxLines: 5,
                          decoration: _field(
                            context,
                            'More about your teaching (optional)',
                          ),
                        )
                      else
                        Text(
                          expertDetails.text.trim().isEmpty
                              ? 'Not added yet'
                              : expertDetails.text.trim(),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _profileCard(
                context,
                'CERTIFICATIONS',
                editing
                    ? TextField(
                        controller: certifications,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 2000,
                        decoration: _field(
                          context,
                          'Courses, certificates, and issuing organizations',
                        ),
                      )
                    : Text(
                        certifications.text.trim().isEmpty
                            ? 'Not added yet'
                            : certifications.text.trim(),
                      ),
              ),
              const SizedBox(height: 14),
              _profileCard(
                context,
                'ACHIEVEMENTS',
                editing
                    ? TextField(
                        controller: achievements,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 2000,
                        decoration: _field(
                          context,
                          'Awards, milestones, and recognition',
                        ),
                      )
                    : Text(
                        achievements.text.trim().isEmpty
                            ? 'Not added yet'
                            : achievements.text.trim(),
                      ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (editing)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: FilledButton.icon(
                    onPressed: saving ? null : save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(saving ? 'Saving…' : 'Save changes'),
                  ),
                ),
              if (signedIn && profileIsMaster(role)) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () async {
                    final id = await createIndependentAcademy(context);
                    if (id != null && context.mounted) {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              AcademyPage(academyId: id, startOnBranches: true),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.account_balance_outlined),
                  label: const Text('Create an academy'),
                ),
              ],
              if (signedIn) ...[
                const SizedBox(height: 16),
                const AcademyInvitesSection(),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: saving ? null : signOutAccount,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ],
            ],
          ),
  );

  Widget _profileCard(BuildContext context, String label, Widget child) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: appCardDecoration(context, radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_ProfileLabel(label), const SizedBox(height: 8), child],
        ),
      );

  @override
  Widget build(BuildContext context) => _profileDetails(context);

  // ignore: unused_element
  Widget _legacyBuild(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Profile'),
      actions: [
        TextButton.icon(
          onPressed: saving
              ? null
              : () => setState(() {
                  editing = !editing;
                  error = null;
                  if (!editing) selectedPhoto = null;
                }),
          icon: Icon(editing ? Icons.close : Icons.edit_outlined),
          label: Text(editing ? 'Cancel' : 'Edit'),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 6),
      ],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            children: [
              const AppPageIntro(
                eyebrow: 'Your account',
                title: 'Profile',
                description: 'Your learning identity, preferences, and classes in one place.',
              ),
              const SizedBox(height: 14),
              if (mcId.isNotEmpty) ...[
                McIdBanner(mcId: mcId),
                const SizedBox(height: 14),
              ],
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: appCardDecoration(context, radius: 16),
                child: Column(
                  children: [
                    ProfileAvatar(
                      url: photoUrl,
                      name: displayName,
                      radius: 46,
                      localPhoto: selectedPhoto == null
                          ? null
                          : File(selectedPhoto!.path),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      displayName,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _RoleChip(role: role),
                        if (profileCity.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 16,
                                color: AppPalette.of(context).muted,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                profileCity,
                                style: TextStyle(
                                  color: AppPalette.of(context).muted,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: choosePhoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Change photo'),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: appCardDecoration(context, radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _ProfileLabel('CONTACT'),
                    _ProfileInfoRow(
                      icon: Icons.mail_outline,
                      label: 'Email',
                      value: displayEmail,
                    ),
                    const Divider(height: 1),
                    if (editing)
                      TextField(
                        controller: phoneField,
                        keyboardType: TextInputType.phone,
                        decoration: _field(context, 'Phone number'),
                      )
                    else
                      _ProfileInfoRow(
                        icon: Icons.call_outlined,
                        label: 'Phone',
                        value: profilePhone.isEmpty
                            ? 'Not added yet'
                            : profilePhone,
                      ),
                    if (!editing) const Divider(height: 1),
                    if (editing)
                      TextField(
                        controller: cityField,
                        textCapitalization: TextCapitalization.words,
                        decoration: _field(context, 'City'),
                      )
                    else
                      _ProfileInfoRow(
                        icon: Icons.location_city_outlined,
                        label: 'City',
                        value: profileCity.isEmpty
                            ? 'Not added yet'
                            : profileCity,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: appCardDecoration(context, radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _ProfileLabel('BIO'),
                    if (editing)
                      TextField(
                        controller: expertDetails,
                        minLines: 3,
                        maxLines: 5,
                        decoration: _field(
                          context,
                          'Your skills, experience, and subjects you teach',
                        ),
                      )
                    else
                      Text(
                        expertDetails.text.trim().isEmpty
                            ? 'Add your skills and teaching experience to introduce yourself to learners.'
                            : expertDetails.text.trim(),
                        style: TextStyle(
                          height: 1.45,
                          fontSize: 13,
                          color: expertDetails.text.trim().isEmpty
                              ? AppPalette.of(context).muted
                              : AppPalette.of(context).ink,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: appCardDecoration(context, radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _ProfileLabel('ROLE'),
                    if (editing)
                      _RoleSelector(
                        role: role,
                        onChanged: (value) => setState(() => role = value),
                      )
                    else
                      Text(
                        profileRoleLabel(role),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    const SizedBox(height: 16),
                    const _ProfileLabel('UPI ID'),
                    if (editing)
                      TextField(
                        controller: upiField,
                        decoration: _field(context, 'name@okbank'),
                      )
                    else
                      Text(
                        upiField.text.trim().isEmpty
                            ? 'Add a UPI ID so learners can pay you.'
                            : upiField.text.trim(),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    if (profileIsMaster(role)) ...[
                      const SizedBox(height: 16),
                      const _ProfileLabel('AREA OF EXPERTISE'),
                      if (editing)
                        ExpertiseField(
                          choices: expertiseChoices(board.categories),
                          selected: topicInterests,
                          onChanged: (values) => setState(() {
                            topicInterests
                              ..clear()
                              ..addAll(values);
                          }),
                        )
                      else if (topicInterests.isEmpty)
                        Text(
                          'Not added yet',
                          style: TextStyle(color: AppPalette.of(context).muted),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final name in topicInterests)
                              Chip(
                                label: Text(name),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                    ],
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    if (editing) ...[
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: saving ? null : save,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        icon: const Icon(Icons.save_outlined),
                        label: Text(saving ? 'Saving…' : 'Save changes'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const AcademyInvitesSection(),
              const SizedBox(height: 8),
              const FollowingSection(),
              const VerificationSubmitButton(),
              SharePosterButton(
                title: displayName,
                subtitle: profileCity.isEmpty ? 'Master Class' : profileCity,
                detail: mcId.isEmpty ? 'Learner profile' : mcId,
                link: masterShareLink(signedIn ? user.uid : 'preview'),
                color: const Color(0xFFD3ECF8),
              ),
              const SizedBox(height: 14),
              Builder(
                builder: (context) {
                  final colors = AppPalette.of(context);
                  final text = Theme.of(context).textTheme;
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.school_outlined,
                          color: colors.onAccentSoft,
                          size: 30,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'YOUR CLASSES',
                                style: text.labelSmall?.copyWith(
                                  color: colors.onAccentSoft,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Manage your posts',
                                style: text.titleMedium?.copyWith(
                                  color: colors.onAccentSoft,
                                ),
                              ),
                              Text(
                                'Open a class to view it, or tap Update',
                                style: text.bodySmall?.copyWith(
                                  color: colors.onAccentSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => openAllClassFees(context),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('All class fees'),
                ),
              ),
              if (!signedIn)
                Text(
                  'No classes posted yet.',
                  style: TextStyle(color: AppPalette.of(context).muted),
                )
              else
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: firestore
                      .collection('listings')
                      .where('creatorId', isEqualTo: user.uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    final classes = snapshot.data?.docs ?? [];
                    if (classes.isEmpty) {
                      return Text(
                        'No classes posted yet.',
                        style: TextStyle(color: AppPalette.of(context).muted),
                      );
                    }
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: classes.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: .48,
                          ),
                      itemBuilder: (context, index) {
                        final doc = classes[index];
                        return _PostedClassCard(
                          data: {...doc.data(), 'id': doc.id},
                          onOpen: () => showMasterClassDetails(context, {
                            ...doc.data(),
                            'id': doc.id,
                          }),
                          onUpdate: () => showModalBottomSheet<bool>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => FractionallySizedBox(
                              heightFactor: .94,
                              child: MasterClassPostForm(
                                existing: doc.data(),
                                listingId: doc.id,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              const SizedBox(height: 18),
              const _ProfileLabel('MY INTERESTED CLASSES'),
              if (!signedIn)
                Text(
                  'No class interests yet.',
                  style: TextStyle(color: AppPalette.of(context).muted),
                )
              else
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: firestore
                      .collectionGroup('interests')
                      .where('userId', isEqualTo: user.uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    final interests =
                        snapshot.data?.docs
                            .where(
                              (doc) => doc.data()['status'] == 'interested',
                            )
                            .toList() ??
                        [];
                    if (interests.isEmpty) {
                      return Text(
                        'No class interests yet.',
                        style: TextStyle(color: AppPalette.of(context).muted),
                      );
                    }
                    return Column(
                      children: interests
                          .map(
                            (doc) => ListTile(
                              tileColor: board.paper,
                              title: Text(
                                (doc.data()['listingTitle'] ??
                                        'Interested class')
                                    .toString(),
                              ),
                              subtitle: _InterestSessionAccess(
                                listingId: (doc.data()['listingId'] ?? '')
                                    .toString(),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
              const SizedBox(height: 14),
              if (!editing && upiField.text.trim().isNotEmpty)
                UpiIdCard(upiId: upiField.text.trim(), name: displayName),
              LearnerBadgesCard(mcId: mcId),
              MasterReviewsCard(masterId: signedIn ? user.uid : ''),
              const _ProfileLabel('SAVED CLASSES'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SavedClassesPage(
                        onOpen: (data) => showMasterClassDetails(context, data),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.favorite_border),
                  label: const Text('Open saved classes'),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_none),
                title: const Text('Notifications'),
                subtitle: const Text(
                  'Class reminders, fees, and announcements',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const NotificationInboxPage(),
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.chat_bubble_outline),
                title: const Text('Messages'),
                subtitle: const Text('All learner and Master conversations'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MessagesPage()),
                ),
              ),
              const _ProfileLabel('ACCOUNT'),
              Card(
                child: ListTile(
                  onTap: () async {
                    if (!signedIn) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Sign in to use this account.'),
                        ),
                      );
                      return;
                    }
                    await FirebaseAuth.instance.signOut();
                    await _googleSignIn.signOut();
                    if (!context.mounted) return;
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  leading: Icon(
                    Icons.logout,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Sign out',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  subtitle: const Text('Sign out of your account'),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppPalette.of(context).muted,
                  ),
                ),
              ),
            ],
          ),
  );
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    final style = categoryStyleForId(role == 'Master' ? 'yoga' : 'language');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        role,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: style.ink),
      ),
    );
  }
}

class _PostedClassCard extends StatelessWidget {
  const _PostedClassCard({
    required this.data,
    required this.onOpen,
    required this.onUpdate,
  });

  final Map<String, dynamic> data;
  final VoidCallback onOpen;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final format = board.listingFormat(data);
    final title = (data['title'] ?? 'Untitled class').toString();
    final categoryId = (data['category'] ?? '').toString();
    var category = categoryId.isEmpty ? 'Class' : categoryId;
    for (final entry in board.categoryIds.entries) {
      if (entry.value == categoryId) {
        category = entry.key;
        break;
      }
    }
    final subcategory = (data['subcategory'] ?? '').toString();
    final place = format == 'online'
        ? 'Online'
        : [
            (data['area'] ?? '').toString(),
            (data['city'] ?? '').toString(),
          ].where((value) => value.trim().isNotEmpty).join(', ');

    final colors = AppPalette.of(context);
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 112,
                child: ListingBanner(data: data, height: 112),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 8, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            board.formats[format] ?? 'Class',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF1A1A1A),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          board.listingPrice(data),
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF1A1A1A),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      [
                        category,
                        subcategory,
                      ].where((value) => value.trim().isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          size: 13,
                          color: Color(0xFF799487),
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            place.isEmpty ? 'Location to be announced' : place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF1A1A1A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (listingExpiryApplies(data)) ...[
                      const SizedBox(height: 4),
                      _ListingExpiryLine(data: data),
                    ],
                    if (data['is_academy'] == true &&
                        (data['academyId'] ?? '').toString().isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => openAcademy(
                            context,
                            (data['academyId'] ?? '').toString(),
                          ),
                          child: const Text('Academy'),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: onUpdate,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF0C6A5A),
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          minimumSize: const Size(0, 28),
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 13),
                        label: const Text(
                          'Update',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListingExpiryLine extends StatelessWidget {
  const _ListingExpiryLine({required this.data});

  final Map<String, dynamic> data;

  bool get expired => listingStatusLabel(data) == 'Expired';

  @override
  Widget build(BuildContext context) {
    final when = readExpiresAt(data);
    final label = when == null
        ? 'Expiry not set'
        : expired
        ? 'Expired'
        : 'Expires ${formatExpiryDate(when)}';
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: expired
                  ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
                  : EdgeInsets.zero,
              decoration: expired
                  ? BoxDecoration(
                      color: const Color(0xFFFFE8ED),
                      borderRadius: BorderRadius.circular(20),
                    )
                  : null,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: expired
                      ? const Color(0xFF9F1239)
                      : const Color(0xFF1A1A1A),
                ),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: () => extendListing(context, data),
          child: const Text('Extend'),
        ),
      ],
    );
  }
}

Future<void> extendListing(
  BuildContext context,
  Map<String, dynamic> data,
) async {
  if (!listingExpiryApplies(data)) return;
  if (onlineExpiryApplies(data)) {
    await renewOnlineListing(data);
    return;
  }
  final start = DateTime.tryParse((data['start_date'] ?? '').toString());
  final now = DateTime.now();
  final first = earliestExtendDay(now: now, startDate: start);
  final initial = defaultExtendDay(
    now: now,
    currentExpiry: readExpiresAt(data),
    startDate: start,
  );
  final picked = await showDatePicker(
    context: context,
    initialDate: initial.isBefore(first) ? first : initial,
    firstDate: first,
    lastDate: now.add(const Duration(days: 3650)),
  );
  if (picked == null) return;
  await saveUncappedListingExpiry(data, picked);
}

Future<void> renewOnlineListing(Map<String, dynamic> data) async {
  final id = (data['id'] ?? '').toString();
  if (id.isEmpty) return;
  final anchor = DateTime.now();
  final expires = capOnlineExpiry(anchor: anchor);
  await firestore.collection('listings').doc(id).update({
    'expires_at': Timestamp.fromDate(expires),
    'expiry_date': expires.toIso8601String().substring(0, 10),
    'renewedAt': Timestamp.fromDate(anchor),
  });
  await scheduleListingExpiryReminder(
    listingId: id,
    title: (data['title'] ?? 'Online class').toString(),
    expiresAt: expires,
    listingType: 'online',
  );
}

Future<void> saveUncappedListingExpiry(
  Map<String, dynamic> data,
  DateTime day,
) async {
  final id = (data['id'] ?? '').toString();
  if (id.isEmpty) return;
  final expires = endOfListingDay(day);
  await firestore.collection('listings').doc(id).update({
    'expires_at': Timestamp.fromDate(expires),
    'expiry_date': expires.toIso8601String().substring(0, 10),
    'renewedAt': Timestamp.fromDate(DateTime.now()),
  });
  await scheduleListingExpiryReminder(
    listingId: id,
    title: (data['title'] ?? 'Your listing').toString(),
    expiresAt: expires,
    listingType: normalizedListingFormat(data),
  );
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4E6),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(icon, size: 18, color: const Color(0xFFD87824)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF8B8B8B),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProfileLabel extends StatelessWidget {
  const _ProfileLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w700,
        color: board.muted,
      ),
    ),
  );
}

InputDecoration _field(BuildContext context, String hint) {
  final colors = AppPalette.of(context);
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: colors.muted, fontSize: 14),
    filled: true,
    fillColor: colors.canvas,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.line),
    ),
  );
}

class _InterestSessionAccess extends StatelessWidget {
  const _InterestSessionAccess({required this.listingId});
  final String listingId;

  Future<void> _openSession(BuildContext context, String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the session link.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: listingId.isEmpty
            ? null
            : firestore.collection('listings_contact').doc(listingId).get(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data();
          if (data == null) {
            return const Text('Private session details are not available yet.');
          }
          final contact = (data['contactNumber'] ?? '').toString();
          final session = (data['sessionLink'] ?? '').toString();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (contact.isNotEmpty) Text('Owner contact: $contact'),
              if (session.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _openSession(context, session),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Open session link'),
                ),
            ],
          );
        },
      );
}
