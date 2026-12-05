import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_network_image.dart';
import 'download_pet_image_button.dart';

/// Full-screen zoomable pet image viewer featuring InteractiveViewer with
/// double-tap zoom (1.0x <-> 2.5x), on-screen bottom zoom controls (+, -, Reset),
/// multi-photo swiping with PageView and counter badge, and CupertinoActivityIndicator.
class ZoomablePetImageViewer extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String? petName;

  const ZoomablePetImageViewer({
    super.key,
    required this.imageUrls,
    this.initialIndex = 0,
    this.petName,
  });

  /// Convenient helper to open the viewer with a smooth fade route.
  static Future<void> show(
    BuildContext context, {
    required List<String> imageUrls,
    int initialIndex = 0,
    String? petName,
  }) async {
    final cleanUrls = imageUrls.where((u) => u.trim().isNotEmpty).toList();
    if (cleanUrls.isEmpty) return;

    await Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        barrierColor: const Color(0xF21C140E), // Espresso-tinted dark backdrop
        pageBuilder: (context, animation, secondaryAnimation) {
          return ZoomablePetImageViewer(
            imageUrls: cleanUrls,
            initialIndex: initialIndex.clamp(0, cleanUrls.length - 1),
            petName: petName,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
            child: child,
          );
        },
      ),
    );
  }

  @override
  State<ZoomablePetImageViewer> createState() => _ZoomablePetImageViewerState();
}

