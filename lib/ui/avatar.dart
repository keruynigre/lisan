import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'common.dart';

/// Konuşurken ağzı hareket eden, göz kırpan çizim avatar (Emma).
class AvatarFace extends StatefulWidget {
  final double size;
  final bool listening;
  const AvatarFace({super.key, this.size = 160, this.listening = false});

  @override
  State<AvatarFace> createState() => _AvatarFaceState();
}

class _AvatarFaceState extends State<AvatarFace> with TickerProviderStateMixin {
  late final AnimationController mouth =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
  late final AnimationController idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);
  final _rnd = Random();
  Timer? _blinkTimer;
  bool blink = false;

  @override
  void initState() {
    super.initState();
    Speech.speaking.addListener(_onSpeaking);
    _scheduleBlink();
  }

  void _onSpeaking() {
    if (Speech.speaking.value) {
      _talkLoop();
    } else {
      mouth.animateTo(0, duration: const Duration(milliseconds: 120));
    }
  }

  // Düzensiz ağız hareketi: gerçekçi görünmesi için her hece farklı açıklıkta.
  Future<void> _talkLoop() async {
    while (mounted && Speech.speaking.value) {
      await mouth.animateTo(.35 + _rnd.nextDouble() * .65,
          duration: Duration(milliseconds: 70 + _rnd.nextInt(70)));
      if (!mounted) return;
      await mouth.animateTo(_rnd.nextDouble() * .25, duration: Duration(milliseconds: 60 + _rnd.nextInt(60)));
    }
    if (mounted) mouth.animateTo(0);
  }

  void _scheduleBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 2200 + _rnd.nextInt(2600)), () {
      if (!mounted) return;
      setState(() => blink = true);
      Timer(const Duration(milliseconds: 130), () {
        if (mounted) setState(() => blink = false);
        _scheduleBlink();
      });
    });
  }

  @override
  void dispose() {
    Speech.speaking.removeListener(_onSpeaking);
    _blinkTimer?.cancel();
    mouth.dispose();
    idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([mouth, idle]),
      builder: (_, _) => Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: widget.listening
              ? [BoxShadow(color: AppColors.accent.withValues(alpha: .55), blurRadius: 18, spreadRadius: 4)]
              : null,
        ),
        child: CustomPaint(
          painter: _FacePainter(mouth: mouth.value, blink: blink, breathe: idle.value),
        ),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  final double mouth; // 0..1 açıklık
  final bool blink;
  final double breathe; // 0..1 hafif nefes hareketi
  _FacePainter({required this.mouth, required this.blink, required this.breathe});

  static const skin = Color(0xFFF6C9A8);
  static const skinShade = Color(0xFFE8B08C);
  static const hair = Color(0xFF4A2C22);
  static const top = Color(0xFF6C4DF6);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final p = Paint()..isAntiAlias = true;

    // Arka plan
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: s / 2)));
    p.color = const Color(0xFFEDE7FF);
    canvas.drawRect(Offset.zero & size, p);

    final dy = breathe * s * .008;

    // Arka saç
    p.color = hair;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(s * .22, s * .18 + dy, s * .56, s * .62), Radius.circular(s * .26)), p);

    // Omuzlar / kıyafet
    p.color = top;
    canvas.drawOval(Rect.fromLTWH(s * .12, s * .80 + dy, s * .76, s * .5), p);
    // Boyun
    p.color = skinShade;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(s * .43, s * .62 + dy, s * .14, s * .2), Radius.circular(s * .04)), p);
    // Yaka
    p.color = Colors.white;
    final collar = Path()
      ..moveTo(s * .40, s * .82 + dy)
      ..lineTo(s * .5, s * .9 + dy)
      ..lineTo(s * .60, s * .82 + dy)
      ..close();
    canvas.drawPath(collar, p);

    // Kulaklar ve küpeler
    p.color = skinShade;
    canvas.drawOval(Rect.fromCenter(center: Offset(s * .29, s * .47 + dy), width: s * .07, height: s * .11), p);
    canvas.drawOval(Rect.fromCenter(center: Offset(s * .71, s * .47 + dy), width: s * .07, height: s * .11), p);
    p.color = AppColors.gold;
    canvas.drawCircle(Offset(s * .29, s * .54 + dy), s * .015, p);
    canvas.drawCircle(Offset(s * .71, s * .54 + dy), s * .015, p);

    // Yüz
    p.color = skin;
    canvas.drawOval(Rect.fromLTWH(s * .3, s * .26 + dy, s * .4, s * .46), p);

    // Ön saç (perçem)
    p.color = hair;
    final bangs = Path()
      ..moveTo(s * .28, s * .44 + dy)
      ..quadraticBezierTo(s * .26, s * .2 + dy, s * .5, s * .19 + dy)
      ..quadraticBezierTo(s * .74, s * .2 + dy, s * .72, s * .44 + dy)
      ..quadraticBezierTo(s * .66, s * .3 + dy, s * .52, s * .31 + dy)
      ..quadraticBezierTo(s * .42, s * .36 + dy, s * .28, s * .44 + dy)
      ..close();
    canvas.drawPath(bangs, p);

    // Kaşlar
    final brow = Paint()
      ..color = hair
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * .014;
    canvas.drawArc(Rect.fromCenter(center: Offset(s * .42, s * .42 + dy), width: s * .09, height: s * .04), pi * 1.1,
        pi * .8, false, brow);
    canvas.drawArc(Rect.fromCenter(center: Offset(s * .58, s * .42 + dy), width: s * .09, height: s * .04), pi * 1.1,
        pi * .8, false, brow);

    // Gözler
    final eyeY = s * .47 + dy;
    if (blink) {
      final lid = Paint()
        ..color = const Color(0xFF2B1D18)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * .012;
      canvas.drawArc(Rect.fromCenter(center: Offset(s * .42, eyeY), width: s * .06, height: s * .03), 0, pi, false, lid);
      canvas.drawArc(Rect.fromCenter(center: Offset(s * .58, eyeY), width: s * .06, height: s * .03), 0, pi, false, lid);
    } else {
      p.color = Colors.white;
      canvas.drawOval(Rect.fromCenter(center: Offset(s * .42, eyeY), width: s * .07, height: s * .06), p);
      canvas.drawOval(Rect.fromCenter(center: Offset(s * .58, eyeY), width: s * .07, height: s * .06), p);
      p.color = const Color(0xFF3D6B4F);
      canvas.drawCircle(Offset(s * .42, eyeY), s * .022, p);
      canvas.drawCircle(Offset(s * .58, eyeY), s * .022, p);
      p.color = const Color(0xFF1B1210);
      canvas.drawCircle(Offset(s * .42, eyeY), s * .011, p);
      canvas.drawCircle(Offset(s * .58, eyeY), s * .011, p);
      p.color = Colors.white;
      canvas.drawCircle(Offset(s * .427, eyeY - s * .008), s * .006, p);
      canvas.drawCircle(Offset(s * .587, eyeY - s * .008), s * .006, p);
    }

    // Yanaklar
    p.color = const Color(0xFFFF8FA3).withValues(alpha: .35);
    canvas.drawCircle(Offset(s * .38, s * .56 + dy), s * .03, p);
    canvas.drawCircle(Offset(s * .62, s * .56 + dy), s * .03, p);

    // Burun
    final nose = Paint()
      ..color = skinShade
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * .01;
    canvas.drawArc(
        Rect.fromCenter(center: Offset(s * .5, s * .53 + dy), width: s * .04, height: s * .03), 0, pi, false, nose);

    // Ağız
    final mouthC = Offset(s * .5, s * .615 + dy);
    if (mouth < .05) {
      final smile = Paint()
        ..color = const Color(0xFFB4425A)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * .014;
      canvas.drawArc(Rect.fromCenter(center: mouthC.translate(0, -s * .01), width: s * .1, height: s * .045), .15,
          pi - .3, false, smile);
    } else {
      final h = s * (.015 + mouth * .055);
      final w = s * (.075 + mouth * .02);
      p.color = const Color(0xFF7A2335);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: mouthC, width: w, height: h), Radius.circular(h)), p);
      // dişler
      p.color = Colors.white;
      canvas.drawRect(Rect.fromCenter(center: mouthC.translate(0, -h * .32), width: w * .7, height: h * .22), p);
      // dil
      p.color = const Color(0xFFE07A8B);
      canvas.drawOval(Rect.fromCenter(center: mouthC.translate(0, h * .28), width: w * .5, height: h * .35), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FacePainter old) =>
      old.mouth != mouth || old.blink != blink || old.breathe != breathe;
}
