import "dart:typed_data";

import "package:flutter/material.dart";

/// Player portrait, separate from the account photo in the app bar.
///
/// A missing photo, or one that fails to load, shows the person placeholder.
class PlayerPhoto extends StatelessWidget {
  const PlayerPhoto({
    super.key,
    this.photoUrl,
    this.imageBytes,
    this.size = 40,
    this.backgroundColor = const Color(0xFF607D8B),
  });

  final String? photoUrl;
  final Uint8List? imageBytes;
  final double size;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final bytes = imageBytes;
    final url = photoUrl;
    final Widget image;
    if (bytes != null && bytes.isNotEmpty) {
      image = Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    } else if (url != null && url.isNotEmpty) {
      image = Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _PlayerPhotoFallback(size: size),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return ColoredBox(color: backgroundColor);
        },
      );
    } else {
      image = _PlayerPhotoFallback(size: size);
    }

    return Semantics(
      label: url == null || url.isEmpty ? "Photo manquante" : "Photo de profil",
      child: ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: ColoredBox(
            color: backgroundColor,
            child: image,
          ),
        ),
      ),
    );
  }
}

class _PlayerPhotoFallback extends StatelessWidget {
  const _PlayerPhotoFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.person,
      size: size * 0.7,
      color: Colors.white,
    );
  }
}
