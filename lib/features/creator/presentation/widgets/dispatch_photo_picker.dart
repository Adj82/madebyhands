import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:madebyhands/core/constants/image_upload.dart';
import 'package:madebyhands/features/orders/domain/order_status.dart';

/// Lets a creator add 1–4 photos of the packed item before dispatching it.
/// The photos protect both sides if the buyer later reports damage.
class DispatchPhotoPicker extends StatelessWidget {
  final List<Uint8List> photos;
  final ValueChanged<List<Uint8List>> onChanged;
  final String? errorText;

  /// Replaced in tests; picks one or more photos from [source].
  final Future<List<Uint8List>> Function(ImageSource source, int limit)?
  pickPhotos;

  const DispatchPhotoPicker({
    super.key,
    required this.photos,
    required this.onChanged,
    this.errorText,
    this.pickPhotos,
  });

  static const _maroon = Color(0xFF8B261D);

  static Future<List<Uint8List>> _pick(ImageSource source, int limit) async {
    final picker = ImagePicker();
    final files = source == ImageSource.camera
        ? [
            ?await picker.pickImage(
              source: ImageSource.camera,
              imageQuality: kImageQuality,
              maxWidth: kProductImageMaxSide,
              maxHeight: kProductImageMaxSide,
            ),
          ]
        : await picker.pickMultiImage(
            imageQuality: kImageQuality,
            maxWidth: kProductImageMaxSide,
            maxHeight: kProductImageMaxSide,
            limit: limit > 1 ? limit : null,
          );
    return [for (final file in files.take(limit)) await file.readAsBytes()];
  }

  Future<void> _add(BuildContext context, ImageSource source) async {
    final room = OrderStatus.maxDispatchPhotos - photos.length;
    if (room <= 0) return;
    try {
      final picked = await (pickPhotos ?? _pick)(source, room);
      if (picked.isEmpty) return;
      onChanged([...photos, ...picked.take(room)]);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the photo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = photos.length < OrderStatus.maxDispatchPhotos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Photos of the packed item * (${photos.length}/${OrderStatus.maxDispatchPhotos})',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Show the item and its packing. The buyer sees these, which helps '
          'settle any damage claims.',
          style: TextStyle(fontSize: 11.5, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < photos.length; i++)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      photos[i],
                      width: 72,
                      height: 72,
                      cacheWidth: 216,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: InkWell(
                      onTap: () => onChanged([...photos]..removeAt(i)),
                      customBorder: const CircleBorder(),
                      child: const CircleAvatar(
                        radius: 11,
                        backgroundColor: Colors.black54,
                        child: Icon(Icons.close, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
        if (canAdd)
          Wrap(
            spacing: 8,
            children: [
              // The browser has no direct camera capture here; its file
              // picker offers the camera on phones.
              if (!kIsWeb)
                TextButton.icon(
                  onPressed: () => _add(context, ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, color: _maroon),
                  label: const Text(
                    'Take photo',
                    style: TextStyle(color: _maroon),
                  ),
                ),
              TextButton.icon(
                onPressed: () => _add(context, ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, color: _maroon),
                label: Text(
                  kIsWeb ? 'Add photos' : 'From gallery',
                  style: const TextStyle(color: _maroon),
                ),
              ),
            ],
          ),
        if (errorText != null)
          Text(
            errorText!,
            style: const TextStyle(fontSize: 12, color: Colors.red),
          ),
      ],
    );
  }
}