class _ZoomablePetImageViewerState extends State<ZoomablePetImageViewer>
    with SingleTickerProviderStateMixin {
  late PageController _pageController;
  final Map<int, TransformationController> _controllers = {};

  late AnimationController _animController;
  Animation<Matrix4>? _matrixAnimation;

  int _currentIndex = 0;
  double _currentScale = 1.0;
  Offset? _doubleTapPosition;

  TransformationController _getController(int index) {
    if (!_controllers.containsKey(index)) {
      final ctrl = TransformationController();
      if (index == _currentIndex) {
        ctrl.addListener(_onScaleChanged);
      }
      _controllers[index] = ctrl;
    }
    return _controllers[index]!;
  }

  void _onScaleChanged() {
    final ctrl = _getController(_currentIndex);
    final scale = ctrl.value.getMaxScaleOnAxis();
    if ((scale - _currentScale).abs() > 0.02) {
      setState(() {
        _currentScale = scale;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.imageUrls.isEmpty ? 0 : widget.imageUrls.length - 1,
    );
    _pageController = PageController(initialPage: _currentIndex);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        if (_matrixAnimation != null) {
          _getController(_currentIndex).value = _matrixAnimation!.value;
        }
      });
  }

  @override
  void dispose() {
    _animController.dispose();
    _pageController.dispose();
    for (final ctrl in _controllers.values) {
      ctrl.removeListener(_onScaleChanged);
      ctrl.dispose();
    }
    _controllers.clear();
    super.dispose();
  }

  void _onPageChanged(int index) {
    // Detach listener from old controller and reset scale
    _controllers[_currentIndex]?.removeListener(_onScaleChanged);
    _controllers[_currentIndex]?.value = Matrix4.identity();

    setState(() {
      _currentIndex = index;
      _currentScale = 1.0;
    });

    // Attach listener to new controller
    _getController(index).addListener(_onScaleChanged);
  }

  void _animateToMatrix(Matrix4 targetMatrix) {
    final currentMatrix = _getController(_currentIndex).value;
    _matrixAnimation = Matrix4Tween(
      begin: currentMatrix,
      end: targetMatrix,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));

    _animController.forward(from: 0.0);
  }

  void _zoomTo(double targetScale, {Offset? focalPoint}) {
    final clamped = targetScale.clamp(1.0, 4.5);
    final size = MediaQuery.of(context).size;
    final center = focalPoint ?? Offset(size.width / 2, size.height / 2);

    final Matrix4 endMatrix;
    if (clamped <= 1.02) {
      endMatrix = Matrix4.identity();
    } else {
      final tx = -center.dx * (clamped - 1.0);
      final ty = -center.dy * (clamped - 1.0);
      endMatrix = Matrix4.identity()
        ..translate(tx, ty)
        ..scale(clamped);
    }

    _animateToMatrix(endMatrix);
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    _doubleTapPosition = details.localPosition;
  }

  void _handleDoubleTap() {
    if (_currentScale > 1.15) {
      // Toggle back to 1.0x
      _zoomTo(1.0);
    } else {
      // Toggle to 2.5x zoom
      _zoomTo(2.5, focalPoint: _doubleTapPosition);
    }
  }

  void _zoomBy(double delta) {
    final next = (_currentScale + delta).clamp(1.0, 4.5);
    _zoomTo(next);
  }

  void _resetZoom() {
    _zoomTo(1.0);
  }

  @override
  Widget build(BuildContext context) {
    final hasMultiple = widget.imageUrls.length > 1;
    final isZoomed = _currentScale > 1.05;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.escape) {
            Navigator.of(context).pop();
            return KeyEventResult.handled;
          }
          if (hasMultiple && !isZoomed) {
            if (event.logicalKey == LogicalKeyboardKey.arrowLeft &&
                _currentIndex > 0) {
              _pageController.previousPage(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
              );
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
                _currentIndex < widget.imageUrls.length - 1) {
              _pageController.nextPage(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
              );
              return KeyEventResult.handled;
            }
          }
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        backgroundColor: const Color(0xF21C140E), // Espresso dark backdrop
        body: Stack(
          children: [
            // Main Interactive PageView
            PageView.builder(
              controller: _pageController,
              itemCount: widget.imageUrls.length,
              physics: isZoomed
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(),
              onPageChanged: _onPageChanged,
              itemBuilder: (context, index) {
                final controller = _getController(index);
                final imageUrl = widget.imageUrls[index];

                return GestureDetector(
                  onDoubleTapDown: _handleDoubleTapDown,
                  onDoubleTap: _handleDoubleTap,
                  child: InteractiveViewer(
                    transformationController: controller,
                    minScale: 1.0,
                    maxScale: 4.5,
                    panEnabled: true,
                    scaleEnabled: true,
                    clipBehavior: Clip.none,
                    child: Center(
                      child: AppNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.contain,
                        placeholder: (context, url) => const Center(
                          child: CupertinoActivityIndicator(
                            radius: 18,
                            color: Color(0xFFF7992C), // Amber
                          ),
                        ),
                        errorWidget: (context, url, error) => Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                Icons.broken_image_rounded,
                                color: Colors.white54,
                                size: 54,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Unable to load pet photo',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            // Desktop / Web previous button
            if (hasMultiple && _currentIndex > 0 && !isZoomed)
              Positioned(
                left: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(28),
                      onTap: () {
                        _pageController.previousPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xAA2B1810),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Desktop / Web next button
            if (hasMultiple &&
                _currentIndex < widget.imageUrls.length - 1 &&
                !isZoomed)
              Positioned(
                right: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(28),
                      onTap: () {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xAA2B1810),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.chevron_right,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Top Header: Pet Name, Image Counter, and Close Button
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      // Pet Name Pill (if provided)
                      if (widget.petName != null &&
                          widget.petName!.trim().isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xCC2B1810),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0x40F7992C),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.pets,
                                size: 14,
                                color: Color(0xFFF7992C),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                widget.petName!,
                                style: const TextStyle(
                                  color: Color(0xFFFFF5EB),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(width: 40),

                      const Spacer(),

                      // Image Counter Badge (1 / 3) for multiple photos
                      if (hasMultiple)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xCC2B1810),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            '${_currentIndex + 1} / ${widget.imageUrls.length}',
                            style: const TextStyle(
                              color: Color(0xFFFFF5EB),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),

                      const Spacer(),

                      // Top-right Action Buttons: Download & Close
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DownloadPetImageButton(
                            imageUrl: widget.imageUrls.isNotEmpty
                                ? widget.imageUrls[_currentIndex]
                                : null,
                            petName: widget.petName,
                            size: 20,
                            backgroundColor: const Color(0xCC2B1810),
                            iconColor: Colors.white,
                            padding: const EdgeInsets.all(9),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: const Color(0xCC2B1810),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    width: 1,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 20,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom On-Screen Zoom Controls (+ Zoom In, - Zoom Out, and Reset pill)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xE62A170D), // Espresso dark
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: const Color(0x66F7992C), // Amber glow border
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Zoom Out button (-)
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: _currentScale > 1.02
                                  ? () => _zoomBy(-0.5)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Icon(
                                  Icons.remove,
                                  size: 20,
                                  color: _currentScale > 1.02
                                      ? const Color(0xFFFFF5EB)
                                      : Colors.white24,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),

                          // Reset Pill with scale indicator
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: _currentScale > 1.02 ? _resetZoom : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _currentScale > 1.02
                                      ? const Color(0xFFF7992C)
                                          .withValues(alpha: 0.25)
                                      : Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: _currentScale > 1.02
                                        ? const Color(0xFFF7992C)
                                        : Colors.white12,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_currentScale > 1.02) ...[
                                      const Icon(
                                        Icons.restart_alt,
                                        size: 14,
                                        color: Color(0xFFF7992C),
                                      ),
                                      const SizedBox(width: 4),
                                      const Text(
                                        "Reset",
                                        style: TextStyle(
                                          color: Color(0xFFF7992C),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Text(
                                      "${(_currentScale * 100).round()}%",
                                      style: TextStyle(
                                        color: _currentScale > 1.02
                                            ? Colors.white
                                            : const Color(0xFFFFF5EB)
                                                .withValues(alpha: 0.8),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),

                          // Zoom In button (+)
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: _currentScale < 4.48
                                  ? () => _zoomBy(0.5)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Icon(
                                  Icons.add,
                                  size: 20,
                                  color: _currentScale < 4.48
                                      ? const Color(0xFFFFF5EB)
                                      : Colors.white24,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
