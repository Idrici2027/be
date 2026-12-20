import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../design/tokens.dart';

class BirdRecordingDetails {
  const BirdRecordingDetails({required this.birdName, this.imageSourcePath});

  final String birdName;
  final String? imageSourcePath;
}

Future<BirdRecordingDetails?> showBirdRecordingFormDialog(
  BuildContext context,
) {
  return showDialog<BirdRecordingDetails>(
    context: context,
    builder: (_) => const _BirdRecordingFormDialog(),
  );
}

class _BirdRecordingFormDialog extends StatefulWidget {
  const _BirdRecordingFormDialog();

  @override
  State<_BirdRecordingFormDialog> createState() =>
      _BirdRecordingFormDialogState();
}

class _BirdRecordingFormDialogState extends State<_BirdRecordingFormDialog> {
  final _nameController = TextEditingController();
  final _picker = ImagePicker();
  String? _imagePath;
  String? _nameError;
  bool _pickingImage = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _pickingImage = true);
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1800,
      );
      if (mounted && image != null) setState(() => _imagePath = image.path);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر فتح معرض الصور.')));
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  void _save() {
    final birdName = _nameController.text.trim();
    if (birdName.isEmpty) {
      setState(() => _nameError = 'أدخل اسماً للتسجيل.');
      return;
    }
    Navigator.of(context).pop(
      BirdRecordingDetails(birdName: birdName, imageSourcePath: _imagePath),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: const Text('أضف التسجيل إلى مكتبتك'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اكتب اسم التسجيل بنفسك، ويمكنك إضافة صورة الآن أو لاحقاً من صفحة التفاصيل.',
                style: TextStyle(
                  color: MantiqColors.secondary,
                  fontSize: 12,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('bird-name-field'),
                controller: _nameController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
                decoration: InputDecoration(
                  labelText: 'اسم الطائر أو التسجيل',
                  hintText: 'مثال: طائر الحديقة',
                  errorText: _nameError,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(MantiqCorners.subtle),
                child: SizedBox(
                  height: 132,
                  child: _imagePath == null
                      ? const ColoredBox(
                          color: MantiqColors.plot,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.photo_outlined,
                                  color: MantiqColors.quiet,
                                  size: 25,
                                ),
                                SizedBox(height: 7),
                                Text(
                                  'صورة اختيارية للتعريف بالتسجيل',
                                  style: TextStyle(
                                    color: MantiqColors.quiet,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Image.file(
                          File(_imagePath!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: MantiqColors.plot,
                            child: Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: MantiqColors.quiet,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('choose-bird-image'),
                onPressed: _pickingImage ? null : _pickImage,
                icon: _pickingImage
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 1.6),
                      )
                    : const Icon(Icons.add_photo_alternate_outlined, size: 20),
                label: Text(
                  _imagePath == null
                      ? 'إضافة صورة للطائر'
                      : 'تغيير صورة الطائر',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('ليس الآن'),
        ),
        FilledButton.icon(
          key: const Key('save-bird-recording'),
          onPressed: _save,
          icon: const Icon(Icons.archive_outlined, size: 17),
          label: const Text('حفظ'),
        ),
      ],
    );
  }
}
