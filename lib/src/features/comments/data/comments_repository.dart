import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/comments/domain/comments.dart';
import 'package:dio/dio.dart';

/// ReleaseComments on https://www.aniliberty.top/anime/releases/fool-night
/// uses https://cdn.anilibria.top/static/D5h0fqCw.js. These routes are not
/// yet listed in the public OpenAPI schema.
final class CommentsRepository implements ICommentsRepository {
  final Dio _client;
  final Object _session;
  const CommentsRepository({required this._client, required this._session});

  String _threads(int releaseId) => '/anime/releases/$releaseId/comments';

  String _item(int releaseId, String id) {
    if (id.isEmpty || id == '.' || id == '..') {
      throw const CommentsException(userMessage: 'Комментарий недоступен');
    }
    return '${_threads(releaseId)}/${Uri.encodeComponent(id)}';
  }

  @override
  Future<CommentsPage> load(int releaseId, {String? cursor, int? limit}) =>
      _loadPage(
        _threads(releaseId),
        cursor: cursor,
        limit: limit ?? (cursor == null ? 5 : 15),
      );

  @override
  Future<CommentsPage> replies(
    int releaseId,
    String commentId, {
    String? cursor,
    int limit = 50,
  }) async => _loadPage(
    '${_item(releaseId, commentId)}/replies',
    cursor: cursor,
    limit: limit,
  );

  Future<CommentsPage> _loadPage(
    String path, {
    required int limit,
    required String? cursor,
  }) => _request(
    path,
    method: 'GET',
    query: {'limit': limit, if (cursor != null) 'cursor': cursor},
    decode: (data) => _page(data, cursor),
  );

  @override
  Future<ReleaseComment> create(
    int releaseId, {
    required String message,
    String? parentId,
    bool isSpoiler = false,
  }) async => _request(
    _threads(releaseId),
    method: 'POST',
    body: {
      'message': _validate(message),
      'parent_id': parentId,
      'is_spoiler': isSpoiler,
    },
    decode: _comment,
  );

  @override
  Future<ReleaseComment> update(
    int releaseId,
    String commentId, {
    required String message,
    required bool isSpoiler,
  }) async => _request(
    _item(releaseId, commentId),
    method: 'PATCH',
    body: {'message': _validate(message), 'is_spoiler': isSpoiler},
    decode: (data) => _comment(data, expectedId: commentId),
  );

  @override
  Future<ReleaseComment> remove(int releaseId, String commentId) async =>
      _request(
        _item(releaseId, commentId),
        method: 'DELETE',
        decode: (data) => _comment(data, expectedId: commentId),
      );

  @override
  Future<ReleaseComment> setLike(
    int releaseId,
    String commentId, {
    required bool liked,
  }) async => _request(
    '${_item(releaseId, commentId)}/like',
    method: liked ? 'POST' : 'DELETE',
    decode: (data) => _comment(data, expectedId: commentId),
  );

  Future<T> _request<T>(
    String path, {
    required String method,
    required T Function(Object?) decode,
    Map<String, Object?>? body,
    Map<String, Object>? query,
  }) async {
    try {
      final response = await _client.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          extra: {AuthInterceptor.sessionKey: _session},
        ),
      );
      return decode(response.data);
    } on DioException catch (error, stack) {
      Error.throwWithStackTrace(_failure(error), stack);
    } on FormatException catch (error, stack) {
      Error.throwWithStackTrace(
        CommentsException(
          userMessage: 'Сервер вернул некорректные данные комментариев',
          cause: error,
        ),
        stack,
      );
    }
  }
}

// The site rejects a body made entirely of spaces, invisible characters and
// combining marks, but preserves those characters inside visible text.
final _visibleText = RegExp(
  r'[^\s\u200B-\u200F\u2060\uFEFF\u115F\u1160\u3164\uFFA0\u2800\p{M}]',
  unicode: true,
);

String _validate(String message) {
  final text = message.trim();
  if (!_visibleText.hasMatch(text)) {
    throw const CommentsException(userMessage: 'Введите комментарий');
  }
  return text;
}

CommentsPage _page(Object? data, String? cursor) {
  if (data case {
    'data': final List<Object?> rows,
    'meta':
        final Map<String, Object?> meta &&
        {
          'cursor': {'next': final String? next, 'has_more': final bool more},
        },
  }) {
    if (more && (next == null || next.isEmpty || next == cursor)) {
      throw const FormatException('Invalid comments cursor');
    }
    return CommentsPage(
      items: List.unmodifiable(rows.map(_comment)),
      nextCursor: more ? next : null,
      commentsCount: _field<int>(meta, 'comments_count'),
    );
  }
  throw const FormatException('Invalid comments page');
}

