import "package:flutter/material.dart";

/// Account photo shown in the app bar.
///
/// [photoUrl] is the connected Gmail account's Google profile photo.
/// When the account has no photo, or the image cannot be loaded, the
/// account icon is shown instead.
///
/// Pass [onPressed] when this avatar replaces the account button.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.onPressed});

  final VoidCallback? onPressed;

  static const String? photoUrl =
      "https://lh3.googleusercontent.com/a/ACg8ocJfQQhTvN8ssrOWqdjSa6QgTSAdsmWdPVNPpt68n-LhLGuEgBmR=s128";

  static const double _size = 32;

  @override
  Widget build(BuildContext context) {
    final photo = _ProfilePhoto(url: photoUrl);
    if (onPressed != null) {
      return IconButton(
        tooltip: "Compte",
        onPressed: onPressed,
        icon: photo,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: photo,
    );
  }
}

class _ProfilePhoto extends StatelessWidget {
  const _ProfilePhoto({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final photoUrl = url;
    return SizedBox(
      width: ProfileAvatar._size,
      height: ProfileAvatar._size,
      child: photoUrl == null || photoUrl.isEmpty
          ? const _ProfileFallback()
          : ClipOval(
              child: Image.network(
                photoUrl,
                width: ProfileAvatar._size,
                height: ProfileAvatar._size,
                fit: BoxFit.cover,
                semanticLabel: "Profile photo",
                errorBuilder: (_, __, ___) => const _ProfileFallback(),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const ColoredBox(color: Colors.white24);
                },
              ),
            ),
    );
  }
}

class _ProfileFallback extends StatelessWidget {
  const _ProfileFallback();

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.account_circle,
      size: ProfileAvatar._size,
    );
  }
}
