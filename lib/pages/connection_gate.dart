import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import 'homepage.dart';

enum _ConnState { checking, failed }

class ConnectionGate extends StatefulWidget {
  const ConnectionGate({super.key});

  @override
  State<ConnectionGate> createState() => _ConnectionGateState();
}

class _ConnectionGateState extends State<ConnectionGate>
    with TickerProviderStateMixin {
  static const Color _bg0 = Color(0xFF0B0B10);
  static const Color _bg2 = Color(0xFF1C1826);

  static const Color _glowA = Color(0xFF6C5CE7);
  static const Color _glowB = Color(0xFF3E3552);

  static const Color _accent = Color(0xFF8B7CF6);
  static const Color _errorColor = Color(0xFFFF6B8B);

  static const Color _ink = Color(0xFFF3F1F8);
  static const Color _inkMuted = Color(0xFF9C97AC);

  late final AnimationController _pulseController;
  late final AnimationController _bgController;
  late final AnimationController _introController;
  late final Animation<double> _introFade;

  _ConnState _state = _ConnState.checking;
  Timer? _dotTimer;
  int _dotCount = 1;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat(reverse: true);

    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();

    _introFade = CurvedAnimation(
      parent: _introController,
      curve: Curves.easeOutCubic,
    );

    _dotTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (!mounted) return;
      setState(() => _dotCount = _dotCount % 3 + 1);
    });

    _checkConnection();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _bgController.dispose();
    _introController.dispose();
    _dotTimer?.cancel();
    super.dispose();
  }

  static const Duration _minCheckDuration = Duration(seconds: 3);

  Future<void> _checkConnection() async {
    setState(() => _state = _ConnState.checking);

    final start = DateTime.now();

    final ok = await ApiService.checkServer();

    final elapsed = DateTime.now().difference(start);

    if (elapsed < _minCheckDuration) {
      await Future.delayed(_minCheckDuration - elapsed);
    }

    if (!mounted) return;

    if (ok) {
      _goToHome();
    } else {
      setState(() => _state = _ConnState.failed);
    }
  }

  void _goToHome() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const HomePage(),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  TextStyle _display({
    double size = 22,
    FontWeight weight = FontWeight.w700,
    Color color = _ink,
  }) => GoogleFonts.spaceGrotesk(
    fontSize: size,
    fontWeight: weight,
    color: color,
  );

  TextStyle _body({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = _inkMuted,
    double? height,
  }) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg0,
      body: Stack(
        children: [
          AnimatedBuilder(
            animation: _bgController,
            builder: (context, child) {
              final t = _bgController.value;
              return Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.3 + t * 0.6, -0.6 + t * 0.4),
                    radius: 1.3,
                    colors: [
                      _glowA.withOpacity(0.22),
                      _glowB.withOpacity(0.10),
                      _bg0,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              );
            },
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, _bg2.withOpacity(0.4)],
              ),
            ),
          ),
          SafeArea(
            child: FadeTransition(
              opacity: _introFade,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: _state == _ConnState.checking
                      ? _buildChecking()
                      : _buildFailed(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecking() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final scale = 1.0 + _pulseController.value * 0.12;
            final glow = 0.25 + _pulseController.value * 0.35;

            return Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _accent.withOpacity(glow),
                    blurRadius: 40,
                    spreadRadius: 6,
                  ),
                ],
              ),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_accent, _glowB],
                    ),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.15),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(
                    Icons.psychology_alt_rounded,
                    color: Colors.white,
                    size: 44,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 32),
        Text('AI Detector', style: _display()),
        const SizedBox(height: 10),
        Text('Connecting to server${'.' * _dotCount}', style: _body(size: 14)),
        const SizedBox(height: 28),
        SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            valueColor: AlwaysStoppedAnimation<Color>(_accent),
          ),
        ),
      ],
    );
  }

  Widget _buildFailed() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _errorColor.withOpacity(0.12),
            border: Border.all(color: _errorColor.withOpacity(0.4), width: 1.4),
          ),
          child: Icon(Icons.cloud_off_rounded, color: _errorColor, size: 40),
        ),
        const SizedBox(height: 28),
        Text('Connection failed', style: _display(size: 20)),
        const SizedBox(height: 10),
        Text(
          'Could not reach the AI detector server.\nCheck your internet connection and try again.',
          textAlign: TextAlign.center,
          style: _body(size: 13.5, height: 1.5),
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _checkConnection,
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.refresh_rounded, size: 19),
                const SizedBox(width: 8),
                Text(
                  'Retry',
                  style: _body(
                    size: 14.5,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