T? _field<T>(Map<String, Object?> row, String name) {
  final value = row[name];
  if (value is T?) return value;
  throw FormatException('Invalid comment field $name');
}

DateTime? _date(Map<String, Object?> row, String name) {
  final value = _field<String>(row, name);
  return value == null ? null : DateTime.parse(value);
}

ReleaseComment _comment(Object? row, {String? expectedId}) {
  if (row is! Map<String, Object?>) {
    throw const FormatException('Invalid release comment');
  }
  final id = _field<String>(row, 'id');
  if (id == null || id.isEmpty || (expectedId != null && id != expectedId)) {
    throw const FormatException('Invalid comment ID');
  }
  final status = _field<String>(row, 'status');
  final message = status == null ? _field<String>(row, 'message') : '';
  if (message == null) throw const FormatException('Missing comment text');
  final author = _field<Map<String, Object?>>(row, 'author');
  final replies = _field<List<Object?>>(row, 'replies') ?? const [];
  return ReleaseComment(
    id: id,
    parentId: _field<String>(row, 'parent_id'),
    message: message,
    status: status,
    isSpoiler: _field<bool>(row, 'is_spoiler') ?? false,
    isSpoilerByModerator: _field<bool>(row, 'is_spoiler_by_moderator') ?? false,
    likesCount: _field<int>(row, 'likes_count') ?? 0,
    repliesCount: _field<int>(row, 'replies_count') ?? replies.length,
    isLiked: _field<bool>(row, 'is_liked') ?? false,
    isEditable: status == null && (_field<bool>(row, 'is_editable') ?? false),
    editedAt: _date(row, 'edited_at'),
    createdAt: _date(row, 'created_at'),
    authorId: author == null ? null : _field<int>(author, 'id'),
    nickname: author == null ? null : _field<String>(author, 'nickname'),
    avatar: switch (author?['avatar']) {
      {'thumbnail': final String thumbnail} => thumbnail,
      {'preview': final String preview} => preview,
      _ => null,
    },
    replies: List.unmodifiable(replies.map(_comment)),
  );
}

CommentsException _failure(DioException error) {
  final response = error.response;
  final status = response?.statusCode;
  final code = switch (response?.data) {
    {'code': final String value} => value,
    _ => null,
  };
  final limited = status == 429 || code == 'COMMENTING_TOO_FAST';
  final delay = response?.headers['retry-after']?.firstOrNull;
  final seconds = delay == null ? null : int.tryParse(delay);
  final retryAfter = switch (seconds) {
    _ when !limited => null,
    final int value when value >= 0 => value,
    _ => 15,
  };
  final message = switch (code) {
    'COMMENTS_ARE_CLOSED' => 'Обсуждение закрыто',
    'USER_IS_BANNED' => 'Вашему аккаунту запрещено участвовать в обсуждении',
    'EMAIL_IS_NOT_VERIFIED' => 'Подтвердите адрес электронной почты',
    'ACCOUNT_IS_TOO_NEW' => 'Новые аккаунты смогут участвовать чуть позже',
    'MESSAGE_IS_DUPLICATE' => 'Этот комментарий уже опубликован',
    'PARENT_IS_NOT_COMMENTABLE' => 'На этот комментарий нельзя ответить',
    'COMMENT_IS_NOT_PUBLISHED' => 'Комментарий недоступен',
    'EDIT_WINDOW_IS_CLOSED' => 'Время редактирования истекло',
    'IS_NOT_AUTHOR' => 'Изменять можно только свои комментарии',
    'SELF_LIKE_IS_NOT_ALLOWED' => 'Нельзя поставить лайк своему комментарию',
    _ when limited => 'Слишком много запросов. Повторите через $retryAfter с',
    _ when status == 401 => 'Войдите в аккаунт ещё раз',
    _ when status == 403 => 'Недостаточно прав для этого действия',
    _ when status == 404 => 'Обсуждение или комментарий недоступны',
    _ when status == 422 => 'Проверьте текст комментария',
    _ => 'Не удалось выполнить запрос к обсуждению',
  };
  return CommentsException(
    userMessage: message,
    code: code,
    statusCode: status,
    retryAfter: retryAfter,
    cause: error,
  );
}
