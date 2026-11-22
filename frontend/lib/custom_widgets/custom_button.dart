import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class CustomButton extends StatelessWidget {
  final Color? backgroundcolor;
  final String text;
  final Color? fontcolor;
  final Function()? onTap;
  final double? height;
  final bool enabled;
  final bool isLoading; // 🚀 Added loading state parameter
  final BorderRadiusGeometry? borderRadius;

  const CustomButton({
    super.key,
    this.height,
    this.enabled = true,
    this.backgroundcolor,
    required this.text,
    this.fontcolor,
    this.onTap,
    this.isLoading = false, // Defaults to false
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundcolor,
          foregroundColor: fontcolor,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius ?? BorderRadius.circular(5),
          ),
        ),
        // Disable click while loading or disabled
        onPressed: (enabled && !isLoading) ? onTap : null,
        child: isLoading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CupertinoActivityIndicator(
                  radius: 10,
                  color: fontcolor ?? Colors.white,
                ),
              )
            : Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: fontcolor),
        ),
      ),
    );
  }
}