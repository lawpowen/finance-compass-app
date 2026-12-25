import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/ai_chat_client.dart';
import '../sync/ledger_sync.dart';
import 'repository_provider.dart';

enum AiChatAvailability { offline, checking, disabled, ready, unavailable }

enum AiChatRole { user, assistant }

class AiChatMessage {
  const AiChatMessage({
    required this.role,
    required this.text,
    this.refusalReason,
  });

  final AiChatRole role;
  final String text;
  final String? refusalReason;
}

class AiChatState {
  const AiChatState({
    this.availability = AiChatAvailability.offline,
    this.messages = const [],
    this.threads = const [],
    this.activeThreadId,
    this.generating = false,
    this.statusText,
    this.errorText,
    this.hasPending = false,
    this.revision,
    this.asOf,
  });

  final AiChatAvailability availability;
  final List<AiChatMessage> messages;
  final List<AiChatThreadSummary> threads;
  final String? activeThreadId;
  final bool generating;
  final String? statusText;
  final String? errorText;
  final bool hasPending;
  final int? revision;
  final String? asOf;

  AiChatState _update({
    AiChatAvailability? availability,
    List<AiChatMessage>? messages,
    List<AiChatThreadSummary>? threads,
    String? activeThreadId,
    bool clearActiveThread = false,
    bool? generating,
    String? statusText,
    String? errorText,
    bool clearFeedback = false,
    bool? hasPending,
    int? revision,
    String? asOf,
    bool clearMeta = false,
  }) =>
      AiChatState(
        availability: availability ?? this.availability,
        messages:
            messages == null ? this.messages : List.unmodifiable(messages),
        threads: threads == null ? this.threads : List.unmodifiable(threads),
        activeThreadId:
            clearActiveThread ? null : (activeThreadId ?? this.activeThreadId),
        generating: generating ?? this.generating,
        statusText: statusText ?? (clearFeedback ? null : this.statusText),
        errorText: errorText ?? (clearFeedback ? null : this.errorText),
        hasPending: hasPending ?? this.hasPending,
        revision: clearMeta ? revision : (revision ?? this.revision),
        asOf: clearMeta ? asOf : (asOf ?? this.asOf),
      );
}

final aiChatClientFactoryProvider = Provider<AiChatClient Function(Uri)>(
  (ref) =>
      (origin) => AiChatClient(baseUri: origin, supportsBackgroundJobs: true),
);

// Keep history across navigation, scoped to this particular hosted login.
final aiChatProvider = NotifierProvider<AiChatController, AiChatState>(
  AiChatController.new,
  dependencies: [ledgerSyncSessionProvider, aiChatClientFactoryProvider],
);

class AiChatController extends Notifier<AiChatState> {
  LedgerSyncSession? _session;
  AiChatClient? _client;
  _ChatRequest? _active;
  int _statusAttempt = 0;
  int _viewEpoch = 0;
  bool _expired = false;
  final _completedTurns = <({String question, String answer})>[];

  @override
  AiChatState build() {
    final session = ref.watch(ledgerSyncSessionProvider);
    if (session == null) return const AiChatState();
    final client = ref.watch(aiChatClientFactoryProvider)(session.api.origin);
    _client = client;
    _session = session;
    _expired = session.authenticationExpired || session.accountMismatch;
    session.addListener(_sessionChanged);
    ref.onDispose(() {
      _session = null;
      _client = null;
      _statusAttempt++;
      _finishRequest();
      _completedTurns.clear();
      session.removeListener(_sessionChanged);
      client.close();
    });
    if (_expired) return _expiredState(session);
    scheduleMicrotask(() {
      if (identical(_client, client)) unawaited(retryStatus());
    });
    return AiChatState(
      availability: AiChatAvailability.checking,
      hasPending: session.hasPending,
    );
  }

  static AiChatState _expiredState(LedgerSyncSession session) => AiChatState(
        availability: AiChatAvailability.unavailable,
        errorText:
            session.accountMismatch ? '登录账号已切换，请重新打开账本。' : '登录已过期，请重新登录。',
      );

