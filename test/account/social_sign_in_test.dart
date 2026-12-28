import 'package:aniliberty_multiplatform/src/features/auth/data/data.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/model/auth_token.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/repository/social_sign_in.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/social_sign_in.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_fixture.dart';

void main() {
  late AccountFixture fixture;
  late SocialSignInRepository repository;

  setUp(() async {
    fixture = AccountFixture();
    addTearDown(fixture.dispose);
    await fixture.init();
    repository = SocialSignInRepository(
      client: fixture.coreV2,
      auth: fixture.auth,
    );
    fixture.response = {
      'url': 'https://provider.invalid/login',
      'state': 'example',
    };
  });

  for (final provider in SocialProvider.values) {
    test('${provider.name} can confirm a pending login', () async {
      final challenge = await repository.start(provider);
      expect(fixture.requests.single.path, endsWith('/${provider.name}/login'));
      expect(challenge.url.host, 'provider.invalid');
      fixture.status = 404;
      expect(await challenge.complete(), isFalse);
      expect(fixture.auth.currentToken, isNull);
      fixture
        ..response = {'token': 'confirmed'}
        ..status = 200;
      expect(await challenge.complete(), isTrue);
      expect(fixture.requests.last.queryParameters, {'state': 'example'});
      expect(fixture.tokens.value, 'confirmed');
    });
  }

  test('invalid provider URLs and empty tokens never sign in', () async {
    final challenge = await repository.start(SocialProvider.google);
    fixture.response = {'url': 'http://provider.invalid', 'state': 'test'};
    await expectLater(
      repository.start(SocialProvider.vk),
      throwsFormatException,
    );
    fixture.response = {'token': ''};
    await expectLater(challenge.complete(), throwsFormatException);
    expect(fixture.tokens.value, isNull);
  });

  test('a previous challenge cannot replace a password login', () async {
    final challenge = await repository.start(SocialProvider.patreon);
    fixture.response = {'token': 'first'};
    await AuthRepository(
      localDB: fixture.auth,
      remoteDB: AuthRemoteDB(appNetwork: fixture),
    ).login(login: 'example', password: 'example');
    await expectLater(challenge.complete(), throwsA(isA<DioException>()));
    expect(fixture.tokens.value, 'first');
    expect(fixture.requests, hasLength(2));
  });

  test(
    'duplicate login responses and stale logout cannot win the queue',
    () async {
      final session = fixture.auth.session;
      final first = fixture.login();
      final late = fixture.auth.createOrUpdateToken(
        const AuthToken(token: 'late'),
        session: session,
      );
      await expectLater(late, throwsA(isA<AuthSessionChanged>()));
      await first;
      await expectLater(
        fixture.auth.deleteToken(session: session),
        throwsA(isA<AuthSessionChanged>()),
      );
      expect(fixture.tokens.value, 'test-token');
      await fixture.auth.deleteToken(session: fixture.auth.session);
      expect(fixture.tokens.value, isNull);
    },
  );
}
