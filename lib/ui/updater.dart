import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'common.dart';

/// Uzaktan güncelleme: GitHub'daki son sürümü (Releases) kontrol eder,
/// yeni APK varsa indirip Android yükleyicisini açar.
class UpdateInfo {
  final String version;
  final String notes;
  final String apkUrl;
  final String? sha256;
  final int sizeBytes;
  const UpdateInfo(this.version, this.notes, this.apkUrl, this.sha256, this.sizeBytes);
}

class Updater {
  static const repo = 'keruynigre/lisan';
  static const _lastCheckKey = 'update_last_check';

  /// "1.10.0" > "1.9.2" gibi sürüm karşılaştırması. a > b ise pozitif.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) =>
        v.replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final x = parts(a), y = parts(b);
    for (var i = 0; i < 3; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d;
    }
    return 0;
  }

  /// GitHub API cevabından uygun APK'yı seçer (arm64 öncelikli).
  static UpdateInfo? parseRelease(Map<String, dynamic> json) {
    final tag = (json['tag_name'] ?? '').toString();
    final assets = (json['assets'] as List? ?? const []).whereType<Map>().where((a) {
      final n = (a['name'] ?? '').toString().toLowerCase();
      return n.endsWith('.apk');
    }).toList();
    if (tag.isEmpty || assets.isEmpty) return null;
    Map pick = assets.first;
    for (final key in ['arm64', 'universal', 'release']) {
      final m = assets.where((a) => a['name'].toString().toLowerCase().contains(key));
      if (m.isNotEmpty) {
        pick = m.first;
        break;
      }
    }
    final digest = pick['digest']?.toString();
    return UpdateInfo(
      tag.replaceFirst(RegExp(r'^[vV]'), ''),
      (json['body'] ?? '').toString().trim(),
      pick['browser_download_url'].toString(),
      digest != null && digest.startsWith('sha256:') ? digest.substring(7) : null,
      (pick['size'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<String> currentVersion() async => (await PackageInfo.fromPlatform()).version;

  /// Yeni sürüm varsa döndürür, yoksa null. Ağ hatasında hata fırlatır.
  static Future<UpdateInfo?> check() async {
    final res = await http.get(Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
        headers: {'accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 10));
    if (res.statusCode == 404) return null; // henüz sürüm yok
    if (res.statusCode != 200) throw Exception('GitHub cevap vermedi (${res.statusCode})');
    final info = parseRelease(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
    if (info == null) return null;
    return compareVersions(info.version, await currentVersion()) > 0 ? info : null;
  }

  /// Açılışta günde en fazla bir kez sessizce kontrol eder; yeni sürüm varsa sorar.
  static Future<void> checkOnStartup(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - (prefs.getInt(_lastCheckKey) ?? 0) < const Duration(hours: 20).inMilliseconds) return;
      await prefs.setInt(_lastCheckKey, now);
      final info = await check();
      if (info != null && context.mounted) await showUpdateDialog(context, info);
    } catch (_) {
      // İnternet yoksa sessiz geç.
    }
  }

  /// Ayarlar'daki "Güncellemeleri denetle" düğmesi.
  static Future<void> checkManually(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Güncellemeler denetleniyor...'), duration: Duration(seconds: 1)));
    try {
      final info = await check();
      if (!context.mounted) return;
      if (info == null) {
        messenger.showSnackBar(SnackBar(content: Text('En güncel sürümü kullanıyorsun (${await currentVersion()}).')));
      } else {
        await showUpdateDialog(context, info);
      }
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Güncelleme sunucusuna ulaşılamadı. İnternetini kontrol et.')));
    }
  }
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(info: info),
  );
}

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo info;
  const _UpdateDialog({required this.info});
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  StreamSubscription<OtaEvent>? _sub;
  double? progress;
  String? status;
  bool busy = false;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() {
      busy = true;
      progress = 0;
      status = 'İndiriliyor...';
    });
    try {
      _sub = OtaUpdate()
          .execute(widget.info.apkUrl,
              destinationFilename: 'lisan-${widget.info.version}.apk', sha256checksum: widget.info.sha256)
          .listen((e) {
        if (!mounted) return;
        setState(() {
          switch (e.status) {
            case OtaStatus.DOWNLOADING:
              progress = (double.tryParse(e.value ?? '') ?? 0) / 100;
              status = 'İndiriliyor... %${e.value}';
            case OtaStatus.INSTALLING:
            case OtaStatus.INSTALLATION_DONE:
              progress = 1;
              status = 'Yükleyici açıldı. "Güncelle"ye dokun.';
              busy = false;
            case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
              status = 'İzin gerekli: Ayarlar > Bilinmeyen uygulamaları yükle > Lisan\'a izin ver, sonra tekrar dene.';
              busy = false;
            case OtaStatus.CHECKSUM_ERROR:
              status = 'İndirilen dosya bozuk çıktı. Tekrar dene.';
              busy = false;
            default:
              status = 'Hata: ${e.value ?? e.status.name}';
              busy = false;
          }
        });
      }, onError: (Object err) {
        if (mounted) {
          setState(() {
            status = 'Hata: $err';
            busy = false;
          });
        }
      });
    } catch (err) {
      setState(() {
        status = 'Hata: $err';
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mb = widget.info.sizeBytes > 0 ? ' (${(widget.info.sizeBytes / 1048576).toStringAsFixed(1)} MB)' : '';
    return AlertDialog(
      title: Text('🚀 Yeni sürüm: ${widget.info.version}'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.info.notes.isNotEmpty) Text(widget.info.notes, style: const TextStyle(height: 1.4)),
          const SizedBox(height: 10),
          Text('İlerlemen korunur.$mb', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          if (progress != null) ...[
            const SizedBox(height: 14),
            LinearProgressIndicator(value: progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
          ],
          if (status != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(status!)),
        ]),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Sonra'),
        ),
        FilledButton(
          onPressed: busy ? null : _start,
          child: Text(progress == null ? 'Güncelle' : 'Tekrar dene'),
        ),
      ],
    );
  }
}
