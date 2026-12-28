import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/user/user.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/comments/domain/comments.dart';
import 'package:aniliberty_multiplatform/src/features/comments/widget/comments_screen.dart';
import 'package:aniliberty_multiplatform/src/features/profile/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_scope/yx_scope.dart';

import '../catalog/discovery_host.dart';

const _reply = ReleaseComment(
  id: 'reply',
  authorId: 9,
  nickname: 'Iris',
  message: 'Первый ответ',
);
const _other = ReleaseComment(
  id: 'other',
  authorId: 9,
  nickname: 'Iris',
  message: 'Чужой текст',
);
const _root = ReleaseComment(
  id: 'root',
  authorId: 7,
  nickname: 'Viewer',
  message: 'Моя запись',
  isEditable: true,
  repliesCount: 2,
  replies: [_reply],
);

class _Comments extends Fake implements ICommentsRepository {
  CommentsPage page;
  _Comments(List<ReleaseComment> items, {String? nextCursor})
    : page = CommentsPage(items: items, nextCursor: nextCursor);

  final loads = <String?>[];
  final replyLoads = <(String, String?)>[];
  final likes = <(String, bool)>[];
  final creates = <(String?, String, bool)>[];
  final edits = <(String, String, bool)>[];
  final removes = <String>[];
  CommentsException? failure;
  Completer<ReleaseComment>? pending;

  void _check() {
    if (failure case final error?) throw error;
  }

  @override
  Future<CommentsPage> load(int releaseId, {String? cursor, int? limit}) async {
    expect(releaseId, 42);
    loads.add(cursor);
    _check();
    return page;
  }

  @override
  Future<CommentsPage> replies(
    int releaseId,
    String commentId, {
    String? cursor,
    int limit = 50,
  }) async {
    replyLoads.add((commentId, cursor));
    _check();
    return const CommentsPage(
      items: [
        _reply,
        ReleaseComment(id: 'second', message: 'Ещё один ответ'),
      ],
    );
  }

  @override
  Future<ReleaseComment> setLike(
    int releaseId,
    String commentId, {
    required bool liked,
  }) async {
    likes.add((commentId, liked));
    _check();
    return ReleaseComment(
      id: commentId,
      authorId: 9,
      message: _other.message,
      isLiked: liked,
      likesCount: liked ? 1 : 0,
    );
  }

  @override
  Future<ReleaseComment> create(
    int releaseId, {
    required String message,
    String? parentId,
    bool isSpoiler = false,
  }) async {
    creates.add((parentId, message, isSpoiler));
    _check();
    if (pending case final delayed?) return delayed.future;
    return ReleaseComment(
      id: 'new',
      authorId: 7,
      message: message,
      isSpoiler: isSpoiler,
      parentId: parentId,
    );
  }

  @override
  Future<ReleaseComment> update(
    int releaseId,
    String commentId, {
    required String message,
    required bool isSpoiler,
  }) async {
    edits.add((commentId, message, isSpoiler));
    _check();
    return ReleaseComment(
      id: commentId,
      authorId: 7,
      message: message,
      isSpoiler: isSpoiler,
    );
  }

  @override
  Future<ReleaseComment> remove(int releaseId, String commentId) async {
    removes.add(commentId);
    _check();
    return ReleaseComment(id: commentId, status: 'REMOVED_BY_AUTHOR');
  }
}

class _Navigation extends Fake implements IAuthNavigationInteractor {
  int logins = 0;
  @override
  void openLogin() => logins++;
}

class _AuthSM extends Fake implements AuthSM {
  final _states = StreamController<AuthState>.broadcast();
  @override
  AuthState state = const AuthState.authenticated();
  @override
  Stream<AuthState> get stream => _states.stream;

  void logout() {
    state = const AuthState.unauthenticated();
    _states.add(state);
  }

  @override
  Future<void> close() => _states.close();
}

class _Auth extends Fake implements AuthContainerOutputScope {
  @override
  final _AuthSM authSM = _AuthSM();
  @override
  final _Navigation navigationInteractor = _Navigation();
  @override
  final ProfileContainerHolder profileContainerHolder;
  _Comments comments;

  _Auth(this.comments, _Profile profile)
    : profileContainerHolder = _ProfileHolder(profile);

  @override
  ICommentsRepository createComments() => comments;
}

class _ProfileHolder extends ProfileContainerHolder {
  final ProfileContainerOutputScope _profile;
  _ProfileHolder(this._profile);
  @override
  ProfileContainerOutputScope get scope => _profile;
  @override
  ScopeState<ProfileContainerOutputScope> get state =>
      ScopeState.available(scope: _profile);
}

class _Profile extends Fake implements ProfileContainerOutputScope {
  @override
  final ProfileSM profileSM;

  _Profile({required bool isNew})
    : profileSM = ProfileSM(repository: _ProfileRepository(isNew: isNew));
}

