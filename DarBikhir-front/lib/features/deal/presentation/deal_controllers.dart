import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/paging/paged_list_controller.dart';
import '../../../shared/paging/result_page.dart';
import '../data/deal_repository.dart';
import '../models/deal.dart';

class ConversationListController extends PagedListController<Conversation> {
  ConversationListController({required this._repository});

  final DealRepository _repository;

  @override
  Future<ResultPage<Conversation>> fetchPage(int page) =>
      _repository.fetchConversations(page: page);

  @override
  String idOf(Conversation item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger vos messages.';
}

/// Keeps an open conversation up to date.
class ChatController extends ChangeNotifier {
  ChatController({
    required this._repository,
    required this._conversationId,
    required this._onRead,
  });

  final DealRepository _repository;
  final String _conversationId;

  /// Called when notifications about this conversation were marked as read.
  final VoidCallback _onRead;

  Conversation? _conversation;
  List<Message> _messages = const [];
  List<Offer> _offers = const [];
  List<Visit> _visits = const [];
  bool _hasOlder = false;
  bool _isLoadingOlder = false;
  bool _isBusy = false;
  bool _isRefreshing = false;
  bool _isDisposed = false;
  int _requestId = 0;
  String? _loadError;

  Conversation? get conversation => _conversation;
  bool get hasOlder => _hasOlder;
  bool get isLoadingOlder => _isLoadingOlder;

  /// True while an action is being sent.
  bool get isBusy => _isBusy;

  /// Set when the last refresh failed; what was already loaded stays visible.
  String? get loadError => _loadError;

  bool get hasPendingOffer => _offers.any((offer) => offer.isPending);

  /// Latest first. Older offers and visits appear with the messages around them,
  /// unless they still need attention.
  List<ThreadEntry> get entries {
    final firstNumber =
        _hasOlder && _messages.isNotEmpty ? _messages.first.number : 0;
    return [
      ..._messages,
      ..._offers.where((o) => o.number > firstNumber || o.isPending),
      ..._visits.where((v) => v.number > firstNumber || v.isUpcoming),
    ]..sort((a, b) => b.number.compareTo(a.number));
  }

  /// For the timer: skipped while another request is running.
  Future<void> refreshIfIdle() async {
    if (!_isRefreshing && !_isBusy) {
      await refresh();
    }
  }

  Future<void> refresh() async {
    // An answer older than the member's last action must not overwrite its result.
    final requestId = ++_requestId;
    _isRefreshing = true;
    String? error;
    try {
      bool mayHaveMore;
      do {
        final after = _messages.isEmpty ? null : _messages.last.number;
        final thread =
            await _repository.fetchThread(_conversationId, after: after);
        if (_isDisposed || requestId != _requestId) return;
        _apply(thread, isFirstPage: after == null);
        mayHaveMore =
            after != null && thread.page.messages.length >= MessagePage.size;
      } while (mayHaveMore);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger cette conversation.';
    }
    if (_isDisposed || requestId != _requestId) return;
    _isRefreshing = false;
    _loadError = error;
    notifyListeners();
    if (error == null) {
      await _markRead();
    }
  }

  void _apply(ConversationThread thread, {required bool isFirstPage}) {
    _conversation = thread.conversation;
    _offers = thread.offers;
    _visits = thread.visits;
    if (isFirstPage) {
      _messages = thread.page.messages;
      _hasOlder = thread.page.hasOlder;
    } else {
      _messages = [..._messages, ...thread.page.messages];
    }
  }

  Future<void> _markRead() async {
    final conversation = _conversation!;
    if (!conversation.hasNews && conversation.unreadCount == 0) return;
    try {
      await _repository.markRead(_conversationId, conversation.lastNumber);
    } catch (_) {
      return; // The next refresh tries again.
    }
    if (!_isDisposed) {
      _onRead();
    }
  }

  /// Returns the message to show when the request fails.
  Future<String?> loadOlder() async {
    if (_isLoadingOlder || !_hasOlder) return null;
    _isLoadingOlder = true;
    notifyListeners();
    String? error;
    try {
      final page = await _repository.fetchOlderMessages(
        _conversationId,
        before: _messages.first.number,
      );
      _messages = [...page.messages, ..._messages];
      _hasOlder = page.hasOlder;
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger les anciens messages.';
    }
    _isLoadingOlder = false;
    if (!_isDisposed) {
      notifyListeners();
    }
    return error;
  }

  Future<String?> send(String body) =>
      _act(() => _repository.send(_conversationId, body));

  Future<String?> setBlocked(bool blocked) =>
      _act(() => _repository.setBlocked(_conversationId, blocked: blocked));

  Future<String?> proposeOffer(OfferDraft draft) =>
      _act(() => _repository.proposeOffer(_conversationId, draft));

  Future<String?> counterOffer(Offer offer, OfferDraft draft) =>
      _act(() => _repository.counterOffer(_conversationId, offer.id, draft));

  Future<String?> answerOffer(Offer offer, OfferAnswer answer) =>
      _act(() => _repository.answerOffer(_conversationId, offer.id, answer));

  Future<String?> proposeVisit(DateTime scheduledAt) =>
      _act(() => _repository.proposeVisit(_conversationId, scheduledAt));

  Future<String?> confirmVisit(Visit visit) =>
      _act(() => _repository.confirmVisit(_conversationId, visit.id));

  Future<String?> cancelVisit(Visit visit) =>
      _act(() => _repository.cancelVisit(_conversationId, visit.id));

  /// Then shows the real state, also after a refusal. Returns null on success.
  Future<String?> _act(Future<void> Function() action) async {
    if (_isBusy) {
      return 'Une action est déjà en cours.';
    }
    _isBusy = true;
    notifyListeners();
    String? error;
    try {
      await action();
    } on AppException catch (e) {
      // The buttons follow the rules, so a refusal means that something has just changed.
      error = e.type == AppErrorType.unknown || e.type == AppErrorType.conflict
          ? 'Cette action n’est plus possible : la conversation a changé.'
          : e.message;
    } catch (_) {
      error = 'Une erreur inattendue est survenue.';
    }
    if (!_isDisposed) {
      await refresh();
    }
    _isBusy = false;
    if (!_isDisposed) {
      notifyListeners();
    }
    return error;
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
