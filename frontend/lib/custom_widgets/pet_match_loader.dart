import 'package:flutter/cupertino.dart';

class PetMatchLoader extends StatelessWidget {
  final String? message;
  final double? size;
  final double? radius;
  final Color? color;

  const PetMatchLoader({
    super.key,
    this.message,
    this.size,
    this.radius,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    const espresso = Color(0xFF3E2723);
    final themeColor = color ?? espresso;
    final effectiveRadius =
        radius ?? (size != null ? (size! / 2).clamp(8.0, 24.0) : 16.0);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CupertinoActivityIndicator(
            radius: effectiveRadius,
            color: themeColor,
          ),
          if (message != null && message!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: themeColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
