import '../game/i18n.dart';
import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'analytics.dart';
import 'theme.dart';

enum UpdateLevel { none, optional, required }

/// Reads appConfig/{latestVersion, requiredVersion} (iOS: iosLatestVersion,
/// iosRequiredVersion, since App Store releases lag Play) from the Realtime Database
/// and tells the player to update. Never blocks play when offline or when the
/// lookup fails: only an explicit requiredVersion above ours blocks.
class UpdateCheck {
  UpdateCheck._();

  static const databaseUrl = 'https://medievallifesimulator-default-rtdb.firebaseio.com';
  static const packageName = 'com.mgsofts.medieval_life_simulator';

  /// App Store numeric ID (App Store Connect > App Information > Apple ID).
  /// Empty: no update check on iOS.
  static const appStoreId = '';
  static bool _showing = false;
  static DateTime? _lastCheck;

  /// Compares dotted numeric versions: negative if a is older, 0 if equal, positive if newer.
  /// Build suffixes ("+3") and missing parts ("1.2") are handled.
  static int compare(String a, String b) {
    List<int> parts(String v) =>
        v.split('+').first.trim().split('.').map((x) => int.tryParse(x.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    final pa = parts(a), pb = parts(b);
    for (var i = 0; i < 3; i++) {
      final x = i < pa.length ? pa[i] : 0, y = i < pb.length ? pb[i] : 0;
      if (x != y) return x - y;
    }
    return 0;
  }

  static UpdateLevel levelFor({required String current, String? latest, String? required}) {
    if (required != null && required.isNotEmpty && compare(current, required) < 0) return UpdateLevel.required;
    if (latest != null && latest.isNotEmpty && compare(current, latest) < 0) return UpdateLevel.optional;
    return UpdateLevel.none;
  }

  /// Checks at most every 30 minutes (launch and resume), then shows UI.
  static Future<void> run(GlobalKey<NavigatorState> nav) async {
    if (kIsWeb || _showing || Firebase.apps.isEmpty) return;
    if (!Platform.isAndroid && !(Platform.isIOS && appStoreId.isNotEmpty)) return;
    final now = DateTime.now();
    if (_lastCheck != null && now.difference(_lastCheck!) < const Duration(minutes: 30)) return;
    _lastCheck = now;
    try {
      final info = await PackageInfo.fromPlatform();
      final snap = await FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: databaseUrl)
          .ref('appConfig')
          .get()
          .timeout(const Duration(seconds: 6));
      final cfg = snap.value is Map ? Map<String, dynamic>.from(snap.value as Map) : const <String, dynamic>{};
      final ios = Platform.isIOS;
      final latest = cfg[ios ? 'iosLatestVersion' : 'latestVersion']?.toString();
      final required = cfg[ios ? 'iosRequiredVersion' : 'requiredVersion']?.toString();
      final level = levelFor(current: info.version, latest: latest, required: required);
      final ctx = nav.currentContext;
      if (level == UpdateLevel.none || ctx == null || !ctx.mounted) return;
      if (level == UpdateLevel.required) {
        Analytics.log('update_required_shown', {'current': info.version, 'required': required ?? ''});
        _showing = true;
        await nav.currentState!.push(MaterialPageRoute(
          settings: const RouteSettings(name: 'update_required'),
          fullscreenDialog: true,
          builder: (_) => _RequiredUpdateScreen(current: info.version, required: required!),
        ));
        _showing = false;
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final key = 'update_dismissed_$latest';
      if (prefs.getBool(key) ?? false) return;
      if (!ctx.mounted) return;
      Analytics.log('update_optional_shown', {'current': info.version, 'latest': latest ?? ''});
      _showing = true;
      final update = await showDialog<bool>(
        context: ctx,
        builder: (c) => AlertDialog(
          title: Text(tr('A new version is ready'), style: const TextStyle(fontFamily: displayFont)),
          content: Text(tr('Version {v} brings new events and improvements. Update now?', {'v': latest})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Later'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Update'))),
          ],
        ),
      );
      _showing = false;
      if (update == true) {
        await openStore();
      } else {
        await prefs.setBool(key, true); // ask once per version
      }
    } catch (e) {
      debugPrint('Update check skipped: $e');
      _showing = false;
    }
  }

  static Future<void> openStore() async {
    if (Platform.isIOS) {
      await launchUrl(Uri.parse('https://apps.apple.com/app/id$appStoreId'), mode: LaunchMode.externalApplication);
      return;
    }
    final market = Uri.parse('market://details?id=$packageName');
    final web = Uri.parse('https://play.google.com/store/apps/details?id=$packageName');
    try {
      if (await launchUrl(market, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    await launchUrl(web, mode: LaunchMode.externalApplication);
  }
}

class _RequiredUpdateScreen extends StatelessWidget {
  final String current;
  final String required;
  const _RequiredUpdateScreen({required this.current, required this.required});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // there is no way past this screen except updating
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.system_update, size: 72, color: Palette.crimson),
                  const SizedBox(height: 18),
                  Text(tr('Update required'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: displayFont, fontSize: 26, fontWeight: FontWeight.w800, color: Palette.crimson)),
                  const SizedBox(height: 10),
                  Text(
                    tr('This version ({current}) is no longer supported. Please update to version {required} or newer to keep playing. '
                        'Your dynasty is saved on this phone and will be waiting for you.', {'current': current, 'required': required}),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17),
                  ),
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: UpdateCheck.openStore,
                      icon: const Icon(Icons.shop),
                      label: Text(tr('UPDATE ON GOOGLE PLAY')),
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
