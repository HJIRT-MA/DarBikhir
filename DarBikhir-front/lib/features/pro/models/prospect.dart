enum ProspectStage {
  isNew('NEW', 'Nouveau'),
  contacted('CONTACTED', 'Contacté'),
  visit('VISIT', 'Visite'),
  negotiation('NEGOTIATION', 'Négociation'),
  won('WON', 'Gagné'),
  lost('LOST', 'Perdu');

  const ProspectStage(this.code, this.label);
  final String code;
  final String label;
}

/// Possible client, visible only to the semsar who added them.
class Prospect {
  const Prospect({
    required this.id,
    required this.name,
    this.phone,
    this.notes,
    required this.stage,
    this.listingId,
    this.listingTitle,
    this.conversationId,
    required this.updatedAt,
  });

  factory Prospect.fromJson(Map<String, dynamic> json) => Prospect(
        id: json['id'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        notes: json['notes'] as String?,
        stage: ProspectStage.values
            .firstWhere((stage) => stage.code == json['stage']),
        listingId: json['listingId'] as String?,
        listingTitle: json['listingTitle'] as String?,
        conversationId: json['conversationId'] as String?,
        updatedAt: DateTime.parse(json['updatedAt'] as String).toLocal(),
      );

  final String id;
  final String name;
  final String? phone;
  final String? notes;
  final ProspectStage stage;
  final String? listingId;
  final String? listingTitle;
  final String? conversationId;
  final DateTime updatedAt;
}

class ProspectDraft {
  const ProspectDraft({
    required this.name,
    this.phone,
    this.notes,
    this.listingId,
    this.conversationId,
  });

  final String name;
  final String? phone;
  final String? notes;
  final String? listingId;
  final String? conversationId;

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'notes': notes,
        'listingId': listingId,
        'conversationId': conversationId,
      };
}

class ProDashboard {
  const ProDashboard({required this.prospects, required this.publishedListings});

  factory ProDashboard.fromJson(Map<String, dynamic> json) {
    final counts = json['prospects'] as Map<String, dynamic>;
    return ProDashboard(
      prospects: {
        for (final stage in ProspectStage.values)
          stage: (counts[stage.code] as num? ?? 0).toInt(),
      },
      publishedListings: (json['publishedListings'] as num).toInt(),
    );
  }

  final Map<ProspectStage, int> prospects;
  final int publishedListings;
}
