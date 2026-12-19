import 'app_icons.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'image_store.dart';
import 'profile_photo.dart';

/// Gallery or camera photo, compressed, with a preview and remove.
class PhotoPickerField extends StatefulWidget {
  const PhotoPickerField({
    super.key,
    this.initialBytes,
    required this.onChanged,
  });

  final Uint8List? initialBytes;
  final ValueChanged<Uint8List?> onChanged;

  @override
  State<PhotoPickerField> createState() => _PhotoPickerFieldState();
}

class _PhotoPickerFieldState extends State<PhotoPickerField> {
  Uint8List? bytes;
  var busy = false;

  @override
  void initState() {
    super.initState();
    bytes = widget.initialBytes;
  }

  @override
  void didUpdateWidget(PhotoPickerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialBytes != widget.initialBytes) {
      bytes = widget.initialBytes;
    }
  }

  Future<void> _pick() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final source = await askImageSource(context);
      if (source == null || !mounted) return;
      final photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (photo == null || !mounted) return;
      final raw = await File(photo.path).readAsBytes();
      final jpeg = compressForUpload(raw);
      setState(() => bytes = jpeg);
      widget.onChanged(jpeg);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not use that photo.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _remove() {
    setState(() => bytes = null);
    widget.onChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (bytes != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes!,
              height: 140,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : _pick,
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      bytes == null
                          ? AppIcons.camera
                          : Icons.photo_library_outlined,
                    ),
              label: Text(bytes == null ? 'Add photo' : 'Change photo'),
            ),
            if (bytes != null)
              TextButton.icon(
                onPressed: busy ? null : _remove,
                icon: const Icon(AppIcons.delete),
                label: const Text('Remove'),
              ),
          ],
        ),
        Text(
          'Camera or gallery. The photo is compressed before it is saved.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}
