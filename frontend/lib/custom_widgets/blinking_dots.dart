import 'package:flutter/cupertino.dart';

class BlinkingDot extends StatelessWidget {
  final double size;
  final Color color;
  final bool isVisible;

  const BlinkingDot({
    super.key,
    this.size = 12,
    this.color = const Color.fromARGB(255, 146, 61, 5),
    required this.isVisible,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: isVisible ? 1.0 : 0.2,
      duration: const Duration(milliseconds: 300),
      child: Container(
        width: size,
        height: size,
        margin: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1000), // Fully rounded
        ),
      ),
    );
  }
}

class BlinkingDotsLoader extends StatelessWidget {
  final int dotCount;

  const BlinkingDotsLoader({super.key, this.dotCount = 6});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CupertinoActivityIndicator(
        radius: 16,
        color: Color(0xFF3E2723),
      ),
    );
  }
}
