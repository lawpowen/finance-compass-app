import 'dart:async';
import 'dart:convert';

import 'ai_chat_transport.dart';
import 'ai_chat_transport_native.dart'
    if (dart.library.js_interop) 'ai_chat_transport_web.dart' as platform;

class AiChatStatus {
  const AiChatStatus({required this.enabled, this.provider});
  final bool enabled;
  final String? provider;
}

enum AiChatEventType { status, delta, refused, done, error }

class AiChatEvent {
  const AiChatEvent(
    this.type, {
    this.seq,
    this.text = '',
    this.reason,
    this.code,
    this.revision,
    this.asOf,
    this.toolsUsed = const [],
  });

  final AiChatEventType type;
  final int? seq;
  final String text;
  final String? reason;
  final String? code;
  final int? revision;
  final String? asOf;
  final List<String> toolsUsed;
}

class AiChatThreadSummary {
  const AiChatThreadSummary({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.lastRevision,
    this.lastAsOf,
    this.messageCount = 0,
  });

  final String id;
  final String title;
  final int createdAt;
  final int updatedAt;
  final int? lastRevision;
  final String? lastAsOf;
  final int messageCount;
}

class AiChatSavedMessage {
  const AiChatSavedMessage({
    required this.id,
    required this.role,
    required this.content,
    this.refusalReason,
    required this.createdAt,
  });

  final int id;
  final String role;
  final String content;
  final String? refusalReason;
  final int createdAt;
}

class AiChatThreadDetail {
  const AiChatThreadDetail({required this.thread, required this.messages});

  final AiChatThreadSummary thread;
  final List<AiChatSavedMessage> messages;
}

class AiStartedJob {
  const AiStartedJob({required this.jobId, this.threadId});

  final String jobId;
  final String? threadId;
}

class AiChatJobSnapshot {
  const AiChatJobSnapshot({
    required this.jobId,
    this.threadId,
    required this.question,
    required this.status,
    this.statusText,
    this.text = '',
    this.refusalReason,
    this.errorCode,
    this.errorMessage,
    this.revision,
    this.asOf,
    this.toolsUsed = const [],
    this.lastSeq = 0,
  });

  final String jobId;
  final String? threadId;
  final String question;
  final String status;
  final String? statusText;
  final String text;
  final String? refusalReason;
  final String? errorCode;
  final String? errorMessage;
  final int? revision;
  final String? asOf;
  final List<String> toolsUsed;
  final int lastSeq;
}

class AiChatException implements Exception {
  const AiChatException(this.code, this.message, {this.statusCode});
  final String code;
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

const _invalidResponse = AiChatException('invalid_response', '助手响应格式异常，请重试。');
const _timeout = AiChatException('timeout', '助手响应超时，请重试。');
const _closed = AiChatException('closed', '助手会话已关闭。');
const _network = AiChatException('network', '无法连接理财助手，请检查网络后重试。');

class AiChatClient {
  AiChatClient({
    Uri? baseUri,
    AiChatRequest Function()? openRequest,
    Duration statusTimeout = const Duration(seconds: 12),
    Duration chatTimeout = const Duration(seconds: 125),
    this.supportsBackgroundJobs = false,
  })  : _baseUri = baseUri ?? Uri.base,
        _openRequest = openRequest ?? platform.openAiChatRequest,
        _statusTimeout = statusTimeout,
        _chatTimeout = chatTimeout;

  final Uri _baseUri;
  final AiChatRequest Function() _openRequest;
  final Duration _statusTimeout;
  final Duration _chatTimeout;
  final bool supportsBackgroundJobs;
  final Set<void Function()> _active = {};
  bool _isClosed = false;

  Future<AiChatStatus> status(String accountId) async {
    if (_isClosed) throw _closed;
    final request = _openRequest();
    final abort = request.abort;
    _active.add(abort);
    try {
      return await _loadStatus(request, accountId).timeout(_statusTimeout);
    } on TimeoutException {
      throw _timeout;
    } on FormatException {
      throw _invalidResponse;
    } on AiChatException {
      rethrow;
    } catch (_) {
      throw _isClosed ? _closed : _network;
    } finally {
      if (_active.remove(abort)) abort();
    }
  }

