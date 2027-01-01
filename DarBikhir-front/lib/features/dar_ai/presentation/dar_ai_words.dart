import '../../explore/models/explore.dart';
import '../../listings/models/listing.dart';
import '../models/dar_ai.dart';

/// The languages of the answers. Same names as `ReplyLanguage` on the server.
enum DarAiLanguage {
  french('FRENCH'),
  english('ENGLISH'),
  arabic('ARABIC', isRightToLeft: true),
  darija('DARIJA'),
  darijaInArabic('DARIJA_ARABIC', isRightToLeft: true);

  const DarAiLanguage(this.code, {this.isRightToLeft = false});

  factory DarAiLanguage.of(String? code) => values.firstWhere(
        (language) => language.code == code,
        orElse: () => french,
      );

  final String code;
  final bool isRightToLeft;
}

/// What the app writes around an answer, in the language of this answer.
/// The sentences themselves and the cards to confirm come from the server.
class DarAiWords {
  const DarAiWords(this.language);

  final DarAiLanguage language;

  /// In the order of [DarAiLanguage].
  static const _texts = {
    'noListing': [
      'Aucune annonce',
      'No listing',
      'لا إعلانات',
      '7tta annonce',
      'حتى إعلان',
    ],
    'oneListing': [
      '1 annonce',
      '1 listing',
      'إعلان واحد',
      'Annonce w7da',
      'إعلان واحد',
    ],
    'listings': [
      '{n} annonces',
      '{n} listings',
      'الإعلانات: {n}',
      '{n} dyal les annonces',
      '{n} ديال الإعلانات',
    ],
    'firstListings': [
      '{n} premières annonces sur {total}',
      'First {n} of {total} listings',
      'أول {n} من {total}',
      '{n} lwlin mn {total}',
      '{n} اللولين من {total}',
    ],
    'see': ['Voir', 'View', 'عرض', 'Chouf', 'شوف'],
    'seeOnMap': [
      'Voir sur la carte',
      'See on the map',
      'عرض على الخريطة',
      'Chouf f la carte',
      'شوف فالخريطة',
    ],
    'seeAllOnMap': [
      'Voir les {n} sur la carte',
      'See all {n} on the map',
      'عرض الكل على الخريطة ({n})',
      'Chouf homa b {n} f la carte',
      'شوفهم كاملين فالخريطة ({n})',
    ],
    'seeAgainOne': [
      'Revoir l’annonce sur la carte',
      'See the listing on the map again',
      'عرض الإعلان على الخريطة مجددا',
      '3awd chouf l’annonce f la carte',
      'عاود شوف الإعلان فالخريطة',
    ],
    'seeAgain': [
      'Revoir les {n} annonces sur la carte',
      'See the {n} listings on the map again',
      'عرض الإعلانات على الخريطة مجددا ({n})',
      '3awd chouf {n} annonces f la carte',
      'عاود شوف الإعلانات فالخريطة ({n})',
    ],
    'price': [
      '{n}\u00A0DH',
      '{n}\u00A0DH',
      '{n}\u00A0درهم',
      '{n}\u00A0DH',
      '{n}\u00A0درهم',
    ],
    'mois': ['mois', 'month', 'شهر', 'chher', 'شهر'],
    'nuit': ['nuit', 'night', 'ليلة', 'lila', 'ليلة'],
    'from': ['Min {n}', 'Min {n}', 'من {n}', 'Mn {n}', 'من {n}'],
    'upTo': ['Max {n}', 'Max {n}', 'حتى {n}', '7tta l {n}', 'حتى ل {n}'],
    'between': [
      '{n} à {total}',
      '{n} to {total}',
      'من {n} إلى {total}',
      'Mn {n} 7tta l {total}',
      'من {n} حتى ل {total}',
    ],
    'kilometers': [
      '{n}\u00A0km',
      '{n}\u00A0km',
      '{n}\u00A0كلم',
      '{n}\u00A0km',
      '{n}\u00A0كلم',
    ],
    'meters': [
      '{n}\u00A0m',
      '{n}\u00A0m',
      '{n}\u00A0متر',
      '{n}\u00A0m',
      '{n}\u00A0متر',
    ],
    'oneBedroom': [
      '1 chambre',
      '1 bedroom',
      'غرفة واحدة',
      'Bit wa7d',
      'بيت واحد',
    ],
    'bedrooms': [
      '{n} chambres',
      '{n} bedrooms',
      'الغرف: {n}',
      '{n} byout',
      '{n} ديال البيوت',
    ],
    'minBedrooms': [
      '{n} ch. ou plus',
      '{n}+ bedrooms',
      '{n} غرف أو أكثر',
      '{n} byout wla kter',
      '{n} بيوت ولا كتر',
    ],
    'furnished': ['Meublé', 'Furnished', 'مفروش', 'Mfrech', 'مفرش'],
    'notFurnished': [
      'Non meublé',
      'Not furnished',
      'غير مفروش',
      'Ma mfrechch',
      'ما مفرشش',
    ],
    'APARTMENT': ['Appartement', 'Apartment', 'شقة', 'Bertma', 'برطمة'],
    'HOUSE': ['Maison', 'House', 'منزل', 'Dar', 'دار'],
    'STUDIO': ['Studio', 'Studio', 'استوديو', 'Studio', 'ستوديو'],
    'ROOM': ['Chambre', 'Room', 'غرفة', 'Bit', 'بيت'],
    'LONG_TERM': [
      'Longue durée',
      'Long stay',
      'مدة طويلة',
      'Modda twila',
      'مدة طويلة',
    ],
    'SHORT_TERM': [
      'Courte durée',
      'Short stay',
      'مدة قصيرة',
      'Modda 9sira',
      'مدة قصيرة',
    ],
    'COLOCATION': [
      'Colocation',
      'Shared home',
      'سكن مشترك',
      'Colocation',
      'كولوكاسيون',
    ],
    'WIFI': ['Wi-Fi', 'Wi-Fi', 'واي فاي', 'Wi-Fi', 'واي فاي'],
    'PARKING': ['Parking', 'Parking', 'موقف سيارات', 'Parking', 'باركينغ'],
    'ELEVATOR': ['Ascenseur', 'Elevator', 'مصعد', 'Ascenseur', 'أسانسور'],
    'AIR_CONDITIONING': [
      'Climatisation',
      'Air conditioning',
      'مكيف',
      'Climatisation',
      'كليماتيزور',
    ],
    'HEATING': ['Chauffage', 'Heating', 'تدفئة', 'Chauffage', 'شوفاج'],
    'BALCONY': ['Balcon', 'Balcony', 'شرفة', 'Balcon', 'بالكون'],
    'EQUIPPED_KITCHEN': [
      'Cuisine équipée',
      'Equipped kitchen',
      'مطبخ مجهز',
      'Cuisine équipée',
      'كوزينة مجهزة',
    ],
    'WASHING_MACHINE': [
      'Machine à laver',
      'Washing machine',
      'آلة غسيل',
      'Machine à laver',
      'ماكينة الصابون',
    ],
    'SECURITY': [
      'Résidence sécurisée',
      'Secure building',
      'إقامة محروسة',
      '3essas',
      'العساس',
    ],
    'ACCESSIBLE': [
      'Accessible PMR',
      'Accessible',
      'سهل الولوج',
      'Accessible PMR',
      'ساهل الدخول',
    ],
    'NEAR_TRANSPORT': [
      'Proche des transports',
      'Near transport',
      'قريب من النقل',
      '9rib l transport',
      'قريب للطرونسبور',
    ],
    'PETS_ALLOWED': [
      'Animaux acceptés',
      'Pets allowed',
      'الحيوانات مسموحة',
      'L7ayawanat ma3lich',
      'الحيوانات معليش',
    ],
    'NON_SMOKING': [
      'Non-fumeur',
      'Non-smoking',
      'لغير المدخنين',
      'Bla tadkhin',
      'بلا تدخين',
    ],
    'QUIET': ['Environnement calme', 'Quiet', 'هادئ', 'Mhenni', 'مهني'],
    'CITY': ['Ville', 'City', 'مدينة', 'Mdina', 'مدينة'],
    'DISTRICT': ['Quartier', 'District', 'حي', '7ay', 'حي'],
    'STREET': ['Rue', 'Street', 'شارع', 'Zen9a', 'زنقة'],
    'ADDRESS': ['Adresse', 'Address', 'عنوان', 'Adresse', 'عنوان'],
    'SCHOOL': ['Enseignement', 'Education', 'مؤسسة تعليمية', '9raya', 'قراية'],
    'LIBRARY': ['Bibliothèque', 'Library', 'مكتبة', 'Maktaba', 'مكتبة'],
    'HEALTH': ['Santé', 'Health', 'صحة', 'Sse77a', 'الصحة'],
    'PUBLIC_OFFICE': [
      'Administration',
      'Public office',
      'إدارة',
      'Idara',
      'إدارة',
    ],
    'SHOP': ['Commerce', 'Shop', 'متجر', '7anout', 'حانوت'],
    'STATION': ['Transport', 'Transport', 'نقل', 'Transport', 'الطرونسبور'],
    'WORSHIP': [
      'Lieu de culte',
      'Place of worship',
      'مكان عبادة',
      'Jame3',
      'جامع',
    ],
    'FOOD': ['Restaurant', 'Restaurant', 'مطعم', 'Restaurant', 'ريسطو'],
    'LANDMARK': [
      'Lieu connu',
      'Known place',
      'مكان معروف',
      'Blassa ma3roufa',
      'بلاصة معروفة',
    ],
    'OTHER': ['Lieu', 'Place', 'مكان', 'Blassa', 'بلاصة'],
    'thinking': [
      'DarAI réfléchit…',
      'DarAI is thinking…',
      'DarAI يفكر…',
      'DarAI kayfekker…',
      'DarAI كيفكر…',
    ],
    'searching': [
      'Recherche…',
      'Searching…',
      'جار البحث…',
      'Kan9elleb…',
      'كانقلب…',
    ],
    'reading': ['Lecture…', 'Reading…', 'جار القراءة…', 'Kan9ra…', 'كنقرا…'],
    'preparing': [
      'Préparation…',
      'Preparing…',
      'جار التحضير…',
      'Kanwejjed…',
      'كانوجد…',
    ],
    'retry': ['Réessayer', 'Retry', 'إعادة المحاولة', '3awd jreb', 'عاود جرب'],
    'usualSearch': [
      'Recherche habituelle',
      'Usual search',
      'البحث العادي',
      'Recherche l3adia',
      'البحث العادي',
    ],
    'unavailable': [
      'DarAI ne répond pas pour le moment. Réessayez dans un instant, ou utilisez la recherche habituelle.',
      'DarAI does not answer right now. Try again in a moment, or use the usual search.',
      'DarAI لا يجيب حاليا. أعد المحاولة بعد لحظة أو استعمل البحث العادي.',
      'DarAI ma kayjawbch daba. 3awd jreb mn b3d chwiya, wla st3mel recherche l3adia.',
      'DarAI ما كيجاوبش دابا. عاود جرب من بعد شوية، ولا ستعمل البحث العادي.',
    ],
    'busy': [
      'Beaucoup de personnes utilisent DarAI en ce moment. Réessayez dans une minute.',
      'Many people are using DarAI right now. Try again in a minute.',
      'عدد كبير من الأشخاص يستعملون DarAI الآن. أعد المحاولة بعد دقيقة.',
      'Bezzaf dyal nnas kaysta3mlou DarAI daba. 3awd jreb mn b3d d9i9a.',
      'بزاف ديال الناس كيستعملو DarAI دابا. عاود جرب من بعد دقيقة.',
    ],
    'stillAnswering': [
      'DarAI termine sa réponse précédente. Réessayez dans un instant.',
      'DarAI is finishing its last answer. Try again in a moment.',
      'DarAI ينهي جوابه السابق. أعد المحاولة بعد لحظة.',
      'DarAI ba9i kaykemmel ljawab lli 9bel. 3awd jreb mn b3d chwiya.',
      'DarAI باقي كيكمل الجواب اللي قبل. عاود جرب من بعد شوية.',
    ],
    'tooMany': [
      'Vous avez envoyé beaucoup de messages. Réessayez dans une heure, ou utilisez la recherche habituelle.',
      'You have sent many messages. Try again in an hour, or use the usual search.',
      'أرسلت رسائل كثيرة. أعد المحاولة بعد ساعة أو استعمل البحث العادي.',
      'Sifetti bezzaf dyal les messages. 3awd jreb mn b3d sa3a, wla st3mel recherche l3adia.',
      'صيفطتي بزاف ديال الميساجات. عاود جرب من بعد ساعة، ولا ستعمل البحث العادي.',
    ],
    'notDone': [
      'Cette action n’a pas pu être faite. Réessayez.',
      'This action could not be done. Try again.',
      'تعذر تنفيذ هذا الإجراء. أعد المحاولة.',
      'Had l7aja ma bghatch tddar. 3awd jreb.',
      'هاد الحاجة ما بغاتش تدار. عاود جرب.',
    ],
    'expired': [
      'Cette demande n’est plus valable : elle a déjà été traitée, ou elle date de plus d’une heure.',
      'This request is no longer valid: it was already handled, or it is more than an hour old.',
      'هذا الطلب لم يعد صالحا: تمت معالجته من قبل، أو مرت عليه أكثر من ساعة.',
      'Had ttalab ma b9ach kheddam: ya ddar mn 9bel, ya dazt 3lih kter mn sa3a.',
      'هاد الطلب ما بقاش خدام: يا تدار من قبل، يا دازت عليه كتر من ساعة.',
    ],
  };

