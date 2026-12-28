import 'dart:typed_data';

import 'package:aniliberty_multiplatform/src/datasource_v2/user/user.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/profile/data/account_repository.dart';
import 'package:aniliberty_multiplatform/src/features/profile/domain/account_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../account/account_fixture.dart';

const _settings = '/accounts/users/me/settings';

void main() {
  late AccountFixture api;
  late AccountRepository account;

  setUp(() async {
    api = AccountFixture();
    addTearDown(api.dispose);
    await api.init();
    await api.login();
    account = AccountRepository(client: api.coreV2, auth: api.auth);
  });

  RequestOptions request() {
    expect(api.requests, hasLength(1));
    return api.requests.singleOrNull ?? fail('Expected one request');
  }

  test(
    'sorts the current device first, then by most recent activity',
    () async {
      api.response = [
        {'id': 'old', 'is_current': false},
        {
          'id': 42,
          'is_current': false,
          'is_mobile': true,
          'last_active': '2026-04-04T15:00:00+03:00',
          'browser': {'name': 'Browser', 'version': 12},
          'device': {'name': 'Phone', 'platform': 'Android'},
          'location': {'country': 'Canada'},
          'ip_address': '192.0.2.1',
        },
        {'id': 'local', 'is_current': true},
      ];
      final devices = await account.sessions();
      final sent = request();
      expect(sent.path, '$_settings/sessions/fetchUserSessions');
      expect(sent.method, 'GET');
      expect(sent.extra[AuthInterceptor.sessionKey], same(api.auth.session));
      expect(devices.map((device) => device.id), ['local', '42', 'old']);
      final remote = devices.elementAtOrNull(1) ?? fail('Missing device');
      expect(remote.device, 'Phone Android');
      expect(remote.browser, 'Browser 12');
      expect(remote.country, 'Canada');
      expect(remote.address, '192.0.2.1');
      expect(remote.lastActive, DateTime.utc(2026, 4, 4, 12));
      expect(remote.mobile, isTrue);
    },
  );

  test(
    'does not present a session without a current flag as revocable',
    () async {
      api.response = [
        {'id': 'unknown'},
      ];
      await expectLater(account.sessions(), throwsA(isA<AccountException>()));
    },
  );

  test('current sessions cannot be revoked remotely', () async {
    const here = AccountSession(id: 'local', current: true);
    await expectLater(account.revoke(here), throwsA(isA<AccountException>()));
    expect(api.requests, isEmpty);
  });

  test('revocation targets just the requested session', () async {
    await account.revoke(const AccountSession(id: 'remote', current: false));
    final sent = request();
    expect(sent.method, 'DELETE');
    expect(sent.path, '$_settings/sessions/deleteUserSession/remote');
  });

  test('revoking other devices does not clear local credentials', () async {
    await account.revokeOthers();
    final sent = request();
    expect(sent.method, 'DELETE');
    expect(sent.path, '$_settings/sessions/deleteAllOtherSessions');
    expect(api.auth.currentToken, isNotNull);
  });

  test(
    'an old settings screen cannot submit changes for another login',
    () async {
      await api.auth.deleteToken(session: api.auth.session);
      await api.login();
      await expectLater(
        account.deleteAccount(),
        throwsA(isA<AccountException>()),
      );
      expect(api.requests, isEmpty);
      expect(api.auth.currentToken, isNotNull);
    },
  );

  test('the general ads flag does not imply per-placement values', () {
    final profile = UserProfileModel.fromJson({
      'id': 1,
      'email': 'reader@example.invalid',
      'login': 'reader',
      'nickname': 'Reader',
      'created_at': '2026-03-01T10:00:00Z',
      'is_with_ads': true,
      'is_with_video_ads': false,
      'is_with_content_ads': true,
      'is_new': true,
    });
    expect(profile.isWithVideoAds, isFalse);
    expect(profile.isWithContentAds, isTrue);
    expect(profile.isWithVideoAdsAlways, isNull);
    expect(profile.isNew, isTrue);
  });

  for (final (placement, action) in [
    (AccountAd.video, 'toggleIsWithVideoAds'),
    (AccountAd.everyEpisode, 'toggleIsWithVideoAdsAlways'),
    (AccountAd.content, 'toggleIsWithContentAds'),
  ]) {
    test('toggles ${placement.name} with a single bodyless POST', () async {
      await account.toggleAd(placement);
      final sent = request();
      expect(sent.path, '$_settings/site/$action');
      expect(sent.method, 'POST');
      expect(sent.data, isNull);
    });
  }

  test(
    'an origin restriction is shown without a synthetic Origin header',
    () async {
      api.status = 403;
      await expectLater(
        account.changeNickname('Reader'),
        throwsA(
          isA<AccountException>().having(
            (e) => e.restricted,
            'restricted',
            true,
          ),
        ),
      );
      final sent = request();
      expect(sent.path, '$_settings/account/updateNickname');
      expect(sent.data, {'new_nickname': 'Reader'});
      expect(
        sent.headers.keys.map((key) => key.toLowerCase()),
        isNot(contains('origin')),
      );
      expect(api.auth.currentToken, isNotNull);
    },
  );

  test('the login is not sent as a nickname', () async {
    await account.changeLogin(' reader ');
    final sent = request();
    expect(sent.path, '$_settings/account/updateLogin');
    expect(sent.data, {'new_login': 'reader'});
  });

  test('email changes require a separate verification step', () async {
    await account.requestEmailCode(' user@example.invalid ');
    await account.confirmEmail(' 123456 ');
    expect(api.requests.map((request) => request.path), [
      '$_settings/account/sendVerificationTokenToUpdateEmail',
      '$_settings/account/verifySentTokenToUpdateEmail',
    ]);
    expect(api.requests.map((request) => request.data), [
      {'new_email': 'user@example.invalid'},
      {'verification_token': '123456'},
    ]);
  });

  test(
    'password whitespace is preserved and only sent in the request body',
    () async {
      await account.changePassword(
        current: ' old ',
        password: ' new ',
        confirmation: ' new ',
      );
      final sent = request();
      expect(sent.path, '$_settings/account/updatePassword');
      expect(sent.queryParameters, isEmpty);
      expect(sent.data, {
        'current_password': ' old ',
        'new_password': ' new ',
        'new_password_confirmation': ' new ',
      });
    },
  );

  test(
    'server validation messages cannot echo a credential to the UI',
    () async {
      api
        ..status = 422
        ..response = {
          'errors': {
            'current_password': ['unexpected sensitive value'],
          },
        };
      await expectLater(
        account.changePassword(
          current: 'old',
          password: 'new',
          confirmation: 'new',
        ),
        throwsA(
          isA<AccountException>().having(
            (e) => e.message,
            'message',
            'Проверьте текущий пароль',
          ),
        ),
      );
    },
  );

  test('avatar upload uses a fixed filename and PNG multipart body', () async {
    await account.changeAvatar(Uint8List(20));
    final sent = request();
    expect(sent.path, '$_settings/account/updateAvatar');
    expect(sent.contentType, Headers.multipartFormDataContentType);
    final data = sent.data;
    if (data is! FormData) fail('Expected multipart body');
    expect(data.files, hasLength(1));
    final file = data.files.singleOrNull ?? fail('Missing image');
    expect(file.key, 'avatar');
    expect(file.value.filename, 'avatar.png');
    expect(file.value.contentType.toString(), 'image/png');
  });

  test('removing an avatar uses a bodyless request', () async {
    await account.changeAvatar(null);
    final sent = request();
    expect(sent.method, 'POST');
    expect(sent.path, '$_settings/account/updateAvatar');
    expect(sent.data, isNull);
  });

  test('deletion logs out only after an accepted request', () async {
    expect(await account.deleteAccount(), AccountDeletion.signedOut);
    expect(api.requests.map((request) => (request.method, request.path)), [
      ('DELETE', '$_settings/account/deleteAccount'),
      ('POST', '/accounts/users/auth/logout'),
    ]);
    expect(api.auth.currentToken, isNull);
    expect(api.tokens.value, isNull);
  });

  test('a rejected deletion does not sign out', () async {
    api.status = 403;
    await expectLater(
      account.deleteAccount(),
      throwsA(isA<AccountException>()),
    );
    expect(api.requests, hasLength(1));
    expect(api.auth.currentToken, isNotNull);
  });
}
