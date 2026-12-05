import 'package:flutter/material.dart';

/// Unified PetMatch Admin design tokens.
class AdminTheme {
  const AdminTheme._();

  static const Color bgCream = Color(0xFFFAF4EC);
  static const Color cardSurface = Color(0xFFFDF6EE);
  static const Color cardBorder = Color(0xFFEDDDCB);
  static const Color espressoDark = Color(0xFF3D1B00);
  static const Color amberAccent = Color(0xFFE67E00);
  static const Color textPrimary = Color(0xFF2B1404);
  static const Color textMuted = Color(0xFF7A6555);

  static const LinearGradient headerGradient = LinearGradient(
    colors: [espressoDark, amberAccent],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Espresso-to-amber gradient header banner with rounded bottom corners.
class AdminHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onRefresh;
  final List<Widget>? actions;
  final bool centerTitle;

  const AdminHeader({
    super.key,
    required this.title,
    this.onBack,
    this.onRefresh,
    this.actions,
    this.centerTitle = false,
  });

  @override
  Widget build(BuildContext context) {
    final backButton = onBack == null
        ? null
        : Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onBack,
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: AdminTheme.espressoDark,
                  size: 20,
                ),
              ),
            ),
          );

    final rightActions = <Widget>[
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
          constraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
        ),
      if (actions != null) ...actions!,
    ];

    const titleStyle = TextStyle(
      color: Colors.white,
      fontSize: 19,
      fontWeight: FontWeight.bold,
    );

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: AdminTheme.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: centerTitle
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    if (backButton != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: backButton,
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 96),
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: titleStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (rightActions.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: rightActions,
                        ),
                      ),
                  ],
                )
              : Row(
                  children: [
                    if (backButton != null) ...[
                      backButton,
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: titleStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...rightActions,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Pill-shaped search input with 1px cardBorder and clear button.
class AdminSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final String hintText;
  final EdgeInsetsGeometry padding;

  const AdminSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.onClear,
    this.hintText = 'Search...',
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 10),
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: const BorderSide(color: AdminTheme.cardBorder, width: 1),
    );

    return Padding(
      padding: padding,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          return TextField(
            controller: controller,
            onChanged: onChanged,
            style: const TextStyle(
              color: AdminTheme.textPrimary,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: const TextStyle(
                color: AdminTheme.textMuted,
                fontSize: 14,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AdminTheme.espressoDark,
                size: 20,
              ),
              suffixIcon: value.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AdminTheme.textMuted,
                        size: 18,
                      ),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                        onClear?.call();
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(
                  color: AdminTheme.amberAccent,
                  width: 1.2,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Horizontal scrollable filter chip bar with espresso active pill.
class AdminFilterChips extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  final EdgeInsetsGeometry padding;

  const AdminFilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (int i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _FilterChipItem(
              label: options[i],
              isSelected: options[i] == selected,
              onTap: () => onSelected(options[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AdminTheme.espressoDark : AdminTheme.cardSurface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color:
                  isSelected ? AdminTheme.espressoDark : AdminTheme.cardBorder,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : AdminTheme.textPrimary,
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Warm surface card container with 16dp radius, 1px cardBorder, and 14dp padding.
class AdminCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Gradient? gradient;
  final Color? color;
  final Color? borderColor;
  final double borderRadius;
  final VoidCallback? onTap;

  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.only(bottom: 10),
    this.gradient,
    this.color,
    this.borderColor,
    this.borderRadius = 16,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBorderColor = borderColor ??
        (gradient != null ? Colors.transparent : AdminTheme.cardBorder);

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AdminTheme.cardSurface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: effectiveBorderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: AdminTheme.espressoDark.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return card;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: card,
    );
  }
}

/// Compact pill badge with standardized color pairs for statuses and role tags.
class AdminStatusBadge extends StatelessWidget {
  final String label;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final IconData? icon;

  const AdminStatusBadge({
    super.key,
    required this.label,
    this.foregroundColor,
    this.backgroundColor,
    this.icon,
  });

  static ({Color fg, Color bg}) _resolveColors(String label) {
    switch (label.trim().toLowerCase()) {
      case 'live':
      case 'approved':
      case 'verified':
        return (fg: const Color(0xFF1B7F3A), bg: const Color(0xFFE7F6EC));
      case 'pending':
        return (fg: const Color(0xFFB45309), bg: const Color(0xFFFEF3C7));
      case 'rejected':
      case 'blocked':
        return (fg: const Color(0xFFB91C1C), bg: const Color(0xFFFEE2E2));
      case 'admin':
        return (fg: AdminTheme.espressoDark, bg: const Color(0xFFF3E8DD));
      case 'donor':
        return (fg: const Color(0xFF0369A1), bg: const Color(0xFFE0F2FE));
      case 'adopter':
        return (fg: const Color(0xFF6D28D9), bg: const Color(0xFFEDE9FE));
      case 'ngo':
        return (fg: const Color(0xFF0F766E), bg: const Color(0xFFCCFBF1));
      default:
        return (fg: AdminTheme.textPrimary, bg: AdminTheme.cardSurface);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolved = _resolveColors(label);
    final fg = foregroundColor ?? resolved.fg;
    final bg = backgroundColor ?? resolved.bg;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.35), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// 34x34 rounded-square icon button for Edit, Delete, and Role/View actions.
class AdminSquareIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final String? tooltip;

  const AdminSquareIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = AdminTheme.espressoDark,
    this.tooltip,
  });

  factory AdminSquareIconButton.edit({
    Key? key,
    required VoidCallback onTap,
    String tooltip = 'Edit',
  }) {
    return AdminSquareIconButton(
      key: key,
      icon: Icons.edit_rounded,
      onTap: onTap,
      color: AdminTheme.espressoDark,
      tooltip: tooltip,
    );
  }

  factory AdminSquareIconButton.delete({
    Key? key,
    required VoidCallback onTap,
    String tooltip = 'Delete',
  }) {
    return AdminSquareIconButton(
      key: key,
      icon: Icons.delete_outline_rounded,
      onTap: onTap,
      color: Colors.red.shade600,
      tooltip: tooltip,
    );
  }

  factory AdminSquareIconButton.role({
    Key? key,
    required VoidCallback onTap,
    IconData icon = Icons.manage_accounts_rounded,
    String tooltip = 'Manage Role',
  }) {
    return AdminSquareIconButton(
      key: key,
      icon: icon,
      onTap: onTap,
      color: AdminTheme.amberAccent,
      tooltip: tooltip,
    );
  }

  factory AdminSquareIconButton.view({
    Key? key,
    required VoidCallback onTap,
    IconData icon = Icons.visibility_rounded,
    String tooltip = 'View',
  }) {
    return AdminSquareIconButton(
      key: key,
      icon: icon,
      onTap: onTap,
      color: AdminTheme.amberAccent,
      tooltip: tooltip,
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: color.withValues(alpha: 0.28),
              width: 1,
            ),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Shared color-coded pill badge for Adopter Track-Record Tiers.
class AdopterTrackRecordBadge extends StatelessWidget {
  final String? trustTier;
  final int completedAdoptionsCount;
  final int maxOverdueDays;
  final bool showUnverified;

  const AdopterTrackRecordBadge({
    super.key,
    required this.trustTier,
    this.completedAdoptionsCount = 0,
    this.maxOverdueDays = 0,
    this.showUnverified = false,
  });

  @override
  Widget build(BuildContext context) {
    final tier = (trustTier ?? '').trim().toLowerCase();
    late final String label;
    late final IconData icon;
    late final Color fg;
    late final Color bg;

    switch (tier) {
      case 'verified_new':
        label = 'Verified • New Adopter';
        icon = Icons.verified_user_rounded;
        fg = const Color(0xFF0F766E);
        bg = const Color(0xFFCCFBF1);
        break;
      case 'proven_adopter':
        label = 'Proven Adopter ($completedAdoptionsCount Adopted)';
        icon = Icons.workspace_premium_rounded;
        fg = const Color(0xFF047857);
        bg = const Color(0xFFD1FAE5);
        break;
      case 'less_trusted_7d':
        label = maxOverdueDays > 0
            ? 'Less Trusted • ${maxOverdueDays}d Overdue'
            : 'Less Trusted • 7d+ Overdue';
        icon = Icons.warning_amber_rounded;
        fg = const Color(0xFFB45309);
        bg = const Color(0xFFFEF3C7);
        break;
      case 'restricted_30d':
        label = 'Restricted • 30d+ Overdue';
        icon = Icons.gpp_bad_rounded;
        fg = const Color(0xFFB91C1C);
        bg = const Color(0xFFFEE2E2);
        break;
      default:
        if (!showUnverified) return const SizedBox.shrink();
        label = 'Unverified Adopter';
        icon = Icons.person_outline_rounded;
        fg = AdminTheme.textMuted;
        bg = AdminTheme.bgCream;
        break;
    }

    return AdminStatusBadge(
      label: label,
      icon: icon,
      foregroundColor: fg,
      backgroundColor: bg,
    );
  }
}

/// Compact human-readable summary of an adopter's track record for review modals.
String? adopterTrackRecordSummaryText({
  required String? trustTier,
  int completedAdoptionsCount = 0,
  int onTimeCheckinsCount = 0,
  int maxOverdueDays = 0,
}) {
  switch ((trustTier ?? '').trim().toLowerCase()) {
    case 'verified_new':
      return 'First-time verified adopter';
    case 'proven_adopter':
      final checkInLabel =
          onTimeCheckinsCount > 0 ? 'Timely ($onTimeCheckinsCount)' : 'Timely';
      return 'Completed Adoptions: $completedAdoptionsCount • Check-Ins: $checkInLabel';
    case 'less_trusted_7d':
      final checkInLabel = maxOverdueDays > 0
          ? '${maxOverdueDays}d Overdue'
          : 'Marked Less Trusted';
      return 'Completed Adoptions: $completedAdoptionsCount • Check-Ins: $checkInLabel';
    case 'restricted_30d':
      return 'Completed Adoptions: $completedAdoptionsCount • Check-Ins: ${maxOverdueDays}d+ Overdue (Restricted)';
    default:
      return null;
  }
}
