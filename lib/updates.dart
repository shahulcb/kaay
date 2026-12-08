import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _latest = 'https://api.github.com/repos/shahulcb/kaay/releases/latest';
const _downloads = 'https://github.com/shahulcb/kaay/releases/download/';
const _channel = MethodChannel('kaay/update');

class Update {
  const Update(this.version, this.notes, this.url, this.size);
  final String version;
  final String notes;
  final String url;
  final int size;
}

/// True if version [a] ("1.10.0" or "v1.10.0") is newer than [b].
bool isNewer(String a, String b) {
  List<int> parts(String v) => [
    for (final p in v.replaceFirst('v', '').split('+').first.split('.'))
      int.tryParse(p) ?? 0,
  ];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}

/// The release if it is newer than [current] and has an APK from this repo.
Update? parseRelease(Map<String, dynamic> json, String current) {
  final tag = json['tag_name'] as String;
  if (!isNewer(tag, current)) return null;
  for (final a in json['assets'] as List) {
    final url = a['browser_download_url'] as String;
    if (url.startsWith(_downloads) && url.endsWith('.apk')) {
      return Update(
        tag.replaceFirst('v', ''),
        (json['body'] as String? ?? '').trim(),
        url,
        a['size'] as int,
      );
    }
  }
  return null;
}

Future<String> appVersion() async => (await PackageInfo.fromPlatform()).version;

/// Null when up to date. Throws if GitHub cannot be reached.
Future<Update?> checkForUpdate() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final request = await client.getUrl(Uri.parse(_latest));
    request.headers.set(HttpHeaders.userAgentHeader, 'kaay-app');
    final response = await request.close().timeout(const Duration(seconds: 15));
    // No release has been published yet.
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw HttpException('GitHub answered ${response.statusCode}');
    }
    final body = await response.transform(utf8.decoder).join();
    return parseRelease(
      jsonDecode(body) as Map<String, dynamic>,
      await appVersion(),
    );
  } finally {
    client.close();
  }
}

/// The automatic check, at most once a day and silent about failures.
Future<Update?> dailyCheck() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (prefs.getString('updateCheck') == today) return null;
    final update = await checkForUpdate();
    await prefs.setString('updateCheck', today);
    return update;
  } catch (_) {
    return null;
  }
}

Future<File> download(Update u, void Function(double) onProgress) async {
  final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
  await dir.create(recursive: true);
  final file = File('${dir.path}/kaay.apk');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final request = await client.getUrl(Uri.parse(u.url));
    request.headers.set(HttpHeaders.userAgentHeader, 'kaay-app');
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('Download failed: ${response.statusCode}');
    }
    var received = 0;
    final sink = file.openWrite();
    try {
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        received += chunk.length;
        onProgress(received / u.size);
      }
    } finally {
      await sink.close();
    }
    if (received != u.size) throw const HttpException('Incomplete download');
    return file;
  } finally {
    client.close();
  }
}

/// Opens Android's installer, which asks the user to confirm. Android refuses
/// the file unless it is signed with the same key as the installed app.
Future<void> install(File apk) =>
    _channel.invokeMethod('install', {'path': apk.path});