  static Iterable<List<String>> get all => _texts.values;

  /// [name] is a key of the table, or the code of a type, a place or an equipment.
  String say(String name, {Object? n, Object? total}) =>
      _texts[name]![language.index]
          .replaceFirst('{n}', '$n')
          .replaceFirst('{total}', '$total');

  String price(double value) =>
      say('price', n: formatPrice(value).replaceFirst(RegExp(r'\s?DH$'), ''));

  String priceOf(ExplorePin pin) =>
      '${price(pin.price)} / ${say(pin.rentalType.priceUnit)}';

  String distance(num meters) {
    final [value, unit] = formatDistance(meters).split('\u00A0');
    return say(unit == 'm' ? 'meters' : 'kilometers', n: value);
  }

  String bedrooms(int count) =>
      count == 1 ? say('oneBedroom') : say('bedrooms', n: count);

  String place(ExploreZone zone) => [
        say(zone.type.code),
        if (zone.kind != ZoneKind.city && zone.city.isNotEmpty) zone.city,
      ].join(' · ');

  String found(ListingsPart part) {
    final count = part.pins.length;
    return [
      if (part.total == 0)
        say('noListing')
      else if (count < part.total)
        say('firstListings', n: count, total: part.total)
      else
        count == 1 ? say('oneListing') : say('listings', n: count),
      ...criteria(part.criteria),
    ].join(' · ');
  }

  /// What was understood, so that the member can check it.
  List<String> criteria(SearchCriteria search) {
    final min = search.minPrice;
    final max = search.maxPrice;
    final radius = search.radiusKm;
    return [
      if (search.placeName case final name?)
        radius == null ? name : '$name · ${distance(radius * 1000)}',
      if (min != null && max != null)
        say('between', n: price(min), total: price(max))
      else if (max != null)
        say('upTo', n: price(max))
      else if (min != null)
        say('from', n: price(min)),
      if (search.propertyType case final type?) say(type.code),
      if (search.rentalType case final type?) say(type.code),
      if (search.bedrooms case final count?) bedrooms(count),
      if (search.minBedrooms case final count?) say('minBedrooms', n: count),
      if (search.isFurnished case final isFurnished?)
        say(isFurnished ? 'furnished' : 'notFurnished'),
      for (final feature in search.features) say(feature.code),
    ];
  }
}