class _ProfileRepository extends Fake implements IProfileRepository {
  final bool isNew;
  _ProfileRepository({required this.isNew});

  @override
  Future<UserProfileModel> getProfile() async => UserProfileModel(
    id: 7,
    login: 'viewer',
    email: 'viewer@example.test',
    nickname: 'Viewer',
    isNew: isNew,
    createdAt: DateTime.utc(2025),
  );
}

Future<_Auth> _open(
  WidgetTester tester,
  _Comments comments, {
  bool closed = false,
  bool guest = false,
  bool isNew = false,
  double width = 320,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final profile = _Profile(isNew: isNew);
  await profile.profileSM.init();
  addTearDown(profile.profileSM.close);
  final auth = _Auth(comments, profile);
  if (guest) auth.authSM.logout();
  addTearDown(auth.authSM.close);
  await tester.pumpWidget(
    discoveryHost<AuthContainerOutputScope>(
      auth,
      CommentsScreen(releaseId: 42, closed: closed),
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.pump();
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new account can read but cannot post or like', (tester) async {
    final comments = _Comments([_other]);
    await _open(tester, comments, isNew: true);
    expect(find.text(_other.message), findsOneWidget);
    expect(find.textContaining('Новые аккаунты'), findsOneWidget);
    expect(find.text('Написать комментарий'), findsNothing);
    await _tap(tester, find.text('Ответить'));
    await _tap(tester, find.byTooltip('Поставить лайк'));
    expect(find.byType(TextField), findsNothing);
    expect(comments.likes, isEmpty);
  });

  testWidgets('guest sees neither hidden nor deleted content and can log in', (
    tester,
  ) async {
    final comments = _Comments(const [
      ReleaseComment(
        id: '1',
        message: '@[Iris], финал',
        isSpoilerByModerator: true,
      ),
      ReleaseComment(
        id: '2',
        message: 'Скрытый текст',
        nickname: 'Скрытый автор',
        status: 'REMOVED_BY_MODERATOR',
      ),
    ]);
    final auth = await _open(tester, comments, guest: true);
    expect(find.text('@Iris, финал'), findsNothing);
    expect(find.text('Комментарий удалён модератором'), findsOneWidget);
    expect(find.text('Скрытый текст'), findsNothing);
    expect(find.text('Скрытый автор'), findsNothing);
    await _tap(tester, find.text('Показать спойлер'));
    expect(find.text('@Iris, финал'), findsOneWidget);
    await _tap(tester, find.text('Скрыть спойлер'));
    expect(find.text('@Iris, финал'), findsNothing);
    await _tap(tester, find.text('Ответить'));
    await _tap(tester, find.byTooltip('Поставить лайк'));
    await _tap(tester, find.text('Войти, чтобы комментировать'));
    expect(auth.navigationInteractor.logins, 3);
    expect(comments.likes, isEmpty);
    expect(comments.creates, isEmpty);
  });

  testWidgets(
    'root and reply retries keep independent cursors and deduplicate overlaps',
    (tester) async {
      final comments = _Comments([_root], nextCursor: 'page2');
      await _open(tester, comments, width: 1200);
      expect(find.text(_reply.message), findsNothing);
      await _tap(tester, find.text('Ответы · 2'));
      expect(find.text(_reply.message), findsOneWidget);
      comments.failure = const CommentsException(userMessage: 'Нет сети');
      await _tap(tester, find.text('Ещё ответы'));
      expect(find.text('Нет сети'), findsOneWidget);
      comments.failure = null;
      await _tap(tester, find.text('Повторить'));
      expect(comments.replyLoads, [('root', 'reply'), ('root', 'reply')]);
      expect(find.text(_reply.message), findsOneWidget);
      expect(find.text('Ещё один ответ'), findsOneWidget);
      await _tap(tester, find.text('Свернуть ответы'));
      comments.failure = const CommentsException(
        userMessage: 'Ошибка страницы',
      );
      await _tap(tester, find.text('Ещё комментарии'));
      expect(find.text(_root.message), findsOneWidget);
      comments
        ..failure = null
        ..page = const CommentsPage(items: [_root, _other]);
      await _tap(tester, find.text('Повторить'));
      expect(comments.loads, [null, 'page2', 'page2']);
      expect(find.text(_root.message), findsOneWidget);
      expect(find.text(_other.message), findsOneWidget);
      await _tap(tester, find.text('Ответы · 2'));
      expect(find.text('Ещё один ответ'), findsOneWidget);
    },
  );

  testWidgets('closed discussion still allows likes on other authors only', (
    tester,
  ) async {
    final comments = _Comments([_root, _other]);
    await _open(tester, comments, closed: true);
    expect(find.text('Обсуждение закрыто'), findsOneWidget);
    expect(find.text('Ответить'), findsNothing);
    expect(find.text('Написать комментарий'), findsNothing);
    await _tap(tester, find.byTooltip('Поставить лайк').first);
    expect(comments.likes, isEmpty);
    await _tap(tester, find.byTooltip('Поставить лайк').last);
    await _tap(tester, find.byTooltip('Убрать лайк'));
    expect(comments.likes, [('other', true), ('other', false)]);
  });

  testWidgets(
    'empty state, validation, throttled retry, spoiler and posting cooldown',
    (tester) async {
      final comments = _Comments([]);
      await _open(tester, comments);
      expect(find.text('Комментариев пока нет'), findsOneWidget);
      await _tap(tester, find.text('Написать комментарий'));
      await tester.enterText(find.byType(TextField), '   ');
      await _tap(tester, find.text('Отправить'));
      expect(comments.creates, isEmpty);
      await tester.enterText(find.byType(TextField), '  Тайна  ');
      await _tap(tester, find.text('Спойлер'));
      comments.failure = const CommentsException(
        userMessage: 'Подождите',
        retryAfter: 5,
      );
      await _tap(tester, find.text('Отправить'));
      expect(find.text('Подождите'), findsOneWidget);
      expect(find.text('  Тайна  '), findsOneWidget);
      expect(find.text('Отправить'), findsNothing);
      comments.failure = null;
      await tester.pump(const Duration(seconds: 5));
      await _tap(tester, find.text('Отправить'));
      expect(comments.creates, [(null, 'Тайна', true), (null, 'Тайна', true)]);
      expect(find.text('Тайна'), findsNothing);
      await _tap(tester, find.text('Показать спойлер'));
      expect(find.text('Тайна'), findsOneWidget);
      await _tap(tester, find.text('Написать комментарий'));
      expect(find.text('Отправить'), findsNothing);
      await tester.pump(const Duration(seconds: 15));
      expect(find.text('Отправить'), findsOneWidget);
    },
  );

  testWidgets(
    'nested reply targets the selected comment without skipping earlier replies',
    (tester) async {
      final comments = _Comments([_root]);
      await _open(tester, comments);
      await _tap(tester, find.text('Ответы · 2'));
      await _tap(tester, find.text('Ответить').last);
      expect(find.text('@[Iris], '), findsOneWidget);
      await tester.enterText(find.byType(TextField), '@[Iris], верно');
      await _tap(tester, find.text('Отправить'));
      expect(comments.creates, [('reply', '@[Iris], верно', false)]);
      expect(find.text('@Iris, верно'), findsOneWidget);
      await _tap(tester, find.text('Ещё ответы'));
      expect(comments.replyLoads, [('root', 'reply')]);
      expect(find.text('@Iris, верно'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('@Iris, верно')).dy,
        greaterThan(tester.getTopLeft(find.text('Ещё один ответ')).dy),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'editing expires separately from deletion and replies survive both',
    (tester) async {
      final comments = _Comments([_root]);
      await _open(tester, comments);
      await _tap(tester, find.text('Ответы · 2'));
      await _tap(tester, find.byTooltip('Редактировать'));
      expect(find.text('Моя запись'), findsNWidgets(2));
      await tester.enterText(find.byType(TextField), 'Исправлено');
      await _tap(tester, find.text('Сохранить'));
      expect(comments.edits, [('root', 'Исправлено', false)]);
      expect(find.text('Исправлено'), findsOneWidget);
      expect(find.byTooltip('Редактировать'), findsNothing);
      await _tap(tester, find.byTooltip('Удалить комментарий'));
      await _tap(tester, find.text('Отмена'));
      expect(comments.removes, isEmpty);
      await _tap(tester, find.byTooltip('Удалить комментарий'));
      await _tap(tester, find.text('Удалить'));
      expect(comments.removes, ['root']);
      expect(find.text('Комментарий удалён автором'), findsOneWidget);
      expect(find.text(_reply.message), findsOneWidget);
    },
  );

  testWidgets('logout detaches an in-flight reply and drops its draft', (
    tester,
  ) async {
    final delayed = Completer<ReleaseComment>();
    final comments = _Comments([_other])..pending = delayed;
    final auth = await _open(tester, comments);
    await _tap(tester, find.text('Ответить'));
    await tester.enterText(find.byType(TextField), 'Черновик');
    await tester.pump();
    await tester.tap(find.text('Отправить'));
    await tester.pump();
    expect(comments.creates, [('other', 'Черновик', false)]);
    auth.comments = _Comments([]);
    auth.authSM.logout();
    await tester.pumpAndSettle();
    delayed.complete(
      const ReleaseComment(id: 'stale', message: 'Устаревший ответ'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Черновик'), findsNothing);
    expect(find.text('Устаревший ответ'), findsNothing);
    expect(find.text('Комментариев пока нет'), findsOneWidget);
  });
}
