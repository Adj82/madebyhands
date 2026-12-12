import 'package:flutter/material.dart';

/// A row of order photo thumbnails (the packed-item photos taken at
/// dispatch). Tapping one opens it full screen with pinch-to-zoom.
class OrderPhotoGallery extends StatelessWidget {
  final List<String> photos;
  final double size;

  const OrderPhotoGallery({super.key, required this.photos, this.size = 76});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < photos.length; i++)
          Semantics(
            button: true,
            label: 'Packed item photo ${i + 1} of ${photos.length}',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => _PhotoViewer(photos: photos, initial: i),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  photos[i],
                  width: size,
                  height: size,
                  cacheWidth: (size * 3).round(),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _placeholder(size),
                  loadingBuilder: (context, child, progress) =>
                      progress == null ? child : _placeholder(size),
                ),
              ),
            ),
          ),
      ],
    );
  }

  static Widget _placeholder(double size) => Container(
    width: size,
    height: size,
    color: const Color(0xFFEDE4D8),
    child: const Icon(Icons.image_outlined, color: Colors.black38),
  );
}

class _PhotoViewer extends StatefulWidget {
  final List<String> photos;
  final int initial;

  const _PhotoViewer({required this.photos, required this.initial});

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _controller = PageController(
    initialPage: widget.initial,
  );
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Photo ${_index + 1} of ${widget.photos.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.photos.length,
        onPageChanged: (index) => setState(() => _index = index),
        itemBuilder: (context, index) => InteractiveViewer(
          maxScale: 4,
          child: Center(
            child: Image.network(
              widget.photos[index],
              cacheWidth: 1600,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
                size: 48,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
