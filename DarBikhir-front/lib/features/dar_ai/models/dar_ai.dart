import '../../community/models/community.dart';
import '../../explore/models/explore.dart';
import '../../listings/data/photo_picker.dart';
import '../../listings/models/listing.dart';

/// What the server sends while DarAI answers. Same names as `ChatEvent` on the server.
sealed class DarAiEvent {
  const DarAiEvent();

  /// Returns null for an event that this version of the app does not know.
  static DarAiEvent? fromJson(String name, Map<String, dynamic> json) =>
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
            ScreenPart(
              json['label'] as String,
              json['route'] as String,
              opens: json['opens'] == true,
            ),
          ),
        'items' => PartAdded(ItemsPart.fromJson(json)),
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

class AnswerStarted extends DarAiEvent {
  const AnswerStarted(this.conversationId);

  final String conversationId;
}

class ToolStarted extends DarAiEvent {
  const ToolStarted(this.tool);

  final String tool;
}

class TextWritten extends DarAiEvent {
  const TextWritten(this.text);

  final String text;
}

class PartAdded extends DarAiEvent {
  const PartAdded(this.part);

  final AnswerPart part;
}

class AnswerFailed extends DarAiEvent {
  const AnswerFailed({this.isBusy = false});

  /// Too many members are waiting, so DarAI does work.
  final bool isBusy;
}

class AnswerFinished extends DarAiEvent {
  const AnswerFinished();
}

/// A piece of an answer, shown in the order of arrival.
sealed class AnswerPart {
  const AnswerPart();

  /// Something to tap, shown after the sentence that introduces it.
  bool get isButton => switch (this) {
        ScreenPart() ||
        SuggestionsPart() ||
        ConfirmationPart() =>
          true,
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
  const ScreenPart(this.label, this.route, {this.opens = false});

  final String label;
  final String route;

  /// The member asked for this screen, so it opens at once.
  final bool opens;
}

typedef DarAiItem = ({String title, String? subtitle, String? route});

/// Posts, conversations, listings of the member...
class ItemsPart extends AnswerPart {
  const ItemsPart(this.items, {this.isChoice = false});

  factory ItemsPart.fromJson(Map<String, dynamic> json) => ItemsPart(
        _list(
          json,
          'items',
          (item) => (
            title: item['title'] as String,
            subtitle: item['subtitle'] as String?,
            route: item['route'] as String?,
          ),
        ),
        isChoice: json['isChoice'] == true,
      );

  final List<DarAiItem> items;

  /// DarAI asked which one: a tap answers with its number.
  final bool isChoice;
}

class SuggestionsPart extends AnswerPart {
  const SuggestionsPart(this.suggestions);

  final List<String> suggestions;
}

enum ConfirmationStatus { waiting, sending, accepted, refused, expired }

/// How a detail of an action is typed. Same names as on the server.
enum ActionFieldKind {
  text('TEXT'),
  longText('LONG_TEXT'),
  number('NUMBER'),
  choice('CHOICE'),
  date('DATE'),
  dateTime('DATE_TIME'),
  place('PLACE'),
  phone('PHONE');

  const ActionFieldKind(this.code);
  final String code;
}

/// One detail of an action, exactly as it will be used.
class ActionField {
  const ActionField({
    required this.name,
    required this.label,
    this.kind = ActionFieldKind.text,
    this.value = '',
    this.text = '',
    this.isEditable = true,
    this.isRequired = false,
    this.max = 0,
    this.options = const [],
  });

  factory ActionField.fromJson(Map<String, dynamic> json) => ActionField(
        name: json['field'] as String,
        label: json['label'] as String,
        kind: ActionFieldKind.values.firstWhere(
          (kind) => kind.code == json['kind'],
          orElse: () => ActionFieldKind.text,
        ),
        value: json['value'] as String? ?? '',
        text: json['text'] as String? ?? '',
        isEditable: json['isEditable'] == true,
        isRequired: json['isRequired'] == true,
        max: (json['max'] as num?)?.toInt() ?? 0,
        options: _list(
          json,
          'options',
          (option) => (
            value: option['value'] as String,
            label: option['label'] as String,
          ),
        ),
      );

