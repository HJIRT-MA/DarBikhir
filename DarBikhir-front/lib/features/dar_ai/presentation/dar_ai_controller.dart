import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../explore/models/explore.dart';
import '../data/dar_ai_repository.dart';
import '../models/dar_ai.dart';

/// A question and its answer.
class Exchange {
  Exchange._(this.question, {required this.isSuggested});

  final String question;
  final bool isSuggested;
  final List<AnswerPart> _parts = [];
  String? _tool;
  String? _error;
  bool _isWriting = true;

  List<AnswerPart> get parts => List.unmodifiable(_parts);

  /// The tool that is running, to say why it takes time.
  String? get tool => _tool;
  String? get error => _error;
  bool get isWriting => _isWriting;
}

/// Lives as long as the app: the conversation is found again after a listing or the map.
/// Nothing is stored on the device.
class DarAiController extends ChangeNotifier {
  DarAiController({required this._repository, this._isSignedIn = _always});

  static bool _always() => true;

  static const maxLength = 500;

  static const _unavailable =
      'DarAI ne répond pas pour le moment. Réessayez dans un instant, '
      'ou utilisez la recherche habituelle.';
  static const _busy =
      'Beaucoup de personnes utilisent DarAI en ce moment. '
      'Réessayez dans une minute.';

  final DarAiRepository _repository;

  /// Every message costs a search or a contact, so DarAI only answers members.
  final bool Function() _isSignedIn;

  /// Called when DarAI opens the map; only while its screen is shown.
  ValueChanged<List<ExplorePin>>? onMapRequested;

  final List<Exchange> _exchanges = [];
  String? _conversationId;
  String? _waitingQuestion;
  CancelToken? _cancelToken;
  bool _isDisposed = false;

  List<Exchange> get exchanges => List.unmodifiable(_exchanges);
  /// Written by a visitor: it is asked as soon as they have signed in.
  String? get waitingQuestion => _waitingQuestion;
  bool get isAnswering => _exchanges.isNotEmpty && _exchanges.last.isWriting;

  Future<void> ask(String text, {bool isSuggested = false}) async {
    final question = text.trim();
    if (question.isEmpty || isAnswering) return;
    if (!_isSignedIn()) {
      _waitingQuestion = question;
      _notify();
      return;
    }
    final exchange = Exchange._(question, isSuggested: isSuggested);
    _exchanges.add(exchange);
    _notify();
    await _answer(exchange);
  }

  /// The last question again, after a failure.
  Future<void> retry() async {
    if (_exchanges.isEmpty || _exchanges.last.error == null) return;
    final failed = _exchanges.removeLast();
    await ask(failed.question, isSuggested: failed.isSuggested);
  }

  Future<void> _answer(Exchange exchange) async {
    final cancelToken = _cancelToken = CancelToken();
    final knownConversation = _conversationId;
    var hasEnded = false;
    try {
      final events = _repository.ask(
        exchange.question,
        conversationId: knownConversation,
        isSuggested: exchange.isSuggested,
        cancelToken: cancelToken,
      );
      await for (final event in events) {
        if (cancelToken.isCancelled) return;
        hasEnded = event is AnswerFinished || event is AnswerFailed;
        _apply(exchange, event);
      }
      if (!hasEnded) exchange._error = _unavailable;
    } on AppException catch (e) {
      if (cancelToken.isCancelled) return;
      if (e.type == AppErrorType.notFound && knownConversation != null) {
        // The server forgets a conversation after an hour: the question starts a new one.
        _conversationId = null;
        return _answer(exchange);
      }
      exchange._error = switch (e.type) {
        AppErrorType.conflict =>
          'DarAI termine sa réponse précédente. Réessayez dans un instant.',
        AppErrorType.tooManyRequests =>
          'Vous avez envoyé beaucoup de messages. Réessayez dans une heure, '
              'ou utilisez la recherche habituelle.',
        AppErrorType.backendUnavailable => _unavailable,
        _ => e.message,
      };
    } catch (_) {
      if (cancelToken.isCancelled) return;
      exchange._error = _unavailable;
    }
    exchange
      .._isWriting = false
      .._tool = null;
    _notify();
  }

  void _apply(Exchange exchange, DarAiEvent event) {
    final parts = exchange._parts;
    switch (event) {
      case AnswerStarted(:final conversationId):
        _conversationId = conversationId;
      case ToolStarted(:final tool):
        exchange._tool = tool;
      case TextWritten(:final text):
        exchange._tool = null;
        // The sentence introduces the buttons, but the server sends them first.
        final end = parts.lastIndexWhere((part) => !part.isButton) + 1;
        final previous = end == 0 ? null : parts[end - 1];
        if (previous is TextPart) {
          parts[end - 1] = TextPart(previous.text + text);
        } else {
          parts.insert(end, TextPart(text.trimLeft()));
        }
      case PartAdded(:final part):
        exchange._tool = null;
        parts.add(part);
        if (part is MapPart) onMapRequested?.call(part.pins);
      case AnswerFailed(:final isBusy):
        exchange._error = isBusy ? _busy : _unavailable;
      case AnswerFinished():
        break;
    }
    _notify();
  }

  /// Returns null on success, or the reason of the failure.
  Future<String?> decide(
    ConfirmationPart confirmation, {
    required bool isAccepted,
    String? message,
  }) async {
    final conversationId = _conversationId;
    if (conversationId == null) return null;
    final sending = confirmation.withStatus(
      ConfirmationStatus.sending,
      message: message,
    );
    _replace(sending);
    try {
      final dealConversationId = await _repository.decide(
        conversationId,
        confirmation.id,
        isAccepted: isAccepted,
        message: message,
      );
      _replace(
        sending.withStatus(
          isAccepted ? ConfirmationStatus.accepted : ConfirmationStatus.refused,
          dealConversationId: dealConversationId,
        ),
      );
      return null;
    } on AppException catch (e) {
      _replace(sending.withStatus(ConfirmationStatus.waiting));
      return e.type == AppErrorType.notFound
          ? 'Cette demande a expiré. Redemandez-la à DarAI.'
          : e.message;
    } catch (_) {
      _replace(sending.withStatus(ConfirmationStatus.waiting));
      return 'Cette action n’a pas pu être faite. Réessayez.';
    }
  }

  void _replace(ConfirmationPart updated) {
    for (final exchange in _exchanges) {
      final index = exchange._parts.indexWhere(
        (part) => part is ConfirmationPart && part.id == updated.id,
      );
      if (index != -1) exchange._parts[index] = updated;
    }
    _notify();
  }

  void startNewConversation() {
    final conversationId = _conversationId;
    _clear();
    if (conversationId != null) {
      // Otherwise the server forgets it by itself.
      unawaited(_repository.forget(conversationId).catchError((Object _) {}));
    }
  }

  /// Nothing of a conversation is left for the next member of this device.
  void onSessionChanged() {
    final question = _isSignedIn() ? _waitingQuestion : null;
    _clear();
    if (question != null) unawaited(ask(question));
  }

  void _clear() {
    _cancelToken?.cancel();
    _cancelToken = null;
    _conversationId = null;
    _waitingQuestion = null;
    _exchanges.clear();
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cancelToken?.cancel();
    super.dispose();
  }
}
