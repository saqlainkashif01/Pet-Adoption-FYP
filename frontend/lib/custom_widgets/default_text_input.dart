import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DefaultTextInput extends StatelessWidget {
  final List<TextInputFormatter>? formatters;
  final String? hintText;
  final String? labelText;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final void Function(String?)? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextInputAction? textInputAction;
  final bool isPassword;
  final bool enabled;
  final bool isDropDown;
  final bool showPassword;
  final bool visibility;
  final bool readOnly;
  final bool secureText;
  final bool border;
  final IconData? icon;
  final bool suffixicon;
  final Function()? onEyePressed;
  final Function()? onTap;
  final int? maxLines;
  final TextAlign align;
  final TextInputType keyboardType;
  final Color fillColor;
  final Key? fieldKey;
  final AutovalidateMode? autovalidateMode;
  final BorderRadius? borderRadius;
  final Color? borderColor;
  final Color? focusedBorderColor;
  final EdgeInsetsGeometry? contentPadding;
  final bool? alignLabelWithHint;
  final Color? iconColor;

  const DefaultTextInput({
    super.key,
    this.fieldKey,
    this.autovalidateMode,
    this.formatters,
    this.hintText,
    this.controller,
    this.validator,
    this.isPassword = false,
    this.showPassword = false,
    this.align = TextAlign.left,
    this.enabled = true,
    this.isDropDown = false,
    this.onChanged,
    this.onFieldSubmitted,
    this.textInputAction,
    this.onEyePressed,
    this.keyboardType = TextInputType.text,
    this.onTap,
    this.readOnly = false,
    this.maxLines = 1,
    this.icon,
    this.suffixicon = false,
    this.labelText,
    this.visibility = true,
    this.secureText = false,
    this.border = true,
    this.fillColor = Colors.white,
    this.borderRadius,
    this.borderColor,
    this.focusedBorderColor,
    this.contentPadding,
    this.alignLabelWithHint,
    this.iconColor,
  });
  @override
  Widget build(BuildContext context) {
    final effectiveBorderRadius = borderRadius ?? BorderRadius.circular(50);
    final effectiveBorderColor = borderColor ?? Colors.grey;
    final effectiveFocusedBorderColor =
        focusedBorderColor ?? Theme.of(context).primaryColor;
    final isMultiline = maxLines != null && maxLines! > 1;

    return Visibility(
      visible: visibility,
      child: TextFormField(
        key: fieldKey,
        onTap: onTap,
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        obscureText: secureText,
        maxLines: maxLines,
        textAlign: align,
        inputFormatters: formatters,
        readOnly: isDropDown || readOnly,
        enabled: enabled,
        keyboardType: keyboardType,
        autocorrect: !isPassword &&
            !secureText &&
            keyboardType != TextInputType.emailAddress,
        enableSuggestions: !isPassword &&
            !secureText &&
            keyboardType != TextInputType.emailAddress,
        textInputAction: textInputAction,
        onFieldSubmitted: onFieldSubmitted,
        controller: controller,
        validator: validator,
        autovalidateMode:
            autovalidateMode ?? AutovalidateMode.onUserInteraction,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 14, height: 1.3),
        decoration: InputDecoration(
          hintText: hintText,
          labelText: labelText,
          alignLabelWithHint: alignLabelWithHint ?? isMultiline,
          errorMaxLines: 3,
          hintStyle: const TextStyle(fontSize: 12),
          prefixIcon: icon != null
              ? (isMultiline
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(
                              top: 16, left: 16, right: 12),
                          child: Icon(icon, size: 20, color: iconColor),
                        ),
                      ],
                    )
                  : Icon(icon, size: 20, color: iconColor))
              : null,
          suffixIcon: suffixicon
              ? IconButton(
                  onPressed: onEyePressed,
                  icon: Icon(
                    secureText ? Icons.visibility_off : Icons.visibility,
                    size: 20,
                  ),
                )
              : null,
          filled: true,
          fillColor: fillColor,
          contentPadding: contentPadding ??
              const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          enabledBorder: border
              ? OutlineInputBorder(
                  borderRadius: effectiveBorderRadius,
                  borderSide: BorderSide(color: effectiveBorderColor),
                )
              : InputBorder.none,
          disabledBorder: border
              ? OutlineInputBorder(
                  borderRadius: effectiveBorderRadius,
                  borderSide:
                      BorderSide(color: borderColor ?? Colors.grey.shade400),
                )
              : InputBorder.none,
          focusedBorder: border
              ? OutlineInputBorder(
                  borderRadius: effectiveBorderRadius,
                  borderSide: BorderSide(
                      color: effectiveFocusedBorderColor, width: 1.5),
                )
              : InputBorder.none,
          errorBorder: border
              ? OutlineInputBorder(
                  borderRadius: effectiveBorderRadius,
                  borderSide: const BorderSide(color: Colors.red),
                )
              : InputBorder.none,
          focusedErrorBorder: border
              ? OutlineInputBorder(
                  borderRadius: effectiveBorderRadius,
                  borderSide: const BorderSide(color: Colors.red, width: 1.5),
                )
              : InputBorder.none,
        ),
      ),
    );
  }
}