  Future<AiChatStatus> _loadStatus(
      AiChatRequest request, String accountId) async {
    final response = await request.send(
      'GET',
      _baseUri.resolve('/api/sync/v1/ai/status'),
      {'Accept': 'application/json', 'X-Finance-Account': accountId},
    );
    _checkResponse(response, 'application/json');
    final bytes = <int>[];
    await for (final chunk in response.body) {
      if (bytes.length + chunk.length > 8192) throw _invalidResponse;
      bytes.addAll(chunk);
    }
    final data = jsonDecode(utf8.decode(bytes));
    if (data case {'enabled': false}) return const AiChatStatus(enabled: false);
    if (data
        case {
          'enabled': true,
          'streaming': true,
          'provider': String provider
        }) {
      return AiChatStatus(enabled: true, provider: provider);
    }
    throw _invalidResponse;
  }

  Future<AiStartedJob> startJob({
    required String accountId,
    required String message,
    List<Map<String, String>> history = const [],
    String? timezone,
    String? threadId,
  }) async {
    if (_isClosed) throw _closed;
    final request = _openRequest();
    final abort = request.abort;
    _active.add(abort);
    try {
      final payload = <String, Object?>{
        'message': message,
        'history': history,
        'timezone': timezone ?? platform.localTimezone(),
        if (threadId != null) 'threadId': threadId,
      };
      final response = await request
          .send(
            'POST',
            _baseUri.resolve('/api/sync/v1/ai/jobs'),
            {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
              'X-Finance-Account': accountId,
            },
            jsonEncode(payload),
          )
          .timeout(_statusTimeout);
      _checkStatus(response,
          expectedStatus: 201, expectedType: 'application/json');
      final bytes = <int>[];
      await for (final chunk in response.body.timeout(_statusTimeout)) {
        if (bytes.length + chunk.length > 8192) throw _invalidResponse;
        bytes.addAll(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes));
      if (data case {'jobId': String jobId} when jobId.isNotEmpty) {
        final returnedThread = data['threadId'];
        return AiStartedJob(
          jobId: jobId,
          threadId: returnedThread is String && returnedThread.isNotEmpty
              ? returnedThread
              : null,
        );
      }
      throw _invalidResponse;
    } on TimeoutException {
      throw _timeout;
    } on FormatException {
      throw _invalidResponse;
    } on AiChatException {
      rethrow;
    } catch (_) {
      throw _isClosed ? _closed : _network;
    } finally {
      if (_active.remove(abort)) abort();
    }
  }

  Future<List<AiChatThreadSummary>> listThreads(String accountId) async {
    if (_isClosed) throw _closed;
    final request = _openRequest();
    final abort = request.abort;
    _active.add(abort);
    try {
      final response = await request.send(
        'GET',
        _baseUri.resolve('/api/sync/v1/ai/threads'),
        {'Accept': 'application/json', 'X-Finance-Account': accountId},
      ).timeout(_statusTimeout);
      _checkResponse(response, 'application/json');
      final bytes = <int>[];
      await for (final chunk in response.body.timeout(_statusTimeout)) {
        if (bytes.length + chunk.length > 128 * 1024) throw _invalidResponse;
        bytes.addAll(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes));
      if (data case {'threads': List rawList}) {
        return List<AiChatThreadSummary>.unmodifiable(
          rawList.map(_parseThreadSummary),
        );
      }
      throw _invalidResponse;
    } on TimeoutException {
      throw _timeout;
    } on FormatException {
      throw _invalidResponse;
    } on AiChatException {
      rethrow;
    } catch (_) {
      throw _isClosed ? _closed : _network;
    } finally {
      if (_active.remove(abort)) abort();
    }
  }

