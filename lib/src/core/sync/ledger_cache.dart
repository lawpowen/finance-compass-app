import 'dart:convert';

import 'ledger_cache_browser_stub.dart'
    if (dart.library.js_interop) 'ledger_cache_browser_web.dart' as browser;

/// Persisted copy of the last signed-in synced ledger so the user can view
/// and edit their exact synced ledger when the server is unreachable.
final class CachedSyncedLedger {
  const CachedSyncedLedger({
    required this.accountId,
    required this.username,
    required this.revision,
    required this.snapshot,
    required this.cachedAt,
  });

  final String accountId;
  final String username;
  final int revision;
  final Map<String, dynamic>? snapshot;
  final DateTime cachedAt;
}

abstract interface class LedgerCacheStore {
  Future<CachedSyncedLedger?> read();

  Future<void> write(CachedSyncedLedger entry);

  Future<void> clear();
}

LedgerCacheStore openLedgerCacheStore() => const _BrowserLedgerCacheStore();

final class _BrowserLedgerCacheStore implements LedgerCacheStore {
  const _BrowserLedgerCacheStore();

  @override
  Future<CachedSyncedLedger?> read() async {
    try {
      final raw = await browser.readCache();
      if (raw == null || raw.isEmpty) return null;
      return _decodeEntry(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(CachedSyncedLedger entry) async {
    try {
      await browser.writeCache(_encodeEntry(entry));
    } catch (_) {
      // Cache persistence is best-effort and must never break online sync.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await browser.clearCache();
    } catch (_) {
      // Best-effort wipe on logout.
    }
  }
}

/// In-memory cache with JSON copy isolation for unit and widget tests.
final class MemoryLedgerCacheStore implements LedgerCacheStore {
  String? _payload;

  @override
  Future<CachedSyncedLedger?> read() async {
    final raw = _payload;
    if (raw == null) return null;
    return _decodeEntry(raw);
  }

  @override
  Future<void> write(CachedSyncedLedger entry) async {
    _payload = _encodeEntry(entry);
  }

  @override
  Future<void> clear() async {
    _payload = null;
  }
}

String _encodeEntry(CachedSyncedLedger entry) => jsonEncode({
      'version': 1,
      'accountId': entry.accountId,
      'username': entry.username,
      'revision': entry.revision,
      'snapshot': entry.snapshot,
      'cachedAt': entry.cachedAt.toUtc().toIso8601String(),
    });

CachedSyncedLedger? _decodeEntry(String raw) {
  try {
    final json = jsonDecode(raw);
    if (json is! Map<String, dynamic> || json['version'] != 1) return null;
    final accountId = json['accountId'];
    final username = json['username'];
    final revision = json['revision'];
    final snapshot = json['snapshot'];
    final cachedAtRaw = json['cachedAt'];
    if (accountId is! String ||
        accountId.isEmpty ||
        username is! String ||
        username.isEmpty ||
        revision is! int ||
        revision < 0 ||
        (snapshot != null && snapshot is! Map<String, dynamic>) ||
        cachedAtRaw is! String) {
      return null;
    }
    final cachedAt = DateTime.tryParse(cachedAtRaw);
    if (cachedAt == null) return null;
    return CachedSyncedLedger(
      accountId: accountId,
      username: username,
      revision: revision,
      snapshot: snapshot as Map<String, dynamic>?,
      cachedAt: cachedAt.toUtc(),
    );
  } catch (_) {
    return null;
  }
}
