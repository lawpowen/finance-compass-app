import 'dart:async';
import 'dart:js_interop';

import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

import '../database/app_database.dart';
import 'pwa_update_status.dart';
export 'pwa_update_status.dart';

Future<AppDatabase> openSyncDatabase() async {
  final sqlite =
      await WasmSqlite3.loadFromUrl(Uri.base.resolve('/sqlite3.wasm'));
  sqlite.registerVirtualFileSystem(InMemoryFileSystem(), makeDefault: true);
  return AppDatabase.withExecutor(WasmDatabase.inMemory(sqlite));
}

@JS('window.addEventListener')
external void _addEventListener(JSString type, JSFunction callback);

@JS('window.removeEventListener')
external void _removeEventListener(JSString type, JSFunction callback);

extension type _BeforeUnloadEvent(JSObject _) implements JSObject {
  external void preventDefault();
  external set returnValue(JSString value);
}

final _beforeUnload = ((_BeforeUnloadEvent event) {
  event.preventDefault();
  event.returnValue = ''.toJS;
}).toJS;

bool _protected = false;

@JS('window.financeCompassProtectPendingChanges')
external set _protectGraphicsRecovery(JSBoolean value);

void protectPendingChanges(bool protect) {
  if (protect == _protected) return;
  _protected = protect;
  _protectGraphicsRecovery = protect.toJS;
  if (protect) {
    _addEventListener('beforeunload'.toJS, _beforeUnload);
  } else {
    _removeEventListener('beforeunload'.toJS, _beforeUnload);
  }
}

@JS('window.financeCompassUpdateReady')
external JSBoolean? get _updateReady;

@JS('window.financeCompassApplyUpdate')
external JSPromise<JSAny?> _applyUpdate();

@JS('window.financeCompassCheckForUpdate')
external JSFunction? get _checkForUpdateFn;

@JS('window.financeCompassCheckForUpdate')
external JSPromise<JSString?> _checkForUpdate();

@JS('window.financeCompassReloadPage')
external JSFunction? get _reloadPageFn;

@JS('window.financeCompassReloadPage')
external void _reloadPage();

void Function() listenForPwaUpdates(void Function() onReady) {
  const type = 'finance-compass-update-ready';
  final listener = onReady.toJS;
  _addEventListener(type.toJS, listener);
  if (_updateReady?.toDart == true) scheduleMicrotask(onReady);
  return () => _removeEventListener(type.toJS, listener);
}

void Function() listenForNetworkReconnect(void Function() onReconnect) {
  final listener = onReconnect.toJS;
  _addEventListener('online'.toJS, listener);
  return () => _removeEventListener('online'.toJS, listener);
}

@JS('window.financeCompassHasOpenEditor')
external JSFunction? get _hasOpenEditor;
@JS('window.financeCompassHasOpenEditor')
external set _hasOpenEditor(JSFunction? callback);

void Function() listenForPwaRepaint(void Function() repaint,
    {required bool Function() hasOpenEditor}) {
  final type = 'finance-compass-repaint'.toJS;
  final listener = ((JSAny? _) => repaint()).toJS;
  final editor = hasOpenEditor.toJS;
  _hasOpenEditor = editor;
  _addEventListener(type, listener);
  return () {
    _removeEventListener(type, listener);
    if (_hasOpenEditor == editor) _hasOpenEditor = null;
  };
}

Future<void> applyPwaUpdate() async {
  await _applyUpdate().toDart;
}

Future<PwaUpdateCheckStatus> checkForPwaUpdate() async {
  if (_checkForUpdateFn == null) {
    return PwaUpdateCheckStatus.unsupported;
  }
  final result = (await _checkForUpdate().toDart)?.toDart;
  return switch (result) {
    'ready' => PwaUpdateCheckStatus.ready,
    'reload-needed' => PwaUpdateCheckStatus.reloadNeeded,
    'up-to-date' => PwaUpdateCheckStatus.upToDate,
    _ => PwaUpdateCheckStatus.unsupported,
  };
}

void reloadPwaPage() {
  if (_reloadPageFn != null) _reloadPage();
}