  void _sessionChanged() {
    final session = _session;
    if (session == null) return;
    if (session.authenticationExpired || session.accountMismatch) {
      if (!_expired) {
        _expired = true;
        _statusAttempt++;
        _finishRequest();
        _completedTurns.clear();
        state = _expiredState(session);
      }
      return;
    }
    if (_expired) {
      _expired = false;
      unawaited(retryStatus());
    }
    if (state.hasPending != session.hasPending) {
      state = state._update(hasPending: session.hasPending);
    }
    if (!session.hasPending || session.needsRecovery) _active?.endSyncWait();
  }

  Future<void> retryStatus() async {
    final session = _session;
    final client = _client;
    if (session == null || client == null || _expired || state.generating) {
      return;
    }
    final attempt = ++_statusAttempt;
    state = state._update(
        availability: AiChatAvailability.checking, clearFeedback: true);
    try {
      final status = await client.status(session.accountId);
      if (attempt != _statusAttempt) return;
      state = state._update(
          availability: status.enabled
              ? AiChatAvailability.ready
              : AiChatAvailability.disabled);
      if (status.enabled &&
          client.supportsBackgroundJobs &&
          state.messages.isEmpty &&
          state.activeThreadId == null &&
          _active == null) {
        unawaited(_recoverLatestJob(session, client));
      }
    } catch (error) {
      if (attempt != _statusAttempt || _handleAuthError(error, session)) return;
      state = state._update(
          availability: AiChatAvailability.unavailable,
          errorText: '暂时无法连接理财助手，请重试。');
    }
  }

  bool _handleAuthError(Object error, LedgerSyncSession session) {
    if (error is! AiChatException) return false;
    final status = switch (error.code) {
      'unauthorized' => 401,
      'account_changed' => 409,
      _ => error.statusCode,
    };
    if (status != 401 && status != 409) return false;
    session.markAuthenticationExpired(SyncException(error.message,
        status: status, code: status == 409 ? 'account_changed' : error.code));
    return true;
  }

  Future<void> send(String input) async {
    final session = _session;
    final client = _client;
    if (session == null ||
        client == null ||
        state.availability != AiChatAvailability.ready ||
        _active != null) {
      return;
    }
    final question = input.trim();
    if (question.isEmpty || question.runes.length > 1000) {
      state =
          state._update(errorText: '问题长度需为 1 至 1000 个字符。', clearFeedback: true);
      return;
    }
    if (_invalidControls.hasMatch(question)) {
      state = state._update(errorText: '问题中含有无法发送的控制字符。', clearFeedback: true);
      return;
    }
    final request = _ChatRequest();
    _active = request;
    state = state._update(
      messages: [
        ...state.messages,
        AiChatMessage(role: AiChatRole.user, text: question),
        const AiChatMessage(role: AiChatRole.assistant, text: '')
      ],
      generating: true,
      clearFeedback: true,
      statusText: session.hasPending ? '正在尝试同步待上传记录…' : '正在读取已同步账本…',
    );
    try {
      if (session.hasPending) {
        session.kickBackgroundSync(immediate: true);
        if (session.hasPending &&
            !session.needsRecovery &&
            identical(_active, request)) {
          await request.waitForSync();
        }
      }
      if (!identical(_active, request)) return;
      state = state._update(
          hasPending: session.hasPending, statusText: '正在读取已同步账本…');
      if (client.supportsBackgroundJobs) {
        final started = await client.startJob(
          accountId: session.accountId,
          message: question,
          history: _historyFor(question),
          threadId: state.activeThreadId,
        );
        if (!identical(_active, request)) {
          unawaited(client.cancelJob(
              accountId: session.accountId, jobId: started.jobId));
          return;
        }
        request.jobId = started.jobId;
        if (started.threadId != null &&
            started.threadId != state.activeThreadId) {
          state = state._update(activeThreadId: started.threadId);
        }
        await _consumeJobStream(
          session: session,
          client: client,
          request: request,
          question: question,
          jobId: started.jobId,
        );
        return;
      }
      final stream = client.chat(
          accountId: session.accountId,
          message: question,
          history: _historyFor(question));
      final subscription = stream.listen(
        (event) => _handleEvent(event, request, question, session),
        onError: (Object error) {
          if (!identical(_active, request) ||
              _handleAuthError(error, session)) {
            return;
          }
          _fail(error is AiChatException ? error.message : '连接中断，请重新提问。');
        },
        onDone: () {
          if (identical(_active, request)) _fail('回复传输中断，请重新提问。');
        },
      );
      if (identical(_active, request)) {
        request.subscription = subscription;
      } else {
        unawaited(subscription.cancel());
      }
      await request.finished.future;
    } catch (error) {
      if (!identical(_active, request) || _handleAuthError(error, session)) {
        return;
      }
      _fail(error is AiChatException ? error.message : '连接中断，请重新提问。');
    }
  }

