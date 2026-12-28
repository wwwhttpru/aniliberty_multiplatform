/// A page of threads or a page of replies to one thread.
final class CommentsPage {
  final List<ReleaseComment> items;
  final String? nextCursor;

  /// Total for the release, including replies, even on a replies page.
  final int? commentsCount;

  const CommentsPage({
    required this.items,
    this.nextCursor,
    this.commentsCount,
  });

  bool get hasMore => nextCursor != null;
}

/// A thread may include a preview of its replies. Removed comments keep
/// their position in the discussion but never expose the original message.
final class ReleaseComment {
  final String id;
  final String? parentId;
  final String message;
  final bool isSpoiler;
  final bool isSpoilerByModerator;
  final String? status;
  final int likesCount;
  final int repliesCount;
  final bool isLiked;
  final bool isEditable;
  final DateTime? editedAt;
  final DateTime? createdAt;
  final int? authorId;
  final String? nickname;
  final String? avatar;
  final List<ReleaseComment> replies;

  const ReleaseComment({
    required this.id,
    this.parentId,
    this.message = '',
    this.isSpoiler = false,
    this.isSpoilerByModerator = false,
    this.status,
    this.likesCount = 0,
    this.repliesCount = 0,
    this.isLiked = false,
    this.isEditable = false,
    this.editedAt,
    this.createdAt,
    this.authorId,
    this.nickname,
    this.avatar,
    this.replies = const [],
  });

  bool get isRemoved => status != null;
  bool get hiddenBySpoiler => isSpoiler || isSpoilerByModerator;

  static final _mention = RegExp(r'@\[([^\]\n]+)\]');

  /// Keep mention markup in [message] for editing.
  String get displayMessage => isRemoved
      ? ''
      : message.replaceAllMapped(_mention, (match) => '@${match.group(1)}');
}

/// Scoped to the current session, including guests. Mutations return the
/// server's updated comment. Failures are reported as [CommentsException].
abstract interface class ICommentsRepository {
  Future<CommentsPage> load(int releaseId, {String? cursor, int? limit});

  /// Start after the last preview reply ID, then use [CommentsPage.nextCursor].
  Future<CommentsPage> replies(
    int releaseId,
    String commentId, {
    String? cursor,
    int limit = 50,
  });

  /// [parentId] identifies the comment being answered, or null for a new thread.
  Future<ReleaseComment> create(
    int releaseId, {
    required String message,
    String? parentId,
    bool isSpoiler = false,
  });

  Future<ReleaseComment> update(
    int releaseId,
    String commentId, {
    required String message,
    required bool isSpoiler,
  });

  Future<ReleaseComment> remove(int releaseId, String commentId);

  Future<ReleaseComment> setLike(
    int releaseId,
    String commentId, {
    required bool liked,
  });
}

/// Only [userMessage] is intended for display. [retryAfter] is in seconds.
final class CommentsException implements Exception {
  final String userMessage;
  final String? code;
  final int? retryAfter;
  final int? statusCode;
  final Object? cause;

  const CommentsException({
    required this.userMessage,
    this.code,
    this.retryAfter,
    this.statusCode,
    this.cause,
  });
}
