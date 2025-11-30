// lib/splash_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  /// Widget to navigate to after the splash finishes (e.g., RootPage).
  final Widget nextPage;

  /// Duration to show the splash screen.
  final Duration duration;

  /// Optional image asset (e.g. "assets/logo.png").
  final String? logoAsset;

  const SplashScreen({
    Key? key,
    required this.nextPage,
    this.duration = const Duration(milliseconds: 1500),
    this.logoAsset,
  }) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  Timer? _timer; // <-- We track the timer so we can cancel it on dispose

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );

    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeIn),
    );

    _ctrl.forward();

    // SAFE Timer — will be canceled on dispose
    _timer = Timer(widget.duration, () {
      if (!mounted) return; // prevents crashes
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => widget.nextPage),
      );
    });
  }

  @override
  void dispose() {
    // Cancel timer to avoid "render after dispose" errors
    _timer?.cancel();

    // Safe dispose animation controller
    try {
      _ctrl.dispose();
    } catch (_) {}

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logoWidget = widget.logoAsset != null
        ? Image.asset(
            widget.logoAsset!,
            width: 140,
            height: 140,
            fit: BoxFit.contain,
          )
        : const FlutterLogo(size: 120);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Circular background highlight
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          Theme.of(context).primaryColor.withOpacity(0.15),
                    ),
                    child: logoWidget,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'BMI Explorer',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
