import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _pulseController;
  late AnimationController _bgCircleRotationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _percentageOpacity;
  late Animation<double> _percentageScale;

  @override
  void initState() {
    super.initState();

    // Main controller for 5 seconds progress animation
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    _controller.forward();

    // Separate controller for pulse effect, loops infinitely
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    // Controller for slow rotation of background circles
    _bgCircleRotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..repeat();

    // Slide in animation with easeInOutBack curve
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutBack),
    );

    // Fade in animation
    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    // Pulsate scale animation for logo container
    _pulseAnimation = Tween<double>(begin: 0.9, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Percentage text fade & scale animation (delayed)
    _percentageOpacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.6, 1.0, curve: Curves.easeIn),
      ),
    );
    _percentageScale = Tween<double>(begin: 0.85, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.6, 1.0, curve: Curves.elasticOut),
      ),
    );

    // Navigate after 6 seconds
    Timer(const Duration(seconds: 1), () {
      Navigator.pushReplacementNamed(context, '/login');
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _pulseController.dispose();
    _bgCircleRotationController.dispose();
    super.dispose();
  }

  Color getProgressColor(double progress) {
    return Color.lerp(
          const Color(0xFF90E0EF),
          const Color(0xFF0077B6),
          progress,
        ) ??
        Colors.blue;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FF),
      body: Stack(
        children: [
          // Animated background circles with slow rotation
          AnimatedBuilder(
            animation: _bgCircleRotationController,
            builder: (_, __) {
              return Stack(
                children: [
                  Positioned(
                    top: -100,
                    left: -100,
                    child: Transform.rotate(
                      angle: _bgCircleRotationController.value * 2 * pi,
                      child: Container(
                        width: 200,
                        height: 200,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFFADE8F4), Color(0xFFCAF0F8)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -80,
                    right: -80,
                    child: Transform.rotate(
                      angle: -_bgCircleRotationController.value * 2 * pi,
                      child: Container(
                        width: 160,
                        height: 160,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFFBDE0FE), Color(0xFF90E0EF)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // Center content with animations
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_controller, _pulseController]),
                  builder: (context, child) {
                    final progress = _controller.value;
                    final progressColor = getProgressColor(progress);

                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: size.width * 0.5,
                          height: size.width * 0.5,
                          child: CustomPaint(
                            painter: CircleProgressPainter(
                              progress,
                              progressColor,
                            ),
                          ),
                        ),

                        // Glow around progress circle for a modern look
                        Container(
                          width: size.width * 0.5,
                          height: size.width * 0.5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: progressColor.withOpacity(0.25),
                                blurRadius: 25,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                        ),

                        // Pulsating logo container with shadow glow
                        ScaleTransition(
                          scale: _pulseAnimation,
                          child: Container(
                            width: size.width * 0.4,
                            height: size.width * 0.4,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: progressColor.withOpacity(0.35),
                                  blurRadius: 20,
                                  spreadRadius: 6,
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(20),
                            child: Image.asset(
                              'assets/images/logoBlue.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),

                        // Animated numeric percentage text
                        Positioned(
                          bottom: size.width * 0.1,
                          child: FadeTransition(
                            opacity: _percentageOpacity,
                            child: ScaleTransition(
                              scale: _percentageScale,
                              child: Text(
                                "${(progress * 100).toInt()}%",
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: progressColor,
                                  shadows: [
                                    Shadow(
                                      blurRadius: 10,
                                      color: Colors.black12,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),

          // Text below with delayed fade & bounce slide
          Positioned(
            bottom: size.height * 0.15,
            left: 0,
            right: 0,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Column(
                  children: [
                    Text(
                      "Welcome to OPM",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "Orchestrate. Perform. Manage.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey.shade700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Subtle floating particles in background for dynamic effect
          ...List.generate(30, (index) {
            final random = Random(index);
            final startX = random.nextDouble() * size.width;
            final startY = random.nextDouble() * size.height;

            return AnimatedParticle(
              key: ValueKey(index),
              startX: startX,
              startY: startY,
              size: random.nextDouble() * 3 + 1,
              duration: Duration(seconds: 8 + random.nextInt(10)),
            );
          }),
        ],
      ),
    );
  }
}

class CircleProgressPainter extends CustomPainter {
  final double progress;
  final Color progressColor;

  CircleProgressPainter(this.progress, this.progressColor);

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = 10.0;
    final radius = (size.width / 2) - strokeWidth;

    final center = Offset(size.width / 2, size.height / 2);

    final backgroundPaint =
        Paint()
          ..color = Colors.blue.shade100
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, radius, backgroundPaint);

    final foregroundPaint =
        Paint()
          ..shader = SweepGradient(
            startAngle: -pi / 2,
            endAngle: 3 * pi / 2,
            colors: [progressColor.withOpacity(0.7), progressColor],
          ).createShader(Rect.fromCircle(center: center, radius: radius))
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

    final startAngle = -pi / 2;
    final sweepAngle = 2 * pi * progress;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      foregroundPaint,
    );
  }

  @override
  bool shouldRepaint(CircleProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.progressColor != progressColor;
  }
}

class AnimatedParticle extends StatefulWidget {
  final double startX;
  final double startY;
  final double size;
  final Duration duration;

  const AnimatedParticle({
    Key? key,
    required this.startX,
    required this.startY,
    required this.size,
    required this.duration,
  }) : super(key: key);

  @override
  State<AnimatedParticle> createState() => _AnimatedParticleState();
}

class _AnimatedParticleState extends State<AnimatedParticle>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  // ignore: unused_field
  late Animation<double> _animation;
  late double dx;
  late double dy;

  @override
  void initState() {
    super.initState();
    dx = widget.startX;
    dy = widget.startY;

    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat(reverse: true);

    _animation = Tween<double>(
      begin: 0,
      end: 10,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    _controller.addListener(() {
      setState(() {
        // Move particles gently in a random direction
        dx += (sin(_controller.value * 2 * pi + widget.startX) * 0.5);
        dy += (cos(_controller.value * 2 * pi + widget.startY) * 0.5);
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: dx,
      top: dy,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: Colors.blue.shade200.withOpacity(0.4),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.blue.shade100.withOpacity(0.5),
              blurRadius: 3,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}
