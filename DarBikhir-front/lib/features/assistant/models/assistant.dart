import '../../community/models/community.dart';
import '../../explore/models/explore.dart';
import '../../listings/models/listing.dart';

/// What the server sends while the assistant answers. Same names as `ChatEvent` on the server.
sealed class AssistantEvent {
  const AssistantEvent();

  /// Returns null for an event that this version of the app does not know.
  static AssistantEvent? fromJson(String name, Map<String, dynamic> json) =>
      switch (name) {
        'started' => AnswerStarted(json['conversationId'] as String),
        'working' => ToolStarted(json['tool'] as String),
        'text' => TextWritten(json['text'] as String),
        'listings' => PartAdded(ListingsPart.fromJson(json)),
        'map' => PartAdded(MapPart(_pins(json))),
        'places' => PartAdded(
            PlacesPart(_list(json, 'places', ExploreZone.fromPlaceJson)),
          ),
        'communities' => PartAdded(
            CommunitiesPart(_list(json, 'communities', Community.fromJson)),
          ),
        'screen' => PartAdded(
            ScreenPart(json['label'] as String, json['route'] as String),
          ),
        'suggestions' => PartAdded(
            SuggestionsPart(
              (json['suggestions'] as List).whereType<String>().toList(),
            ),
          ),
        'confirmation' => PartAdded(ConfirmationPart.fromJson(json)),
        'failed' => AnswerFailed(isBusy: json['reason'] == 'ASSISTANT_BUSY'),
        'finished' => const AnswerFinished(),
        _ => null,
      };
}

class AnswerStarted extends AssistantEvent {
  const AnswerStarted(this.conversationId);

  final String conversationId;
}

class ToolStarted extends AssistantEvent {
  const ToolStarted(this.tool);

  final String tool;
}

class TextWritten extends AssistantEvent {
  const TextWritten(this.text);

  final String text;
}

class PartAdded extends AssistantEvent {
  const PartAdded(this.part);

  final AnswerPart part;
}

class AnswerFailed extends AssistantEvent {
  const AnswerFailed({this.isBusy = false});

  /// Too many members are waiting, so the assistant does work.
  final bool isBusy;
}

class AnswerFinished extends AssistantEvent {
  const AnswerFinished();
}

/// A piece of an answer, shown in the order of arrival.
sealed class AnswerPart {
  const AnswerPart();

  /// Something to tap, shown after the sentence that introduces it.
  bool get isButton => switch (this) {
        ScreenPart() || SuggestionsPart() || ConfirmationPart() => true,
        _ => false,
      };
}

class TextPart extends AnswerPart {
  const TextPart(this.text);

  final String text;
}

class ListingsPart extends AnswerPart {
  const ListingsPart({
    required this.pins,
    required this.total,
    this.criteria = const SearchCriteria(),
  });

  factory ListingsPart.fromJson(Map<String, dynamic> json) => ListingsPart(
        pins: _pins(json),
        total: (json['total'] as num).toInt(),
        criteria: SearchCriteria.fromJson(
          json['criteria'] as Map<String, dynamic>? ?? const {},
        ),
      );

  final List<ExplorePin> pins;

  /// Every matching listing; only the first ones are in [pins].
  final int total;
  final SearchCriteria criteria;
}

/// The map was opened with these listings.
class MapPart extends AnswerPart {
  const MapPart(this.pins);

  final List<ExplorePin> pins;
}

class PlacesPart extends AnswerPart {
  const PlacesPart(this.places);

  final List<ExploreZone> places;
}

class CommunitiesPart extends AnswerPart {
  const CommunitiesPart(this.communities);

  final List<Community> communities;
}

/// A button to a screen of the app.
class ScreenPart extends AnswerPart {
  const ScreenPart(this.label, this.route);

  final String label;
  final String route;
}

class SuggestionsPart extends AnswerPart {
  const SuggestionsPart(this.suggestions);

  final List<String> suggestions;
}

enum AssistantAction { saveFavorite, contactOwner }

enum ConfirmationStatus { waiting, sending, accepted, refused }

