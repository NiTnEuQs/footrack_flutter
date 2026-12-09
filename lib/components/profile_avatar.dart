import 'package:flutter/material.dart';

/// Account photo shown in the app bar.
///
/// [photoUrl] is the connected Gmail account's Google profile photo.
/// When the account has no photo, or the image cannot be loaded, the
/// account icon is shown instead.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({Key? key}) : super(key: key);

  static const String? photoUrl =
      'https://lh3.googleusercontent.com/a/ACg8ocJfQQhTvN8ssrOWqdjSa6QgTSAdsmWdPVNPpt68n-LhLGuEgBmR=s128';

  static const double _size = 32;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: SizedBox(
        width: _size,
        height: _size,
        child: url == null || url.isEmpty
            ? const _ProfileFallback()
            : ClipOval(
                child: Image.network(
                  url,
                  width: _size,
                  height: _size,
                  fit: BoxFit.cover,
                  semanticLabel: 'Profile photo',
                  errorBuilder: (_, __, ___) => const _ProfileFallback(),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const ColoredBox(color: Colors.white24);
                  },
                ),
              ),
      ),
    );
  }
}

class _ProfileFallback extends StatelessWidget {
  const _ProfileFallback({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.account_circle,
      size: ProfileAvatar._size,
    );
  }
}
