import 'dart:js_interop';

@JS('FinanceCompassLedgerCache.read')
external JSPromise<JSString?> _read();

@JS('FinanceCompassLedgerCache.write')
external JSPromise<JSAny?> _write(JSString payload);

@JS('FinanceCompassLedgerCache.clear')
external JSPromise<JSAny?> _clear();

Future<String?> readCache() async {
  final value = await _read().toDart;
  return value?.toDart;
}

Future<void> writeCache(String payload) async {
  await _write(payload.toJS).toDart;
}

Future<void> clearCache() async {
  await _clear().toDart;
}
