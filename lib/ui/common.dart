import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../state/progress.dart';

class AppColors {
  static const primary = Color(0xFF6C4DF6);
  static const primaryDark = Color(0xFF4B31C9);
  static const accent = Color(0xFFFF8A3D);
  static const good = Color(0xFF19B37A);
  static const goodDark = Color(0xFF0F8A5C);
  static const goodBg = Color(0xFFDDF7EC);
  static const bad = Color(0xFFE5484D);
  static const badDark = Color(0xFFB8333A);
  static const badBg = Color(0xFFFDE2E3);
  static const ink = Color(0xFF26233A);
  static const muted = Color(0xFF8C89A3);
  static const line = Color(0xFFE6E3F2);
  static const bg = Color(0xFFF8F7FD);
  static const gold = Color(0xFFFFC233);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, surface: Colors.white),
    scaffoldBackgroundColor: AppColors.bg,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    appBarTheme: const AppBarTheme(backgroundColor: AppColors.bg, elevation: 0, scrolledUnderElevation: 0),
  );
}

// ---------------- Seslendirme ----------------
class TtsVoice {
  final String name;
  final String locale;
  final int quality; // 0 (çok düşük) .. 4 (çok yüksek)
  final bool network;
  const TtsVoice(this.name, this.locale, this.quality, this.network);

  int get score =>
      quality * 10 + (network ? 4 : 0) + (locale == 'en-US' ? 2 : (locale == 'en-GB' ? 1 : 0));

  String get label {
    const regions = {
      'en-US': 'Amerikan', 'en-GB': 'İngiliz', 'en-AU': 'Avustralya', 'en-IN': 'Hindistan',
      'en-CA': 'Kanada', 'en-IE': 'İrlanda', 'en-ZA': 'G. Afrika', 'en-NG': 'Nijerya',
    };
    // Google sesleri "en-us-x-tpf-local" gibi adlandırılır: ortadaki kodu göster.
    final parts = name.split('-');
    final code = parts.length >= 4 ? parts[3].toUpperCase() : name;
    return '${regions[locale] ?? locale} • $code';
  }

  String get detail {
    const q = ['çok düşük', 'düşük', 'normal', 'yüksek', 'çok yüksek'];
    return 'Kalite: ${q[quality.clamp(0, 4)]} • ${network ? 'internet gerekir' : 'çevrimdışı'}';
  }
}

class Speech {
  static final FlutterTts _tts = FlutterTts();
  static bool _ready = false;

  /// Avatarın ağız animasyonu için: şu an konuşuluyor mu?
  static final ValueNotifier<bool> speaking = ValueNotifier(false);

  static Future<void> _init() async {
    if (_ready) return;
    _ready = true;
    try {
      _tts.setStartHandler(() => speaking.value = true);
      _tts.setCompletionHandler(() => speaking.value = false);
      _tts.setCancelHandler(() => speaking.value = false);
      _tts.setErrorHandler((_) => speaking.value = false);
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(false);
      if (progress.voiceName == null) {
        final best = await englishVoices();
        if (best.isNotEmpty) progress.setVoice(best.first.name, best.first.locale);
      }
      await _applyVoice();
    } catch (_) {}
  }

  static Future<void> _applyVoice() async {
    if (progress.voiceName == null || progress.voiceLocale == null) return;
    try {
      await _tts.setVoice({'name': progress.voiceName!, 'locale': progress.voiceLocale!});
    } catch (_) {}
  }

  /// Cihazdaki İngilizce sesler, en kaliteliden başlayarak.
  static Future<List<TtsVoice>> englishVoices() async {
    const qmap = {'very low': 0, 'low': 1, 'normal': 2, 'high': 3, 'very high': 4};
    try {
      final raw = await _tts.getVoices as List<dynamic>? ?? [];
      final list = <TtsVoice>[];
      for (final v in raw) {
        final m = Map<String, dynamic>.from(v as Map);
        final locale = '${m['locale'] ?? ''}';
        if (!locale.toLowerCase().startsWith('en')) continue;
        final features = '${m['features'] ?? ''}';
        if (features.contains('notInstalled')) continue;
        list.add(TtsVoice('${m['name']}', locale, qmap[m['quality']] ?? 2, '${m['network_required']}' == '1'));
      }
      list.sort((a, b) => b.score.compareTo(a.score));
      return list;
    } catch (_) {
      return [];
    }
  }

  static Future<void> useVoice(TtsVoice v) async {
    progress.setVoice(v.name, v.locale);
    await _applyVoice();
  }

  static Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
    speaking.value = false;
  }

  static Future<void> say(String text, {bool slow = false}) async {
    await _init();
    try {
      await _tts.stop();
      // Çok yavaş okuma sesi robotikleştirir; yavaş mod hızı %70'e indirir.
      await _tts.setSpeechRate(slow ? progress.speechRate * 0.7 : progress.speechRate);
      await _tts.speak(text);
    } catch (_) {}
  }
}

void feedbackHaptic(bool correct) {
  if (!progress.soundEffects) return;
  if (correct) {
    HapticFeedback.lightImpact();
  } else {
    HapticFeedback.heavyImpact();
  }
}

// ---------------- Kalın "3B" buton ----------------
class ChunkyButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color shadow;
  final Color textColor;
  final bool outlined;
  final Widget? icon;
  final double height;

  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.primary,
    this.shadow = AppColors.primaryDark,
    this.textColor = Colors.white,
    this.outlined = false,
    this.icon,
    this.height = 52,
  });

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final fill = !enabled ? AppColors.line : (widget.outlined ? Colors.white : widget.color);
    final shadow = !enabled ? const Color(0xFFD3D0E2) : (widget.outlined ? AppColors.line : widget.shadow);
    final text = !enabled ? AppColors.muted : (widget.outlined ? AppColors.primary : widget.textColor);
    const depth = 4.0;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              widget.onPressed!();
            }
          : null,
      child: SizedBox(
        height: widget.height + depth,
        child: Stack(children: [
          Positioned.fill(
            top: depth,
            child: Container(decoration: BoxDecoration(color: shadow, borderRadius: BorderRadius.circular(16))),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 60),
            left: 0,
            right: 0,
            top: _down ? depth : 0,
            height: widget.height,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(16),
                border: widget.outlined ? Border.all(color: AppColors.line, width: 2) : null,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (widget.icon != null) ...[widget.icon!, const SizedBox(width: 8)],
                  Text(trUpper(widget.label),
                      style: TextStyle(color: text, fontWeight: FontWeight.w800, letterSpacing: 0.8, fontSize: 15)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Kelime bankası / seçenek kutusu gibi kenarlı "kart" düğmesi.
class TileButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color border;
  final Color fill;
  final EdgeInsets padding;
  const TileButton({
    super.key,
    required this.child,
    this.onTap,
    this.border = AppColors.line,
    this.fill = Colors.white,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: padding,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(14),
          border: Border(
            top: BorderSide(color: border, width: 2),
            left: BorderSide(color: border, width: 2),
            right: BorderSide(color: border, width: 2),
            bottom: BorderSide(color: border, width: 4),
          ),
        ),
        child: child,
      ),
    );
  }
}

class StatChip extends StatelessWidget {
  final String emoji;
  final String value;
  final Color color;
  final VoidCallback? onTap;
  const StatChip({super.key, required this.emoji, required this.value, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 4),
            Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
        ),
      );
}

/// Türkçeye uygun büyük harf (i → İ, ı → I).
String trUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
