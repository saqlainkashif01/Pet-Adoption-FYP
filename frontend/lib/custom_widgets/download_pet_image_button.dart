import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../services/pet_photo_download.dart';

/// Clean circular translucent/cream download button featuring [Icons.download_rounded]
/// with loading indicator and graceful snackbar feedback.
class DownloadPetImageButton extends StatefulWidget {
  final String? imageUrl;
  final String? petName;
  final double size;
  final Color? iconColor;
  final Color? backgroundColor;
  final String tooltip;
  final EdgeInsets? padding;

  const DownloadPetImageButton({
    super.key,
    required this.imageUrl,
    this.petName,
    this.size = 20,
    this.iconColor,
    this.backgroundColor,
    this.tooltip = 'Download photo',
    this.padding,
  });

  @override
  State<DownloadPetImageButton> createState() => _DownloadPetImageButtonState();
}

class _DownloadPetImageButtonState extends State<DownloadPetImageButton> {
  bool _busy = false;

  Future<void> _handleDownload() async {
    final url = widget.imageUrl?.trim();
    if (url == null || url.isEmpty || _busy) return;

    setState(() => _busy = true);
    try {
      await downloadPetImage(
        url,
        widget.petName ?? 'pet',
        context: context,
      );
    } catch (_) {
      // Handled inside downloadPetImage with SnackBar
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty;
    final bgColor = widget.backgroundColor ?? const Color(0x992B1810);
    final fgColor = widget.iconColor ?? const Color(0xFFFFF5EB);

    return Tooltip(
      message: widget.tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: (hasImage && !_busy) ? _handleDownload : null,
          child: Container(
            padding: widget.padding ?? const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: _busy
                ? SizedBox(
                    width: widget.size,
                    height: widget.size,
                    child: CupertinoActivityIndicator(
                      radius: widget.size * 0.45,
                      color: fgColor,
                    ),
                  )
                : Icon(
                    Icons.download_rounded,
                    size: widget.size,
                    color: hasImage ? fgColor : fgColor.withValues(alpha: 0.3),
                  ),
          ),
        ),
      ),
    );
  }
}
