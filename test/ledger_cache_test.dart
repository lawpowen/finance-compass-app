import 'package:drift/native.dart';
import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/database/app_database.dart';
import 'package:finance_app/src/core/settings/app_settings_controller.dart';
import 'package:finance_app/src/core/sync/ledger_cache.dart';
import 'package:finance_app/src/core/sync/ledger_outbox.dart';
import 'package:finance_app/src/core/sync/ledger_sync.dart';
import 'package:finance_app/src/features/sync/finance_sync_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

Map<String, dynamic> _snapshot(String accountName, double balance) => {
      'format_version': 3,
      'exported_at': '2026-12-20T06:00:00.000Z',
      'meta': {'base_currency': 'MYR'},
      'accounts': [
        {
          'id': 'cash-1',
          'name': accountName,
          'account_type': 'cash',
          'report_group': 'cash',
          'currency': 'MYR',
          'initial_balance': balance,
          'current_balance': balance,
          'is_active': true,
        },
      ],
      'categories': <Map<String, dynamic>>[],
      'transactions': <Map<String, dynamic>>[],
      'budgets': <Map<String, dynamic>>[],
      'asset_goals': <Map<String, dynamic>>[],
      'asset_snapshots': <Map<String, dynamic>>[],
      'transaction_templates': <Map<String, dynamic>>[],
      'recurring_transaction_rules': <Map<String, dynamic>>[],
    };

class _FakeSyncApi extends LedgerSyncApi {
  _FakeSyncApi({
    required this.onRead,
    this.onReadRevision,
    this.onWrite,
  }) : super(http.Client(), Uri.parse('https://finance.example'));

  Future<LedgerRevision> Function() onRead;
  Future<int> Function()? onReadRevision;
  Future<int> Function(int baseRevision, String operationId,
      Map<String, dynamic> snapshot)? onWrite;

  @override
  Future<LedgerRevision> read({String? accountId}) => onRead();

  @override
  Future<int> readRevision({required String accountId}) async {
    if (onReadRevision != null) return onReadRevision!();
    return (await onRead()).revision;
  }

  @override
  Future<void> logout({required String accountId}) async {}

  @override
  Future<int> write({
    required String accountId,
    required int baseRevision,
    required String operationId,
    required Map<String, dynamic> snapshot,
  }) async {
    if (onWrite != null) return onWrite!(baseRevision, operationId, snapshot);
    return baseRevision + 1;
  }
}