  Future<AiChatThreadDetail?> loadThread(
    String accountId,
    String threadId,
  ) async {
    if (_isClosed) throw _closed;
    final request = _openRequest();
    final abort = request.abort;
    _active.add(abort);
    try {
      final response = await request.send(
        'GET',
        _baseUri.resolve('/api/sync/v1/ai/threads/$threadId'),
        {'Accept': 'application/json', 'X-Finance-Account': accountId},
      ).timeout(_statusTimeout);
      if (response.statusCode == 404) return null;
      _checkResponse(response, 'application/json');
      final bytes = <int>[];
      await for (final chunk in response.body.timeout(_statusTimeout)) {
        if (bytes.length + chunk.length > 2 * 1024 * 1024) {
          throw _invalidResponse;
        }
        bytes.addAll(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes));
      if (data case {'thread': Object rawThread, 'messages': List rawMsgs}) {
        return AiChatThreadDetail(
          thread: _parseThreadSummary(rawThread),
          messages: List<AiChatSavedMessage>.unmodifiable(
            rawMsgs.map(_parseSavedMessage),
          ),
        );
      }
      throw _invalidResponse;
    } on TimeoutException {
      throw _timeout;
    } on FormatException {
      throw _invalidResponse;
    } on AiChatException {
      rethrow;
    } catch (_) {
      throw _isClosed ? _closed : _network;
    } finally {
      if (_active.remove(abort)) abort();
    }
  }

  Future<bool> deleteThread(String accountId, String threadId) async {
    if (_isClosed) throw _closed;
    final request = _openRequest();
    final abort = request.abort;
    _active.add(abort);
    try {
      final response = await request.send(
        'DELETE',
        _baseUri.resolve('/api/sync/v1/ai/threads/$threadId'),
        {'X-Finance-Account': accountId},
      ).timeout(_statusTimeout);
      if (response.statusCode == 404) return false;
      if (response.statusCode == 204) return true;
      _checkStatus(response, expectedStatus: 204, expectedType: 'text/plain');
      return true;
    } on TimeoutException {
      throw _timeout;
    } on AiChatException {
      rethrow;
    } catch (_) {
      throw _isClosed ? _closed : _network;
    } finally {
      if (_active.remove(abort)) abort();
    }
  }

  Stream<AiChatEvent> streamJob({
    required String accountId,
    required String jobId,
    int after = 0,
  }) {
    late final StreamController<AiChatEvent> output;
    AiChatRequest? request;
    Timer? deadline;
    bool finished = false;

    void finish([AiChatException? error]) {
      if (finished) return;
      finished = true;
      deadline?.cancel();
      request?.abort();
      _active.remove(finish);
      if (error != null) output.addError(error);
      unawaited(output.close());
    }

    Future<void> start() async {
      if (_isClosed) {
        finish(_closed);
        return;
      }
      try {
        request = _openRequest();
        _active.add(finish);
        deadline = Timer(_chatTimeout, () => finish(_timeout));
        final uri = _baseUri.resolve(
          '/api/sync/v1/ai/jobs/$jobId/stream${after > 0 ? '?after=$after' : ''}',
        );
        final response = await request!.send(
          'GET',
          uri,
          {
            'Accept': 'text/event-stream',
            'X-Finance-Account': accountId,
          },
        );
        if (finished) return;
        _checkResponse(response, 'text/event-stream');
        await for (final event in parseAiChatEvents(response.body)) {
          if (finished) return;
          output.add(event);
        }
        finish();
      } on AiChatException catch (error) {
        finish(error);
      } on FormatException {
        finish(_invalidResponse);
      } catch (_) {
        finish(_network);
      }
    }

    output = StreamController<AiChatEvent>(onListen: start, onCancel: finish);
    return output.stream;
  }

  Future<void> cancelJob({
    required String accountId,
    required String jobId,
  }) async {
    if (_isClosed) return;
    final request = _openRequest();
    final abort = request.abort;
    _active.add(abort);
    try {
      await request.send(
        'POST',
        _baseUri.resolve('/api/sync/v1/ai/jobs/$jobId/cancel'),
        {'X-Finance-Account': accountId},
      ).timeout(_statusTimeout);
    } catch (_) {
      // Best-effort cancellation on stop/clear/logout.
    } finally {
      if (_active.remove(abort)) abort();
    }
  }

