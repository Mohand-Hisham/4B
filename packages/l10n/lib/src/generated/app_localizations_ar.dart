// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get riderAppName => '4B';

  @override
  String get driverAppName => '4B كابتن';

  @override
  String get riderHomeTitle => 'طريقك في القاهرة';

  @override
  String get riderHomeBody => 'لسه بنجهّز الطريق. حجز مشوارك هيبدأ من هنا.';

  @override
  String get driverHomeTitle => 'أهلًا بيك يا كابتن';

  @override
  String get driverHomeBody => 'لسه بنجهّز الطريق. مشاويرك هتظهر هنا.';

  @override
  String get switchLanguage => 'English';

  @override
  String get environmentDev => 'نسخة تطوير';

  @override
  String get environmentStaging => 'نسخة تجريبية';

  @override
  String get phoneTitle => 'اكتب رقم موبايلك';

  @override
  String get phoneBody => 'هنبعتلك كود تدخل بيه.';

  @override
  String get phoneLabel => 'رقم الموبايل';

  @override
  String get phoneHint => '010 1234 5678';

  @override
  String get phoneInvalid => 'اكتب رقم موبايل مصري، زي 010 1234 5678.';

  @override
  String get sendCode => 'ابعت الكود';

  @override
  String get codeTitle => 'اكتب الكود';

  @override
  String get codeLabel => 'الكود (6 أرقام)';

  @override
  String get codeFormat => 'الكود 6 أرقام.';

  @override
  String get confirmCode => 'كمّل';

  @override
  String get resendCode => 'ابعت كود جديد';

  @override
  String get changeNumber => 'غيّر الرقم';

  @override
  String get registerTitle => 'عرّفنا بيك';

  @override
  String get registerBody => 'اسمك الأول بيظهر للطرف التاني وقت المشوار.';

  @override
  String get nameLabel => 'اسمك';

  @override
  String get nameInvalid => 'اكتب اسم من حرفين لـ 60 حرف.';

  @override
  String get consentLabel => 'موافق على شروط الاستخدام وسياسة الخصوصية';

  @override
  String get consentMissing => 'لازم توافق الأول عشان تكمّل.';

  @override
  String get termsTitle => 'شروط الاستخدام';

  @override
  String get privacyTitle => 'سياسة الخصوصية';

  @override
  String get documentDraft =>
      'دي نسخة تجريبية من 4B. النص النهائي لسه مش جاهز، ومفيش مشاوير حقيقية. بنسجّل رقم موبايلك واسمك وموافقتك.';

  @override
  String get saveAccount => 'يلا نبدأ';

  @override
  String get suspendedTitle => 'حسابك موقوف';

  @override
  String get suspendedBody =>
      'مش هتقدر تستخدم 4B دلوقتي. لو شايف إن ده غلط، كلّم الدعم.';

  @override
  String get loadingAccount => 'بنحمّل حسابك';

  @override
  String get accountErrorTitle => 'ماعرفناش نحمّل حسابك';

  @override
  String get retry => 'جرّب تاني';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get back => 'رجوع';

  @override
  String get errorCodeInvalid => 'الكود مش صح. راجعه وجرّب تاني.';

  @override
  String get errorCodeExpired => 'الكود ده مابقاش شغال. اطلب كود جديد.';

  @override
  String get errorRateLimited => 'طلبات كتير. استنى شوية وجرّب تاني.';

  @override
  String get errorDelivery => 'ماعرفناش نبعت الكود. جرّب تاني بعد شوية.';

  @override
  String get errorDocuments => 'الشروط اتغيّرت. اقراها ووافق تاني.';

  @override
  String get errorNetwork => 'مفيش اتصال. راجع النت وجرّب تاني.';

  @override
  String get errorUnknown => 'حصلت مشكلة. جرّب تاني.';

  @override
  String codeBody(String phone) {
    return 'بعتناه لـ $phone.';
  }

  @override
  String resendWait(int seconds) {
    return 'تقدر تطلب كود جديد بعد $seconds ث';
  }

  @override
  String greeting(String name) {
    return 'أهلًا $name';
  }
}
