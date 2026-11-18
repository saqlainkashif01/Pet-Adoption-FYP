import 'package:flutter/material.dart';

/// Non-blocking inline helper banner shown beneath the locked Animal Type field
/// when AI identifies a bird, noting ImageNet's limited variety coverage.
class BirdCoverageInfoBanner extends StatelessWidget {
  final String message;

  const BirdCoverageInfoBanner({
    super.key,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: Colors.amber.shade900,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: Colors.brown.shade800,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