void main() {
  test('MemoryLedgerCacheStore isolates snapshot copies, handles null, and clears',
      () async {
    final store = MemoryLedgerCacheStore();
    expect(await store.read(), isNull);

    final snap = _snapshot('钱包', 500);
    await store.write(CachedSyncedLedger(
      accountId: '1',
      username: 'owner',
      revision: 12,
      snapshot: snap,
      cachedAt: DateTime.utc(2026, 12, 20, 6),
    ));
    (snap['accounts'] as List).clear();

    final read = (await store.read())!;
    expect(read.accountId, '1');
    expect(read.username, 'owner');
    expect(read.revision, 12);
    expect((read.snapshot!['accounts'] as List).first['name'], '钱包');

    await store.write(CachedSyncedLedger(
      accountId: '2',
      username: 'second',
      revision: 0,
      snapshot: null,
      cachedAt: DateTime.utc(2026, 12, 20, 6, 1),
    ));
    final second = (await store.read())!;
    expect(second.accountId, '2');
    expect(second.snapshot, isNull);

    await store.clear();
    expect(await store.read(), isNull);
  });

  test('LedgerSyncSession persists cache on refresh/drain, tracks online recovery, and clears on logout',
      () async {
    final cache = MemoryLedgerCacheStore();
    final outbox = MemoryLedgerOutboxStore();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = await FinanceRepository.load(db);

    final remoteRev2 = (
      accountId: '1',
      username: 'owner',
      revision: 2,
      snapshot: _snapshot('银行主卡', 1200),
    );
    final api = _FakeSyncApi(onRead: () async => remoteRev2);
    final session = LedgerSyncSession(
      api,
      (
        accountId: '1',
        username: 'owner',
        revision: 1,
        snapshot: _snapshot('银行主卡', 1000),
      ),
      outboxStore: outbox,
      cacheStore: cache,
      offlineStartup: true,
    );
    addTearDown(session.dispose);

    expect(session.offlineStartup, isTrue);
    await session.refresh(repo);
    expect(session.offlineStartup, isFalse);
    final cachedAfterRefresh = (await cache.read())!;
    expect(cachedAfterRefresh.revision, 2);
    expect((cachedAfterRefresh.snapshot!['accounts'] as List).first['current_balance'],
        1200);

    await session.logout();
    expect(await cache.read(), isNull);
  });

  testWidgets('FinanceSyncGate opens cached synced ledger on network failure, merges outbox, and reconnects',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cache = MemoryLedgerCacheStore();
    final outbox = MemoryLedgerOutboxStore();
    await cache.write(CachedSyncedLedger(
      accountId: '1',
      username: 'owner',
      revision: 5,
      snapshot: _snapshot('旧缓存账户', 300),
      cachedAt: DateTime.utc(2026, 12, 20, 5),
    ));
    await outbox.replace(
      '1',
      'owner',
      null,
      LedgerOutboxState(head: (
        baseRevision: 5,
        operationId: 'offline-op-0000001',
        snapshot: _snapshot('离线待上传账户', 450),
      )),
    );

    var online = false;
    final api = _FakeSyncApi(
      onRead: () async {
        if (!online) {
          throw const SyncException('无法连接同步服务，请检查网络后重试。');
        }
        return (
          accountId: '1',
          username: 'owner',
          revision: 6,
          snapshot: _snapshot('服务器最新账户', 600),
        );
      },
      onReadRevision: () async {
        if (!online) {
          throw const SyncException('无法连接同步服务，请检查网络后重试。');
        }
        return 6;
      },
      onWrite: (baseRevision, opId, snapshot) async {
        if (!online) {
          throw const SyncException('无法连接同步服务，请检查网络后重试。');
        }
        return baseRevision + 1;
      },
    );

    final settings = AppSettingsController();
    await tester.pumpWidget(FinanceSyncGate(
      settingsController: settings,
      api: api,
      outboxStore: outbox,
      cacheStore: cache,
      databaseOpener: () async => AppDatabase.forTesting(NativeDatabase.memory()),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('离线模式（owner）'), findsOneWidget);
    expect(find.text('立即重连'), findsOneWidget);
    expect(find.text('登录同步账本'), findsNothing);

    // Network comes back and user taps 立即重连.
    online = true;
    await tester.tap(find.text('立即重连'));
    await tester.pumpAndSettle();

    expect(find.textContaining('离线模式（owner）'), findsNothing);
    expect((await cache.read())!.revision, 6);
  });

  testWidgets('FinanceSyncGate stays on login page when server returns 401 even if cache exists',
      (tester) async {
    final cache = MemoryLedgerCacheStore();
    await cache.write(CachedSyncedLedger(
      accountId: '1',
      username: 'owner',
      revision: 5,
      snapshot: _snapshot('已过期账号', 300),
      cachedAt: DateTime.utc(2026, 12, 20, 5),
    ));

    final api = _FakeSyncApi(
      onRead: () async => throw const SyncException('登录失败或会话已过期。', status: 401),
    );
    final settings = AppSettingsController();
    await tester.pumpWidget(FinanceSyncGate(
      settingsController: settings,
      api: api,
      outboxStore: MemoryLedgerOutboxStore(),
      cacheStore: cache,
      databaseOpener: () async => AppDatabase.forTesting(NativeDatabase.memory()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('登录同步账本'), findsOneWidget);
    expect(find.textContaining('离线模式'), findsNothing);
  });
}
