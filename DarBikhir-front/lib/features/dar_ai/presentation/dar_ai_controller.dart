import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../explore/models/explore.dart';
import '../../listings/data/listing_repository.dart';
import '../../listings/data/photo_picker.dart';
import '../data/dar_ai_repository.dart';
import '../models/dar_ai.dart';
import 'dar_ai_words.dart';

/// A question and its answer.
class Exchange {
  Exchange._(
    this.question, {
    required this.isSuggested,
    required this._language,
  });

  final String question;
  final bool isSuggested;
  final List<AnswerPart> _parts = [];
  DarAiLanguage _language;
  String? _tool;
  String? _error;
  bool _isWriting = true;

  /// What the app writes around this answer.
  DarAiWords get words => DarAiWords(_language);
  List<AnswerPart> get parts => List.unmodifiable(_parts);

  /// The tool that is running, to say why it takes time.
  String? get tool => _tool;
  String? get error => _error;
  bool get isWriting => _isWriting;
}

/// Lives as long as the app: the conversation is found again after a listing or the map.
/// Nothing is stored on the device.
class DarAiController extends ChangeNotifier {
  DarAiController({
    required this._repository,
    this._listings,
    this._isSignedIn = _always,
    this.onActionDone,
  });

  static bool _always() => true;

  static const maxLength = 500;

  final DarAiRepository _repository;

  /// Sends the photos of a new listing, which do not go through DarAI.
  final ListingRepository? _listings;

  /// Every message costs a search or a contact, so DarAI only answers members.
  final bool Function() _isSignedIn;

  /// Called with the name of an action that the server confirmed, so that the other screens follow.
  final ValueChanged<String>? onActionDone;

