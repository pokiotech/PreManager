import 'dart:async';
import 'dart:math';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter/material.dart';

import 'login_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;

  late Animation<double> _logoFade;
  late Animation<double> _logoScale;

  late Animation<double> _poweredOpacity;

  late Animation<double> _flipAnimation;

  late Animation<double> _brandOpacity;

  late Animation<double> _brandBounce;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
     // duration: const Duration(milliseconds: 4000),
      duration: const Duration(milliseconds: 6500),
    );

    //---------------------------------------------------------
    // Product Logo Fade
    //---------------------------------------------------------

    _logoFade = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.0,
          0.20,
          curve: Curves.easeIn,
        ),
      ),
    );

    //---------------------------------------------------------
    // Product Logo Scale
    //---------------------------------------------------------

    _logoScale = Tween<double>(
      begin: 0.75,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.0,
          0.22,
          curve: Curves.easeOutBack,
        ),
      ),
    );

    //---------------------------------------------------------
    // Powered By Text
    //---------------------------------------------------------

    _poweredOpacity = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.64,//0.25,
          0.74,//0.40,
          curve: Curves.easeIn,
        ),
      ),
    );

    //---------------------------------------------------------
    // Flip Animation
    //---------------------------------------------------------

    _flipAnimation = Tween<double>(
      begin: 0,
      end: pi,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          /*0.45,
          0.72,*/
          0.32,//0.40,
          0.60,//0.82,
          curve: Curves.easeInOut,
        ),
      ),
    );

    //---------------------------------------------------------
    // Brand Text Fade
    //---------------------------------------------------------

    _brandOpacity = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.74,//0.72,
          0.84,//0.90,
          curve: Curves.easeIn,
        ),
      ),
    );

    //---------------------------------------------------------
    // Bounce
    //---------------------------------------------------------

    _brandBounce = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.08)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.08, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 50,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.74,//0.72,
          0.90,//0.95,
        ),
      ),
    );

    _startAnimation();
  }

  //-------------------------------------------------------------
  // Starts animation then navigates
  //-------------------------------------------------------------

  Future<void> _startAnimation() async {
    await _controller.forward();

    await Future.delayed(
      const Duration(milliseconds: 1000),
    );

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => LoginPage(),
      ),
    );
  }

  //-------------------------------------------------------------
  // Determines which logo to show
  //-------------------------------------------------------------

  bool get _showBrandLogo {
    return _flipAnimation.value >= (pi / 2);
  }

  //-------------------------------------------------------------
  // Builds flipping logo
  //-------------------------------------------------------------

  Widget _buildFlipLogo(double size) {
    final angle = _flipAnimation.value;

    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0018)
        ..rotateY(angle),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..rotateY(_showBrandLogo ? pi : 0),
        child: Image.asset(
          _showBrandLogo
              ? "assets/images/brand_logo.jpeg"
              : "assets/images/product_logo.jpeg",
          width: size,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    // Responsive logo size
    final double logoSize;

    if (size.width > 1400) {
      logoSize = 320;//260;
    } else if (size.width > 900) {
      logoSize = 260;//220;
    } else if (size.width > 600) {
      logoSize = 220;//180;
    } else {
      logoSize = 180;//140;
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Scaffold(
          backgroundColor: Colors.white,
          body:  SafeArea(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [

                    //--------------------------------------------------
                    // LOGO
                    //--------------------------------------------------

                    FadeTransition(
                      opacity: _logoFade,
                      child: ScaleTransition(
                        scale: _logoScale,
                        child: ScaleTransition(
                          scale: _brandBounce,
                          child: _buildFlipLogo(logoSize),
                        ),
                      ),
                    ),

                    const SizedBox(height: 40),

                    //--------------------------------------------------
                    // POWERED BY
                    //--------------------------------------------------

                    Opacity(
                      opacity: _poweredOpacity.value,
                      child: const Text(
                        "Powered by",
                        style: TextStyle(
                          fontSize: 16,
                          color: Color(0xFF5CA6DC),
                          fontWeight: FontWeight.w400,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    //--------------------------------------------------
                    // BRAND NAME
                    //--------------------------------------------------

                    Opacity(
                      opacity: _brandOpacity.value,
                      child: Transform.scale(
                        scale: _brandBounce.value,
                        child: Text(
                          "pokio",
                          style: GoogleFonts.audiowide(
                            fontSize: 34,
                            color: const Color(0xff8A8A8A),
                            letterSpacing: 3,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    //--------------------------------------------------
                    // TAGLINE
                    //--------------------------------------------------

                    Opacity(
                      opacity: _brandOpacity.value,
                      child: const Text(
                        "Technology in your pocket",
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 15,
                          letterSpacing: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Opacity(
                      opacity: _brandOpacity.value,
                      child: const Text(
                        "Version : 1.0.3",
                        style: TextStyle(
                          color: Color(0xFF5CA6DC),
                          fontSize: 13,
                          letterSpacing: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          //),
        );
      },
    );
  }
}