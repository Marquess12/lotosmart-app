import 'dart:math' as math;
import 'package:flutter/material.dart';

class _LotteryBallSpec {
  final String number;
  final Color baseColor;
  final Color highlightColor;

  const _LotteryBallSpec(this.number, this.baseColor, this.highlightColor);
}

class LotterySplashOverlay extends StatefulWidget {
  final bool isReadyToDismiss;
  final VoidCallback onDismissed;

  const LotterySplashOverlay({
    super.key,
    required this.isReadyToDismiss,
    required this.onDismissed,
  });

  @override
  State<LotterySplashOverlay> createState() => _LotterySplashOverlayState();
}

class _LotterySplashOverlayState extends State<LotterySplashOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _orbitController;
  late final AnimationController _ballsController;
  late final AnimationController _exitController;

  bool _minDurationPassed = false;
  bool _isExiting = false;

  static const List<_LotteryBallSpec> _balls = [
    _LotteryBallSpec('07', Color(0xFF10B981), Color(0xFF6EE7B7)), // Mega-Sena
    _LotteryBallSpec('15', Color(0xFF7C3AED), Color(0xFFC4B5FD)), // Lotofácil
    _LotteryBallSpec('23', Color(0xFF2563EB), Color(0xFF93C5FD)), // Quina
    _LotteryBallSpec('42', Color(0xFFF97316), Color(0xFFFDBA74)), // Lotomania
    _LotteryBallSpec('50', Color(0xFFE11D48), Color(0xFFFDA4AF)), // Dupla Sena
    _LotteryBallSpec('06', Color(0xFFF59E0B), Color(0xFFFDE68A)), // +Milionária
  ];

  @override
  void initState() {
    super.initState();

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();

    _ballsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    // Garante tempo mínimo de 1.7s para o efeito de sorteio brilhar suavemente
    Future.delayed(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      _minDurationPassed = true;
      _tryStartExit();
    });

    // Segurança: nunca prender a splash por mais de 4.8s mesmo em internet lenta
    Future.delayed(const Duration(milliseconds: 4800), () {
      if (!mounted) return;
      _minDurationPassed = true;
      _startExit();
    });
  }

  @override
  void didUpdateWidget(covariant LotterySplashOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isReadyToDismiss && !oldWidget.isReadyToDismiss) {
      _tryStartExit();
    }
  }

  void _tryStartExit() {
    if (_minDurationPassed && widget.isReadyToDismiss) {
      _startExit();
    }
  }

  Future<void> _startExit() async {
    if (_isExiting) return;
    _isExiting = true;
    try {
      await _exitController.forward();
    } catch (_) {}
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _orbitController.dispose();
    _ballsController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _exitController,
      builder: (context, child) {
        final fade = 1.0 - Curves.easeOut.transform(_exitController.value);
        final scale = 1.0 + (0.04 * Curves.easeOut.transform(_exitController.value));
        return IgnorePointer(
          ignoring: _isExiting,
          child: Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F172A),
              Color(0xFF1E1B4B),
              Color(0xFF312E81),
            ],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Brilho radial de fundo
            Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF6366F1).withValues(alpha: 0.30),
                    Colors.transparent,
                  ],
                ),
              ),
            ),

            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo oficial dentro de anel giratório estilo globo de sorteio
                SizedBox(
                  width: 148,
                  height: 148,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _orbitController,
                        builder: (_, __) {
                          return Transform.rotate(
                            angle: _orbitController.value * 2 * math.pi,
                            child: CustomPaint(
                              size: const Size(148, 148),
                              painter: _LotteryGlobeRingPainter(),
                            ),
                          );
                        },
                      ),
                      Container(
                        width: 96,
                        height: 96,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                          border: Border.all(
                            color: const Color(0xFF818CF8).withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4F46E5).withValues(alpha: 0.45),
                              blurRadius: 28,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.asset(
                            'assets/icon.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Marca LotoSmart PRO
                RichText(
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                    children: [
                      TextSpan(text: 'Loto', style: TextStyle(color: Colors.white)),
                      TextSpan(text: 'Smart', style: TextStyle(color: Color(0xFF818CF8))),
                      TextSpan(
                        text: ' PRO',
                        style: TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'INTELIGÊNCIA LOTÉRICA',
                  style: TextStyle(
                    color: Color(0xFFA5B4FC),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3.2,
                  ),
                ),

                const SizedBox(height: 36),

                // 6 Bolinhas 3D de Loteria quicando em onda (efeito sorteio)
                AnimatedBuilder(
                  animation: _ballsController,
                  builder: (_, __) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_balls.length, (index) {
                        final phase = (_ballsController.value * 2 * math.pi) - (index * 0.65);
                        final bounce = math.sin(phase);
                        final dy = bounce > 0 ? -14.0 * bounce : 0.0;
                        final scale = bounce > 0 ? 1.0 + (0.08 * bounce) : 1.0;

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Transform.translate(
                            offset: Offset(0, dy),
                            child: Transform.scale(
                              scale: scale,
                              child: _LotteryBallWidget(spec: _balls[index]),
                            ),
                          ),
                        );
                      }),
                    );
                  },
                ),

                const SizedBox(height: 30),

                // Status discreto de carregamento
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          const Color(0xFF818CF8).withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Preparando sorteios e estatísticas...',
                      style: TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LotteryBallWidget extends StatelessWidget {
  final _LotteryBallSpec spec;

  const _LotteryBallWidget({required this.spec});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.35),
          radius: 0.85,
          colors: [
            spec.highlightColor,
            spec.baseColor,
            Color.lerp(spec.baseColor, Colors.black, 0.35)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: spec.baseColor.withValues(alpha: 0.55),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.92),
          ),
          alignment: Alignment.center,
          child: Text(
            spec.number,
            style: TextStyle(
              color: Color.lerp(spec.baseColor, Colors.black, 0.35),
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _LotteryGlobeRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4;

    final trackPaint = Paint()
      ..color = const Color(0xFF818CF8).withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..shader = const SweepGradient(
        colors: [
          Colors.transparent,
          Color(0xFF10B981),
          Color(0xFF818CF8),
          Color(0xFFFBBF24),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      0,
      math.pi * 1.35,
      false,
      arcPaint,
    );

    // Pequena bolinha dourada orbitando o anel
    final dotOffset = Offset(
      center.dx + radius * math.cos(math.pi * 1.35),
      center.dy + radius * math.sin(math.pi * 1.35),
    );
    canvas.drawCircle(
      dotOffset,
      4.5,
      Paint()..color = const Color(0xFFFBBF24),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