  /// Called when the member asked for a screen or created a community; only while the
  /// screen of DarAI is shown.
  ValueChanged<String>? onScreenRequested;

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
    final exchange = Exchange._(
      question,
      isSuggested: isSuggested,
      language: _exchanges.lastOrNull?._language ?? DarAiLanguage.french,
    );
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
      if (!hasEnded) exchange._error = exchange.words.say('unavailable');
    } on AppException catch (e) {
      if (cancelToken.isCancelled) return;
      if (e.type == AppErrorType.notFound && knownConversation != null) {
        // The server forgets a conversation after an hour: the question starts a new one.
        _conversationId = null;
        return _answer(exchange);
      }
      exchange._error = switch (e.type) {
        AppErrorType.conflict => exchange.words.say('stillAnswering'),
        AppErrorType.tooManyRequests => exchange.words.say('tooMany'),
        AppErrorType.backendUnavailable => exchange.words.say('unavailable'),
        _ => e.message,
      };
    } catch (_) {
      if (cancelToken.isCancelled) return;
      exchange._error = exchange.words.say('unavailable');
    }
    exchange
      .._isWriting = false
      .._tool = null;
    _notify();
  }

  void _apply(Exchange exchange, DarAiEvent event) {
    final parts = exchange._parts;
    switch (event) {
      case AnswerStarted(:final conversationId, :final language):
        _conversationId = conversationId;
        exchange._language = language;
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
        if (part is ScreenPart && part.opens) {
          onScreenRequested?.call(part.route);
        }
      case AnswerFailed(:final isBusy):
        exchange._error = exchange.words.say(isBusy ? 'busy' : 'unavailable');
      case AnswerFinished():
        break;
    }
    _notify();
  }

  /// Runs what the card shows, once: a second tap while it runs changes nothing.
  Future<void> decide(String confirmationId, {required bool isAccepted}) async {
    final card = _confirmation(confirmationId);
    final conversationId = _conversationId;
    if (card == null ||
        conversationId == null ||
        card.status != ConfirmationStatus.waiting) {
      return;
    }
    if (isAccepted && card.needsPhoto && card.photos.isEmpty) {
      _replace(card.id, card.copyWith(error: card.label('photoNeeded')));
      return;
    }
    _replace(card.id, card.copyWith(status: ConfirmationStatus.sending));
    try {
      final outcome = await _repository.decide(
        conversationId,
        card.id,
        isAccepted: isAccepted,
      );
      final isDraft = outcome.draftListingId != null;
      final done = card.copyWith(
        status: isDraft
            ? ConfirmationStatus.sending
            : isAccepted
                ? ConfirmationStatus.accepted
                : ConfirmationStatus.refused,
        outcome: outcome,
        isPublished: !isDraft,
      );
      _replace(card.id, done);
      if (isAccepted) onActionDone?.call(card.action);
      if (_exchanges.isNotEmpty && outcome.next.isNotEmpty) {
        final parts = _exchanges.last._parts;
        for (final event in outcome.next) {
          if (event case TextWritten(:final text)) parts.add(TextPart(text));
          if (event case PartAdded(:final part)) parts.add(part);
        }
        _notify();
      }
      if (isDraft) await _publish(done);
      // A new community opens at once. The conversation waits behind it.
      if (isAccepted && card.action == ConfirmationPart.createCommunity) {
        if (outcome.route case final route?) onScreenRequested?.call(route);
      }
    } on AppException catch (e) {
      _fail(card, e);
    } catch (_) {
      _replace(card.id, card.copyWith(error: _wordsOf(card.id).say('notDone')));
    }
  }

  /// The photos first, because a listing without a photo cannot be online.
  Future<void> publishAgain(String confirmationId) async {
    final card = _confirmation(confirmationId);
    if (card == null ||
        card.isPublished ||
        card.status != ConfirmationStatus.accepted) {
      return;
    }
    final sending = card.copyWith(status: ConfirmationStatus.sending);
    _replace(card.id, sending);
    await _publish(sending);
  }

  Future<void> _publish(ConfirmationPart card) async {
    var waiting = card.photos;
    String? error;
    try {
      final listingId = card.outcome!.draftListingId!;
      while (waiting.isNotEmpty) {
        await _listings!.addPhoto(
          listingId,
          waiting.first.bytes,
          waiting.first.name,
        );
        // Not sent twice when the member tries again.
        waiting = waiting.sublist(1);
      }
      await _listings!.publish(listingId);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = _wordsOf(card.id).say('notDone');
    }
    _replace(
      card.id,
      card.copyWith(
        status: ConfirmationStatus.accepted,
        photos: waiting,
        isPublished: error == null,
        error: error,
      ),
    );
    if (error == null) onActionDone?.call(card.action);
  }

  void choosePhotos(String confirmationId, List<PickedPhoto> photos) {
    final card = _confirmation(confirmationId);
    if (card == null || photos.isEmpty) return;
    _replace(card.id, card.copyWith(photos: photos));
  }

  /// Returns the problem of each refused value; empty once the card is changed.
  Future<Map<String, String>> edit(
    String confirmationId,
    Map<String, String> values,
  ) async {
    final card = _confirmation(confirmationId);
    final conversationId = _conversationId;
    if (card == null ||
        conversationId == null ||
        card.status != ConfirmationStatus.waiting) {
      return const {};
    }
    _replace(card.id, card.copyWith(status: ConfirmationStatus.sending));
    try {
      final edited = await _repository.edit(conversationId, card.id, values);
      _replace(card.id, edited.card?.copyWith(photos: card.photos) ?? card);
      return edited.problems;
    } on AppException catch (e) {
      _fail(card, e);
    } catch (_) {
      _replace(card.id, card.copyWith(error: _wordsOf(card.id).say('notDone')));
    }
    return const {};
  }

  void _fail(ConfirmationPart card, AppException e) {
    // The server no longer has this card. Any other reason is about the action itself.
    final isExpired = e.type == AppErrorType.notFound &&
        const {'Confirmation not found', 'Conversation not found'}
            .contains(e.serverMessage);
    final isExplained = switch (e.type) {
      AppErrorType.notFound ||
      AppErrorType.conflict ||
      AppErrorType.tooManyRequests ||
      AppErrorType.unknown =>
        true,
      AppErrorType.forbidden => e.message == AppException.forbidden().message,
      _ => false,
    };
    _replace(
      card.id,
      card.copyWith(
        status:
            isExpired ? ConfirmationStatus.expired : ConfirmationStatus.waiting,
        error: isExpired
            ? _wordsOf(card.id).say('expired')
            : isExplained
                ? e.serverMessage ?? e.message
                : e.message,
      ),
    );
  }

  DarAiWords _wordsOf(String confirmationId) => _exchanges
      .firstWhere(
        (exchange) => exchange._parts.any(
          (part) => part is ConfirmationPart && part.id == confirmationId,
        ),
        orElse: () => _exchanges.last,
      )
      .words;

  ConfirmationPart? _confirmation(String id) => _exchanges
      .expand((exchange) => exchange._parts)
      .whereType<ConfirmationPart>()
      .where((card) => card.id == id)
      .firstOrNull;

  void _replace(String id, ConfirmationPart updated) {
    for (final exchange in _exchanges) {
      final index = exchange._parts.indexWhere(
        (part) => part is ConfirmationPart && part.id == id,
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