  void _handleEvent(
    AiChatEvent event,
    _ChatRequest request,
    String question,
    LedgerSyncSession session,
  ) {
    if (!identical(_active, request)) return;
    if (event.seq != null && event.seq! > request.lastSeq) {
      request.lastSeq = event.seq!;
    }
    final last = state.messages.last;
    switch (event.type) {
      case AiChatEventType.status:
        state = state._update(statusText: event.text);
      case AiChatEventType.delta:
        if (last.refusalReason == null) _reply(last.text + event.text);
      case AiChatEventType.refused:
        _reply(event.text, refusalReason: event.reason ?? 'refused');
      case AiChatEventType.done:
        final answer =
            String.fromCharCodes(last.text.trim().runes.take(1500)).trim();
        if (last.refusalReason == null &&
            answer.isNotEmpty &&
            !_invalidControls.hasMatch(answer)) {
          _completedTurns.add((question: question, answer: answer));
          if (_completedTurns.length > 8) _completedTurns.removeAt(0);
        }
        _finishRequest();
        state = state._update(
            generating: false,
            clearFeedback: true,
            revision: event.revision,
            asOf: event.asOf);
        if (_client?.supportsBackgroundJobs == true) {
          unawaited(refreshThreads());
        }
      case AiChatEventType.error:
        if (!_handleAuthError(
            AiChatException(event.code ?? '', event.text), session)) {
          _fail(event.text);
        }
    }
  }

  static const _reconnectDelays = [
    Duration(milliseconds: 600),
    Duration(milliseconds: 1500),
    Duration(milliseconds: 3000),
    Duration(milliseconds: 3000),
    Duration(milliseconds: 3000),
    Duration(milliseconds: 3000),
  ];

  bool _isTransientDrop(Object error) =>
      error is AiChatException &&
      (error.code == 'network' || error.code == 'incomplete');

  Future<void> _consumeJobStream({
    required LedgerSyncSession session,
    required AiChatClient client,
    required _ChatRequest request,
    required String question,
    required String jobId,
  }) async {
    var attempts = 0;
    while (identical(_active, request) && !request.finished.isCompleted) {
      final attemptDone = Completer<Object?>();
      final stream = client.streamJob(
        accountId: session.accountId,
        jobId: jobId,
        after: request.lastSeq,
      );
      final subscription = stream.listen(
        (event) {
          attempts = 0;
          _handleEvent(event, request, question, session);
          if (request.finished.isCompleted && !attemptDone.isCompleted) {
            attemptDone.complete(null);
          }
        },
        onError: (Object error) {
          if (!attemptDone.isCompleted) attemptDone.complete(error);
        },
        onDone: () {
          if (!attemptDone.isCompleted) {
            attemptDone.complete(
              request.finished.isCompleted
                  ? null
                  : const AiChatException('incomplete', '连接已中断，回复尚未完成。'),
            );
          }
        },
      );
      if (identical(_active, request)) {
        request.subscription = subscription;
      } else {
        unawaited(subscription.cancel());
        return;
      }
      final error = await Future.any<Object?>([
        attemptDone.future,
        request.finished.future.then((_) => null),
      ]);
      if (!identical(_active, request) || request.finished.isCompleted) return;
      if (error == null) return;
      if (_handleAuthError(error, session)) return;
      if (!_isTransientDrop(error) || attempts >= _reconnectDelays.length) {
        _fail(error is AiChatException ? error.message : '连接中断，请重新提问。');
        return;
      }
      final delay = _reconnectDelays[attempts++];
      state = state._update(statusText: '连接暂时中断，正在自动续接…');
      await request.waitReconnect(delay);
    }
  }

