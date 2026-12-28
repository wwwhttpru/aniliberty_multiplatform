import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/otp.dart';

extension OtpMessage on OtpFailure {
  String get message => switch (this) {
    OtpFailure.waiting =>
      'Подтвердите привязку на другом устройстве и повторите проверку.',
    OtpFailure.alreadyLinked =>
      'Код уже использован для другого аккаунта. Запросите новый.',
    OtpFailure.expired =>
      'Код не найден или срок действия истёк. Запросите новый код.',
    OtpFailure.invalid => 'Проверьте код устройства.',
    OtpFailure.rateLimited => 'Слишком много запросов. Повторите позже.',
    OtpFailure.sessionChanged => 'Аккаунт изменился. Откройте экран заново.',
    OtpFailure.unavailable =>
      'Не удалось получить подтверждение от сервиса. Попробуйте ещё раз.',
  };
}
