import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/features/community/data/community_repository.dart';
import 'package:darbikhir_front/features/community/models/community.dart';
import 'package:darbikhir_front/features/moderation/data/moderation_repository.dart';
import 'package:darbikhir_front/features/moderation/models/report.dart';

import 'scripted_api.dart';

const _commentJson = {
  'id': 'parent',
  'authorId': null,
  'authorName': null,
  'body': null,
  'score': 0,
  'myVote': 0,
  'removed': true,
  'hidden': false,
  'hiddenReason': null,
  'createdAt': '2027-01-20T10:00:00Z',
  'editedAt': null,
  'replies': [
    {
      'id': 'reply',
      'authorId': 'member',
      'authorName': 'Salma',
      'body': 'Merci !',
      'score': 2,
      'myVote': 1,
      'removed': false,
      'hidden': false,
      'createdAt': '2027-01-20T11:00:00Z',
      'editedAt': '2027-01-20T12:00:00Z',
      'replies': <Object>[],
    },
  ],
};

CommunityRepository _communityWith(ScriptedAdapter adapter) =>
    CommunityRepository(apiClient: apiClientWith(adapter));

ModerationRepository _moderationWith(ScriptedAdapter adapter) =>
    ModerationRepository(apiClient: apiClientWith(adapter));

Matcher _throwsType(AppErrorType type) =>
    throwsA(isA<AppException>().having((e) => e.type, 'type', type));

void main() {
  test('the communities are read from a JSON list', () async {
    final adapter = ScriptedAdapter([200], [
      {
        'slug': 'fes',
        'kind': 'CITY',
        'name': 'Fès',
        'description': 'Vivre à Fès',
      },
    ]);

    final communities = await _communityWith(adapter).fetchCommunities();

    expect(communities.single.name, 'Fès');
    expect(communities.single.kind, CommunityKind.city);
  });

  test('a removed comment keeps its replies', () async {
    final adapter = ScriptedAdapter([200], {
      'content': [_commentJson],
      'page': 0,
      'totalElements': 1,
      'last': true,
    });

    final page = await _communityWith(adapter)
        .fetchComments('abc', sort: ContributionSort.top);

    expect(adapter.requests.single.uri.path, '/api/v1/posts/abc/comments');
    expect(adapter.requests.single.uri.queryParameters,
        {'sort': 'TOP', 'page': '0'});
    final comment = page.items.single;
    expect(comment.isRemoved, isTrue);
    expect(comment.replies.single.body, 'Merci !');
    expect(comment.replies.single.votes.myVote, 1);
    expect(comment.replies.single.isEdited, isTrue);
  });

  test('a vote is sent with PUT and cancelled with DELETE', () async {
    final adapter =
        ScriptedAdapter([200, 200, 200], {'score': 4, 'myVote': 1});
    final repository = _communityWith(adapter);

    final votes = await repository.votePost('abc', 1);
    await repository.voteComment('def', -1);
    await repository.votePost('abc', 0);

    expect(votes.score, 4);
    expect(adapter.requests.map((r) => '${r.method} ${r.uri.path}'), [
      'PUT /api/v1/posts/abc/vote',
      'PUT /api/v1/comments/def/vote',
      'DELETE /api/v1/posts/abc/vote',
    ]);
    expect(adapter.requests[0].data, {'direction': 'UP'});
    expect(adapter.requests[1].data, {'direction': 'DOWN'});
  });

  test('a report and a decision use the codes of the API', () async {
    final adapter = ScriptedAdapter([201, 200], const {});
    final repository = _moderationWith(adapter);

    await repository.report(
      targetType: ReportTargetType.comment,
      targetId: 'abc',
      reason: ReportReason.other,
      details: 'Hors sujet',
    );
    await repository.decide('r1', hide: true, note: 'Insultes');

    expect(adapter.requests[0].data, {
      'targetType': 'COMMENT',
      'targetId': 'abc',
      'reason': 'OTHER',
      'details': 'Hors sujet',
    });
    expect(adapter.requests[1].uri.path, '/api/v1/admin/reports/r1/decision');
    expect(adapter.requests[1].data, {'action': 'HIDE', 'note': 'Insultes'});
  });

  test('hidden contents are read by type and restored without a body', () async {
    final adapter = ScriptedAdapter([200, 204], {
      'content': [
        {
          'type': 'LISTING',
          'id': 'abc',
          'title': 'Studio',
          'text': 'Au centre',
          'authorName': 'Salma',
          'hiddenReason': 'Photos volées',
          'hiddenAt': '2027-01-20T10:00:00Z',
          'automatic': false,
        },
      ],
      'page': 0,
      'totalElements': 1,
      'last': true,
    });
    final repository = _moderationWith(adapter);

    final page = await repository.fetchHidden(ReportTargetType.listing);
    await repository.restore(ReportTargetType.listing, 'abc');

    expect(page.items.single.hiddenReason, 'Photos volées');
    expect(adapter.requests.map((r) => '${r.method} ${r.uri.path}'), [
      'GET /api/v1/admin/hidden-contents/LISTING',
      'POST /api/v1/admin/hidden-contents/LISTING/abc/restore',
    ]);
  });

  test('conflicts and limits have their own errors', () async {
    final repository =
        _communityWith(ScriptedAdapter([409, 429], const {}));

    await expectLater(
      repository.fetchPost('abc'),
      _throwsType(AppErrorType.conflict),
    );
    await expectLater(
      repository.fetchPost('abc'),
      _throwsType(AppErrorType.tooManyRequests),
    );
  });
}
