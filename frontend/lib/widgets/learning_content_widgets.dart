import 'package:flutter/material.dart';

import '../core/constants.dart';

Uri? learningImageUri(String? imageUrl) {
  if (imageUrl == null || imageUrl.trim().isEmpty) return null;
  final uri = Uri.tryParse(imageUrl);
  if (uri == null) return null;
  if (uri.hasScheme) return uri;
  final base = Uri.parse(AppConstants.apiBaseUrl);
  return (base.hasScheme ? base : Uri.base).resolve(imageUrl);
}

class LearningContentImage extends StatelessWidget {
  const LearningContentImage({
    required this.imageUrl,
    this.width,
    this.height,
    this.icon = Icons.auto_stories_outlined,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String? imageUrl;
  final double? width;
  final double? height;
  final IconData icon;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final uri = learningImageUri(imageUrl);
    if (uri == null) return _fallback();
    return Image.network(
      uri.toString(),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => _fallback(),
    );
  }

  Widget _fallback() => Container(
        width: width,
        height: height,
        color: const Color(0xFFEAF4EC),
        alignment: Alignment.center,
        child: Icon(icon, size: 30, color: AppConstants.primary),
      );
}
