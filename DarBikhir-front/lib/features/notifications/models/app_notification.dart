enum NotificationType {
  newMessage('NEW_MESSAGE'),
  offerReceived('OFFER_RECEIVED'),
  offerCountered('OFFER_COUNTERED'),
  offerAccepted('OFFER_ACCEPTED'),
  offerRefused('OFFER_REFUSED'),
  offerCancelled('OFFER_CANCELLED'),
  visitProposed('VISIT_PROPOSED'),
  visitConfirmed('VISIT_CONFIRMED'),
  visitCancelled('VISIT_CANCELLED'),
  postReply('POST_REPLY'),
  commentReply('COMMENT_REPLY'),
  postHidden('POST_HIDDEN'),
  commentHidden('COMMENT_HIDDEN'),
  listingHidden('LISTING_HIDDEN'),
  postRestored('POST_RESTORED'),
  commentRestored('COMMENT_RESTORED'),
  listingRestored('LISTING_RESTORED'),
  semsarApproved('SEMSAR_APPROVED'),
  semsarRefused('SEMSAR_REFUSED'),
  semsarRevoked('SEMSAR_REVOKED'),

  /// Sent by a more recent server.
  unknown('');

  const NotificationType(this.code);
  final String code;
}

/// Named after the app because Flutter already has a class called Notification.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.actorName,
    required this.listingTitle,
    required this.conversationId,
    required this.listingId,
    required this.postId,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        type: NotificationType.values.firstWhere(
          (type) => type.code == json['type'],
          orElse: () => NotificationType.unknown,
        ),
        actorName: json['actorName'] as String?,
        listingTitle: json['listingTitle'] as String?,
        conversationId: json['conversationId'] as String?,
        listingId: json['listingId'] as String?,
        postId: json['postId'] as String?,
        isRead: json['read'] == true,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );

  final String id;
  final NotificationType type;
  final String? actorName;
  final String? listingTitle;
  final String? conversationId;
  final String? listingId;
  final String? postId;
  final bool isRead;
  final DateTime createdAt;

  /// The sentence shown to the member; it never contains the text of a message.
  String get text {
    final who = actorName ?? 'Un membre';
    return switch (type) {
      NotificationType.newMessage => '$who vous a écrit.',
      NotificationType.offerReceived => '$who vous propose une offre.',
      NotificationType.offerCountered => '$who vous fait une contre-offre.',
      NotificationType.offerAccepted =>
        '$who a accepté votre offre. Aucun bail n’est encore signé.',
      NotificationType.offerRefused => '$who a refusé votre offre.',
      NotificationType.offerCancelled => '$who a retiré son offre.',
      NotificationType.visitProposed => '$who vous propose une visite.',
      NotificationType.visitConfirmed => '$who a confirmé la visite.',
      NotificationType.visitCancelled => '$who a annulé la visite.',
      NotificationType.postReply => '$who a commenté votre publication.',
      NotificationType.commentReply => '$who a répondu à votre commentaire.',
      NotificationType.postHidden =>
        'Votre publication a été masquée par la modération.',
      NotificationType.commentHidden =>
        'Votre commentaire a été masqué par la modération.',
      NotificationType.listingHidden =>
        'Votre annonce a été masquée par la modération.',
      NotificationType.postRestored => 'Votre publication est de nouveau visible.',
      NotificationType.commentRestored =>
        'Votre commentaire est de nouveau visible.',
      NotificationType.listingRestored => 'Votre annonce est de nouveau visible.',
      NotificationType.semsarApproved =>
        'Votre demande de vérification est approuvée.',
      NotificationType.semsarRefused =>
        'Votre demande de vérification est refusée. Consultez le motif.',
      NotificationType.semsarRevoked =>
        'Votre vérification a été retirée. Consultez le motif.',
      NotificationType.unknown => 'Nouvelle activité sur votre compte.',
    };
  }

  bool get isAboutVerification => switch (type) {
        NotificationType.semsarApproved ||
        NotificationType.semsarRefused ||
        NotificationType.semsarRevoked =>
          true,
        _ => false,
      };

  AppNotification asRead() => AppNotification(
        id: id,
        type: type,
        actorName: actorName,
        listingTitle: listingTitle,
        conversationId: conversationId,
        listingId: listingId,
        postId: postId,
        isRead: true,
        createdAt: createdAt,
      );
}
