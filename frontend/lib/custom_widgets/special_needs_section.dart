import 'package:flutter/material.dart';

/// Reusable toggle + animated care instructions input for Special Needs pets.
class SpecialNeedsSection extends StatelessWidget {
  final bool isSpecialNeeds;
  final ValueChanged<bool> onToggleChanged;
  final TextEditingController detailsController;
  final bool enabled;

  const SpecialNeedsSection({
    super.key,
    required this.isSpecialNeeds,
    required this.onToggleChanged,
    required this.detailsController,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF6F0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSpecialNeeds
              ? const Color(0xFFE65100).withValues(alpha: 0.55)
              : const Color(0xFFE67E00).withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            dense: true,
            secondary: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSpecialNeeds
                    ? const Color(0xFFFFE0B2)
                    : const Color(0xFFEFE6DC),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.medical_services_outlined,
                size: 20,
                color: isSpecialNeeds
                    ? const Color(0xFFE65100)
                    : const Color(0xFF5C3419),
              ),
            ),
            title: const Text(
              'Special Needs Pet',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3D1B00),
              ),
            ),
            subtitle: Text(
              'Medical condition, mobility support, daily medication, or special diet',
              style: TextStyle(
                fontSize: 12,
                color: const Color(0xFF3D1B00).withValues(alpha: 0.72),
              ),
            ),
            value: isSpecialNeeds,
            activeTrackColor: const Color(0xFFE67E00),
            activeThumbColor: Colors.white,
            onChanged: enabled ? onToggleChanged : null,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            child: isSpecialNeeds
                ? Padding(
                    padding: const EdgeInsets.only(
                        left: 4, right: 4, top: 6, bottom: 4),
                    child: TextFormField(
                      controller: detailsController,
                      enabled: enabled,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 1000,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF3D1B00),
                      ),
                      decoration: InputDecoration(
                        labelText: 'Special Needs Details & Care Instructions',
                        hintText:
                            'Describe medical condition, mobility needs, daily medication, or special diet...',
                        hintStyle: const TextStyle(
                          color: Colors.black45,
                          fontSize: 13,
                        ),
                        labelStyle: const TextStyle(
                          color: Color(0xFF5C3419),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        counterText: '',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: const Color(0xFFE67E00).withValues(alpha: 0.4),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: const Color(0xFFE67E00).withValues(alpha: 0.4),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE65100),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Pill badge shown on pet cards and pet details when a pet has special needs.
class SpecialNeedsBadge extends StatelessWidget {
  final bool compact;

  const SpecialNeedsBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFFFB74D),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.medical_services_rounded,
            size: compact ? 11.5 : 14,
            color: const Color(0xFFE65100),
          ),
          const SizedBox(width: 4),
          Text(
            'Special Needs',
            style: TextStyle(
              fontSize: compact ? 10.5 : 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFE65100),
            ),
          ),
        ],
      ),
    );
  }
}

/// Care instructions card displayed on Pet Details when `isSpecialNeeds` is true.
class SpecialNeedsDetailsCard extends StatelessWidget {
  final String? details;

  const SpecialNeedsDetailsCard({super.key, this.details});

  @override
  Widget build(BuildContext context) {
    final trimmed = details?.trim() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFFB74D),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              SpecialNeedsBadge(),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Care Instructions',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF5D1F00),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            trimmed.isNotEmpty
                ? trimmed
                : 'This pet has special care needs. Please contact the owner or shelter for full medical and care instructions.',
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: Color(0xFF3D1B00),
            ),
          ),
        ],
      ),
    );
  }
}
