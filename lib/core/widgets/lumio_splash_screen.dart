import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class LumioSplashScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const LumioSplashScreen({super.key, required this.onComplete});

  @override
  State<LumioSplashScreen> createState() => _LumioSplashScreenState();
}

class _LumioSplashScreenState extends State<LumioSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _openingController;
  late final AnimationController _exitController;
  late final Animation<double> _purpleLine;
  late final Animation<double> _orangeLine;
  late final Animation<double> _greenLine;
  late final Animation<double> _wordmarkOpacity;
  late final Animation<double> _wordmarkScale;
  Timer? _exitTimer;

  @override
  void initState() {
    super.initState();
    _openingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1850),
    )..forward();
    _exitController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 520),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) widget.onComplete();
        });

    _purpleLine = _lineAnimation(0, 0.55);
    _orangeLine = _lineAnimation(0.13, 0.69);
    _greenLine = _lineAnimation(0.27, 0.83);
    _wordmarkOpacity = CurvedAnimation(
      parent: _openingController,
      curve: const Interval(0.38, 0.76, curve: Curves.easeOut),
    );
    _wordmarkScale = Tween<double>(begin: 0.84, end: 1).animate(
      CurvedAnimation(
        parent: _openingController,
        curve: const Interval(0.38, 0.82, curve: Curves.easeOutBack),
      ),
    );

    _exitTimer = Timer(const Duration(milliseconds: 2300), () {
      if (mounted) _exitController.forward();
    });
  }

  Animation<double> _lineAnimation(double begin, double end) {
    return Tween<double>(begin: 0.015, end: 1).animate(
      CurvedAnimation(
        parent: _openingController,
        curve: Interval(begin, end, curve: Curves.easeInOutCubic),
      ),
    );
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _openingController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Lumio',
      child: FadeTransition(
        opacity: Tween<double>(begin: 1, end: 0).animate(
          CurvedAnimation(parent: _exitController, curve: Curves.easeInOut),
        ),
        child: ScaleTransition(
          scale: Tween<double>(begin: 1, end: 1.04).animate(
            CurvedAnimation(
              parent: _exitController,
              curve: Curves.easeInOutCubic,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ColoredBox(
                      color: Color.lerp(
                        AppColors.lavender,
                        Colors.black,
                        0.12,
                      )!,
                    ),
                  ),
                  Expanded(
                    child: ColoredBox(
                      color: Color.lerp(AppColors.orange, Colors.black, 0.12)!,
                    ),
                  ),
                  Expanded(
                    child: ColoredBox(
                      color: Color.lerp(
                        AppColors.mintGreen,
                        Colors.black,
                        0.12,
                      )!,
                    ),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildLine(_purpleLine, AppColors.lavender)),
                  Expanded(child: _buildLine(_orangeLine, AppColors.orange)),
                  Expanded(child: _buildLine(_greenLine, AppColors.mintGreen)),
                ],
              ),
              Center(
                child: FadeTransition(
                  opacity: _wordmarkOpacity,
                  child: ScaleTransition(
                    scale: _wordmarkScale,
                    child: const Text(
                      'Lumio',
                      style: TextStyle(
                        color: Colors.black,
                        fontFamily: 'Georgia',
                        fontSize: 64,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLine(Animation<double> animation, Color color) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Transform.scale(
        scaleX: animation.value,
        alignment: Alignment.center,
        child: child,
      ),
      child: ColoredBox(color: color),
    );
  }
}