  Future<AiChatJobSnapshot?> latestJob(String accountId) async {
    if (_isClosed) throw _closed;
    final request = _openRequest();
    final abort = request.abort;
    _active.add(abort);
    try {
      final response = await request.send(
        'GET',
        _baseUri.resolve('/api/sync/v1/ai/jobs/latest'),
        {'Accept': 'application/json', 'X-Finance-Account': accountId},
      ).timeout(_statusTimeout);
      _checkResponse(response, 'application/json');
      final bytes = <int>[];
      await for (final chunk in response.body.timeout(_statusTimeout)) {
        if (bytes.length + chunk.length > 128 * 1024) throw _invalidResponse;
        bytes.addAll(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes));
      if (data case {'job': null}) return null;
      if (data
          case {
            'job': {
              'jobId': String jobId,
              'question': String question,
              'status': String status,
              'text': String text,
              'lastSeq': int lastSeq,
            }
          }) {
        final rawJob = data['job'] as Map<String, dynamic>;
        final rawTools = rawJob['toolsUsed'];
        final tools = rawTools is List && rawTools.every((e) => e is String)
            ? List<String>.unmodifiable(rawTools.cast<String>())
            : const <String>[];
        return AiChatJobSnapshot(
          jobId: jobId,
          threadId: rawJob['threadId'] as String?,
          question: question,
          status: status,
          statusText: rawJob['statusText'] as String?,
          text: text,
          refusalReason: rawJob['refusalReason'] as String?,
          errorCode: rawJob['errorCode'] as String?,
          errorMessage: rawJob['errorMessage'] as String?,
          revision: rawJob['revision'] as int?,
          asOf: rawJob['asOf'] as String?,
          toolsUsed: tools,
          lastSeq: lastSeq,
        );
      }
      throw _invalidResponse;
    } on TimeoutException {
      throw _timeout;
    } on FormatException {
      throw _invalidResponse;
    } on AiChatException {
      rethrow;
    } catch (_) {
      throw _isClosed ? _closed : _network;
    } finally {
      if (_active.remove(abort)) abort();
    }
  }

  Stream<AiChatEvent> chat({
    required String accountId,
    required String message,
    List<Map<String, String>> history = const [],
    String? timezone,
  }) {
    late final StreamController<AiChatEvent> output;
    AiChatRequest? request;
    Timer? deadline;
    bool finished = false;

    void finish([AiChatException? error]) {
      if (finished) return;
      finished = true;
      deadline?.cancel();
      request?.abort();
      _active.remove(finish);
      if (error != null) output.addError(error);
      unawaited(output.close());
    }

    Future<void> start() async {
      if (_isClosed) {
        finish(_closed);
        return;
      }
      try {
        request = _openRequest();
        _active.add(finish);
        deadline = Timer(_chatTimeout, () => finish(_timeout));
        final response = await request!.send(
          'POST',
          _baseUri.resolve('/api/sync/v1/ai/chat'),
          {
            'Accept': 'text/event-stream',
            'Content-Type': 'application/json; charset=utf-8',
            'X-Finance-Account': accountId,
          },
          jsonEncode({
            'message': message,
            'history': history,
            'timezone': timezone ?? platform.localTimezone(),
          }),
        );
        if (finished) return;
        _checkResponse(response, 'text/event-stream');
        await for (final event in parseAiChatEvents(response.body)) {
          if (finished) return;
          output.add(event);
        }
        finish();
      } on AiChatException catch (error) {
        finish(error);
      } on FormatException {
        finish(_invalidResponse);
      } catch (_) {
        finish(_network);
      }
    }

    // An async* generator cannot abort a pending fetch/read until its await
    // resolves. Calling the transport directly also covers stopping pre-headers.
    output = StreamController<AiChatEvent>(onListen: start, onCancel: finish);
    return output.stream;
  }

