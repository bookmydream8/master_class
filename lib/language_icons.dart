import 'package:flutter/material.dart';

import 'app_icons.dart';

/// Speech and learning motifs paired with the visible language name.
class LanguageBadge extends StatelessWidget {
  const LanguageBadge(this.language, {super.key, this.size = 42});

  final String language;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = switch (language) {
      'English' => (Icons.language_rounded, AppIconTone.blue),
      'French' ||
      'Tamil' ||
      'Bengali' => (Icons.forum_rounded, AppIconTone.rose),
      'Spanish' ||
      'Kannada' ||
      'Marathi' => (Icons.record_voice_over_rounded, AppIconTone.teal),
      'Japanese' ||
      'Sanskrit' ||
      'Punjabi' => (Icons.auto_stories_rounded, AppIconTone.orange),
      'Mandarin' ||
      'Hindi' ||
      'Gujarati' => (Icons.g_translate_rounded, AppIconTone.blue),
      'German' ||
      'Telugu' ||
      'Odia' => (Icons.chat_bubble_rounded, AppIconTone.gold),
      'Arabic' ||
      'Urdu' ||
      'Malayalam' => (Icons.interpreter_mode_rounded, AppIconTone.teal),
      'Korean' || 'Russian' => (Icons.voice_chat_rounded, AppIconTone.rose),
      'Italian' || 'Portuguese' => (Icons.public_rounded, AppIconTone.orange),
      _ => (Icons.translate_rounded, AppIconTone.blue),
    };
    return AppIconBadge(
      icon: icon,
      tone: tone,
      size: size,
      iconSize: size * .55,
    );
  }
}