/// An action prepared by the assistant. Nothing happens before the member accepts.
class ConfirmationPart extends AnswerPart {
  const ConfirmationPart({
    required this.id,
    required this.action,
    required this.pin,
    this.message,
    this.status = ConfirmationStatus.waiting,
    this.dealConversationId,
  });

  factory ConfirmationPart.fromJson(Map<String, dynamic> json) =>
      ConfirmationPart(
        id: json['confirmationId'] as String,
        action: json['action'] == 'CONTACT_OWNER'
            ? AssistantAction.contactOwner
            : AssistantAction.saveFavorite,
        pin: ExplorePin.fromJson(json['listing'] as Map<String, dynamic>),
        message: json['message'] as String?,
      );

  final String id;
  final AssistantAction action;
  final ExplorePin pin;

  /// Proposed to the member, who can correct it.
  final String? message;
  final ConfirmationStatus status;

  /// The conversation with the owner, once the message was sent.
  final String? dealConversationId;

  ConfirmationPart withStatus(
    ConfirmationStatus status, {
    String? message,
    String? dealConversationId,
  }) =>
      ConfirmationPart(
        id: id,
        action: action,
        pin: pin,
        message: message ?? this.message,
        status: status,
        dealConversationId: dealConversationId,
      );
}

/// What the assistant understood of the search.
class SearchCriteria {
  const SearchCriteria({
    this.placeName,
    this.radiusKm,
    this.minPrice,
    this.maxPrice,
    this.propertyType,
    this.rentalType,
    this.bedrooms,
    this.minBedrooms,
    this.isFurnished,
    this.features = const {},
  });

  factory SearchCriteria.fromJson(Map<String, dynamic> json) => SearchCriteria(
        placeName: (json['place'] as Map<String, dynamic>?)?['name'] as String?,
        radiusKm: (json['radiusKm'] as num?)?.toDouble(),
        minPrice: (json['minPrice'] as num?)?.toDouble(),
        maxPrice: (json['maxPrice'] as num?)?.toDouble(),
        propertyType: PropertyType.values
            .where((type) => type.code == json['propertyType'])
            .firstOrNull,
        rentalType: RentalType.values
            .where((type) => type.code == json['rentalType'])
            .firstOrNull,
        bedrooms: (json['bedrooms'] as num?)?.toInt(),
        minBedrooms: (json['minBedrooms'] as num?)?.toInt(),
        isFurnished: json['furnished'] as bool?,
        features: ListingFeature.values
            .where(
              (feature) =>
                  (json['features'] as List? ?? const []).contains(feature.code),
            )
            .toSet(),
      );

  final String? placeName;

  /// Null for a whole city.
  final double? radiusKm;
  final double? minPrice;
  final double? maxPrice;
  final PropertyType? propertyType;
  final RentalType? rentalType;
  final int? bedrooms;
  final int? minBedrooms;
  final bool? isFurnished;
  final Set<ListingFeature> features;

  /// Short labels, so that the member can check them.
  List<String> get labels {
    final min = minPrice;
    final max = maxPrice;
    final radius = radiusKm;
    return [
      if (placeName case final name?)
        radius == null ? name : '$name · ${formatDistance(radius * 1000)}',
      if (min != null && max != null)
        '${formatPrice(min)} à ${formatPrice(max)}'
      else if (max != null)
        'Max ${formatPrice(max)}'
      else if (min != null)
        'Min ${formatPrice(min)}',
      if (propertyType case final type?) type.label,
      if (rentalType case final type?) type.label,
      if (bedrooms case final count?)
        count == 1 ? '1 chambre' : '$count chambres',
      if (minBedrooms case final count?) '$count ch. ou plus',
      if (isFurnished case final furnished?)
        furnished ? 'Meublé' : 'Non meublé',
      for (final feature in features) feature.label,
    ];
  }
}

List<ExplorePin> _pins(Map<String, dynamic> json) =>
    _list(json, 'listings', ExplorePin.fromJson);

List<T> _list<T>(
  Map<String, dynamic> json,
  String field,
  T Function(Map<String, dynamic>) read,
) =>
    (json[field] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(read)
        .toList(growable: false);
