import 'package:flutter/material.dart';
import 'package:petadoption/helpers/colors.dart';

/// Shared design tokens for Admin user-management screens.
const Color kAdminPageBg = Color(0xFFFAF4EC);
const Color kAdminCardBg = Color(0xFFFDF6EE);
const Color kAdminCardBorder = Color(0xFFEDDDCB);
const Color kAdminSearchBorder = Color(0xFFE6D8C8);
const Color kAdminEspresso = Color(0xFF3D1B00);
const Color kAdminAmber = Color(0xFFE67E00);

const LinearGradient kAdminHeaderGradient = LinearGradient(
  colors: [kAdminEspresso, kAdminAmber],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Unified espresso-to-amber gradient header banner for admin screens.
class AdminHeaderBanner extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  final VoidCallback? onRefresh;

  const AdminHeaderBanner({
    super.key,
    required this.title,
    required this.onBack,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: const BoxDecoration(
        gradient: kAdminHeaderGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onBack,
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  Icons.arrow_back,
                  color: kAdminEspresso,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onRefresh != null)
            IconButton(
              onPressed: onRefresh,
              tooltip: 'Refresh',
              icon: const Icon(
                Icons.refresh_rounded,
                color: Colors.white,
                size: 22,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
        ],
      ),
    );
  }
}

/// Consistent pill-shaped search bar for admin list screens.
class AdminSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final String hintText;

  const AdminSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: const BorderSide(color: kAdminSearchBorder, width: 1),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          return TextField(
            controller: controller,
            onChanged: onChanged,
            style: TextStyle(color: darkBrown, fontSize: 14),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
              prefixIcon: Icon(Icons.search, color: darkBrown, size: 20),
              suffixIcon: value.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear,
                          color: Colors.grey.shade600, size: 18),
                      onPressed: () {
                        controller.clear();
                        onClear();
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFFFFCF8),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: border,
              enabledBorder: border,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: kAdminAmber, width: 1.2),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Soft warm card surface with 16dp radius, 1px border, and 12dp bottom gap.
class AdminEntityCard extends StatelessWidget {
  final Widget child;

  const AdminEntityCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAdminCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAdminCardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: kAdminEspresso.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Unified status/role pill badge.
class AdminStatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const AdminStatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.65), width: 1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Unified 34x34 rounded-square action button for Edit, Delete, and Link actions.
class AdminActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Gradient? gradient;
  final Color? color;
  final String? tooltip;

  const AdminActionButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.gradient,
    this.color,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Ink(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: gradient,
            color: gradient == null ? color : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: whiteColor, size: 18),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}