  void onAppResumed() {
    final session = _session;
    final client = _client;
    if (session == null || client == null || !client.supportsBackgroundJobs) {
      return;
    }
    if (_active != null) {
      _active!.wakeReconnect();
      return;
    }
    if (state.availability == AiChatAvailability.ready &&
        state.messages.isEmpty &&
        state.activeThreadId == null) {
      unawaited(_recoverLatestJob(session, client));
    }
  }

  List<AiChatMessage> _mapSavedMessages(List<AiChatSavedMessage> saved) => [
        for (final msg in saved)
          AiChatMessage(
            role: msg.role == 'user' ? AiChatRole.user : AiChatRole.assistant,
            text: msg.content,
            refusalReason: msg.refusalReason,
          ),
      ];

  void _rebuildCompletedTurns(List<AiChatMessage> messages) {
    _completedTurns.clear();
    for (var i = 0; i + 1 < messages.length; i += 2) {
      final user = messages[i];
      final assistant = messages[i + 1];
      if (user.role != AiChatRole.user ||
          assistant.role != AiChatRole.assistant) {
        continue;
      }
      if (assistant.refusalReason != null) continue;
      final answer =
          String.fromCharCodes(assistant.text.trim().runes.take(1500)).trim();
      if (answer.isEmpty || _invalidControls.hasMatch(answer)) continue;
      _completedTurns.add((question: user.text, answer: answer));
    }
    if (_completedTurns.length > 8) {
      _completedTurns.removeRange(0, _completedTurns.length - 8);
    }
  }

  Future<void> refreshThreads() async {
    final session = _session;
    final client = _client;
    if (session == null || client == null || !client.supportsBackgroundJobs) {
      return;
    }
    try {
      final threads = await client.listThreads(session.accountId);
      if (!identical(_session, session) || !identical(_client, client)) return;
      state = state._update(threads: threads);
    } catch (error) {
      _handleAuthError(error, session);
    }
  }

  Future<void> selectThread(String threadId) async {
    final session = _session;
    final client = _client;
    if (session == null || client == null || !client.supportsBackgroundJobs) {
      return;
    }
    final epoch = ++_viewEpoch;
    _finishRequest(cancelServerJob: false);
    state = state._update(
      generating: false,
      clearFeedback: true,
      statusText: '正在加载对话…',
    );
    try {
      final detail = await client.loadThread(session.accountId, threadId);
      if (epoch != _viewEpoch ||
          !identical(_session, session) ||
          !identical(_client, client)) {
        return;
      }
      if (detail == null) {
        state = state._update(
          clearFeedback: true,
          errorText: '该对话已不存在或已删除。',
        );
        unawaited(refreshThreads());
        return;
      }
      final messages = _mapSavedMessages(detail.messages);
      _rebuildCompletedTurns(messages);
      state = state._update(
        activeThreadId: detail.thread.id,
        messages: messages,
        generating: false,
        clearFeedback: true,
        clearMeta: true,
        revision: detail.thread.lastRevision,
        asOf: detail.thread.lastAsOf,
      );
    } catch (error) {
      if (epoch != _viewEpoch || _handleAuthError(error, session)) return;
      state = state._update(
        clearFeedback: true,
        errorText: '无法加载历史对话，请重试。',
      );
    }
  }

  void startNewThread() {
    _viewEpoch++;
    _finishRequest(cancelServerJob: true);
    _completedTurns.clear();
    state = state._update(
      clearActiveThread: true,
      messages: const [],
      generating: false,
      clearFeedback: true,
      clearMeta: true,
    );
  }