  final String name;
  final String label;
  final ActionFieldKind kind;

  /// As the server reads it.
  final String value;

  /// As the member reads it.
  final String text;
  final bool isEditable;
  final bool isRequired;

  /// The longest text, or the biggest number.
  final int max;
  final List<({String value, String label})> options;
}

/// What really happened after a decision, told by the server.
class DarAiOutcome {
  const DarAiOutcome({
    required this.text,
    this.openLabel,
    this.route,
    this.draftListingId,
    this.draftText,
    this.next = const [],
  });

  factory DarAiOutcome.fromJson(Map<String, dynamic> json) => DarAiOutcome(
        text: json['text'] as String,
        openLabel: json['openLabel'] as String?,
        route: json['route'] as String?,
        draftListingId: json['draftListingId'] as String?,
        draftText: json['draftText'] as String?,
        next: _list(
          json,
          'next',
          (event) => DarAiEvent.fromJson(
            event['name'] as String,
            event['data'] as Map<String, dynamic>,
          ),
        ).nonNulls.toList(),
      );

  final String text;
  final String? openLabel;
  final String? route;

  /// A listing that is only online once its photos are added.
  final String? draftListingId;
  final String? draftText;

  /// What the action was waiting for: the next question or card.
  final List<DarAiEvent> next;
}

/// An action prepared by DarAI. Nothing happens before the member accepts.
class ConfirmationPart extends AnswerPart {
  const ConfirmationPart({
    required this.id,
    required this.action,
    required this.title,
    this.target,
    this.pin,
    this.fields = const [],
    this.needsPhoto = false,
    this.labels = const {},
    this.photos = const [],
    this.status = ConfirmationStatus.waiting,
    this.outcome,
    this.isPublished = true,
    this.error,
  });

  factory ConfirmationPart.fromJson(Map<String, dynamic> json) =>
      ConfirmationPart(
        id: json['confirmationId'] as String,
        action: json['action'] as String,
        title: json['title'] as String,
        target: json['target'] as String?,
        pin: switch (json['listing']) {
          final Map<String, dynamic> listing => ExplorePin.fromJson(listing),
          _ => null,
        },
        fields: _list(json, 'fields', ActionField.fromJson),
        needsPhoto: json['needsPhoto'] == true,
        labels: (json['labels'] as Map? ?? const {}).cast<String, String>(),
      );

  static const createCommunity = 'CREATE_COMMUNITY';

  final String id;

  /// Name of the action on the server.
  final String action;
  final String title;

  /// The community, the person or the post it is about.
  final String? target;
  final ExplorePin? pin;
  final List<ActionField> fields;
  final bool needsPhoto;

  /// Texts of the card, in the language of the conversation.
  final Map<String, String> labels;

  /// Chosen on the card, sent once the listing exists.
  final List<PickedPhoto> photos;
  final ConfirmationStatus status;
  final DarAiOutcome? outcome;

  /// False when a new listing was created but is not online yet.
  final bool isPublished;
  final String? error;

  bool get isEditable => fields.any((field) => field.isEditable);

  String label(String name) => labels[name] ?? '';

  String valueOf(String field) =>
      fields.where((found) => found.name == field).firstOrNull?.value ?? '';

  ConfirmationPart copyWith({
    ConfirmationStatus? status,
    List<PickedPhoto>? photos,
    DarAiOutcome? outcome,
    bool? isPublished,
    String? error,
  }) =>
      ConfirmationPart(
        id: id,
        action: action,
        title: title,
        target: target,
        pin: pin,
        fields: fields,
        needsPhoto: needsPhoto,
        labels: labels,
        photos: photos ?? this.photos,
        status: status ?? this.status,
        outcome: outcome ?? this.outcome,
        isPublished: isPublished ?? this.isPublished,
        // An error only concerns the last try.
        error: error,
      );
}

/// What DarAI understood of the search.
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