  void close() {
    _isClosed = true;
    for (final abort in _active.toList()) {
      abort();
    }
    _active.clear();
  }
}

AiChatThreadSummary _parseThreadSummary(Object? raw) {
  if (raw
      case {
        'id': String id,
        'title': String title,
        'createdAt': int createdAt,
        'updatedAt': int updatedAt,
      }) {
    final map = raw as Map<String, dynamic>;
    return AiChatThreadSummary(
      id: id,
      title: title,
      createdAt: createdAt,
      updatedAt: updatedAt,
      lastRevision: map['lastRevision'] as int?,
      lastAsOf: map['lastAsOf'] as String?,
      messageCount: (map['messageCount'] as int?) ?? 0,
    );
  }
  throw _invalidResponse;
}

AiChatSavedMessage _parseSavedMessage(Object? raw) {
  if (raw
      case {
        'id': int id,
        'role': String role,
        'content': String content,
        'createdAt': int createdAt,
      } when role == 'user' || role == 'assistant') {
    final map = raw as Map<String, dynamic>;
    return AiChatSavedMessage(
      id: id,
      role: role,
      content: content,
      refusalReason: map['refusalReason'] as String?,
      createdAt: createdAt,
    );
  }
  throw _invalidResponse;
}

void _checkResponse(AiChatResponse response, String expectedType) =>
    _checkStatus(response, expectedStatus: 200, expectedType: expectedType);

void _checkStatus(
  AiChatResponse response, {
  required int expectedStatus,
  required String expectedType,
}) {
  if (response.statusCode != expectedStatus) {
    final (code, message) = switch (response.statusCode) {
      401 => ('unauthorized', '登录已过期，请重新登录。'),
      403 => ('forbidden', '当前请求未获授权。'),
      404 => ('not_found', '当前对话任务已过期，请重新提问。'),
      409 => ('account_changed', '账本账号已切换，请重新进入理财助手。'),
      400 || 413 => ('invalid_input', '消息或对话记录超出限制，请缩短后重试。'),
      429 => ('rate_limited', '当前请求较多，请稍后重试。'),
      503 => ('unavailable', '理财助手暂不可用。'),
      _ => ('http_error', '理财助手请求失败，请稍后重试。'),
    };
    throw AiChatException(code, message, statusCode: response.statusCode);
  }
  if (response.contentType?.split(';').first.trim().toLowerCase() !=
      expectedType) {
    throw _invalidResponse;
  }
}

/// The UTF-8 and line decoders keep incomplete characters and CRLF pairs across
/// chunks. Only a blank line dispatches an SSE event.
Stream<AiChatEvent> parseAiChatEvents(Stream<List<int>> bytes) async* {
  var size = 0;
  final bounded = bytes.map((chunk) {
    size += chunk.length;
    if (size > 1024 * 1024) throw _invalidResponse;
    return chunk;
  });
  var name = '';
  int? seq;
  final data = <String>[];
  await for (final line
      in bounded.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      final type = _eventTypes[name];
      if (type != null && data.isNotEmpty) {
        final event = _decodeEvent(type, data.join('\n'), seq: seq);
        yield event;
        if (type == AiChatEventType.done || type == AiChatEventType.error) {
          return;
        }
      }
      name = '';
      seq = null;
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue;
    final colon = line.indexOf(':');
    final field = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    if (field == 'event') name = value;
    if (field == 'id') seq = int.tryParse(value);
    if (field == 'data') data.add(value);
  }
  throw const AiChatException('incomplete', '连接已中断，回复尚未完成。');
}

final _eventTypes = {
  for (final type in AiChatEventType.values) type.name: type
};

AiChatEvent _decodeEvent(AiChatEventType type, String json, {int? seq}) {
  final data = jsonDecode(json);
  return switch ((type, data)) {
    (AiChatEventType.status || AiChatEventType.delta, {'text': String text}) =>
      AiChatEvent(type, seq: seq, text: text),
    (AiChatEventType.refused, {'reason': String reason, 'text': String text}) =>
      AiChatEvent(type, seq: seq, reason: reason, text: text),
    (AiChatEventType.error, {'code': String code, 'message': String message}) =>
      AiChatEvent(type, seq: seq, code: code, text: message),
    (
      AiChatEventType.done,
      {'revision': int? revision, 'asOf': String asOf, 'toolsUsed': List used}
    )
        when used.every((entry) => entry is String) =>
      AiChatEvent(type,
          seq: seq,
          revision: revision,
          asOf: asOf,
          toolsUsed: List<String>.unmodifiable(used)),
    _ => throw _invalidResponse,
  };
}