  Future<void> deleteThread(String threadId) async {
    final session = _session;
    final client = _client;
    if (session == null || client == null || !client.supportsBackgroundJobs) {
      return;
    }
    try {
      await client.deleteThread(session.accountId, threadId);
      if (!identical(_session, session) || !identical(_client, client)) return;
      final remaining = state.threads.where((t) => t.id != threadId).toList();
      if (state.activeThreadId == threadId) {
        _viewEpoch++;
        _finishRequest(cancelServerJob: true);
        _completedTurns.clear();
        state = state._update(
          threads: remaining,
          clearActiveThread: true,
          messages: const [],
          generating: false,
          clearFeedback: true,
          clearMeta: true,
        );
      } else {
        state = state._update(threads: remaining);
      }
    } catch (error) {
      _handleAuthError(error, session);
    }
  }

  Future<void> _recoverLatestJob(
    LedgerSyncSession session,
    AiChatClient client,
  ) async {
    final epoch = _viewEpoch;
    try {
      final results = await Future.wait<Object?>([
        client
            .listThreads(session.accountId)
            .catchError((Object _) => const <AiChatThreadSummary>[]),
        client
            .latestJob(session.accountId)
            .catchError((Object _) => null),
      ]);
      if (epoch != _viewEpoch ||
          !identical(_session, session) ||
          !identical(_client, client)) {
        return;
      }
      final threads = results[0] as List<AiChatThreadSummary>;
      final job = results[1] as AiChatJobSnapshot?;
      if (threads.isNotEmpty) {
        state = state._update(threads: threads);
      }
      if (_active != null ||
          state.messages.isNotEmpty ||
          state.activeThreadId != null) {
        return;
      }
      if (job != null && job.status == 'running') {
        var priorMessages = const <AiChatMessage>[];
        if (job.threadId != null) {
          final detail = await client
              .loadThread(session.accountId, job.threadId!)
              .catchError((Object _) => null);
          if (epoch != _viewEpoch ||
              !identical(_session, session) ||
              !identical(_client, client) ||
              _active != null) {
            return;
          }
          if (detail != null) {
            priorMessages = _mapSavedMessages(detail.messages);
            _rebuildCompletedTurns(priorMessages);
          }
        }
        final request = _ChatRequest()
          ..jobId = job.jobId
          ..lastSeq = job.lastSeq;
        _active = request;
        state = state._update(
          activeThreadId: job.threadId,
          messages: [
            ...priorMessages,
            AiChatMessage(role: AiChatRole.user, text: job.question),
            AiChatMessage(
              role: AiChatRole.assistant,
              text: job.text,
              refusalReason: job.refusalReason,
            ),
          ],
          generating: true,
          clearFeedback: true,
          statusText: job.statusText ?? '正在续接后台回答…',
        );
        await _consumeJobStream(
          session: session,
          client: client,
          request: request,
          question: job.question,
          jobId: job.jobId,
        );
        return;
      }
      if (threads.isNotEmpty) {
        final detail = await client
            .loadThread(session.accountId, threads.first.id)
            .catchError((Object _) => null);
        if (epoch != _viewEpoch ||
            !identical(_session, session) ||
            !identical(_client, client) ||
            _active != null ||
            state.messages.isNotEmpty) {
          return;
        }
        if (detail != null) {
          final messages = _mapSavedMessages(detail.messages);
          _rebuildCompletedTurns(messages);
          state = state._update(
            activeThreadId: detail.thread.id,
            messages: messages,
            generating: false,
            clearFeedback: true,
            clearMeta: true,
            revision: detail.thread.lastRevision,
            asOf: detail.thread.lastAsOf,
          );
          return;
        }
      }
      if (job != null && (job.status == 'done' || job.status == 'refused')) {
        final answer =
            String.fromCharCodes(job.text.trim().runes.take(1500)).trim();
        if (job.status == 'done' &&
            job.refusalReason == null &&
            answer.isNotEmpty &&
            !_invalidControls.hasMatch(answer)) {
          _completedTurns.add((question: job.question, answer: answer));
          if (_completedTurns.length > 8) _completedTurns.removeAt(0);
        }
        state = state._update(
          activeThreadId: job.threadId,
          messages: [
            AiChatMessage(role: AiChatRole.user, text: job.question),
            AiChatMessage(
              role: AiChatRole.assistant,
              text: job.text,
              refusalReason: job.refusalReason,
            ),
          ],
          generating: false,
          clearFeedback: true,
          revision: job.revision,
          asOf: job.asOf,
        );
      }
    } catch (_) {
      // Best-effort recovery; never block normal chat usage.
    }
  }

