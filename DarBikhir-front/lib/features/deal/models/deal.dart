import '../../listings/models/listing.dart';

DateTime _readInstant(Object? value) =>
    DateTime.parse(value! as String).toLocal();

/// A member's view of one of their conversations.
class Conversation {
  const Conversation({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.rentalType,
    required this.isOwner,
    required this.otherName,
    required this.isBlockedByMe,
    required this.canWrite,
    required this.canPropose,
    required this.lastMessage,
    required this.unreadCount,
    required this.hasNews,
    required this.lastNumber,
    required this.lastActivityAt,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final lastMessage = json['lastMessage'];
    return Conversation(
      id: json['id'] as String,
      listingId: json['listingId'] as String,
      listingTitle: json['listingTitle'] as String?,
      rentalType: RentalType.values.firstWhere(
        (type) => type.code == json['rentalType'],
        orElse: () => RentalType.longTerm,
      ),
      isOwner: json['owner'] == true,
      otherName: json['otherName'] as String?,
      isBlockedByMe: json['blockedByMe'] == true,
      canWrite: json['canWrite'] == true,
      canPropose: json['canPropose'] == true,
      lastMessage: lastMessage is Map<String, dynamic>
          ? Message.fromJson(lastMessage)
          : null,
      unreadCount: (json['unreadCount'] as num? ?? 0).toInt(),
      hasNews: json['hasNews'] == true,
      lastNumber: (json['lastNumber'] as num).toInt(),
      lastActivityAt: _readInstant(json['lastActivityAt']),
    );
  }

  final String id;
  final String listingId;

  /// Null when a moderator hid the listing of the other member.
  final String? listingTitle;
  final RentalType rentalType;
  final bool isOwner;

  /// Null when the other member is suspended.
  final String? otherName;
  final bool isBlockedByMe;
  final bool canWrite;

  /// Offers and visits also need a published listing.
  final bool canPropose;
  final Message? lastMessage;
  final int unreadCount;

  /// True when a message, an offer, a visit or an answer was not seen yet.
  final bool hasNews;
  final int lastNumber;
  final DateTime lastActivityAt;

  String get otherLabel => otherName ?? 'Membre indisponible';

  String get listingLabel => listingTitle ?? 'Annonce indisponible';
}

/// Something shown in a conversation. Numbers follow the real order of the entries.
sealed class ThreadEntry {
  const ThreadEntry({
    required this.id,
    required this.number,
    required this.isMine,
    required this.createdAt,
  });

  final String id;
  final int number;
  final bool isMine;
  final DateTime createdAt;
}

class Message extends ThreadEntry {
  const Message({
    required super.id,
    required super.number,
    required super.isMine,
    required super.createdAt,
    required this.body,
  });

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        number: (json['number'] as num).toInt(),
        isMine: json['mine'] == true,
        createdAt: _readInstant(json['createdAt']),
        body: json['body'] as String?,
      );

  /// Null when its author is suspended.
  final String? body;
}

enum OfferStatus {
  pending('PENDING', 'En attente'),
  accepted('ACCEPTED', 'Acceptée'),
  refused('REFUSED', 'Refusée'),
  countered('COUNTERED', 'Suivie d’une contre-offre'),
  expired('EXPIRED', 'Expirée'),
  cancelled('CANCELLED', 'Retirée');

  const OfferStatus(this.code, this.label);
  final String code;
  final String label;
}

class Offer extends ThreadEntry {
  const Offer({
    required super.id,
    required super.number,
    required super.isMine,
    required super.createdAt,
    required this.previousId,
    required this.amount,
    required this.moveInDate,
    required this.status,
    required this.expiresAt,
  });

  factory Offer.fromJson(Map<String, dynamic> json) {
    final moveInDate = json['moveInDate'] as String?;
    return Offer(
      id: json['id'] as String,
      number: (json['number'] as num).toInt(),
      isMine: json['mine'] == true,
      createdAt: _readInstant(json['createdAt']),
      previousId: json['previousId'] as String?,
      amount: (json['amount'] as num).toDouble(),
      moveInDate: moveInDate == null ? null : DateTime.parse(moveInDate),
      status: OfferStatus.values
          .firstWhere((status) => status.code == json['status']),
      expiresAt: _readInstant(json['expiresAt']),
    );
  }

  /// The offer that this one answers.
  final String? previousId;
  final double amount;
  final DateTime? moveInDate;
  final OfferStatus status;
  final DateTime expiresAt;

  bool get isPending => status == OfferStatus.pending;
}

enum OfferAnswer {
  accept('accept'),
  refuse('refuse'),
  cancel('cancel');

  const OfferAnswer(this.path);
  final String path;
}

enum VisitStatus {
  proposed('PROPOSED', 'Proposée'),
  confirmed('CONFIRMED', 'Confirmée'),
  cancelled('CANCELLED', 'Annulée');

  const VisitStatus(this.code, this.label);
  final String code;
  final String label;
}

class Visit extends ThreadEntry {
  const Visit({
    required super.id,
    required super.number,
    required super.isMine,
    required super.createdAt,
    required this.scheduledAt,
    required this.status,
  });

  factory Visit.fromJson(Map<String, dynamic> json) => Visit(
        id: json['id'] as String,
        number: (json['number'] as num).toInt(),
        isMine: json['mine'] == true,
        createdAt: _readInstant(json['createdAt']),
        scheduledAt: _readInstant(json['scheduledAt']),
        status: VisitStatus.values
            .firstWhere((status) => status.code == json['status']),
      );

  final DateTime scheduledAt;
  final VisitStatus status;

  bool get isUpcoming =>
      status != VisitStatus.cancelled && scheduledAt.isAfter(DateTime.now());
}

List<T> _readList<T>(
  Object? json,
  T Function(Map<String, dynamic> json) readItem,
) =>
    (json as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(readItem)
        .toList(growable: false);

/// Messages, oldest first.
class MessagePage {
  const MessagePage({required this.messages, required this.hasOlder});

  factory MessagePage.fromJson(Map<String, dynamic> json) => MessagePage(
        messages: _readList(json['messages'], Message.fromJson),
        hasOlder: json['hasOlder'] == true,
      );

  /// The number of messages that the server sends at once.
  static const size = 50;

  final List<Message> messages;
  final bool hasOlder;
}

class ConversationThread {
  const ConversationThread({
    required this.conversation,
    required this.page,
    required this.offers,
    required this.visits,
  });

  factory ConversationThread.fromJson(Map<String, dynamic> json) =>
      ConversationThread(
        conversation:
            Conversation.fromJson(json['conversation'] as Map<String, dynamic>),
        page: MessagePage.fromJson(json),
        offers: _readList(json['offers'], Offer.fromJson),
        visits: _readList(json['visits'], Visit.fromJson),
      );

  final Conversation conversation;
  final MessagePage page;

  /// Always complete, because their state changes.
  final List<Offer> offers;
  final List<Visit> visits;
}

/// What a member fills in to propose or counter an offer.
class OfferDraft {
  const OfferDraft({required this.amount, this.moveInDate});

  final double amount;
  final DateTime? moveInDate;

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'moveInDate': moveInDate == null ? null : toIsoDate(moveInDate!),
      };
}
