import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/deal/data/deal_repository.dart';
import 'package:darbikhir_front/features/deal/models/deal.dart';
import 'package:darbikhir_front/features/notifications/data/notification_repository.dart';
import 'package:darbikhir_front/features/notifications/models/app_notification.dart';

import 'scripted_api.dart';

const _threadJson = {
  'conversation': {
    'id': 'c1',
    'listingId': 'l1',
    'listingTitle': null,
    'listingPrice': null,
    'rentalType': 'SHORT_TERM',
    'owner': false,
    'otherName': null,
    'blockedByMe': false,
    'canWrite': false,
    'canPropose': false,
    'lastMessage': null,
    'unreadCount': 1,
    'hasNews': true,
    'lastNumber': 4,
    'lastActivityAt': '2027-02-01T10:00:00Z',
  },
  'messages': [
    {
      'id': 'm1',
      'number': 1,
      'mine': false,
      'body': null,
      'createdAt': '2027-02-01T09:00:00Z',
    },
  ],
  'hasOlder': true,
  'offers': [
    {
      'id': 'o1',
      'number': 2,
      'mine': true,
      'previousId': null,
      'amount': 4300.5,
      'moveInDate': '2027-03-01',
      'status': 'COUNTERED',
      'createdAt': '2027-02-01T09:10:00Z',
      'expiresAt': '2027-02-04T09:10:00Z',
    },
  ],
  'visits': [
    {
      'id': 'v1',
      'number': 4,
      'mine': false,
      'scheduledAt': '2027-02-10T09:00:00Z',
      'status': 'CONFIRMED',
      'createdAt': '2027-02-01T09:20:00Z',
    },
  ],
};

DealRepository _dealsWith(ScriptedAdapter adapter) =>
    DealRepository(apiClient: apiClientWith(adapter));

void main() {
  test('a conversation is read with its messages, offers and visits', () async {
    final adapter = ScriptedAdapter([200, 200], _threadJson);
    final thread = await _dealsWith(adapter).fetchThread('c1');

    expect(adapter.requests.single.path, '/api/v1/conversations/c1/thread');
    expect(adapter.requests.single.queryParameters, isEmpty);
    expect(thread.conversation.otherLabel, 'Membre indisponible');
    expect(thread.conversation.listingLabel, 'Annonce indisponible');
    expect(thread.conversation.rentalType.priceUnit, 'nuit');
    expect(thread.page.hasOlder, isTrue);
    expect(thread.page.messages.single.body, isNull);
    expect(thread.offers.single.amount, 4300.5);
    expect(thread.offers.single.status, OfferStatus.countered);
    expect(thread.offers.single.moveInDate, DateTime(2027, 3));
    expect(thread.visits.single.status, VisitStatus.confirmed);
    expect(thread.visits.single.scheduledAt.toUtc(), DateTime.utc(2027, 2, 10, 9));

    await _dealsWith(adapter).fetchThread('c1', after: 4);
    expect(adapter.requests.last.queryParameters, {'after': 4});
  });

  test('actions use the routes of the API', () async {
    final adapter = ScriptedAdapter(List.filled(9, 200), const {'id': 'c1'});
    final deals = _dealsWith(adapter);
    expect(await deals.contact('l1', 'Bonjour'), 'c1');
    await deals.markRead('c1', 7);
    await deals.setBlocked('c1', blocked: true);
    await deals.setBlocked('c1', blocked: false);
    await deals.proposeOffer(
      'c1',
      OfferDraft(amount: 4000, moveInDate: DateTime(2027, 3)),
    );
    await deals.counterOffer('c1', 'o1', const OfferDraft(amount: 4200));
    await deals.answerOffer('c1', 'o1', OfferAnswer.accept);
    await deals.proposeVisit('c1', DateTime.utc(2027, 2, 10, 9));
    await deals.cancelVisit('c1', 'v1');

    expect(
      adapter.requests.map((request) => '${request.method} ${request.path}'),
      [
        'POST /api/v1/conversations',
        'PUT /api/v1/conversations/c1/read',
        'PUT /api/v1/conversations/c1/block',
        'DELETE /api/v1/conversations/c1/block',
        'POST /api/v1/conversations/c1/offers',
        'POST /api/v1/conversations/c1/offers/o1/counter',
        'POST /api/v1/conversations/c1/offers/o1/accept',
        'POST /api/v1/conversations/c1/visits',
        'POST /api/v1/conversations/c1/visits/v1/cancel',
      ],
    );
    expect(adapter.requests[1].data, {'number': 7});
    expect(
      adapter.requests[4].data,
      {'amount': 4000.0, 'moveInDate': '2027-03-01'},
    );
    expect(
      adapter.requests[7].data,
      {'scheduledAt': '2027-02-10T09:00:00.000Z'},
    );
  });

  test('an answer that arrives too late is a conflict', () {
    expect(
      _dealsWith(ScriptedAdapter([409], const {}))
          .answerOffer('c1', 'o1', OfferAnswer.accept),
      throwsA(
        isA<AppException>()
            .having((e) => e.type, 'type', AppErrorType.conflict),
      ),
    );
  });

  test('notifications are read, even of a type added later', () async {
    final adapter = ScriptedAdapter([200, 204], const {
      'content': [
        {
          'id': 'n1',
          'type': 'OFFER_ACCEPTED',
          'actorName': 'Salma',
          'listingTitle': 'Studio',
          'conversationId': 'c1',
          'listingId': 'l1',
          'postId': null,
          'read': false,
          'createdAt': '2027-02-01T10:00:00Z',
        },
        {
          'id': 'n2',
          'type': 'ADDED_LATER',
          'read': true,
          'createdAt': '2027-02-01T10:00:00Z',
        },
      ],
      'page': 0,
      'totalElements': 2,
      'last': true,
    });
    final repository =
        NotificationRepository(apiClient: apiClientWith(adapter));
    final page = await repository.fetchPage();
    expect(page.items.first.text, contains('Aucun bail n’est encore signé'));
    expect(page.items.last.type, NotificationType.unknown);
    await repository.markRead('n1');
    expect(adapter.requests.last.path, '/api/v1/notifications/n1/read');
  });
}
