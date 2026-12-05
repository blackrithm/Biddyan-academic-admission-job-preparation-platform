import 'package:flutter/material.dart';

import '../core/constants.dart';

String resolveWrittenImageUrl(String value) {
  final uri = Uri.tryParse(value);
  if (uri != null && uri.hasScheme) return value;
  final api = Uri.tryParse(AppConstants.apiBaseUrl);
  return (api != null && api.hasScheme ? api : Uri.base)
      .resolve(value)
      .toString();
}

class WrittenAnswerImage extends StatelessWidget {
  const WrittenAnswerImage({
    super.key,
    required this.imageUrl,
    this.strokes = const [],
  });

  final String imageUrl;
  final List<dynamic> strokes;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.network(
              resolveWrittenImageUrl(imageUrl),
              width: double.infinity,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const SizedBox(
                      height: 220,
                      child: Center(child: CircularProgressIndicator()),
                    ),
              errorBuilder: (context, error, stackTrace) => const SizedBox(
                height: 180,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: WrittenStrokesPainter(strokes)),
              ),
            ),
          ],
        ),
      );
}

class WrittenStrokesPainter extends CustomPainter {
  const WrittenStrokesPainter(this.strokes);

  final List<dynamic> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final rawStroke in strokes) {
      if (rawStroke is! Map) continue;
      final color = switch (rawStroke['color']) {
        'red' => Colors.red,
        'green' => Colors.green,
        'blue' => Colors.blue,
        _ => null,
      };
      final rawPoints = rawStroke['points'];
      if (color == null || rawPoints is! List || rawPoints.isEmpty) continue;
      final points = <Offset>[];
      for (final rawPoint in rawPoints) {
        if (rawPoint is! List ||
            rawPoint.length != 2 ||
            rawPoint[0] is! num ||
            rawPoint[1] is! num) {
          continue;
        }
        points.add(Offset(
          (rawPoint[0] as num).toDouble() * size.width,
          (rawPoint[1] as num).toDouble() * size.height,
        ));
      }
      if (points.isEmpty) continue;
      final paint = Paint()
        ..color = color
        ..strokeWidth = (rawStroke['width'] as num?)?.toDouble() ?? 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (points.length == 1) {
        canvas.drawCircle(points.first, paint.strokeWidth / 2, paint);
      } else {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (final point in points.skip(1)) {
          path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant WrittenStrokesPainter oldDelegate) =>
      oldDelegate.strokes != strokes;
}