  static final _invalidControls = RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]');

  // Include only intact, successful pairs and reserve room for the new question.
  List<Map<String, String>> _historyFor(String question) {
    var remaining = 8000 - question.runes.length;
    final turns = <({String question, String answer})>[];
    for (final turn in _completedTurns.reversed) {
      final length = turn.question.runes.length + turn.answer.runes.length;
      if (length > remaining) break;
      remaining -= length;
      turns.add(turn);
    }
    return [
      for (final turn in turns.reversed) ...[
        {'role': 'user', 'content': turn.question},
        {'role': 'assistant', 'content': turn.answer},
      ],
    ];
  }

  void _reply(String text, {String? refusalReason}) {
    final messages = [...state.messages];
    messages.last = AiChatMessage(
        role: AiChatRole.assistant, text: text, refusalReason: refusalReason);
    state = state._update(messages: messages, clearFeedback: true);
  }

  void _finishRequest({bool cancelServerJob = false}) {
    final request = _active;
    _active = null;
    if (request == null) return;
    request.endSyncWait();
    request.wakeReconnect();
    unawaited(request.subscription?.cancel());
    if (cancelServerJob &&
        request.jobId != null &&
        _session != null &&
        _client != null &&
        _client!.supportsBackgroundJobs) {
      unawaited(_client!
          .cancelJob(accountId: _session!.accountId, jobId: request.jobId!));
    }
    if (!request.finished.isCompleted) request.finished.complete();
  }

  void _fail(String message) {
    _finishRequest();
    state = state._update(
        generating: false, clearFeedback: true, errorText: message);
  }

  void stop() {
    if (_active == null) return;
    _finishRequest(cancelServerJob: true);
    state = state._update(
        generating: false, clearFeedback: true, statusText: '已停止生成');
  }

  void clear() {
    final activeThread = state.activeThreadId;
    final session = _session;
    final client = _client;
    _viewEpoch++;
    _finishRequest(cancelServerJob: true);
    _completedTurns.clear();
    final remaining = activeThread == null
        ? state.threads
        : state.threads.where((t) => t.id != activeThread).toList();
    state = AiChatState(
        availability: state.availability,
        threads: List.unmodifiable(remaining),
        hasPending: state.hasPending,
        errorText: state.availability == AiChatAvailability.unavailable
            ? state.errorText
            : null);
    if (activeThread != null &&
        session != null &&
        client != null &&
        client.supportsBackgroundJobs) {
      unawaited(client
          .deleteThread(session.accountId, activeThread)
          .catchError((Object _) => false));
    }
  }
}

class _ChatRequest {
  final finished = Completer<void>();
  StreamSubscription<AiChatEvent>? subscription;
  String? jobId;
  int lastSeq = 0;
  Completer<void>? _syncWait;
  Timer? _deadline;
  Completer<void>? _reconnectWait;
  Timer? _reconnectTimer;

  Future<void> waitForSync() {
    final wait = _syncWait = Completer<void>();
    _deadline = Timer(const Duration(seconds: 1), endSyncWait);
    return wait.future;
  }

  void endSyncWait() {
    _deadline?.cancel();
    if (_syncWait != null && !_syncWait!.isCompleted) _syncWait!.complete();
    _syncWait = null;
  }

  Future<void> waitReconnect(Duration delay) {
    final wait = _reconnectWait = Completer<void>();
    _reconnectTimer = Timer(delay, wakeReconnect);
    return wait.future;
  }

  void wakeReconnect() {
    _reconnectTimer?.cancel();
    if (_reconnectWait != null && !_reconnectWait!.isCompleted) {
      _reconnectWait!.complete();
    }
    _reconnectWait = null;
  }
}
