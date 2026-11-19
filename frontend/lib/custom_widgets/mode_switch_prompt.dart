import 'package:flutter/material.dart';
import '../helpers/locator.dart';
import '../viewModel/profile_view_model.dart';

Future<void> showSwitchToAdopterPrompt(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.swap_horiz, color: Color(0xFF532406)),
          SizedBox(width: 8),
          Text(
            'Adopter Mode Required',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF532406),
            ),
          ),
        ],
      ),
      content: const Text(
        'Switch to Adopter Mode to browse, favorite, and contact donors',
        style: TextStyle(fontSize: 15, height: 1.3),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF532406),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () {
            Navigator.of(ctx).pop();
            locator<ProfileViewModel>().switchToAdopterMode();
          },
          child: const Text('Switch to Adopter'),
        ),
      ],
    ),
  );
}

class YourListingBadge extends StatelessWidget {
  final bool compact;
  const YourListingBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF532406),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.person,
            size: compact ? 12 : 16,
            color: Colors.white,
          ),
          SizedBox(width: compact ? 4 : 6),
          Text(
            'Your Listing',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 11 : 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class SwitchToAdopterBanner extends StatelessWidget {
  const SwitchToAdopterBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF4E8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF6C85F), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline, color: Color(0xFF532406), size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Switch to Adopter Mode to browse, favorite, and contact donors',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF532406),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF532406),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              onPressed: () =>
                  locator<ProfileViewModel>().switchToAdopterMode(),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text(
                'Switch to Adopter',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class VerifiedShelterBadge extends StatelessWidget {
  final String? shelterName;
  final bool compact;

  const VerifiedShelterBadge({
    super.key,
    this.shelterName,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final name = (shelterName != null && shelterName!.trim().isNotEmpty)
        ? shelterName!.trim()
        : 'Shelter';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 10,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF522501).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(compact ? 8 : 12),
        border: Border.all(
          color: const Color(0xFF522501).withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.verified,
            size: compact ? 12 : 15,
            color: const Color(0xFF522501),
          ),
          SizedBox(width: compact ? 3 : 5),
          Flexible(
            child: Text(
              'Verified Shelter \u2022 $name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 10 : 12,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF522501),
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
