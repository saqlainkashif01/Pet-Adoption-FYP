import 'package:flutter/material.dart';

class QuestionnaireProgressBar extends StatelessWidget {
  final int currentStep;
  final int totalSteps;

  const QuestionnaireProgressBar({
    super.key,
    required this.currentStep,
    required this.totalSteps,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: List.generate(totalSteps, (i) {
        final active = i <= currentStep;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 6,
            margin: EdgeInsets.only(right: i == totalSteps - 1 ? 0 : 8),
            decoration: BoxDecoration(
              color: active
                  ? theme.primaryColor
                  : theme.primaryColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        );
      }),
    );
  }
}