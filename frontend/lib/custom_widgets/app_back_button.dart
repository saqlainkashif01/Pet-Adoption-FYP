import 'package:flutter/material.dart';
import '../helpers/locator.dart';
import '../services/global_service.dart';
import '../services/navigation_service.dart';

class AppBackButton extends StatelessWidget {
  final String? fallbackRoute;
  final VoidCallback? onPressed;
  final Color? color;
  const AppBackButton({
    super.key,
    this.fallbackRoute,
    this.onPressed,
    this.color,
  });
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Back',
        color: color,
        icon: Icon(Icons.arrow_back, color: color),
        onPressed: onPressed ??
            () {
              final navigator = Navigator.of(context);
              if (navigator.canPop()) {
                navigator.pop();
                return;
              }
              final user = locator<GlobalService>().getuser();
              final target = fallbackRoute ??
                  (user == null
                      ? Routes.login
                      : user.role?.toLowerCase() == 'admin'
                          ? Routes.admin
                          : Routes.home);
              locator<NavigationService>().pushNamedAndRemoveUntil(target,
                  args: TransitionType.slideLeft);
            },
      );
}
