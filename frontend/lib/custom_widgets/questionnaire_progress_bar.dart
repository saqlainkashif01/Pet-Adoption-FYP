import 'package:flutter/material.dart';

class QuestionnaireProgressBar extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final Color? activeColor;
  final Color? inactiveColor;

  const QuestionnaireProgressBar({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    this.activeColor,
    this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    const defaultActive = Color(0xFFE65100);
    const defaultInactive = Color(0xFFEADBCE);

    final resolvedActive = activeColor ?? defaultActive;
    final resolvedInactive = inactiveColor ?? defaultInactive;

    return Row(
      children: List.generate(totalSteps, (i) {
        final active = i <= currentStep;
        final isCurrent = i == currentStep;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            height: isCurrent ? 7 : 5,
            margin: EdgeInsets.only(right: i == totalSteps - 1 ? 0 : 8),
            decoration: BoxDecoration(
              gradient: active
                  ? const LinearGradient(
                      colors: [Color(0xFFE65100), Color(0xFFF7992C)],
                    )
                  : null,
              color: active ? null : resolvedInactive,
              borderRadius: BorderRadius.circular(8),
              boxShadow: isCurrent
                  ? [
                      BoxShadow(
                        color: resolvedActive.withValues(alpha: 0.35),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
          ),
        );
      }),
    );
  }
}
