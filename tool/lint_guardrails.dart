import 'dart:io';

/// Zero-dependency static preflight guardrail checker for Finance Compass.
///
/// Run via: `dart run tool/lint_guardrails.dart`
/// Integrated into `tool/check.ps1` and `tool/check.sh`.
void main() {
  final root = Directory.current;
  final failures = <String>[];

  void fail(String rule, String detail) {
    failures.add('[$rule] $detail');
  }

  // 1. Version & Service Worker cache parity
  final pubspec = _readText(root, 'pubspec.yaml', fail);
  final appVersionFile =
      _readText(root, 'lib/src/core/app_version.dart', fail);
  final swFile = _readText(root, 'web/service-worker.js', fail);
  if (pubspec != null && appVersionFile != null && swFile != null) {
    final pubMatch =
        RegExp(r'^version:\s*(\d+\.\d+\.\d+\+\d+)\s*$', multiLine: true)
            .firstMatch(pubspec);
    final dartVerMatch =
        RegExp(r"const appVersion = '([^']+)';").firstMatch(appVersionFile);
    final webLabelMatch =
        RegExp(r"const webReleaseLabel = 'Web (\d+)';").firstMatch(appVersionFile);
    final swMatch =
        RegExp(r"const CACHE_NAME = '([^']+)';").firstMatch(swFile);

    if (pubMatch == null || dartVerMatch == null || webLabelMatch == null || swMatch == null) {
      fail('version-parity', 'Unable to parse version metadata across pubspec.yaml, app_version.dart, or service-worker.js.');
    } else {
      final pubVer = pubMatch.group(1)!;
      final dartVer = dartVerMatch.group(1)!;
      final webNum = webLabelMatch.group(1)!;
      final swCache = swMatch.group(1)!;
      final semver = pubVer.split('+').first;
      if (pubVer != dartVer) {
        fail('version-parity', 'pubspec.yaml ($pubVer) != app_version.dart ($dartVer)');
      }
      if (!swCache.contains('consent-')) {
        fail('sw-consent', 'CACHE_NAME ($swCache) must contain "consent-" so installed clients prompt before activating.');
      }
      if (!swCache.contains('v$semver') || !swCache.contains('sync$webNum')) {
        fail('sw-version-drift', 'CACHE_NAME ($swCache) must reflect v$semver and sync$webNum.');
      }
    }
  }

  // 2. UTF-8 BOM ban across source/config trees
  const bomExts = {
    '.dart',
    '.js',
    '.mjs',
    '.json',
    '.yaml',
    '.yml',
    '.gradle',
    '.kts',
    '.kt',
    '.xml',
  };
  for (final relDir in const ['lib', 'test', 'tool', 'server', 'web', 'android/app/src', 'deploy']) {
    final dir = Directory('${root.path}${Platform.pathSeparator}$relDir');
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final norm = _relPath(root, entity.path);
      if (norm.contains('/node_modules/') || norm.contains('/build/')) continue;
      final dot = norm.lastIndexOf('.');
      if (dot < 0 || !bomExts.contains(norm.substring(dot))) continue;
      final bytes = entity.readAsBytesSync();
      if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) {
        fail('no-utf8-bom', '$norm starts with UTF-8 BOM bytes (EF BB BF).');
      }
    }
  }

  // 3. No silent empty catch / onError handlers & no raw INSERT OR REPLACE
  final emptyCatchPattern = RegExp(
    r'(?:catch\s*\([^)]*\)\s*\{\s*\}|onError\s*:\s*\([^)]*\)\s*\{\s*\}|catchError\s*\(\s*\([^)]*\)\s*\{\s*\}\s*\))',
  );
  final insertOrReplacePattern = RegExp(r'INSERT\s+OR\s+REPLACE', caseSensitive: false);
  for (final relDir in const ['lib', 'server']) {
    final dir = Directory('${root.path}${Platform.pathSeparator}$relDir');
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final norm = _relPath(root, entity.path);
      if (norm.contains('/node_modules/') || norm.endsWith('.g.dart')) continue;
      if (!norm.endsWith('.dart') && !norm.endsWith('.mjs')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (norm.startsWith('lib/') &&
            emptyCatchPattern.hasMatch(line) &&
            !line.contains('queue-tail-isolate')) {
          fail('no-silent-error', '$norm:${i + 1}: silent empty error handler: ${line.trim()}');
        }
        if (insertOrReplacePattern.hasMatch(line)) {
          fail('no-insert-or-replace', '$norm:${i + 1}: raw INSERT OR REPLACE can trigger silent FK ON DELETE cascades.');
        }
      }
    }
  }

  // 4. Dead v1 screens & removed About links regression guard
  for (final retired in const [
    'lib/src/features/accounts/accounts_screen.dart',
    'lib/src/features/budgets/budgets_screen.dart',
    'lib/src/features/dashboard/dashboard_screen.dart',
    'assets/support/touch-n-go-support-qr.jpg',
  ]) {
    if (File('${root.path}${Platform.pathSeparator}$retired').existsSync()) {
      fail('dead-asset-regression', '$retired should stay removed.');
    }
  }

  final settingsV2 = _readText(root, 'lib/src/features/settings/settings_v2_screen.dart', fail);
  if (settingsV2 != null) {
    for (final forbidden in const ['在 GitHub 查看源代码', '请开发者喝杯咖啡', 'touch-n-go-support-qr']) {
      if (settingsV2.contains(forbidden)) {
        fail('about-regression', 'settings_v2_screen.dart contains removed item "$forbidden".');
      }
    }
  }

  // 5. Android release manifest tools:node="remove" guard
  final releaseManifest = File('${root.path}${Platform.pathSeparator}android/app/src/release/AndroidManifest.xml');
  if (releaseManifest.existsSync()) {
    final text = releaseManifest.readAsStringSync();
    if (text.contains('tools:node="remove"')) {
      fail('android-release-manifest', 'android/app/src/release/AndroidManifest.xml must not strip permissions with tools:node="remove".');
    }
  }

  // 6. Theme paired icon asset integrity
  final themeStyleFile = _readText(root, 'lib/src/core/settings/app_theme_style.dart', fail);
  if (themeStyleFile != null) {
    for (final match in RegExp(r"'(assets/icons/themes/[^']+\.png)'").allMatches(themeStyleFile)) {
      final asset = match.group(1)!;
      if (!File('${root.path}${Platform.pathSeparator}$asset').existsSync()) {
        fail('missing-theme-asset', 'Missing bundled theme icon: $asset');
      }
    }
    for (final match in RegExp(r"'(icons/themes/[^']+\.png)'").allMatches(themeStyleFile)) {
      final webAsset = 'web/${match.group(1)!}';
      if (!File('${root.path}${Platform.pathSeparator}$webAsset').existsSync()) {
        fail('missing-web-favicon', 'Missing web theme favicon: $webAsset');
      }
    }
  }

  if (failures.isNotEmpty) {
    stderr.writeln('Guardrail check failed (${failures.length} issue(s)):');
    for (final issue in failures) {
      stderr.writeln('  - $issue');
    }
    exit(1);
  }
  stdout.writeln('Guardrail check passed: all static preflight contracts verified.');
}

String? _readText(Directory root, String rel, void Function(String, String) fail) {
  final file = File('${root.path}${Platform.pathSeparator}$rel');
  if (!file.existsSync()) {
    fail('missing-file', 'Expected file not found: $rel');
    return null;
  }
  return file.readAsStringSync();
}

String _relPath(Directory root, String fullPath) {
  final r = root.path.replaceAll('\\', '/');
  final p = fullPath.replaceAll('\\', '/');
  return p.startsWith('$r/') ? p.substring(r.length + 1) : p;
}
