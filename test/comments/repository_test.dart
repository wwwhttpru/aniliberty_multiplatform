import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/comments/data/comments_repository.dart';
import 'package:aniliberty_multiplatform/src/features/comments/domain/comments.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../account/account_fixture.dart';

const _path = '/anime/releases/10359/comments';
const _comment = {'id': 'root', 'message': 'Hello'};

Map<String, Object> _page(
  List<Object?> items, {
  String? next,
  int? total,
}) => {
  'data': items,
  'meta': {
    'cursor': {'next': next, 'has_more': next != null},
    if (total != null) 'comments_count': total,
  },
};

void main() {
  late AccountFixture api;

  ICommentsRepository repository() => CommentsRepository(
    client: api.coreV2,
    session: api.auth.session,
  );

  RequestOptions request() {
    expect(api.requests, hasLength(1));
    return api.requests.singleOrNull ?? fail('Expected one request');
  }

  setUp(() async {
    api = AccountFixture();
    addTearDown(api.dispose);
    await api.init();
  });

  test(
    'a guest request is pinned to the guest session without a bearer',
    () async {
      api.response = _page([]);
      final page = await repository().load(10359);
      final sent = request();
      expect(sent.method, 'GET');
      expect(sent.path, _path);
      expect(sent.queryParameters, {'limit': 5});
      expect(sent.extra[AuthInterceptor.sessionKey], same(api.auth.session));
      expect(sent.headers.containsKey('Authorization'), isFalse);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    },
  );

  test(
    'threads include a preview, with the full reply and release counts',
    () async {
      api.response = _page(
        [
          {
            ..._comment,
            'created_at': '2026-02-01T10:00:00+03:00',
            'author': {
              'id': 42,
              'nickname': 'Reader',
              'avatar': {'thumbnail': '/tiny.jpg', 'preview': '/large.jpg'},
            },
            'replies_count': 4,
            'replies': [
              {
                'id': 'reply',
                'parent_id': 'root',
                'message': '@[Reader], hello!',
                'is_spoiler_by_moderator': true,
              },
            ],
          },
        ],
        next: 'more',
        total: 18,
      );

      final page = await repository().load(10359);
      expect(page.commentsCount, 18);
      expect(page.nextCursor, 'more');
      expect(page.hasMore, isTrue);
      expect(page.items, hasLength(1));
      final thread = page.items.singleOrNull ?? fail('Missing thread');
      expect(thread.nickname, 'Reader');
      expect(thread.authorId, 42);
      expect(thread.avatar, '/tiny.jpg');
      expect(thread.createdAt, DateTime.utc(2026, 2, 1, 7));
      expect(thread.repliesCount, 4);
      expect(thread.replies, hasLength(1));
      final reply = thread.replies.singleOrNull ?? fail('Missing reply');
      expect(reply.parentId, thread.id);
      expect(reply.hiddenBySpoiler, isTrue);
      expect(reply.message, '@[Reader], hello!');
      expect(reply.displayMessage, '@Reader, hello!');
    },
  );

  test(
    'the next threads page uses the site limit and the opaque cursor',
    () async {
      api.response = _page([_comment]);
      await repository().load(10359, cursor: 'a+b=');
      expect(request().queryParameters, {'limit': 15, 'cursor': 'a+b='});
    },
  );

  test('reply pagination continues from the last preview ID', () async {
    api.response = _page([
      {'id': 'reply2', 'parent_id': 'root', 'message': 'Next'},
    ]);
    final page = await repository().replies(10359, 'root', cursor: 'reply1');
    final sent = request();
    expect(sent.path, '$_path/root/replies');
    expect(sent.queryParameters, {'limit': 50, 'cursor': 'reply1'});
    expect(page.items, hasLength(1));
    expect(page.items.singleOrNull?.id, 'reply2');
    expect(page.hasMore, isFalse);
  });

  test(
    'an unchanged cursor cannot trigger an endless pagination loop',
    () async {
      api.response = _page([_comment], next: 'same');
      await expectLater(
        repository().load(10359, cursor: 'same'),
        throwsA(isA<CommentsException>()),
      );
    },
  );

  test('a removed root can still contain replies by a deleted user', () async {
    api.response = _page([
      {
        'id': 'root',
        'status': 'REMOVED_BY_MODERATOR',
        'author': null,
        'message': null,
        'replies': [
          {
            'id': 'reply',
            'parent_id': 'root',
            'message': 'Still visible',
            'author': {'id': null, 'nickname': 'Former user'},
          },
        ],
      },
    ]);
    final page = await repository().load(10359);
    expect(page.items, hasLength(1));
    final root = page.items.singleOrNull ?? fail('Missing root');
    expect(root.isRemoved, isTrue);
    expect(root.replies, hasLength(1));
    expect(root.replies.singleOrNull?.message, 'Still visible');
  });

  test('an unexpected reply shape is not treated as an empty thread', () async {
    api.response = _page([
      {
        ..._comment,
        'replies': ['invalid'],
      },
    ]);
    await expectLater(
      repository().load(10359),
      throwsA(
        isA<CommentsException>().having(
          (error) => error.cause,
          'cause',
          isA<FormatException>(),
        ),
      ),
    );
  });

  group('account actions', () {
    setUp(() => api.login());

    test('a new thread sends a null parent and uses the returned ID', () async {
      api.response = {..._comment, 'is_editable': true};
      final result = await repository().create(10359, message: '  Hello  ');
      final sent = request();
      expect(sent.headers['Authorization'], 'Bearer test-token');
      expect(sent.method, 'POST');
      expect(sent.path, _path);
      expect(sent.data, {
        'message': 'Hello',
        'parent_id': null,
        'is_spoiler': false,
      });
      expect(result.id, 'root');
      expect(result.isEditable, isTrue);
    });

    test(
      'a reply targets the selected reply while keeping mention markup',
      () async {
        const message = '@[Reader], spoilers';
        api.response = {
          'id': 'reply2',
          'message': message,
          'parent_id': 'root',
          'is_spoiler': true,
        };
        final result = await repository().create(
          10359,
          message: message,
          parentId: 'reply',
          isSpoiler: true,
        );
        expect(request().data, {
          'message': message,
          'parent_id': 'reply',
          'is_spoiler': true,
        });
        expect(result.parentId, 'root');
        expect(result.hiddenBySpoiler, isTrue);
      },
    );

    test('an edit only patches text and the spoiler flag', () async {
      api.response = {..._comment, 'edited_at': '2026-02-01T07:00:00Z'};
      final result = await repository().update(
        10359,
        'root',
        message: 'Hello',
        isSpoiler: false,
      );
      final sent = request();
      expect(sent.method, 'PATCH');
      expect(sent.path, '$_path/root');
      expect(sent.data, {'message': 'Hello', 'is_spoiler': false});
      expect(result.editedAt, DateTime.utc(2026, 2, 1, 7));
    });

    test('blank comments are rejected before sending', () async {
      await expectLater(
        repository().create(10359, message: '  \n\u200B\uFEFF'),
        throwsA(isA<CommentsException>()),
      );
      expect(api.requests, isEmpty);
    });

    test(
      'removing a comment leaves a tombstone without the original message',
      () async {
        api.response = {..._comment, 'status': 'REMOVED_BY_AUTHOR'};
        final result = await repository().remove(10359, 'root');
        final sent = request();
        expect(sent.method, 'DELETE');
        expect(sent.path, '$_path/root');
        expect(result.status, 'REMOVED_BY_AUTHOR');
        expect(result.isRemoved, isTrue);
        expect(result.message, isEmpty);
        expect(result.isEditable, isFalse);
      },
    );

    for (final (liked, method) in [(true, 'POST'), (false, 'DELETE')]) {
      test('$method a like uses the count returned by the server', () async {
        api.response = {..._comment, 'likes_count': 12, 'is_liked': liked};
        final result = await repository().setLike(10359, 'root', liked: liked);
        final sent = request();
        expect(sent.method, method);
        expect(sent.path, '$_path/root/like');
        expect(result.likesCount, 12);
        expect(result.isLiked, liked);
      });
    }

    test('an edit response for a different thread is rejected', () async {
      api.response = _comment;
      await expectLater(
        repository().update(10359, 'other', message: 'Hello', isSpoiler: false),
        throwsA(isA<CommentsException>()),
      );
    });

    test('an expired edit window retains the original error without showing server text', () async {
      api
        ..status = 403
        ..response = {'code': 'EDIT_WINDOW_IS_CLOSED', 'message': 'debug info'};
      await expectLater(
        repository().update(10359, 'root', message: 'Hi', isSpoiler: false),
        throwsA(
          isA<CommentsException>()
              .having((error) => error.code, 'code', 'EDIT_WINDOW_IS_CLOSED')
              .having((error) => error.statusCode, 'status', 403)
              .having((error) => error.cause, 'cause', isA<DioException>())
              .having(
                (error) => error.userMessage,
                'message',
                'Время редактирования истекло',
              ),
        ),
      );
    });

    test('rate limiting does not automatically retry a write', () async {
      api.status = 429;
      await expectLater(
        repository().create(10359, message: 'Hello'),
        throwsA(
          isA<CommentsException>().having(
            (error) => error.retryAfter,
            'retry delay',
            15,
          ),
        ),
      );
      expect(api.requests, hasLength(1));
    });

    test(
      'a client created before logout cannot act for the next user',
      () async {
        final previous = repository();
        await api.auth.deleteToken(session: api.auth.session);
        await api.login();
        await expectLater(
          previous.remove(10359, 'root'),
          throwsA(isA<CommentsException>()),
        );
        expect(api.requests, isEmpty);
      },
    );
  });
}
