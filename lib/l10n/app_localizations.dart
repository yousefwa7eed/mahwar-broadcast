import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ar, this message translates to:
  /// **'محور'**
  String get appTitle;

  /// No description provided for @version.
  ///
  /// In ar, this message translates to:
  /// **'إصدار 1.0.0'**
  String get version;

  /// No description provided for @carOwner.
  ///
  /// In ar, this message translates to:
  /// **'مالك السيارة'**
  String get carOwner;

  /// No description provided for @carOwnerDesc.
  ///
  /// In ar, this message translates to:
  /// **'اطلب أقرب خدمات الطوارئ لسيارتك بكل سهولة'**
  String get carOwnerDesc;

  /// No description provided for @serviceProvider.
  ///
  /// In ar, this message translates to:
  /// **'مقدم الخدمة'**
  String get serviceProvider;

  /// No description provided for @serviceProviderDesc.
  ///
  /// In ar, this message translates to:
  /// **'استقبل طلبات الطوارئ وقدم خدماتك للعملاء'**
  String get serviceProviderDesc;

  /// No description provided for @selectUserType.
  ///
  /// In ar, this message translates to:
  /// **'اختر نوع المستخدم'**
  String get selectUserType;

  /// No description provided for @login.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get login;

  /// No description provided for @signup.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب جديد'**
  String get signup;

  /// No description provided for @skip.
  ///
  /// In ar, this message translates to:
  /// **'تخطي'**
  String get skip;

  /// No description provided for @next.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get next;

  /// No description provided for @termsAndConditions.
  ///
  /// In ar, this message translates to:
  /// **'الشروط والأحكام'**
  String get termsAndConditions;

  /// No description provided for @privacyPolicy.
  ///
  /// In ar, this message translates to:
  /// **'سياسة الخصوصية'**
  String get privacyPolicy;

  /// No description provided for @phoneOrEmail.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف أو البريد الإلكتروني'**
  String get phoneOrEmail;

  /// No description provided for @password.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور'**
  String get confirmPassword;

  /// No description provided for @fullName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الرباعي'**
  String get fullName;

  /// No description provided for @phoneNumber.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get phoneNumber;

  /// No description provided for @email.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني (اختياري)'**
  String get email;

  /// No description provided for @nationalId.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي'**
  String get nationalId;

  /// No description provided for @nationalIdOptionalHint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري عند التسجيل، مطلوب للطلب'**
  String get nationalIdOptionalHint;

  /// No description provided for @nationalIdRequiredHint.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي مطلوب لإجراء طلبات الخدمة'**
  String get nationalIdRequiredHint;

  /// No description provided for @carMake.
  ///
  /// In ar, this message translates to:
  /// **'نوع السيارة'**
  String get carMake;

  /// No description provided for @carModel.
  ///
  /// In ar, this message translates to:
  /// **'الموديل'**
  String get carModel;

  /// No description provided for @carYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الصنع'**
  String get carYear;

  /// No description provided for @agreeToTerms.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على الشروط والأحكام وسياسة الخصوصية'**
  String get agreeToTerms;

  /// No description provided for @workshopName.
  ///
  /// In ar, this message translates to:
  /// **'اسم التوكيل / الورشة'**
  String get workshopName;

  /// No description provided for @address.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get address;

  /// No description provided for @specialization.
  ///
  /// In ar, this message translates to:
  /// **'التخصص'**
  String get specialization;

  /// No description provided for @supportScope.
  ///
  /// In ar, this message translates to:
  /// **'نطاق الدعم'**
  String get supportScope;

  /// No description provided for @hasVehicle.
  ///
  /// In ar, this message translates to:
  /// **'هل لديك سيارة خدمة؟'**
  String get hasVehicle;

  /// No description provided for @yes.
  ///
  /// In ar, this message translates to:
  /// **'نعم'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In ar, this message translates to:
  /// **'لا'**
  String get no;

  /// No description provided for @vehicleSpecs.
  ///
  /// In ar, this message translates to:
  /// **'مواصفات السيارة'**
  String get vehicleSpecs;

  /// No description provided for @loginMethod.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الدخول'**
  String get loginMethod;

  /// No description provided for @phoneTab.
  ///
  /// In ar, this message translates to:
  /// **'هاتف'**
  String get phoneTab;

  /// No description provided for @emailTab.
  ///
  /// In ar, this message translates to:
  /// **'بريد'**
  String get emailTab;

  /// No description provided for @emailLabel.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get emailLabel;

  /// No description provided for @enterPhonePrompt.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال رقم الهاتف'**
  String get enterPhonePrompt;

  /// No description provided for @enterEmailPrompt.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال البريد الإلكتروني'**
  String get enterEmailPrompt;

  /// No description provided for @invalidPhoneShort.
  ///
  /// In ar, this message translates to:
  /// **'رقم هاتف مصري غير صحيح (مثال: 01012345678)'**
  String get invalidPhoneShort;

  /// No description provided for @invalidEmailFormat.
  ///
  /// In ar, this message translates to:
  /// **'صيغة البريد الإلكتروني غير صحيحة'**
  String get invalidEmailFormat;

  /// No description provided for @enterPasswordPrompt.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال كلمة المرور'**
  String get enterPasswordPrompt;

  /// No description provided for @forgotPassword.
  ///
  /// In ar, this message translates to:
  /// **'نسيت كلمة المرور؟'**
  String get forgotPassword;

  /// No description provided for @returnToAccount.
  ///
  /// In ar, this message translates to:
  /// **'العودة إلى حسابك'**
  String get returnToAccount;

  /// No description provided for @dontHaveAccount.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك حساب؟ '**
  String get dontHaveAccount;

  /// No description provided for @loginHeaderTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل دخول'**
  String get loginHeaderTitle;

  /// No description provided for @loginWelcome.
  ///
  /// In ar, this message translates to:
  /// **'مرحباً بعودتك، يرجى إدخال بيانات حسابك للمتابعة'**
  String get loginWelcome;

  /// No description provided for @specTowTruck.
  ///
  /// In ar, this message translates to:
  /// **'ونش طوارئ S.O.S'**
  String get specTowTruck;

  /// No description provided for @specTire.
  ///
  /// In ar, this message translates to:
  /// **'خدمات الإطارات'**
  String get specTire;

  /// No description provided for @specBattery.
  ///
  /// In ar, this message translates to:
  /// **'بطاريات / كهرباء'**
  String get specBattery;

  /// No description provided for @specFuel.
  ///
  /// In ar, this message translates to:
  /// **'تزويد بنزين'**
  String get specFuel;

  /// No description provided for @specMechanical.
  ///
  /// In ar, this message translates to:
  /// **'ميكانيكي طوارئ'**
  String get specMechanical;

  /// No description provided for @signupFullNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الرباعي (إجباري)'**
  String get signupFullNameLabel;

  /// No description provided for @signupFullNameRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال الاسم الرباعي'**
  String get signupFullNameRequired;

  /// No description provided for @signupPhoneLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف (إجباري)'**
  String get signupPhoneLabel;

  /// No description provided for @signupInvalidPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم هاتف مصري غير صحيح (11 رقم مثال: 01012345678)'**
  String get signupInvalidPhone;

  /// No description provided for @signupEmailLabel.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني (اختياري)'**
  String get signupEmailLabel;

  /// No description provided for @signupNationalIdLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي (اختياري)'**
  String get signupNationalIdLabel;

  /// No description provided for @signupNationalIdHint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري عند التسجيل، مطلوب فقط لإتمام طلب خدمة'**
  String get signupNationalIdHint;

  /// No description provided for @signupInvalidNationalId.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي غير صحيح (14 رقم)'**
  String get signupInvalidNationalId;

  /// No description provided for @signupPasswordMismatch.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور غير متطابقة'**
  String get signupPasswordMismatch;

  /// No description provided for @signupAgreeTerms.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على شروط الاستخدام وسياسة الخصوصية'**
  String get signupAgreeTerms;

  /// No description provided for @signupAgreeTermsRequired.
  ///
  /// In ar, this message translates to:
  /// **'يجب الموافقة على شروط الاستخدام وسياسة الخصوصية للمتابعة'**
  String get signupAgreeTermsRequired;

  /// No description provided for @providerEnableLocationService.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تفعيل خدمة الموقع (GPS) من إعدادات جهازك'**
  String get providerEnableLocationService;

  /// No description provided for @providerLocationDenied.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض إذن الوصول للموقع'**
  String get providerLocationDenied;

  /// No description provided for @providerLocationDeniedForever.
  ///
  /// In ar, this message translates to:
  /// **'إذن الموقع مرفوض بشكل دائم، يرجى تفعيله من إعدادات التطبيق'**
  String get providerLocationDeniedForever;

  /// No description provided for @providerLocationFilled.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديد موقعك وكتابة العنوان، يمكنك تعديله يدويًا'**
  String get providerLocationFilled;

  /// No description provided for @providerLocationDetectFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد الموقع الحالي'**
  String get providerLocationDetectFailed;

  /// No description provided for @providerSelectSpecPrompt.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار تخصص واحد على الأقل'**
  String get providerSelectSpecPrompt;

  /// No description provided for @providerAgreeTermsPrompt.
  ///
  /// In ar, this message translates to:
  /// **'يجب الموافقة على الشروط والأحكام وميثاق الخدمة'**
  String get providerAgreeTermsPrompt;

  /// No description provided for @providerFullNameRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال الاسم الرباعي'**
  String get providerFullNameRequired;

  /// No description provided for @providerNameAtLeast3.
  ///
  /// In ar, this message translates to:
  /// **'يرجى كتابة الاسم الثلاثي على الأقل'**
  String get providerNameAtLeast3;

  /// No description provided for @providerEnterPhone.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال رقم الهاتف'**
  String get providerEnterPhone;

  /// No description provided for @providerInvalidPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم هاتف مصري غير صحيح (11 رقم)'**
  String get providerInvalidPhone;

  /// No description provided for @providerNationalIdHint.
  ///
  /// In ar, this message translates to:
  /// **'14 رقم قومي مدون في البطاقة'**
  String get providerNationalIdHint;

  /// No description provided for @providerNationalIdHelper.
  ///
  /// In ar, this message translates to:
  /// **'إجباري لمزودي الخدمة لتوثيق الحساب والأمان'**
  String get providerNationalIdHelper;

  /// No description provided for @providerNationalIdRequired.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي إجباري لمزودي الخدمة'**
  String get providerNationalIdRequired;

  /// No description provided for @providerWorkshopSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الورشة والخدمة'**
  String get providerWorkshopSectionTitle;

  /// No description provided for @providerWorkshopRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال اسم الورشة أو التوكيل'**
  String get providerWorkshopRequired;

  /// No description provided for @providerAddressHint.
  ///
  /// In ar, this message translates to:
  /// **'حدد موقعك تلقائيًا أو اكتب العنوان يدويًا'**
  String get providerAddressHint;

  /// No description provided for @providerLocateTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تحديد موقعي وكتابة العنوان تلقائيًا'**
  String get providerLocateTooltip;

  /// No description provided for @providerAddressRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال عنوان الورشة/المقر'**
  String get providerAddressRequired;

  /// No description provided for @providerAutoFillHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على أيقونة الموقع لملء العنوان تلقائيًا، ويمكنك تعديله بعد ذلك'**
  String get providerAutoFillHint;

  /// No description provided for @providerScopeRoadside.
  ///
  /// In ar, this message translates to:
  /// **'طوارئ الطريق'**
  String get providerScopeRoadside;

  /// No description provided for @providerScopeOnSite.
  ///
  /// In ar, this message translates to:
  /// **'في الورشة'**
  String get providerScopeOnSite;

  /// No description provided for @providerVehicleMakeLabel.
  ///
  /// In ar, this message translates to:
  /// **'ماركة السيارة'**
  String get providerVehicleMakeLabel;

  /// No description provided for @providerVehicleMakeHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: تويوتا'**
  String get providerVehicleMakeHint;

  /// No description provided for @providerVehicleMakeRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال ماركة السيارة'**
  String get providerVehicleMakeRequired;

  /// No description provided for @providerVehicleModelLabel.
  ///
  /// In ar, this message translates to:
  /// **'موديل السيارة'**
  String get providerVehicleModelLabel;

  /// No description provided for @providerVehicleModelHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: كورولا'**
  String get providerVehicleModelHint;

  /// No description provided for @providerVehicleModelRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال موديل السيارة'**
  String get providerVehicleModelRequired;

  /// No description provided for @providerVehicleYearLabel.
  ///
  /// In ar, this message translates to:
  /// **'السنة'**
  String get providerVehicleYearLabel;

  /// No description provided for @providerVehicleYearRequired.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب'**
  String get providerVehicleYearRequired;

  /// No description provided for @providerVehicleColorLabel.
  ///
  /// In ar, this message translates to:
  /// **'اللون'**
  String get providerVehicleColorLabel;

  /// No description provided for @providerVehicleColorHint.
  ///
  /// In ar, this message translates to:
  /// **'أبيض'**
  String get providerVehicleColorHint;

  /// No description provided for @providerVehiclePlateLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم اللوحة'**
  String get providerVehiclePlateLabel;

  /// No description provided for @providerVehiclePlateRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال رقم اللوحة'**
  String get providerVehiclePlateRequired;

  /// No description provided for @providerVehiclePlateHint.
  ///
  /// In ar, this message translates to:
  /// **'أ ب ج 1234'**
  String get providerVehiclePlateHint;

  /// No description provided for @providerVehicleSpecsHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ونش هيدروليك'**
  String get providerVehicleSpecsHint;

  /// No description provided for @providerServiceVehiclePick.
  ///
  /// In ar, this message translates to:
  /// **'اختيار سيارة الخدمة'**
  String get providerServiceVehiclePick;

  /// No description provided for @providerServiceVehicleBody.
  ///
  /// In ar, this message translates to:
  /// **'اختر ماركة وموديل وسنة سيارتك من مكتبة سيارات الخدمة'**
  String get providerServiceVehicleBody;

  /// No description provided for @providerServiceVehicleRequired.
  ///
  /// In ar, this message translates to:
  /// **'اختر عربية الخدمة من المكتبة، أو غيّر طريقة عملك.'**
  String get providerServiceVehicleRequired;

  /// No description provided for @providerEnterPassword.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال كلمة المرور'**
  String get providerEnterPassword;

  /// No description provided for @providerPasswordTooShort.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور يجب أن لا تقل عن 6 خانات'**
  String get providerPasswordTooShort;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In ar, this message translates to:
  /// **'لديك حساب بالفعل؟'**
  String get alreadyHaveAccount;

  /// No description provided for @setNewPasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعيين كلمة مرور جديدة'**
  String get setNewPasswordTitle;

  /// No description provided for @setNewPasswordSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل كلمة مرور جديدة لحسابك (6 أحرف على الأقل).'**
  String get setNewPasswordSubtitle;

  /// No description provided for @setNewPasswordFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الجديدة'**
  String get setNewPasswordFieldLabel;

  /// No description provided for @setNewPasswordConfirmLabel.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور'**
  String get setNewPasswordConfirmLabel;

  /// No description provided for @setNewPasswordConfirmPrompt.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تأكيد كلمة المرور'**
  String get setNewPasswordConfirmPrompt;

  /// No description provided for @setNewPasswordSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير كلمة المرور بنجاح. سجّل الدخول بكلمة المرور الجديدة.'**
  String get setNewPasswordSuccess;

  /// No description provided for @setNewPasswordInvalidLink.
  ///
  /// In ar, this message translates to:
  /// **'الرابط غير صالح أو منتهي'**
  String get setNewPasswordInvalidLink;

  /// No description provided for @setNewPasswordInvalidLinkHint.
  ///
  /// In ar, this message translates to:
  /// **'اطلب رابط استعادة جديدًا من شاشة \"نسيت كلمة المرور\" بالضغط على \"نسيت كلمة المرور؟\" في شاشة تسجيل الدخول.'**
  String get setNewPasswordInvalidLinkHint;

  /// No description provided for @setNewPasswordBackToLogin.
  ///
  /// In ar, this message translates to:
  /// **'العودة لتسجيل الدخول'**
  String get setNewPasswordBackToLogin;

  /// No description provided for @setNewPasswordLinkExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحية رابط استعادة كلمة المرور. يرجى طلب رابط جديد.'**
  String get setNewPasswordLinkExpired;

  /// No description provided for @setNewPasswordFailed.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ في تعيين كلمة المرور. حاول مرة أخرى.'**
  String get setNewPasswordFailed;

  /// No description provided for @otpTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد رقم الهاتف'**
  String get otpTitle;

  /// No description provided for @otpLoginTitle.
  ///
  /// In ar, this message translates to:
  /// **'الدخول برمز التحقق'**
  String get otpLoginTitle;

  /// No description provided for @otpLoginSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم الهاتف المسجّل بحسابك وسنرسل إليه رمز دخول'**
  String get otpLoginSubtitle;

  /// No description provided for @otpSubTitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رمز التحقق المكوّن من 6 أرقام'**
  String get otpSubTitle;

  /// No description provided for @otpCodeSentTo.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رمز التحقق المكوّن من 6 أرقام الذي أُرسل إلى {phone}'**
  String otpCodeSentTo(String phone);

  /// No description provided for @resendCode.
  ///
  /// In ar, this message translates to:
  /// **'إعادة إرسال الرمز'**
  String get resendCode;

  /// No description provided for @resendCodeIn.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الإرسال بعد {seconds} ثانية'**
  String resendCodeIn(int seconds);

  /// No description provided for @useAnotherNumber.
  ///
  /// In ar, this message translates to:
  /// **'استخدام رقم آخر'**
  String get useAnotherNumber;

  /// No description provided for @didNotReceiveCode.
  ///
  /// In ar, this message translates to:
  /// **'لم يصلك الرمز؟'**
  String get didNotReceiveCode;

  /// No description provided for @changeNumberTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيير رقم الهاتف'**
  String get changeNumberTitle;

  /// No description provided for @changeNumberSubTitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم الهاتف الجديد وسنرسل إليه رمز التحقق'**
  String get changeNumberSubTitle;

  /// No description provided for @phoneChangeRequiresOtp.
  ///
  /// In ar, this message translates to:
  /// **'لتغيير رقم الهاتف يجب التحقق منه برمز SMS. استخدم زر تغيير الرقم.'**
  String get phoneChangeRequiresOtp;

  /// No description provided for @sendCode.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الرمز'**
  String get sendCode;

  /// No description provided for @verify.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get verify;

  /// No description provided for @home.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get home;

  /// No description provided for @services.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات'**
  String get services;

  /// No description provided for @notifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get notifications;

  /// No description provided for @notificationsPermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات النظام معطّلة — فعّلها من إعدادات التطبيق حتى تصلك تنبيهات الطلبات'**
  String get notificationsPermissionDenied;

  /// No description provided for @settings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settings;

  /// No description provided for @history.
  ///
  /// In ar, this message translates to:
  /// **'سجل الطلبات'**
  String get history;

  /// No description provided for @aboutApp.
  ///
  /// In ar, this message translates to:
  /// **'عن التطبيق'**
  String get aboutApp;

  /// No description provided for @crane.
  ///
  /// In ar, this message translates to:
  /// **'ونش s.o.s'**
  String get crane;

  /// No description provided for @tire.
  ///
  /// In ar, this message translates to:
  /// **'خدمات الإطارات'**
  String get tire;

  /// No description provided for @fuel.
  ///
  /// In ar, this message translates to:
  /// **'تزويد بنزين'**
  String get fuel;

  /// No description provided for @battery.
  ///
  /// In ar, this message translates to:
  /// **'بطاريات/كهرباء'**
  String get battery;

  /// No description provided for @mechanical.
  ///
  /// In ar, this message translates to:
  /// **'ميكانيكي طوارئ'**
  String get mechanical;

  /// No description provided for @requestService.
  ///
  /// In ar, this message translates to:
  /// **'اطلب خدمة'**
  String get requestService;

  /// No description provided for @offerPrice.
  ///
  /// In ar, this message translates to:
  /// **'تقديم عرض سعر'**
  String get offerPrice;

  /// No description provided for @acceptPrice.
  ///
  /// In ar, this message translates to:
  /// **'قبول السعر'**
  String get acceptPrice;

  /// No description provided for @rejectPrice.
  ///
  /// In ar, this message translates to:
  /// **'رفض السعر'**
  String get rejectPrice;

  /// No description provided for @cancelOrder.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الطلب'**
  String get cancelOrder;

  /// No description provided for @priceOffered.
  ///
  /// In ar, this message translates to:
  /// **'السعر المعروض'**
  String get priceOffered;

  /// No description provided for @egp.
  ///
  /// In ar, this message translates to:
  /// **'ج.م'**
  String get egp;

  /// No description provided for @nearestProviders.
  ///
  /// In ar, this message translates to:
  /// **'أقرب المزوّدين المتاحين'**
  String get nearestProviders;

  /// No description provided for @km.
  ///
  /// In ar, this message translates to:
  /// **'كم'**
  String get km;

  /// No description provided for @orderStatusPending.
  ///
  /// In ar, this message translates to:
  /// **'قيد الإرسال للمزوّد'**
  String get orderStatusPending;

  /// No description provided for @orderStatusPriced.
  ///
  /// In ar, this message translates to:
  /// **'تم تقديم عرض سعر'**
  String get orderStatusPriced;

  /// No description provided for @orderStatusConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد الطلب'**
  String get orderStatusConfirmed;

  /// No description provided for @orderStatusRejectedProvider.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب من المزود'**
  String get orderStatusRejectedProvider;

  /// No description provided for @orderStatusRejectedOwner.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض السعر من العميل'**
  String get orderStatusRejectedOwner;

  /// No description provided for @orderStatusCancelled.
  ///
  /// In ar, this message translates to:
  /// **'ملغى'**
  String get orderStatusCancelled;

  /// No description provided for @lightTheme.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الفاتح'**
  String get lightTheme;

  /// No description provided for @darkTheme.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الداكن'**
  String get darkTheme;

  /// No description provided for @switchToEnglish.
  ///
  /// In ar, this message translates to:
  /// **'التبديل إلى الإنجليزية'**
  String get switchToEnglish;

  /// No description provided for @switchToArabic.
  ///
  /// In ar, this message translates to:
  /// **'التبديل إلى العربية'**
  String get switchToArabic;

  /// No description provided for @policyPlaceholder.
  ///
  /// In ar, this message translates to:
  /// **'سيتم عرض المحتوى الكامل في شاشة مخصصة قريباً.'**
  String get policyPlaceholder;

  /// No description provided for @profile.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي'**
  String get profile;

  /// No description provided for @editPersonalInfo.
  ///
  /// In ar, this message translates to:
  /// **'تعديل البيانات الشخصية'**
  String get editPersonalInfo;

  /// No description provided for @manageCars.
  ///
  /// In ar, this message translates to:
  /// **'إدارة السيارات'**
  String get manageCars;

  /// No description provided for @addCar.
  ///
  /// In ar, this message translates to:
  /// **'إضافة سيارة'**
  String get addCar;

  /// No description provided for @profilePhoto.
  ///
  /// In ar, this message translates to:
  /// **'الصورة الرمزية'**
  String get profilePhoto;

  /// No description provided for @languageLabel.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get languageLabel;

  /// No description provided for @currentLanguage.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get currentLanguage;

  /// No description provided for @lightMode.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الفاتح'**
  String get lightMode;

  /// No description provided for @darkMode.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الداكن'**
  String get darkMode;

  /// No description provided for @termsOfUse.
  ///
  /// In ar, this message translates to:
  /// **'شروط الاستخدام'**
  String get termsOfUse;

  /// No description provided for @logout.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get logout;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج؟'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'هتحتاج تسجّل دخول تاني بنفس رقمك لما ترجع.'**
  String get logoutConfirmBody;

  /// No description provided for @logoutConfirmAction.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get logoutConfirmAction;

  /// No description provided for @logoutFailedMessage.
  ///
  /// In ar, this message translates to:
  /// **'لم نتمكن من تسجيل الخروج. تحقق من اتصالك بالإنترنت وحاول مرة أخرى.'**
  String get logoutFailedMessage;

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry;

  /// No description provided for @profileLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل بياناتك الشخصية'**
  String get profileLoadFailed;

  /// No description provided for @carDataRequired.
  ///
  /// In ar, this message translates to:
  /// **'بيانات السيارة (إجباري)'**
  String get carDataRequired;

  /// No description provided for @selectMakeFirst.
  ///
  /// In ar, this message translates to:
  /// **'اختر ماركة السيارة أولاً'**
  String get selectMakeFirst;

  /// No description provided for @selectModelFirst.
  ///
  /// In ar, this message translates to:
  /// **'اختر الموديل أولاً'**
  String get selectModelFirst;

  /// No description provided for @carMakeRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار ماركة السيارة'**
  String get carMakeRequired;

  /// No description provided for @carModelRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار موديل السيارة'**
  String get carModelRequired;

  /// No description provided for @carYearRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار سنة الصنع'**
  String get carYearRequired;

  /// No description provided for @myAccount.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get myAccount;

  /// No description provided for @orders.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات'**
  String get orders;

  /// No description provided for @noNewNotifications.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إشعارات جديدة'**
  String get noNewNotifications;

  /// No description provided for @welcomeUser.
  ///
  /// In ar, this message translates to:
  /// **'مرحباً،'**
  String get welcomeUser;

  /// No description provided for @setLocation.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الموقع...'**
  String get setLocation;

  /// No description provided for @sosEmergency.
  ///
  /// In ar, this message translates to:
  /// **'S.O.S طوارئ'**
  String get sosEmergency;

  /// No description provided for @sosTapForHelp.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للحصول على نجدة فورية'**
  String get sosTapForHelp;

  /// No description provided for @emergencyServices.
  ///
  /// In ar, this message translates to:
  /// **'خدمات الطوارئ'**
  String get emergencyServices;

  /// No description provided for @homeTourSosTitle.
  ///
  /// In ar, this message translates to:
  /// **'نجدة فورية'**
  String get homeTourSosTitle;

  /// No description provided for @homeTourSosBody.
  ///
  /// In ar, this message translates to:
  /// **'لو عربيتك وقفت في مكان مقلق، الزرار ده يطلّب لك أقرب ونش على طول. مش محتاج تحدد سعر ولا تختار من قائمة — الخادم يبعت لخمسة أقرب وناشين، وأول واحد يقبل يجيلك ويتصل بيك.'**
  String get homeTourSosBody;

  /// No description provided for @homeTourServicesTitle.
  ///
  /// In ar, this message translates to:
  /// **'خدمات الطوارئ'**
  String get homeTourServicesTitle;

  /// No description provided for @homeTourServicesBody.
  ///
  /// In ar, this message translates to:
  /// **'دي الخدمات اللي تنقذك على الطريق: ونش S.O.S، تغيير إطار، تزويد بنزين، بطارية وكهرباء، وميكانيكي طوارئ. أي خدمة تختارها، بتشوف أقرب مزوّدين وسعرهم قبل ما تأكد الطلب.'**
  String get homeTourServicesBody;

  /// No description provided for @homeTourMapTitle.
  ///
  /// In ar, this message translates to:
  /// **'خريطة المزوّدين'**
  String get homeTourMapTitle;

  /// No description provided for @homeTourMapBody.
  ///
  /// In ar, this message translates to:
  /// **'النافذة دي بتوريك مكانك والورش والمزوّدين القريبين منك على الخريطة، عشان تعرف مين أقرب لك قبل ما تطلب. بتتحدّث لوحدها مع تحرّكك.'**
  String get homeTourMapBody;

  /// No description provided for @homeTourSkip.
  ///
  /// In ar, this message translates to:
  /// **'تخطي'**
  String get homeTourSkip;

  /// No description provided for @homeTourNext.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get homeTourNext;

  /// No description provided for @homeTourDone.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get homeTourDone;

  /// No description provided for @providerLabel.
  ///
  /// In ar, this message translates to:
  /// **'المزود:'**
  String get providerLabel;

  /// No description provided for @orderHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل الطلبات'**
  String get orderHistory;

  /// No description provided for @noOrdersCurrently.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات حالياً'**
  String get noOrdersCurrently;

  /// No description provided for @faultLocation.
  ///
  /// In ar, this message translates to:
  /// **'موقع العطل'**
  String get faultLocation;

  /// No description provided for @faultDescription.
  ///
  /// In ar, this message translates to:
  /// **'وصف العطل / ملاحظات'**
  String get faultDescription;

  /// No description provided for @faultHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب وصفاً مختصراً للعطل...'**
  String get faultHint;

  /// No description provided for @createOrderStepLabel.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة 1 من 2'**
  String get createOrderStepLabel;

  /// No description provided for @createOrderPageLabel.
  ///
  /// In ar, this message translates to:
  /// **'طلب جديد'**
  String get createOrderPageLabel;

  /// No description provided for @chooseProviderStepLabel.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة 2 من 2'**
  String get chooseProviderStepLabel;

  /// No description provided for @chooseProviderPageLabel.
  ///
  /// In ar, this message translates to:
  /// **'اختيار المزود'**
  String get chooseProviderPageLabel;

  /// No description provided for @createOrderHeaderSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'حدّد الموقع والعربية واوصف العطل عشان نوصّلك بأقرب مزوّد'**
  String get createOrderHeaderSubtitle;

  /// No description provided for @requiredLabel.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب'**
  String get requiredLabel;

  /// No description provided for @faultGuidanceTitle.
  ///
  /// In ar, this message translates to:
  /// **'وصف واضح = مزوّد أسرع وأدق'**
  String get faultGuidanceTitle;

  /// No description provided for @faultGuidanceTip1.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اللي بيحصل بالظبط: صوت، اهتزاز، لمبة في التابلوه...'**
  String get faultGuidanceTip1;

  /// No description provided for @faultGuidanceTip2.
  ///
  /// In ar, this message translates to:
  /// **'وضّح من امتى بدأت، وهل حصلت قبل كده'**
  String get faultGuidanceTip2;

  /// No description provided for @faultGuidanceTip3.
  ///
  /// In ar, this message translates to:
  /// **'صور واضحة للعطل بتساعد المزوّد يجهّز العدة الصح'**
  String get faultGuidanceTip3;

  /// No description provided for @faultDescriptionRequiredError.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمتين على الأقل حتى يفهم المزوّد المشكلة'**
  String get faultDescriptionRequiredError;

  /// No description provided for @faultDescriptionPencilHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمتين على الأقل عن المشكلة...'**
  String get faultDescriptionPencilHint;

  /// No description provided for @faultDescriptionWordsProgress.
  ///
  /// In ar, this message translates to:
  /// **'{count} من {min} كلمات'**
  String faultDescriptionWordsProgress(int count, int min);

  /// No description provided for @faultDescriptionWordsDone.
  ///
  /// In ar, this message translates to:
  /// **'تمام، الوصف كفاية'**
  String get faultDescriptionWordsDone;

  /// No description provided for @orderCreatedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء الطلب'**
  String get orderCreatedTitle;

  /// No description provided for @orderCreatedBody.
  ///
  /// In ar, this message translates to:
  /// **'اختر المزوّد الأنسب لك من القائمة.'**
  String get orderCreatedBody;

  /// No description provided for @reportReceivedTitle.
  ///
  /// In ar, this message translates to:
  /// **'وصلتنا شكوتك'**
  String get reportReceivedTitle;

  /// No description provided for @reportReceivedBody.
  ///
  /// In ar, this message translates to:
  /// **'هنراجعها بهدوء ونبلغك بالنتيجة، ومش هيتم إبلاغ الطرف الآخر قبل التأكد منها.'**
  String get reportReceivedBody;

  /// No description provided for @carColorSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر لون العربية'**
  String get carColorSectionTitle;

  /// No description provided for @addPhotosOptional.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صور (اختياري)'**
  String get addPhotosOptional;

  /// No description provided for @howToOrderTitle.
  ///
  /// In ar, this message translates to:
  /// **'إزاي تعمل طلب؟'**
  String get howToOrderTitle;

  /// No description provided for @howToOrderStep1Title.
  ///
  /// In ar, this message translates to:
  /// **'حدّد موقعك على الخريطة'**
  String get howToOrderStep1Title;

  /// No description provided for @howToOrderStep1Body.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على الخريطة أو زرار موقعي لتحديد مكان العربية بدقة'**
  String get howToOrderStep1Body;

  /// No description provided for @howToOrderStep2Title.
  ///
  /// In ar, this message translates to:
  /// **'اختار العربية واوصف العطل'**
  String get howToOrderStep2Title;

  /// No description provided for @howToOrderStep2Body.
  ///
  /// In ar, this message translates to:
  /// **'وصف واضح وصور بيخلّوا المزوّد يجيب العدة الصح من أول مرة'**
  String get howToOrderStep2Body;

  /// No description provided for @howToOrderStep3Title.
  ///
  /// In ar, this message translates to:
  /// **'أرسل واختار المزوّد'**
  String get howToOrderStep3Title;

  /// No description provided for @howToOrderStep3Body.
  ///
  /// In ar, this message translates to:
  /// **'هتشوف المزوّدين القريبين منك وتختار مين يوصل، وبعدها يوصلك عرض سعره'**
  String get howToOrderStep3Body;

  /// No description provided for @sendRequest.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الطلب'**
  String get sendRequest;

  /// No description provided for @selectLocationOnMap.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تحديد موقع السيارة على الخريطة'**
  String get selectLocationOnMap;

  /// No description provided for @tapMapToSetLocation.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على الخريطة لتحديد الموقع'**
  String get tapMapToSetLocation;

  /// No description provided for @brokenDownCar.
  ///
  /// In ar, this message translates to:
  /// **'السيارة المتعطلة'**
  String get brokenDownCar;

  /// No description provided for @noCarAdded.
  ///
  /// In ar, this message translates to:
  /// **'لم تقم بإضافة سيارة بعد. أضف سيارة من الملف الشخصي أولاً.'**
  String get noCarAdded;

  /// No description provided for @selectCar.
  ///
  /// In ar, this message translates to:
  /// **'اختر السيارة'**
  String get selectCar;

  /// No description provided for @trackOrder.
  ///
  /// In ar, this message translates to:
  /// **'تتبع الطلب'**
  String get trackOrder;

  /// No description provided for @searchingProvider.
  ///
  /// In ar, this message translates to:
  /// **'جاري البحث عن أقرب مزود متاح...'**
  String get searchingProvider;

  /// No description provided for @backToHome.
  ///
  /// In ar, this message translates to:
  /// **'العودة للرئيسية'**
  String get backToHome;

  /// No description provided for @searchingProviderTitle.
  ///
  /// In ar, this message translates to:
  /// **'جاري البحث عن مزود...'**
  String get searchingProviderTitle;

  /// No description provided for @orderSentToProviderTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلبك للمزوّد'**
  String get orderSentToProviderTitle;

  /// No description provided for @orderSentToProviderSub.
  ///
  /// In ar, this message translates to:
  /// **'يراجع المزوّد طلبك ويرد بعرض سعر — سيصلك إشعار فور الرد.'**
  String get orderSentToProviderSub;

  /// No description provided for @selectedProviderLabel.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد المختار'**
  String get selectedProviderLabel;

  /// No description provided for @priceOfferReceived.
  ///
  /// In ar, this message translates to:
  /// **'تم استلام عرض سعر!'**
  String get priceOfferReceived;

  /// No description provided for @orderConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد الطلب'**
  String get orderConfirmed;

  /// No description provided for @rejectedByProvider.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب من المزود'**
  String get rejectedByProvider;

  /// No description provided for @priceRejected.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض عرض السعر'**
  String get priceRejected;

  /// No description provided for @orderCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الطلب'**
  String get orderCancelled;

  /// No description provided for @searchingProviderSub.
  ///
  /// In ar, this message translates to:
  /// **'نبحث عن أقرب مزود خدمة متاح لمساعدتك'**
  String get searchingProviderSub;

  /// No description provided for @reviewPriceOfferSub.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك مراجعة عرض السعر والقبول أو الرفض'**
  String get reviewPriceOfferSub;

  /// No description provided for @providerOnWaySub.
  ///
  /// In ar, this message translates to:
  /// **'المزود في طريقه إليك الآن'**
  String get providerOnWaySub;

  /// No description provided for @resendOrChooseOther.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك إعادة إرسال الطلب أو اختيار مزود آخر'**
  String get resendOrChooseOther;

  /// No description provided for @orderCancelledSub.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء هذا الطلب'**
  String get orderCancelledSub;

  /// No description provided for @priceOfferLabel.
  ///
  /// In ar, this message translates to:
  /// **'عرض السعر'**
  String get priceOfferLabel;

  /// No description provided for @reject.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get reject;

  /// No description provided for @call.
  ///
  /// In ar, this message translates to:
  /// **'اتصال'**
  String get call;

  /// No description provided for @message.
  ///
  /// In ar, this message translates to:
  /// **'رسالة'**
  String get message;

  /// No description provided for @confirmedLabel.
  ///
  /// In ar, this message translates to:
  /// **'مؤكد'**
  String get confirmedLabel;

  /// No description provided for @noNotifications.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إشعارات'**
  String get noNotifications;

  /// No description provided for @noOrders.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات'**
  String get noOrders;

  /// No description provided for @noOrdersHint.
  ///
  /// In ar, this message translates to:
  /// **'طلباتك هتظهر هنا أول ما يبدأ نشاط جديد'**
  String get noOrdersHint;

  /// No description provided for @allTab.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get allTab;

  /// No description provided for @activeTab.
  ///
  /// In ar, this message translates to:
  /// **'النشطة'**
  String get activeTab;

  /// No description provided for @completedTab.
  ///
  /// In ar, this message translates to:
  /// **'المكتملة'**
  String get completedTab;

  /// No description provided for @cancelledTab.
  ///
  /// In ar, this message translates to:
  /// **'الملغاة'**
  String get cancelledTab;

  /// No description provided for @cancelledAutoCaption.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مدة الرد — أُلغي تلقائيًا'**
  String get cancelledAutoCaption;

  /// No description provided for @cancelledManualCaption.
  ///
  /// In ar, this message translates to:
  /// **'أُلغي يدويًا'**
  String get cancelledManualCaption;

  /// No description provided for @cancelledUnresponsiveCaption.
  ///
  /// In ar, this message translates to:
  /// **'لم يستجب المزوّد — أُغلق تلقائياً'**
  String get cancelledUnresponsiveCaption;

  /// No description provided for @historyLoadingMore.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل المزيد…'**
  String get historyLoadingMore;

  /// No description provided for @historyLoadMoreFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل المزيد — اضغط للمحاولة'**
  String get historyLoadMoreFailed;

  /// No description provided for @serviceLabel.
  ///
  /// In ar, this message translates to:
  /// **'خدمة:'**
  String get serviceLabel;

  /// No description provided for @orderDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الطلب'**
  String get orderDetails;

  /// No description provided for @orderDetailsLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل تفاصيل الطلب'**
  String get orderDetailsLoadFailed;

  /// No description provided for @customerRating.
  ///
  /// In ar, this message translates to:
  /// **'تقييم العميل'**
  String get customerRating;

  /// No description provided for @customerRatingEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لم يقيّم العميل هذه المعاملة بعد'**
  String get customerRatingEmpty;

  /// No description provided for @carLabel.
  ///
  /// In ar, this message translates to:
  /// **'السيارة:'**
  String get carLabel;

  /// No description provided for @addressLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان:'**
  String get addressLabel;

  /// No description provided for @notesLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات:'**
  String get notesLabel;

  /// No description provided for @notificationLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل الإشعار'**
  String get notificationLoadFailed;

  /// No description provided for @notificationNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الإشعار غير موجود'**
  String get notificationNotFound;

  /// No description provided for @orderConfirmedShort.
  ///
  /// In ar, this message translates to:
  /// **'مؤكد'**
  String get orderConfirmedShort;

  /// No description provided for @pendingLabel.
  ///
  /// In ar, this message translates to:
  /// **'قيد الإرسال'**
  String get pendingLabel;

  /// No description provided for @offerReceivedLabel.
  ///
  /// In ar, this message translates to:
  /// **'تم تقديم عرض'**
  String get offerReceivedLabel;

  /// No description provided for @cancelledShortLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملغى'**
  String get cancelledShortLabel;

  /// No description provided for @min.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة'**
  String get min;

  /// No description provided for @markAllRead.
  ///
  /// In ar, this message translates to:
  /// **'قراءة الكل'**
  String get markAllRead;

  /// No description provided for @markAllReadHint.
  ///
  /// In ar, this message translates to:
  /// **'تمييز كمقروءة'**
  String get markAllReadHint;

  /// No description provided for @markAllReadDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تمييز الإشعارات كمقروءة'**
  String get markAllReadDone;

  /// No description provided for @markAllReadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تمييز الإشعارات كمقروءة'**
  String get markAllReadFailed;

  /// No description provided for @notificationDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الإشعار'**
  String get notificationDetails;

  /// No description provided for @notificationSentAt.
  ///
  /// In ar, this message translates to:
  /// **'أُرسل في'**
  String get notificationSentAt;

  /// No description provided for @notificationBroadcast.
  ///
  /// In ar, this message translates to:
  /// **'إشعار عام'**
  String get notificationBroadcast;

  /// No description provided for @nearbyRequests.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات القريبة'**
  String get nearbyRequests;

  /// No description provided for @offlineMessage.
  ///
  /// In ar, this message translates to:
  /// **'أنت غير متاح حالياً'**
  String get offlineMessage;

  /// No description provided for @offlineHint.
  ///
  /// In ar, this message translates to:
  /// **'فعّل وضع التوفر لاستقبال الطلبات'**
  String get offlineHint;

  /// No description provided for @noNearbyRequests.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات قريبة حالياً'**
  String get noNearbyRequests;

  /// No description provided for @workshopInfo.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الورشة'**
  String get workshopInfo;

  /// No description provided for @mySpecializations.
  ///
  /// In ar, this message translates to:
  /// **'تخصصاتي'**
  String get mySpecializations;

  /// No description provided for @attachImages.
  ///
  /// In ar, this message translates to:
  /// **'إرفاق صور (اختياري)'**
  String get attachImages;

  /// No description provided for @camera.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In ar, this message translates to:
  /// **'المعرض'**
  String get gallery;

  /// No description provided for @deleteAccount.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب'**
  String get deleteAccount;

  /// No description provided for @appVersionLabel.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version}'**
  String appVersionLabel(String version);

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت متأكد من حذف حسابك نهائياً؟ لن تتمكن من استعادته.'**
  String get deleteAccountConfirm;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @savedSuccessfully.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ بنجاح'**
  String get savedSuccessfully;

  /// No description provided for @avatarSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الصورة، حاول مرة أخرى'**
  String get avatarSaveFailed;

  /// No description provided for @settingsSectionAccount.
  ///
  /// In ar, this message translates to:
  /// **'الحساب'**
  String get settingsSectionAccount;

  /// No description provided for @settingsSectionWorkshop.
  ///
  /// In ar, this message translates to:
  /// **'ملفي والورشة'**
  String get settingsSectionWorkshop;

  /// No description provided for @settingsSectionApp.
  ///
  /// In ar, this message translates to:
  /// **'التطبيق'**
  String get settingsSectionApp;

  /// No description provided for @settingsSectionSupportLegal.
  ///
  /// In ar, this message translates to:
  /// **'الدعم والقانون'**
  String get settingsSectionSupportLegal;

  /// No description provided for @reviewReportAction.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ'**
  String get reviewReportAction;

  /// No description provided for @reviewReportMenuItem.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن التعليق'**
  String get reviewReportMenuItem;

  /// No description provided for @reviewActionsTooltip.
  ///
  /// In ar, this message translates to:
  /// **'خيارات التعليق'**
  String get reviewActionsTooltip;

  /// No description provided for @reviewReported.
  ///
  /// In ar, this message translates to:
  /// **'تم الإبلاغ'**
  String get reviewReported;

  /// No description provided for @reviewReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن تعليق'**
  String get reviewReportTitle;

  /// No description provided for @reviewReportSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بلاغك يصل لإدارة محور فقط. صاحب التعليق والمزوّد مش هيعرفوا بيه، والإدارة هي اللي تقرر.'**
  String get reviewReportSubtitle;

  /// No description provided for @reviewReportReasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'سبب الإبلاغ'**
  String get reviewReportReasonLabel;

  /// No description provided for @reviewReasonAbuse.
  ///
  /// In ar, this message translates to:
  /// **'سب أو إهانة'**
  String get reviewReasonAbuse;

  /// No description provided for @reviewReasonSpam.
  ///
  /// In ar, this message translates to:
  /// **'إعلان أو تكرار'**
  String get reviewReasonSpam;

  /// No description provided for @reviewReasonFalseInfo.
  ///
  /// In ar, this message translates to:
  /// **'معلومات مضلّلة'**
  String get reviewReasonFalseInfo;

  /// No description provided for @reviewReasonContactInfo.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة رقم أو رابط تواصل'**
  String get reviewReasonContactInfo;

  /// No description provided for @reviewReasonOther.
  ///
  /// In ar, this message translates to:
  /// **'سبب آخر'**
  String get reviewReasonOther;

  /// No description provided for @reviewReportNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل إضافية (اختياري)'**
  String get reviewReportNoteLabel;

  /// No description provided for @reviewReportNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: التعليق فيه رقم واتساب لدعوة العملاء للتواصل خارج التطبيق.'**
  String get reviewReportNoteHint;

  /// No description provided for @reviewReportSubmit.
  ///
  /// In ar, this message translates to:
  /// **'إرسال البلاغ'**
  String get reviewReportSubmit;

  /// No description provided for @reviewReportSentTitle.
  ///
  /// In ar, this message translates to:
  /// **'وصلنا بلاغك'**
  String get reviewReportSentTitle;

  /// No description provided for @reviewReportSentBody.
  ///
  /// In ar, this message translates to:
  /// **'هنراجع التعليق بهدوء، والقرار هيبان في أقرب وقت. صاحب التعليق مش هيعرف مين بلّغ.'**
  String get reviewReportSentBody;

  /// No description provided for @rpcErrorReviewNotFound.
  ///
  /// In ar, this message translates to:
  /// **'التعليق مش متاح للإبلاغ عنه (ربما اتشال).'**
  String get rpcErrorReviewNotFound;

  /// No description provided for @rpcErrorCannotReportOwnReview.
  ///
  /// In ar, this message translates to:
  /// **'مش هينفع تبلّغ عن تعليقك أنت.'**
  String get rpcErrorCannotReportOwnReview;

  /// No description provided for @rpcErrorReviewReportAlreadySubmitted.
  ///
  /// In ar, this message translates to:
  /// **'سبق إنك بلّغت عن التعليق ده، وهو عند الإدارة.'**
  String get rpcErrorReviewReportAlreadySubmitted;

  /// No description provided for @autoCancelTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الطلب تلقائياً بعد 5 دقائق'**
  String get autoCancelTitle;

  /// No description provided for @autoCancelSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إذا لم يكتمل طلبك خلال 5 دقائق سيُلغى تلقائياً (مفعّل افتراضياً)'**
  String get autoCancelSubtitle;

  /// No description provided for @workingHours.
  ///
  /// In ar, this message translates to:
  /// **'ساعات العمل'**
  String get workingHours;

  /// No description provided for @workingHoursHint.
  ///
  /// In ar, this message translates to:
  /// **'حدد ساعات عملك — خارج هذه الساعات لن تظهر في قائمة المزودين المتاحين'**
  String get workingHoursHint;

  /// No description provided for @closed.
  ///
  /// In ar, this message translates to:
  /// **'مغلق'**
  String get closed;

  /// No description provided for @openAt.
  ///
  /// In ar, this message translates to:
  /// **'بداية العمل'**
  String get openAt;

  /// No description provided for @closeAt.
  ///
  /// In ar, this message translates to:
  /// **'نهاية العمل'**
  String get closeAt;

  /// No description provided for @workingHoursSetTimes.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تحديد وقت بداية ونهاية العمل'**
  String get workingHoursSetTimes;

  /// No description provided for @workingHoursInvalidRange.
  ///
  /// In ar, this message translates to:
  /// **'يجب أن يكون وقت البداية قبل وقت النهاية'**
  String get workingHoursInvalidRange;

  /// No description provided for @searchProviderHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن مزوّد بالاسم'**
  String get searchProviderHint;

  /// No description provided for @noProvidersMatch.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّدون مطابقون للبحث'**
  String get noProvidersMatch;

  /// No description provided for @nationalIdInvalid.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي غير صحيح، تأكد من كتابة 14 رقماً مطابقاً للبطاقة'**
  String get nationalIdInvalid;

  /// No description provided for @nationalIdValid.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي صحيح'**
  String get nationalIdValid;

  /// No description provided for @nationalIdRequiredToOrderTitle.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي مطلوب'**
  String get nationalIdRequiredToOrderTitle;

  /// No description provided for @nationalIdRequiredToOrderBody.
  ///
  /// In ar, this message translates to:
  /// **'لإرسال طلب خدمة يجب إضافة رقمك القومي الصحيح أولاً في البيانات الشخصية.'**
  String get nationalIdRequiredToOrderBody;

  /// No description provided for @goToPersonalInfo.
  ///
  /// In ar, this message translates to:
  /// **'الذهاب للبيانات الشخصية'**
  String get goToPersonalInfo;

  /// No description provided for @sharePhoneConsent.
  ///
  /// In ar, this message translates to:
  /// **'سيتم مشاركة رقم هاتفك مع مقدم الخدمة حتى انتهاء الطلب.'**
  String get sharePhoneConsent;

  /// No description provided for @m.
  ///
  /// In ar, this message translates to:
  /// **'م'**
  String get m;

  /// No description provided for @locationAccuracyLabel.
  ///
  /// In ar, this message translates to:
  /// **'دقة الموقع'**
  String get locationAccuracyLabel;

  /// No description provided for @approximateLocationWarning.
  ///
  /// In ar, this message translates to:
  /// **'الموقع تقريبي، قد لا يكون دقيقاً'**
  String get approximateLocationWarning;

  /// No description provided for @locatingNow.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحديد موقعك…'**
  String get locatingNow;

  /// No description provided for @preciseLocationOffHint.
  ///
  /// In ar, this message translates to:
  /// **'الموقع الدقيق متوقف من إعدادات النظام — التحديد سيبقى تقريبياً حتى تفعّله'**
  String get preciseLocationOffHint;

  /// No description provided for @openSettingsButton.
  ///
  /// In ar, this message translates to:
  /// **'فتح الإعدادات'**
  String get openSettingsButton;

  /// No description provided for @refineLocation.
  ///
  /// In ar, this message translates to:
  /// **'تحسين الدقة'**
  String get refineLocation;

  /// No description provided for @providerListUpdateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديث القائمة'**
  String get providerListUpdateFailed;

  /// No description provided for @providerLastSeen.
  ///
  /// In ar, this message translates to:
  /// **'آخر ظهور: {time}'**
  String providerLastSeen(String time);

  /// No description provided for @changePassword.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة المرور'**
  String get changePassword;

  /// No description provided for @changePasswordSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل كلمة المرور الحالية ثم اختر كلمة مرور جديدة (٦ أحرف على الأقل).'**
  String get changePasswordSubtitle;

  /// No description provided for @currentPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الحالية'**
  String get currentPasswordLabel;

  /// No description provided for @newPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الجديدة'**
  String get newPasswordLabel;

  /// No description provided for @confirmNewPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور الجديدة'**
  String get confirmNewPasswordLabel;

  /// No description provided for @passwordChangedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير كلمة المرور بنجاح'**
  String get passwordChangedSuccess;

  /// No description provided for @passwordTooShort.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور يجب أن لا تقل عن 6 أحرف'**
  String get passwordTooShort;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In ar, this message translates to:
  /// **'كلمتا المرور غير متطابقتين'**
  String get passwordsDoNotMatch;

  /// No description provided for @enterCurrentPassword.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال كلمة المرور الحالية'**
  String get enterCurrentPassword;

  /// No description provided for @enterNewPassword.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال كلمة المرور الجديدة'**
  String get enterNewPassword;

  /// No description provided for @enterConfirmPassword.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تأكيد كلمة المرور الجديدة'**
  String get enterConfirmPassword;

  /// No description provided for @currentPasswordIncorrect.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الحالية غير صحيحة'**
  String get currentPasswordIncorrect;

  /// No description provided for @newPasswordSameAsCurrent.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الجديدة يجب أن تختلف عن الحالية'**
  String get newPasswordSameAsCurrent;

  /// No description provided for @reauthenticationRequired.
  ///
  /// In ar, this message translates to:
  /// **'لأمان حسابك، يرجى تسجيل الدخول من جديد قبل تغيير كلمة المرور'**
  String get reauthenticationRequired;

  /// No description provided for @changePasswordNoEmail.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تغيير كلمة المرور لعدم وجود بريد إلكتروني مرتبط بالحساب'**
  String get changePasswordNoEmail;

  /// No description provided for @changePasswordFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تغيير كلمة المرور. حاول مرة أخرى.'**
  String get changePasswordFailed;

  /// No description provided for @deleteAccountOtpPrompt.
  ///
  /// In ar, this message translates to:
  /// **'لتأكيد الحذف سنرسل رمز تحقق إلى رقم هاتفك المسجّل.'**
  String get deleteAccountOtpPrompt;

  /// No description provided for @deleteAccountSendOtp.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رمز التحقق'**
  String get deleteAccountSendOtp;

  /// No description provided for @deleteAccountOtpSentTo.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الرمز المكوّن من 6 أرقام المرسل إلى {phone}'**
  String deleteAccountOtpSentTo(String phone);

  /// No description provided for @deleteAccountOtpLabel.
  ///
  /// In ar, this message translates to:
  /// **'رمز التحقق'**
  String get deleteAccountOtpLabel;

  /// No description provided for @deleteAccountOtpIncomplete.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رمز التحقق المكوّن من 6 أرقام'**
  String get deleteAccountOtpIncomplete;

  /// No description provided for @deleteAccountInvalidOtp.
  ///
  /// In ar, this message translates to:
  /// **'رمز التحقق غير صحيح أو منتهي الصلاحية. اطلب رمزًا جديدًا.'**
  String get deleteAccountInvalidOtp;

  /// No description provided for @deleteAccountRateLimited.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كثيرة في وقت قصير. حاول بعد قليل.'**
  String get deleteAccountRateLimited;

  /// No description provided for @deleteAccountPhoneMissing.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد رقم هاتف مرتبط بالحساب. تواصل مع الدعم لحذف الحساب.'**
  String get deleteAccountPhoneMissing;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حذف الحساب. حاول مرة أخرى.'**
  String get deleteAccountFailed;

  /// No description provided for @changePasswordRateLimited.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كثيرة، حاول بعد قليل'**
  String get changePasswordRateLimited;

  /// No description provided for @delete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get delete;

  /// No description provided for @notificationTitleNewOrder.
  ///
  /// In ar, this message translates to:
  /// **'طلب جديد'**
  String get notificationTitleNewOrder;

  /// No description provided for @notificationTitlePriceOffer.
  ///
  /// In ar, this message translates to:
  /// **'عرض سعر جديد'**
  String get notificationTitlePriceOffer;

  /// No description provided for @notificationTitleOrderConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد الطلب'**
  String get notificationTitleOrderConfirmed;

  /// No description provided for @notificationTitleOrderRejected.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب'**
  String get notificationTitleOrderRejected;

  /// No description provided for @notificationTitleOrderRejectedForProvider.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض عرضك'**
  String get notificationTitleOrderRejectedForProvider;

  /// No description provided for @notificationTitleOrderCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الطلب'**
  String get notificationTitleOrderCancelled;

  /// No description provided for @notificationTitleOrderCompleted.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام الطلب'**
  String get notificationTitleOrderCompleted;

  /// No description provided for @notificationTitleCompletionRequest.
  ///
  /// In ar, this message translates to:
  /// **'أكّد إغلاق الطلب'**
  String get notificationTitleCompletionRequest;

  /// No description provided for @notificationTitleCompletionReminder.
  ///
  /// In ar, this message translates to:
  /// **'طلبك لسه معلّق'**
  String get notificationTitleCompletionReminder;

  /// No description provided for @notificationTitleShiftStarted.
  ///
  /// In ar, this message translates to:
  /// **'بدء ساعات العمل'**
  String get notificationTitleShiftStarted;

  /// No description provided for @notificationTitleShiftEnded.
  ///
  /// In ar, this message translates to:
  /// **'انتهاء ساعات العمل'**
  String get notificationTitleShiftEnded;

  /// No description provided for @notificationTitleRatingReceived.
  ///
  /// In ar, this message translates to:
  /// **'تقييم جديد'**
  String get notificationTitleRatingReceived;

  /// No description provided for @notificationTitleNewMessage.
  ///
  /// In ar, this message translates to:
  /// **'رسالة جديدة'**
  String get notificationTitleNewMessage;

  /// No description provided for @notificationTitleBroadcast.
  ///
  /// In ar, this message translates to:
  /// **'إشعار'**
  String get notificationTitleBroadcast;

  /// No description provided for @notificationTitleDefault.
  ///
  /// In ar, this message translates to:
  /// **'إشعار جديد'**
  String get notificationTitleDefault;

  /// No description provided for @notificationBodyNewOrderWithService.
  ///
  /// In ar, this message translates to:
  /// **'لديك طلب جديد: {service}'**
  String notificationBodyNewOrderWithService(String service);

  /// No description provided for @notificationBodyNewOrder.
  ///
  /// In ar, this message translates to:
  /// **'لديك طلب جديد'**
  String get notificationBodyNewOrder;

  /// No description provided for @notificationBodyPriceOfferWithService.
  ///
  /// In ar, this message translates to:
  /// **'{provider} قدم عرض سعر {price} {currency} لطلب {service}'**
  String notificationBodyPriceOfferWithService(
    String provider,
    String price,
    String currency,
    String service,
  );

  /// No description provided for @notificationBodyPriceOffer.
  ///
  /// In ar, this message translates to:
  /// **'{provider} قدم عرض سعر {price} {currency}'**
  String notificationBodyPriceOffer(
    String provider,
    String price,
    String currency,
  );

  /// No description provided for @notificationBodyPriceOfferReceived.
  ///
  /// In ar, this message translates to:
  /// **'تم استلام عرض سعر جديد'**
  String get notificationBodyPriceOfferReceived;

  /// No description provided for @notificationBodyOrderConfirmedForProvider.
  ///
  /// In ar, this message translates to:
  /// **'وافق العميل على عرضك — يمكنك بدء التنفيذ'**
  String get notificationBodyOrderConfirmedForProvider;

  /// No description provided for @notificationBodyOrderRejectedWithProvider.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب من {provider}'**
  String notificationBodyOrderRejectedWithProvider(String provider);

  /// No description provided for @notificationBodyOrderRejected.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب'**
  String get notificationBodyOrderRejected;

  /// No description provided for @notificationBodyOrderRejectedForProvider.
  ///
  /// In ar, this message translates to:
  /// **'رفض العميل عرضك'**
  String get notificationBodyOrderRejectedForProvider;

  /// No description provided for @notificationBodyOrderCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء هذا الطلب'**
  String get notificationBodyOrderCancelled;

  /// No description provided for @notificationBodyOrderCancelledForProvider.
  ///
  /// In ar, this message translates to:
  /// **'قام العميل بإلغاء الطلب'**
  String get notificationBodyOrderCancelledForProvider;

  /// No description provided for @notificationBodyOrderCompleted.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام خدمة الطلب بنجاح'**
  String get notificationBodyOrderCompleted;

  /// No description provided for @notificationBodyCompletionRequest.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد أكّد إنه خلّص الخدمة. أكّد الإغلاق، أو بلّغ لو فيه مشكلة — الطلب معلّق لحد ردّك.'**
  String get notificationBodyCompletionRequest;

  /// No description provided for @notificationBodyCompletionReminder.
  ///
  /// In ar, this message translates to:
  /// **'من فضلك أكّد إغلاق طلبك — مش هتقدر تطلب خدمة جديدة غير لما يتقفل.'**
  String get notificationBodyCompletionReminder;

  /// No description provided for @notificationBodyShiftStarted.
  ///
  /// In ar, this message translates to:
  /// **'بدأت ساعات عملك — أنت الآن متاح أمام العملاء'**
  String get notificationBodyShiftStarted;

  /// No description provided for @notificationBodyShiftEnded.
  ///
  /// In ar, this message translates to:
  /// **'انتهت ساعات عملك — أصبحت الآن غير متاح'**
  String get notificationBodyShiftEnded;

  /// No description provided for @notificationBodyRatingWithValue.
  ///
  /// In ar, this message translates to:
  /// **'حصلت على تقييم {rating} من 5'**
  String notificationBodyRatingWithValue(String rating);

  /// No description provided for @notificationBodyRating.
  ///
  /// In ar, this message translates to:
  /// **'حصلت على تقييم جديد'**
  String get notificationBodyRating;

  /// No description provided for @notificationBodyNewMessage.
  ///
  /// In ar, this message translates to:
  /// **'وصلتك رسالة جديدة'**
  String get notificationBodyNewMessage;

  /// No description provided for @notificationBodyDefault.
  ///
  /// In ar, this message translates to:
  /// **'يوجد تحديث جديد لتطبيق محور'**
  String get notificationBodyDefault;

  /// No description provided for @notificationTitlePriceChangeRequest.
  ///
  /// In ar, this message translates to:
  /// **'طلب تعديل السعر'**
  String get notificationTitlePriceChangeRequest;

  /// No description provided for @notificationBodyPriceChangeRequest.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد طلب تعديل السعر من {oldPrice} {currency} إلى {newPrice} {currency}. راجع السبب وقرّر خلال 10 دقائق.'**
  String notificationBodyPriceChangeRequest(
    String oldPrice,
    String newPrice,
    String currency,
  );

  /// No description provided for @notificationTitlePriceChangeApproved.
  ///
  /// In ar, this message translates to:
  /// **'تمت الموافقة على تعديل السعر'**
  String get notificationTitlePriceChangeApproved;

  /// No description provided for @notificationBodyPriceChangeApproved.
  ///
  /// In ar, this message translates to:
  /// **'وافق العميل على السعر الجديد {newPrice} {currency} — أكمل التنفيذ'**
  String notificationBodyPriceChangeApproved(String newPrice, String currency);

  /// No description provided for @notificationTitlePriceChangeRejected.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض تعديل السعر'**
  String get notificationTitlePriceChangeRejected;

  /// No description provided for @notificationBodyPriceChangeRejected.
  ///
  /// In ar, this message translates to:
  /// **'رفض العميل السعر الجديد {newPrice} {currency}. اختر: أكمل بالسعر الأصلي أو انسحب.'**
  String notificationBodyPriceChangeRejected(String newPrice, String currency);

  /// No description provided for @notificationTitlePriceChangeContinued.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد سيكمل العمل'**
  String get notificationTitlePriceChangeContinued;

  /// No description provided for @notificationBodyPriceChangeContinued.
  ///
  /// In ar, this message translates to:
  /// **'أبلغ المزوّد أنه سيكمل بالسعر الأصلي {price} {currency}'**
  String notificationBodyPriceChangeContinued(String price, String currency);

  /// No description provided for @notificationTitlePriceChangeExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة تعديل السعر'**
  String get notificationTitlePriceChangeExpired;

  /// No description provided for @notificationBodyPriceChangeExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة الرد على طلب تعديل السعر — يمكن للمزوّد الإكمال بالسعر الأصلي أو الانسحاب.'**
  String get notificationBodyPriceChangeExpired;

  /// No description provided for @notificationTitleOrderWithdrawnAfterInspection.
  ///
  /// In ar, this message translates to:
  /// **'اعتذر المزوّد عن الطلب'**
  String get notificationTitleOrderWithdrawnAfterInspection;

  /// No description provided for @notificationBodyOrderWithdrawnAfterInspection.
  ///
  /// In ar, this message translates to:
  /// **'انسحب المزوّد بعد الكشف على المشكلة. يمكنك اختيار مزوّد آخر لإكمال الطلب.'**
  String get notificationBodyOrderWithdrawnAfterInspection;

  /// No description provided for @priceChangeRequestTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلب تعديل السعر'**
  String get priceChangeRequestTitle;

  /// No description provided for @priceChangeCurrentPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر الحالي: {price} {currency}'**
  String priceChangeCurrentPrice(String price, String currency);

  /// No description provided for @priceChangeNewPriceLabel.
  ///
  /// In ar, this message translates to:
  /// **'السعر الجديد'**
  String get priceChangeNewPriceLabel;

  /// No description provided for @priceChangeReasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'سبب التعديل'**
  String get priceChangeReasonLabel;

  /// No description provided for @priceChangeReasonHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: العطل أكبر من الوصف ويحتاج قطع غيار إضافية'**
  String get priceChangeReasonHint;

  /// No description provided for @priceChangePhotosHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف صوراً للعطل (اختياري، حتى 5 صور)'**
  String get priceChangePhotosHint;

  /// No description provided for @priceChangeSubmit.
  ///
  /// In ar, this message translates to:
  /// **'إرسال طلب التعديل'**
  String get priceChangeSubmit;

  /// No description provided for @priceChangeSent.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلب التعديل — بانتظار رد العميل'**
  String get priceChangeSent;

  /// No description provided for @priceChangeOnlyOnce.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن إرسال طلب تعديل جديد — يوجد طلب تعديل لهذا الطلب بالفعل.'**
  String get priceChangeOnlyOnce;

  /// No description provided for @priceChangeInvalidNewPrice.
  ///
  /// In ar, this message translates to:
  /// **'أدخل سعراً صحيحاً ومختلفاً عن السعر الحالي.'**
  String get priceChangeInvalidNewPrice;

  /// No description provided for @priceChangePendingHint.
  ///
  /// In ar, this message translates to:
  /// **'طلبت تعديل السعر — بانتظار رد العميل'**
  String get priceChangePendingHint;

  /// No description provided for @priceChangeRejectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفض العميل السعر الجديد'**
  String get priceChangeRejectedTitle;

  /// No description provided for @priceChangeContinueOriginal.
  ///
  /// In ar, this message translates to:
  /// **'أكمل بالسعر الأصلي'**
  String get priceChangeContinueOriginal;

  /// No description provided for @priceChangeWithdraw.
  ///
  /// In ar, this message translates to:
  /// **'انسحب من الطلب'**
  String get priceChangeWithdraw;

  /// No description provided for @priceChangeWithdrawConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'الانسحاب من الطلب؟'**
  String get priceChangeWithdrawConfirmTitle;

  /// No description provided for @priceChangeWithdrawConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُنهى الطلب ويختار العميل مزوّداً آخر. لا يمكن التراجع.'**
  String get priceChangeWithdrawConfirmBody;

  /// No description provided for @priceChangeWithdrawConfirmLabel.
  ///
  /// In ar, this message translates to:
  /// **'نعم، انسحب'**
  String get priceChangeWithdrawConfirmLabel;

  /// No description provided for @priceChangeContinuedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم — سيستمر الطلب بالسعر الأصلي'**
  String get priceChangeContinuedToast;

  /// No description provided for @priceChangeWithdrawnToast.
  ///
  /// In ar, this message translates to:
  /// **'تم الانسحاب من الطلب'**
  String get priceChangeWithdrawnToast;

  /// No description provided for @priceChangeRequest.
  ///
  /// In ar, this message translates to:
  /// **'طلب تعديل السعر'**
  String get priceChangeRequest;

  /// No description provided for @priceRevisionPendingTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد طلب تعديل السعر'**
  String get priceRevisionPendingTitle;

  /// No description provided for @priceRevisionFromTo.
  ///
  /// In ar, this message translates to:
  /// **'من {oldPrice} {currency} إلى {newPrice} {currency}'**
  String priceRevisionFromTo(String oldPrice, String newPrice, String currency);

  /// No description provided for @priceRevisionReasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get priceRevisionReasonLabel;

  /// No description provided for @priceRevisionApprove.
  ///
  /// In ar, this message translates to:
  /// **'موافقة على السعر الجديد'**
  String get priceRevisionApprove;

  /// No description provided for @priceRevisionReject.
  ///
  /// In ar, this message translates to:
  /// **'رفض السعر الجديد'**
  String get priceRevisionReject;

  /// No description provided for @priceRevisionTimeLeft.
  ///
  /// In ar, this message translates to:
  /// **'مهلة الرد متبقية {time}'**
  String priceRevisionTimeLeft(String time);

  /// No description provided for @priceRevisionExpiredHint.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة الرد — اعتُبر التعديل مرفوضاً وسيقرّر المزوّد.'**
  String get priceRevisionExpiredHint;

  /// No description provided for @priceRevisionApprovedHint.
  ///
  /// In ar, this message translates to:
  /// **'وافقت على السعر الجديد، والطلب مستمر.'**
  String get priceRevisionApprovedHint;

  /// No description provided for @priceRevisionRejectedHint.
  ///
  /// In ar, this message translates to:
  /// **'رفضت السعر الجديد — المزوّد يختار بين الإكمال بالسعر الأصلي أو الانسحاب.'**
  String get priceRevisionRejectedHint;

  /// No description provided for @priceRevisionAwaitProvider.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار قرار المزوّد.'**
  String get priceRevisionAwaitProvider;

  /// No description provided for @priceRevisionContinued.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد سيكمل بالسعر الأصلي.'**
  String get priceRevisionContinued;

  /// No description provided for @chooseAnotherProvider.
  ///
  /// In ar, this message translates to:
  /// **'اختر مزوّداً آخر'**
  String get chooseAnotherProvider;

  /// No description provided for @providersAvailableNow.
  ///
  /// In ar, this message translates to:
  /// **'متاح الآن: {count}'**
  String providersAvailableNow(int count);

  /// No description provided for @providersBusyNow.
  ///
  /// In ar, this message translates to:
  /// **'مشغول: {count}'**
  String providersBusyNow(int count);

  /// No description provided for @providersHeaderHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر مزوّداً قريباً منك — الأسعار تختلف بينهم'**
  String get providersHeaderHint;

  /// No description provided for @notificationTimeNow.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get notificationTimeNow;

  /// No description provided for @notificationTimeMinutes.
  ///
  /// In ar, this message translates to:
  /// **'منذ {count} دقيقة'**
  String notificationTimeMinutes(int count);

  /// No description provided for @notificationTimeHours.
  ///
  /// In ar, this message translates to:
  /// **'منذ {count} ساعة'**
  String notificationTimeHours(int count);

  /// No description provided for @notificationTimeDays.
  ///
  /// In ar, this message translates to:
  /// **'منذ {count} يوم'**
  String notificationTimeDays(int count);

  /// No description provided for @notificationRatingLabel.
  ///
  /// In ar, this message translates to:
  /// **'تقييم'**
  String get notificationRatingLabel;

  /// No description provided for @notificationRatingOfFive.
  ///
  /// In ar, this message translates to:
  /// **'{rating} من 5'**
  String notificationRatingOfFive(String rating);

  /// No description provided for @notificationFromCustomer.
  ///
  /// In ar, this message translates to:
  /// **'من العميل'**
  String get notificationFromCustomer;

  /// No description provided for @notificationCustomerFallback.
  ///
  /// In ar, this message translates to:
  /// **'العميل'**
  String get notificationCustomerFallback;

  /// No description provided for @notificationRatingDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التقييم'**
  String get notificationRatingDate;

  /// No description provided for @notificationCommentLabel.
  ///
  /// In ar, this message translates to:
  /// **'تعليق'**
  String get notificationCommentLabel;

  /// No description provided for @viewTransactionDetails.
  ///
  /// In ar, this message translates to:
  /// **'عرض تفاصيل المعاملة'**
  String get viewTransactionDetails;

  /// No description provided for @availabilityOnlineTitle.
  ///
  /// In ar, this message translates to:
  /// **'أنا متاح للخدمة الآن'**
  String get availabilityOnlineTitle;

  /// No description provided for @availabilityOfflineTitle.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح حالياً'**
  String get availabilityOfflineTitle;

  /// No description provided for @availabilityOnlineHint.
  ///
  /// In ar, this message translates to:
  /// **'ستتلقى الطلبات القريبة من موقعك'**
  String get availabilityOnlineHint;

  /// No description provided for @availabilityOfflineHint.
  ///
  /// In ar, this message translates to:
  /// **'لن تتلقى أي طلبات حالياً'**
  String get availabilityOfflineHint;

  /// No description provided for @stepAssigned.
  ///
  /// In ar, this message translates to:
  /// **'الإسناد'**
  String get stepAssigned;

  /// No description provided for @stepPriceOffer.
  ///
  /// In ar, this message translates to:
  /// **'عرض السعر'**
  String get stepPriceOffer;

  /// No description provided for @stepConfirmation.
  ///
  /// In ar, this message translates to:
  /// **'التأكيد'**
  String get stepConfirmation;

  /// No description provided for @stepCompletion.
  ///
  /// In ar, this message translates to:
  /// **'الإتمام'**
  String get stepCompletion;

  /// No description provided for @ownerStepSent.
  ///
  /// In ar, this message translates to:
  /// **'تم الإرسال'**
  String get ownerStepSent;

  /// No description provided for @ownerStepProviderResponse.
  ///
  /// In ar, this message translates to:
  /// **'استجابة المزوّد'**
  String get ownerStepProviderResponse;

  /// No description provided for @acceptOffer.
  ///
  /// In ar, this message translates to:
  /// **'قبول العرض'**
  String get acceptOffer;

  /// No description provided for @rejectOffer.
  ///
  /// In ar, this message translates to:
  /// **'رفض العرض'**
  String get rejectOffer;

  /// No description provided for @providerRespondedWithOffer.
  ///
  /// In ar, this message translates to:
  /// **'ردّ المزوّد على طلبك بعرض سعر'**
  String get providerRespondedWithOffer;

  /// No description provided for @agreedPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر المُتفق عليه'**
  String get agreedPrice;

  /// No description provided for @completeOrder.
  ///
  /// In ar, this message translates to:
  /// **'إتمام الطلب'**
  String get completeOrder;

  /// No description provided for @acceptOrder.
  ///
  /// In ar, this message translates to:
  /// **'قبول الطلب'**
  String get acceptOrder;

  /// No description provided for @waitingYourResponse.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار ردّك على الطلب'**
  String get waitingYourResponse;

  /// No description provided for @waitingCustomerConfirmation.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد العميل للعرض'**
  String get waitingCustomerConfirmation;

  /// No description provided for @locationUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الموقع غير متاح'**
  String get locationUnavailable;

  /// No description provided for @autoCancelCountdown.
  ///
  /// In ar, this message translates to:
  /// **'مهلة رد المزوّد — سيُلغى الطلب تلقائياً بعد {time}'**
  String autoCancelCountdown(String time);

  /// No description provided for @tapToViewFullMap.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لعرض الخريطة الكاملة'**
  String get tapToViewFullMap;

  /// No description provided for @orderStatusCompletedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام الطلب'**
  String get orderStatusCompletedTitle;

  /// No description provided for @orderStatusCompletedSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تمت الخدمة بنجاح، نأمل أن تكون تجربتك جيدة'**
  String get orderStatusCompletedSubtitle;

  /// No description provided for @imagePickError.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء اختيار الصورة'**
  String get imagePickError;

  /// No description provided for @orderLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل بيانات الطلب'**
  String get orderLoadFailed;

  /// No description provided for @orderNoLongerAvailable.
  ///
  /// In ar, this message translates to:
  /// **'عذراً، هذا الطلب لم يعد متاحاً (ربما انتهت مدته)'**
  String get orderNoLongerAvailable;

  /// No description provided for @enterPrice.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال السعر المقترح'**
  String get enterPrice;

  /// No description provided for @enterValidPrice.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال سعر صحيح'**
  String get enterValidPrice;

  /// No description provided for @offerSentSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال عرض السعر بنجاح'**
  String get offerSentSuccess;

  /// No description provided for @offerSendingPleaseWait.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ إرسال العرض… لا تغلق التطبيق'**
  String get offerSendingPleaseWait;

  /// No description provided for @rejectSendingPleaseWait.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ رفض الطلب… لا تغلق التطبيق'**
  String get rejectSendingPleaseWait;

  /// No description provided for @rejectOrder.
  ///
  /// In ar, this message translates to:
  /// **'رفض الطلب'**
  String get rejectOrder;

  /// No description provided for @rejectOrderConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت متأكد من رفض هذا الطلب؟'**
  String get rejectOrderConfirm;

  /// No description provided for @orderRejectedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب'**
  String get orderRejectedToast;

  /// No description provided for @customerPhotos.
  ///
  /// In ar, this message translates to:
  /// **'صور من العميل'**
  String get customerPhotos;

  /// No description provided for @customerLocationMap.
  ///
  /// In ar, this message translates to:
  /// **'خريطة موقع العميل'**
  String get customerLocationMap;

  /// No description provided for @proposedPriceEgp.
  ///
  /// In ar, this message translates to:
  /// **'السعر المقترح (ج.م)'**
  String get proposedPriceEgp;

  /// No description provided for @priceHintExample.
  ///
  /// In ar, this message translates to:
  /// **'مثال: 350'**
  String get priceHintExample;

  /// No description provided for @etaMinutesLabel.
  ///
  /// In ar, this message translates to:
  /// **'الوقت المتوقع للوصول (دقيقة)'**
  String get etaMinutesLabel;

  /// No description provided for @etaHintExample.
  ///
  /// In ar, this message translates to:
  /// **'مثال: 15'**
  String get etaHintExample;

  /// No description provided for @notesToOwnerOptional.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات للمالك (اختياري)'**
  String get notesToOwnerOptional;

  /// No description provided for @notesHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب أي تفاصيل إضافية عن الخدمة...'**
  String get notesHint;

  /// No description provided for @yourAttachedPhotos.
  ///
  /// In ar, this message translates to:
  /// **'صور مرفقة منك ({count})'**
  String yourAttachedPhotos(int count);

  /// No description provided for @submitOffer.
  ///
  /// In ar, this message translates to:
  /// **'تقديم العرض'**
  String get submitOffer;

  /// No description provided for @cancelOrderConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الطلب؟'**
  String get cancelOrderConfirmTitle;

  /// No description provided for @cancelOrderConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إلغاء الطلب الحالي وإخطار المزوّد (إن تم إسناده).'**
  String get cancelOrderConfirmBody;

  /// No description provided for @goBack.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get goBack;

  /// No description provided for @providerPhoneUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'رقم المزوّد غير متاح'**
  String get providerPhoneUnavailable;

  /// No description provided for @selectRatingPrompt.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار تقييم من 1 إلى 5'**
  String get selectRatingPrompt;

  /// No description provided for @ratingSubmittedThanks.
  ///
  /// In ar, this message translates to:
  /// **'شكراً لك! تم إرسال تقييمك'**
  String get ratingSubmittedThanks;

  /// No description provided for @providerRated.
  ///
  /// In ar, this message translates to:
  /// **'تم تقييم المزوّد'**
  String get providerRated;

  /// No description provided for @ratingExperiencePrompt.
  ///
  /// In ar, this message translates to:
  /// **'كيف كانت تجربتك مع المزوّد؟'**
  String get ratingExperiencePrompt;

  /// No description provided for @addCommentOptionalHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف تعليقاً (اختياري)...'**
  String get addCommentOptionalHint;

  /// No description provided for @submitRating.
  ///
  /// In ar, this message translates to:
  /// **'إرسال التقييم'**
  String get submitRating;

  /// No description provided for @providerRejectOrderConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفض الطلب؟'**
  String get providerRejectOrderConfirmTitle;

  /// No description provided for @providerRejectOrderConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إخطار العميل وإلغاء هذا الطلب.'**
  String get providerRejectOrderConfirmBody;

  /// No description provided for @providerRejectOrderConfirmLabel.
  ///
  /// In ar, this message translates to:
  /// **'نعم، رفض الطلب'**
  String get providerRejectOrderConfirmLabel;

  /// No description provided for @providerOrderNoLongerAvailable.
  ///
  /// In ar, this message translates to:
  /// **'هذا الطلب لم يعد متاحاً (ربما انتهت مدته)'**
  String get providerOrderNoLongerAvailable;

  /// No description provided for @completeOrderTitle.
  ///
  /// In ar, this message translates to:
  /// **'إتمام الطلب؟'**
  String get completeOrderTitle;

  /// No description provided for @completeOrderConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُعتبر الخدمة مكتملة وسيتمكّن العميل من تقييمك بعدها.'**
  String get completeOrderConfirmBody;

  /// No description provided for @orderCompletedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام الطلب بنجاح'**
  String get orderCompletedToast;

  /// No description provided for @currentOrdersTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلباتك الحالية'**
  String get currentOrdersTitle;

  /// No description provided for @providerNewOrderBadge.
  ///
  /// In ar, this message translates to:
  /// **'طلب جديد'**
  String get providerNewOrderBadge;

  /// No description provided for @providerViewOrder.
  ///
  /// In ar, this message translates to:
  /// **'عرض الطلب'**
  String get providerViewOrder;

  /// No description provided for @providePriceOffer.
  ///
  /// In ar, this message translates to:
  /// **'تقديم عرض سعر'**
  String get providePriceOffer;

  /// No description provided for @locatingLocation.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحديد الموقع...'**
  String get locatingLocation;

  /// No description provided for @openingBrowser.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ فتح المتصفح...'**
  String get openingBrowser;

  /// No description provided for @providerDataUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'بيانات المزوّد غير متاحة'**
  String get providerDataUnavailable;

  /// No description provided for @providerLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل بيانات المزوّد. تأكد من اتصالك وحاول تاني.'**
  String get providerLoadFailed;

  /// No description provided for @mustLoginToSend.
  ///
  /// In ar, this message translates to:
  /// **'يجب تسجيل الدخول لإرسال الطلب'**
  String get mustLoginToSend;

  /// No description provided for @requestDataNotFound.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر العثور على بيانات الطلب، يرجى إعادة إدخاله من جديد'**
  String get requestDataNotFound;

  /// No description provided for @phoneUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف غير متاح'**
  String get phoneUnavailable;

  /// No description provided for @cannotCallNumber.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن الاتصال بهذا الرقم'**
  String get cannotCallNumber;

  /// No description provided for @providerDetailsTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيانات المزوّد'**
  String get providerDetailsTitle;

  /// No description provided for @requestSummaryTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبك'**
  String get requestSummaryTitle;

  /// No description provided for @editRequestAction.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get editRequestAction;

  /// No description provided for @summaryServiceLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع الخدمة'**
  String get summaryServiceLabel;

  /// No description provided for @summaryCarLabel.
  ///
  /// In ar, this message translates to:
  /// **'السيارة'**
  String get summaryCarLabel;

  /// No description provided for @summaryPhotosLabel.
  ///
  /// In ar, this message translates to:
  /// **'الصور المرفقة'**
  String get summaryPhotosLabel;

  /// No description provided for @providerContactSection.
  ///
  /// In ar, this message translates to:
  /// **'بيانات التواصل'**
  String get providerContactSection;

  /// No description provided for @providerServiceSection.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الخدمة'**
  String get providerServiceSection;

  /// No description provided for @providerActionsSection.
  ///
  /// In ar, this message translates to:
  /// **'الإجراءات'**
  String get providerActionsSection;

  /// No description provided for @providerCompletedStat.
  ///
  /// In ar, this message translates to:
  /// **'طلب مكتمل'**
  String get providerCompletedStat;

  /// No description provided for @providerRatingsStat.
  ///
  /// In ar, this message translates to:
  /// **'تقييم'**
  String get providerRatingsStat;

  /// No description provided for @fileComplaintAction.
  ///
  /// In ar, this message translates to:
  /// **'تقديم شكوى'**
  String get fileComplaintAction;

  /// No description provided for @complaintTicketTitle.
  ///
  /// In ar, this message translates to:
  /// **'تذكرة شكوى ضد مزوّد'**
  String get complaintTicketTitle;

  /// No description provided for @complaintTicketSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'شكوتك توصل لفريق محور مباشرة، وتقدر تتابع الرد من «تذاكراتي».'**
  String get complaintTicketSubtitle;

  /// No description provided for @complaintTicketStamp.
  ///
  /// In ar, this message translates to:
  /// **'شكوى'**
  String get complaintTicketStamp;

  /// No description provided for @complaintReasonSection.
  ///
  /// In ar, this message translates to:
  /// **'سبب الشكوى'**
  String get complaintReasonSection;

  /// No description provided for @complaintReasonNoShow.
  ///
  /// In ar, this message translates to:
  /// **'تأخر أو لم يحضر'**
  String get complaintReasonNoShow;

  /// No description provided for @complaintReasonOvercharge.
  ///
  /// In ar, this message translates to:
  /// **'طلب مبلغ أكبر من المتفق عليه'**
  String get complaintReasonOvercharge;

  /// No description provided for @complaintReasonBehavior.
  ///
  /// In ar, this message translates to:
  /// **'سلوك غير لائق'**
  String get complaintReasonBehavior;

  /// No description provided for @complaintReasonPoorService.
  ///
  /// In ar, this message translates to:
  /// **'خدمة سيئة أو غير مكتملة'**
  String get complaintReasonPoorService;

  /// No description provided for @complaintReasonRefused.
  ///
  /// In ar, this message translates to:
  /// **'رفض إكمال الخدمة'**
  String get complaintReasonRefused;

  /// No description provided for @complaintReasonSafety.
  ///
  /// In ar, this message translates to:
  /// **'مشكلة في السلامة أو سيارة الخدمة'**
  String get complaintReasonSafety;

  /// No description provided for @complaintReasonOther.
  ///
  /// In ar, this message translates to:
  /// **'سبب آخر'**
  String get complaintReasonOther;

  /// No description provided for @complaintReasonRequired.
  ///
  /// In ar, this message translates to:
  /// **'اختر سبب الشكوى الأول'**
  String get complaintReasonRequired;

  /// No description provided for @complaintDetailsSection.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الشكوى'**
  String get complaintDetailsSection;

  /// No description provided for @complaintDetailsHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اللي حصل: الوقت، المكان، والاتفاق اللي كان قبل الشغل.'**
  String get complaintDetailsHint;

  /// No description provided for @complaintDetailsTooShort.
  ///
  /// In ar, this message translates to:
  /// **'اكتب 15 حرف على الأقل عشان فريقنا يفهم المشكلة.'**
  String get complaintDetailsTooShort;

  /// No description provided for @complaintNotice.
  ///
  /// In ar, this message translates to:
  /// **'الشكاوى الكاذبة أو المتكررة بدون سبب واضح ممكن تتسبب في إيقاف الحساب.'**
  String get complaintNotice;

  /// No description provided for @complaintSubmit.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الشكوى'**
  String get complaintSubmit;

  /// No description provided for @complaintSuccessTitle.
  ///
  /// In ar, this message translates to:
  /// **'وصلت شكوتك'**
  String get complaintSuccessTitle;

  /// No description provided for @complaintSuccessBody.
  ///
  /// In ar, this message translates to:
  /// **'فريق محور هيراجع الشكوى، وتقدر تتابع الرد من «تذاكراتي» في أي وقت.'**
  String get complaintSuccessBody;

  /// No description provided for @complaintDone.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get complaintDone;

  /// No description provided for @viewProviderProfile.
  ///
  /// In ar, this message translates to:
  /// **'عرض الملف الشخصي'**
  String get viewProviderProfile;

  /// No description provided for @serviceVehicle.
  ///
  /// In ar, this message translates to:
  /// **'سيارة الخدمة'**
  String get serviceVehicle;

  /// No description provided for @hasServiceVehicle.
  ///
  /// In ar, this message translates to:
  /// **'لديه سيارة خدمة'**
  String get hasServiceVehicle;

  /// No description provided for @noServiceVehicle.
  ///
  /// In ar, this message translates to:
  /// **'بدون سيارة خدمة'**
  String get noServiceVehicle;

  /// No description provided for @availableNow.
  ///
  /// In ar, this message translates to:
  /// **'متاح الآن'**
  String get availableNow;

  /// No description provided for @providerBusyNow.
  ///
  /// In ar, this message translates to:
  /// **'مشغول بطلب الآن'**
  String get providerBusyNow;

  /// No description provided for @filterProvidersTitle.
  ///
  /// In ar, this message translates to:
  /// **'فلتر المزوّدين'**
  String get filterProvidersTitle;

  /// No description provided for @filterAvailability.
  ///
  /// In ar, this message translates to:
  /// **'التوفر'**
  String get filterAvailability;

  /// No description provided for @filterAvailableOnly.
  ///
  /// In ar, this message translates to:
  /// **'متاح فقط'**
  String get filterAvailableOnly;

  /// No description provided for @filterMinRating.
  ///
  /// In ar, this message translates to:
  /// **'أقل تقييم'**
  String get filterMinRating;

  /// No description provided for @filterMaxDistance.
  ///
  /// In ar, this message translates to:
  /// **'أقصى مسافة'**
  String get filterMaxDistance;

  /// No description provided for @filterClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح الفلتر'**
  String get filterClear;

  /// No description provided for @sendRequestToProvider.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الطلب لهذا المزوّد'**
  String get sendRequestToProvider;

  /// No description provided for @sendRequestNote.
  ///
  /// In ar, this message translates to:
  /// **'سيُرسل الطلب لهذا المزوّد فقط، وله مهلة قصيرة للرد قبل الإلغاء التلقائي.'**
  String get sendRequestNote;

  /// No description provided for @providersLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل المزودين: {error}'**
  String providersLoadFailed(String error);

  /// No description provided for @selectProvider.
  ///
  /// In ar, this message translates to:
  /// **'اختر المزوّد'**
  String get selectProvider;

  /// No description provided for @noNearbyProviders.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزودون متاحون قريباً'**
  String get noNearbyProviders;

  /// No description provided for @nearbyMapEntryTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزوّدون حولك على الخريطة'**
  String get nearbyMapEntryTitle;

  /// No description provided for @nearbyMapEntrySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'شوف الورش والمزوّدين المتاحين حوالين موقعك'**
  String get nearbyMapEntrySubtitle;

  /// No description provided for @ownerMapPreviewHint.
  ///
  /// In ar, this message translates to:
  /// **'انقر لرؤية الخدمات حواليك'**
  String get ownerMapPreviewHint;

  /// No description provided for @comingSoonMoreServices.
  ///
  /// In ar, this message translates to:
  /// **'قريباً المزيد من الخدمات'**
  String get comingSoonMoreServices;

  /// No description provided for @moreServicesBetaTitle.
  ///
  /// In ar, this message translates to:
  /// **'التطبيق تحت الاختبار'**
  String get moreServicesBetaTitle;

  /// No description provided for @moreServicesBetaBody.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات الجديدة بنعلنها على إنستجرام.'**
  String get moreServicesBetaBody;

  /// No description provided for @moreServicesFollowAction.
  ///
  /// In ar, this message translates to:
  /// **'تابعنا @mahwar_app'**
  String get moreServicesFollowAction;

  /// No description provided for @moreServicesVisitSite.
  ///
  /// In ar, this message translates to:
  /// **'زور موقعنا'**
  String get moreServicesVisitSite;

  /// No description provided for @homeHowItWorksTitle.
  ///
  /// In ar, this message translates to:
  /// **'كيف يعمل محور؟'**
  String get homeHowItWorksTitle;

  /// No description provided for @homeHowItWorksStep1Title.
  ///
  /// In ar, this message translates to:
  /// **'اطلب خدمتك'**
  String get homeHowItWorksStep1Title;

  /// No description provided for @homeHowItWorksStep1Body.
  ///
  /// In ar, this message translates to:
  /// **'حدد نوع المساعدة وموقعك، واختر المزوّد اللي يناسبك'**
  String get homeHowItWorksStep1Body;

  /// No description provided for @homeHowItWorksStep2Title.
  ///
  /// In ar, this message translates to:
  /// **'استلم السعر ووافق'**
  String get homeHowItWorksStep2Title;

  /// No description provided for @homeHowItWorksStep2Body.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد يبعت سعره، وتوافق أو ترفض براحتك'**
  String get homeHowItWorksStep2Body;

  /// No description provided for @homeHowItWorksStep3Title.
  ///
  /// In ar, this message translates to:
  /// **'تابع وقيّم'**
  String get homeHowItWorksStep3Title;

  /// No description provided for @homeHowItWorksStep3Body.
  ///
  /// In ar, this message translates to:
  /// **'تابع وصول المزوّد، وبعد الخدمة قيّم التجربة'**
  String get homeHowItWorksStep3Body;

  /// No description provided for @homeSupportTitle.
  ///
  /// In ar, this message translates to:
  /// **'محتاج مساعدة؟'**
  String get homeSupportTitle;

  /// No description provided for @homeSupportSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'فريق الدعم جاهز يساعدك في أي وقت'**
  String get homeSupportSubtitle;

  /// No description provided for @currentLocationLabel.
  ///
  /// In ar, this message translates to:
  /// **'موقعك الحالي'**
  String get currentLocationLabel;

  /// No description provided for @faultLocationOnMap.
  ///
  /// In ar, this message translates to:
  /// **'موقع العطل موضّح على الخريطة'**
  String get faultLocationOnMap;

  /// No description provided for @providersMapTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزوّدون حولك'**
  String get providersMapTitle;

  /// No description provided for @providersMapCount.
  ///
  /// In ar, this message translates to:
  /// **'متاح الآن: {count} مزوّد'**
  String providersMapCount(int count);

  /// No description provided for @providersMapEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّدون متاحون حاليًا — جرّب تحديث الخريطة بعد قليل'**
  String get providersMapEmpty;

  /// No description provided for @providersMapLocationFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد موقعك. فعّل خدمة الموقع ثم أعد المحاولة.'**
  String get providersMapLocationFailed;

  /// No description provided for @providersMapLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل المزوّدين على الخريطة.'**
  String get providersMapLoadFailed;

  /// No description provided for @providersMapRefresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get providersMapRefresh;

  /// No description provided for @providersMapRecenter.
  ///
  /// In ar, this message translates to:
  /// **'العودة لموقعي'**
  String get providersMapRecenter;

  /// No description provided for @providersMapViewProfile.
  ///
  /// In ar, this message translates to:
  /// **'عرض التفاصيل'**
  String get providersMapViewProfile;

  /// No description provided for @providersMapDirections.
  ///
  /// In ar, this message translates to:
  /// **'الاتجاهات'**
  String get providersMapDirections;

  /// No description provided for @providersMapFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get providersMapFilterAll;

  /// No description provided for @providersMapListView.
  ///
  /// In ar, this message translates to:
  /// **'قائمة'**
  String get providersMapListView;

  /// No description provided for @providersMapMapView.
  ///
  /// In ar, this message translates to:
  /// **'خريطة'**
  String get providersMapMapView;

  /// No description provided for @providersMapZoomIn.
  ///
  /// In ar, this message translates to:
  /// **'تكبير'**
  String get providersMapZoomIn;

  /// No description provided for @providersMapZoomOut.
  ///
  /// In ar, this message translates to:
  /// **'تصغير'**
  String get providersMapZoomOut;

  /// No description provided for @providersMapSelfWorkshop.
  ///
  /// In ar, this message translates to:
  /// **'ورشتك'**
  String get providersMapSelfWorkshop;

  /// No description provided for @providerMapSettingsTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الخريطة'**
  String get providerMapSettingsTooltip;

  /// No description provided for @providerMapSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الخريطة'**
  String get providerMapSettingsTitle;

  /// No description provided for @providerMapSettingsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات هنا على جهازك فقط، والعميل لسه شايف الشكل الأساسي. بروز إضافي وأنيميشن على الخريطة جاي ضمن باقة الظهور المدفوعة.'**
  String get providerMapSettingsSubtitle;

  /// No description provided for @providerMapVisibilityTitle.
  ///
  /// In ar, this message translates to:
  /// **'نسبة ظهورك'**
  String get providerMapVisibilityTitle;

  /// No description provided for @providerMapVisibilityHint.
  ///
  /// In ar, this message translates to:
  /// **'مؤشر مبني على بياناتك الحالية — كل ما كمّلت العناصر دي، زاد ظهورك للعملاء.'**
  String get providerMapVisibilityHint;

  /// No description provided for @providerMapVisibilityFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حساب نسبة الظهور'**
  String get providerMapVisibilityFailed;

  /// No description provided for @providerMapFactorOnline.
  ///
  /// In ar, this message translates to:
  /// **'حسابك متاح الآن'**
  String get providerMapFactorOnline;

  /// No description provided for @providerMapFactorWorkplace.
  ///
  /// In ar, this message translates to:
  /// **'موقع الورشة محدد'**
  String get providerMapFactorWorkplace;

  /// No description provided for @providerMapFactorAvatar.
  ///
  /// In ar, this message translates to:
  /// **'صورة شخصية'**
  String get providerMapFactorAvatar;

  /// No description provided for @providerMapFactorServices.
  ///
  /// In ar, this message translates to:
  /// **'تخصصات مسجّلة'**
  String get providerMapFactorServices;

  /// No description provided for @providerMapFactorRatings.
  ///
  /// In ar, this message translates to:
  /// **'تقييمات من العملاء'**
  String get providerMapFactorRatings;

  /// No description provided for @providerMapProminenceTitle.
  ///
  /// In ar, this message translates to:
  /// **'بروز علامتك'**
  String get providerMapProminenceTitle;

  /// No description provided for @providerMapProminenceHint.
  ///
  /// In ar, this message translates to:
  /// **'شكل علامتك على شاشتك — العميل مش شايف التعديل ده دلوقتي.'**
  String get providerMapProminenceHint;

  /// No description provided for @providerMapProminenceCalm.
  ///
  /// In ar, this message translates to:
  /// **'هادئ'**
  String get providerMapProminenceCalm;

  /// No description provided for @providerMapProminenceBalanced.
  ///
  /// In ar, this message translates to:
  /// **'متوازن'**
  String get providerMapProminenceBalanced;

  /// No description provided for @providerMapProminenceBold.
  ///
  /// In ar, this message translates to:
  /// **'بارز'**
  String get providerMapProminenceBold;

  /// No description provided for @providerMapPreviewNote.
  ///
  /// In ar, this message translates to:
  /// **'معاينة على جهازك فقط'**
  String get providerMapPreviewNote;

  /// No description provided for @providerMapSettingsDone.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get providerMapSettingsDone;

  /// No description provided for @mapLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل بيانات الخريطة: {error}'**
  String mapLoadFailed(String error);

  /// No description provided for @mapTilesUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل الخريطة'**
  String get mapTilesUnavailable;

  /// No description provided for @noMapAppsAvailable.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تطبيقات خرائط متاحة على جهازك'**
  String get noMapAppsAvailable;

  /// No description provided for @navigateToCustomerTitle.
  ///
  /// In ar, this message translates to:
  /// **'العميل وافق على السعر — توجّه إليه الآن'**
  String get navigateToCustomerTitle;

  /// No description provided for @navigateToCustomerAction.
  ///
  /// In ar, this message translates to:
  /// **'التوجّه إلى العميل'**
  String get navigateToCustomerAction;

  /// No description provided for @enableLocationService.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تفعيل خدمة الموقع (GPS) من إعدادات جهازك'**
  String get enableLocationService;

  /// No description provided for @locationPermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض إذن الوصول للموقع'**
  String get locationPermissionDenied;

  /// No description provided for @locationPermissionDeniedForever.
  ///
  /// In ar, this message translates to:
  /// **'إذن الموقع مرفوض بشكل دائم، يرجى تفعيله من إعدادات التطبيق'**
  String get locationPermissionDeniedForever;

  /// No description provided for @locationDetectFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد الموقع الحالي'**
  String get locationDetectFailed;

  /// No description provided for @accessMapTitle.
  ///
  /// In ar, this message translates to:
  /// **'خريطة الوصول'**
  String get accessMapTitle;

  /// No description provided for @customerLocationLabel.
  ///
  /// In ar, this message translates to:
  /// **'موقع العميل'**
  String get customerLocationLabel;

  /// No description provided for @yourLocationLabel.
  ///
  /// In ar, this message translates to:
  /// **'موقعك'**
  String get yourLocationLabel;

  /// No description provided for @approxDistanceToCustomer.
  ///
  /// In ar, this message translates to:
  /// **'المسافة التقريبية عن العميل: {distance}'**
  String approxDistanceToCustomer(String distance);

  /// No description provided for @approxDistance.
  ///
  /// In ar, this message translates to:
  /// **'المسافة التقريبية: {distance}'**
  String approxDistance(String distance);

  /// No description provided for @openRouteInMaps.
  ///
  /// In ar, this message translates to:
  /// **'فتح مسار في الخرائط'**
  String get openRouteInMaps;

  /// No description provided for @locateCurrentPositionTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تحديد موقعي الحالي'**
  String get locateCurrentPositionTooltip;

  /// No description provided for @orderStatusCompleted.
  ///
  /// In ar, this message translates to:
  /// **'مكتمل'**
  String get orderStatusCompleted;

  /// No description provided for @orderStatusAwaitingCompletion.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد الإغلاق'**
  String get orderStatusAwaitingCompletion;

  /// No description provided for @orderAwaitingCompletionSub.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد أتمّ الخدمة — الطلب بيتقفل بعد تأكيد الإغلاق.'**
  String get orderAwaitingCompletionSub;

  /// No description provided for @rpcErrorOrderClosureRequired.
  ///
  /// In ar, this message translates to:
  /// **'عندك طلب معلّق من المزوّد ولازم تأكّد إغلاقه قبل ما تطلب خدمة جديدة.'**
  String get rpcErrorOrderClosureRequired;

  /// No description provided for @rpcErrorOrderNotAwaiting.
  ///
  /// In ar, this message translates to:
  /// **'هذا الطلب مش في حالة انتظار إغلاق — حدّث الصفحة.'**
  String get rpcErrorOrderNotAwaiting;

  /// No description provided for @rpcErrorComplaintTooEarly.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تقدّم شكوى «تعليق الإغلاق» بعد ساعة من طلب الإغلاق.'**
  String get rpcErrorComplaintTooEarly;

  /// No description provided for @rpcErrorInvalidReportContext.
  ///
  /// In ar, this message translates to:
  /// **'نوع البلاغ غير صالح لهذه الحالة.'**
  String get rpcErrorInvalidReportContext;

  /// No description provided for @rpcErrorNoProvider.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّد مرتبط بهذا الطلب حالياً — حدّث الصفحة وحاول مرة أخرى.'**
  String get rpcErrorNoProvider;

  /// No description provided for @rpcErrorInvalidReportCategory.
  ///
  /// In ar, this message translates to:
  /// **'تصنيف البلاغ غير صحيح. اختر تصنيفاً من القائمة.'**
  String get rpcErrorInvalidReportCategory;

  /// No description provided for @rpcErrorInvalidReportReason.
  ///
  /// In ar, this message translates to:
  /// **'سبب البلاغ غير صحيح. اختر سبباً من القائمة.'**
  String get rpcErrorInvalidReportReason;

  /// No description provided for @rpcErrorReportBodyTooLong.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل البلاغ طويلة جداً. اختصرها وحاول مرة أخرى.'**
  String get rpcErrorReportBodyTooLong;

  /// No description provided for @rpcErrorNoCounterparty.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّد مرتبط بهذا الطلب بعد.'**
  String get rpcErrorNoCounterparty;

  /// No description provided for @rpcErrorTooManyIds.
  ///
  /// In ar, this message translates to:
  /// **'عدد الحسابات المطلوبة كبير جداً.'**
  String get rpcErrorTooManyIds;

  /// No description provided for @rpcErrorInvalidAccuracy.
  ///
  /// In ar, this message translates to:
  /// **'قراءة الموقع غير صالحة — أعد المحاولة بعد لحظات.'**
  String get rpcErrorInvalidAccuracy;

  /// No description provided for @rpcErrorInvalidBody.
  ///
  /// In ar, this message translates to:
  /// **'نص الرسالة غير صالح — راجع طوله وحاول مرة أخرى.'**
  String get rpcErrorInvalidBody;

  /// No description provided for @rpcErrorOrderNotActive.
  ///
  /// In ar, this message translates to:
  /// **'هذا الإجراء متاح فقط أثناء الطلب المؤكد — حدّث الصفحة.'**
  String get rpcErrorOrderNotActive;

  /// No description provided for @rpcErrorProviderNotFound.
  ///
  /// In ar, this message translates to:
  /// **'حساب المزوّد غير موجود. أعد تسجيل الدخول وحاول مرة أخرى.'**
  String get rpcErrorProviderNotFound;

  /// No description provided for @rpcErrorUserNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الحساب غير موجود.'**
  String get rpcErrorUserNotFound;

  /// No description provided for @exactAlarmPromptTitle.
  ///
  /// In ar, this message translates to:
  /// **'خلّي المنبّه يوصل في وقته'**
  String get exactAlarmPromptTitle;

  /// No description provided for @exactAlarmPromptBody.
  ///
  /// In ar, this message translates to:
  /// **'عشان يوصلك منبّه المتابعة لو المزوّد اختفى، محور محتاج صلاحية «المنبهات الدقيقة» من إعدادات أندرويد. هنفتحهم مرة واحدة — فعّلها وارجع للتطبيق.'**
  String get exactAlarmPromptBody;

  /// No description provided for @exactAlarmPromptEnable.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإعدادات'**
  String get exactAlarmPromptEnable;

  /// No description provided for @exactAlarmPromptLater.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get exactAlarmPromptLater;

  /// No description provided for @completionChoiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد أكّد إنه خلّص الخدمة'**
  String get completionChoiceTitle;

  /// No description provided for @completionChoiceBody.
  ///
  /// In ar, this message translates to:
  /// **'الطلب هيتقفل بعد ردّك. أكّد الإغلاق لو الخدمة تمّت، أو بلّغ لو فيه مشكلة — البلاغ يوصل للإدارة بس.'**
  String get completionChoiceBody;

  /// No description provided for @completionChoiceGood.
  ///
  /// In ar, this message translates to:
  /// **'تمّت بشكل مرضي'**
  String get completionChoiceGood;

  /// No description provided for @completionChoiceProblem.
  ///
  /// In ar, this message translates to:
  /// **'عندي مشكلة'**
  String get completionChoiceProblem;

  /// No description provided for @completionConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد إن الخدمة تمّت؟'**
  String get completionConfirmTitle;

  /// No description provided for @completionConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'هيتقفل الطلب بعد تأكيدك ومش هينفع ترجع عن الإغلاق.'**
  String get completionConfirmBody;

  /// No description provided for @completionConfirmLabel.
  ///
  /// In ar, this message translates to:
  /// **'نعم، تمّت الخدمة'**
  String get completionConfirmLabel;

  /// No description provided for @completionClosedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق الطلب بنجاح'**
  String get completionClosedToast;

  /// No description provided for @completionPendingBadge.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار ردّك'**
  String get completionPendingBadge;

  /// No description provided for @completionPendingSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد الإغلاق'**
  String get completionPendingSectionTitle;

  /// No description provided for @completionArchiveTab.
  ///
  /// In ar, this message translates to:
  /// **'الأرشيف'**
  String get completionArchiveTab;

  /// No description provided for @completionArchiveEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش طلبات في الأرشيف'**
  String get completionArchiveEmpty;

  /// No description provided for @closureComplaintTitle.
  ///
  /// In ar, this message translates to:
  /// **'بلّغ عن المشكلة'**
  String get closureComplaintTitle;

  /// No description provided for @closureComplaintSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الطلب هيتقفل بعد إرسال البلاغ، والبلاغ يوصل لإدارة محور فقط — المزوّد مش هيعرف بيه غير لما الإدارة تتأكد.'**
  String get closureComplaintSubtitle;

  /// No description provided for @closureComplaintSubmit.
  ///
  /// In ar, this message translates to:
  /// **'إرسال البلاغ وإغلاق الطلب'**
  String get closureComplaintSubmit;

  /// No description provided for @closureComplaintReceivedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إغلاق الطلب'**
  String get closureComplaintReceivedTitle;

  /// No description provided for @closureComplaintReceivedBody.
  ///
  /// In ar, this message translates to:
  /// **'وصلنا بلاغك وهيتُراجع بهدوء. شكراً إنك ساعدتنا نحافظ على جودة محور.'**
  String get closureComplaintReceivedBody;

  /// No description provided for @orderClosureRequiredTitle.
  ///
  /// In ar, this message translates to:
  /// **'فيه طلب لسه معلّق'**
  String get orderClosureRequiredTitle;

  /// No description provided for @orderClosureRequiredBody.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد أتمّ خدمة طلب سابق ومستني تأكيدك للإغلاق. مش هتقدر تطلب خدمة جديدة (ولا نجدة) قبل ما تقفله.'**
  String get orderClosureRequiredBody;

  /// No description provided for @orderClosureRequiredOpen.
  ///
  /// In ar, this message translates to:
  /// **'افتح الطلب المعلّق'**
  String get orderClosureRequiredOpen;

  /// No description provided for @providerCompleteSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'أتممت الخدمة؟'**
  String get providerCompleteSheetTitle;

  /// No description provided for @providerCompleteSheetBody.
  ///
  /// In ar, this message translates to:
  /// **'هيتبعت للعميل طلب تأكيد الإغلاق. الطلب بيتقفل بردّه — تابعه لحد ما يأكّد، والعملية بتتحسبلك بعد الإغلاق.'**
  String get providerCompleteSheetBody;

  /// No description provided for @providerCompleteSheetConfirm.
  ///
  /// In ar, this message translates to:
  /// **'أتممت — اطلب تأكيد العميل'**
  String get providerCompleteSheetConfirm;

  /// No description provided for @providerCompleteSheetReport.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن مشكلة في العميل'**
  String get providerCompleteSheetReport;

  /// No description provided for @providerCompletionRequestedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إبلاغ العميل — الطلب بانتظار تأكيده للإغلاق'**
  String get providerCompletionRequestedToast;

  /// No description provided for @providerAwaitingClosureTitle.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد العميل'**
  String get providerAwaitingClosureTitle;

  /// No description provided for @providerAwaitingClosureBody.
  ///
  /// In ar, this message translates to:
  /// **'الإغلاق في إيد العميل — تابعه عشان العملية تتحسبلك. لو ماردّش بعد ساعة تقدر تقدّم شكوى والإدارة بتتصرف.'**
  String get providerAwaitingClosureBody;

  /// No description provided for @activityAwaitingClosure.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد الإغلاق'**
  String get activityAwaitingClosure;

  /// No description provided for @activityCompletionRequested.
  ///
  /// In ar, this message translates to:
  /// **'أتمّ المزوّد الخدمة وطلب تأكيد الإغلاق'**
  String get activityCompletionRequested;

  /// No description provided for @waitingOwnerClosure.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد أتمّ الخدمة — محتاج تأكيدك'**
  String get waitingOwnerClosure;

  /// No description provided for @waitingOwnerClosureHint.
  ///
  /// In ar, this message translates to:
  /// **'أكّد الإغلاق أو بلّغ عن مشكلة من شاشة الطلب'**
  String get waitingOwnerClosureHint;

  /// No description provided for @providerStallComplaint.
  ///
  /// In ar, this message translates to:
  /// **'العميل مش بيرد — قدّم شكوى'**
  String get providerStallComplaint;

  /// No description provided for @noRatingsYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تقييمات بعد'**
  String get noRatingsYet;

  /// No description provided for @ratingSummary.
  ///
  /// In ar, this message translates to:
  /// **'{avg}م ({count} تقييم)'**
  String ratingSummary(String avg, int count);

  /// No description provided for @supportScopeEmergency.
  ///
  /// In ar, this message translates to:
  /// **'طوارئ الطريق'**
  String get supportScopeEmergency;

  /// No description provided for @supportScopeOnSite.
  ///
  /// In ar, this message translates to:
  /// **'في الورشة'**
  String get supportScopeOnSite;

  /// No description provided for @supportScopeBoth.
  ///
  /// In ar, this message translates to:
  /// **'كلاهما'**
  String get supportScopeBoth;

  /// No description provided for @supportScopeBothDetailed.
  ///
  /// In ar, this message translates to:
  /// **'بداخل الورشة وعلى الطريق'**
  String get supportScopeBothDetailed;

  /// No description provided for @providerServiceModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'طبيعة عملك'**
  String get providerServiceModeTitle;

  /// No description provided for @providerServiceModeBody.
  ///
  /// In ar, this message translates to:
  /// **'طوارئ فقط يعني إنك بتتنقل للعميل وما عندك ورشة ثابتة. ورشة يعني إن العميل بييجي لك. حدد بصراحة عشان العميل يلاقيك صح.'**
  String get providerServiceModeBody;

  /// No description provided for @providerServiceModeEmergency.
  ///
  /// In ar, this message translates to:
  /// **'طوارئ فقط'**
  String get providerServiceModeEmergency;

  /// No description provided for @providerServiceModeOnSite.
  ///
  /// In ar, this message translates to:
  /// **'ورشة فقط'**
  String get providerServiceModeOnSite;

  /// No description provided for @providerServiceModeBoth.
  ///
  /// In ar, this message translates to:
  /// **'ورشة وطوارئ'**
  String get providerServiceModeBoth;

  /// No description provided for @providerWorkplaceTitle.
  ///
  /// In ar, this message translates to:
  /// **'موقع الورشة'**
  String get providerWorkplaceTitle;

  /// No description provided for @providerWorkplaceBody.
  ///
  /// In ar, this message translates to:
  /// **'ده المكان اللي هيظهر على خريطة الخدمات، والعميل هيتوجه له.'**
  String get providerWorkplaceBody;

  /// No description provided for @providerWorkplaceRequired.
  ///
  /// In ar, this message translates to:
  /// **'حدد موقع ورشتك على الخريطة أولًا (مطلوب لو بتقدم خدمة من الورشة).'**
  String get providerWorkplaceRequired;

  /// No description provided for @providerWorkplacePick.
  ///
  /// In ar, this message translates to:
  /// **'حدد موقع الورشة على الخريطة'**
  String get providerWorkplacePick;

  /// No description provided for @providerWorkplaceConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد موقع الورشة'**
  String get providerWorkplaceConfirm;

  /// No description provided for @providerWorkplaceChange.
  ///
  /// In ar, this message translates to:
  /// **'تغيير موقع الورشة'**
  String get providerWorkplaceChange;

  /// No description provided for @providerWorkplaceSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ موقع الورشة.'**
  String get providerWorkplaceSaved;

  /// No description provided for @providerWorkplaceMissingTitle.
  ///
  /// In ar, this message translates to:
  /// **'موقع ورشتك غير محدد'**
  String get providerWorkplaceMissingTitle;

  /// No description provided for @providerWorkplaceMissingBody.
  ///
  /// In ar, this message translates to:
  /// **'عميل خريطة الخدمات مش شايفك لأن موقع ورشتك مش محدد. حدده عشان تظهر على الخريطة.'**
  String get providerWorkplaceMissingBody;

  /// No description provided for @providerWorkplaceMissingCta.
  ///
  /// In ar, this message translates to:
  /// **'حدد موقع ورشتك'**
  String get providerWorkplaceMissingCta;

  /// No description provided for @mapEmergencyProvidersNote.
  ///
  /// In ar, this message translates to:
  /// **'خريطة الخدمات تعرض الورش فقط — مزوّدو الطوارئ يظهرون عند طلب خدمة بالطريق.'**
  String get mapEmergencyProvidersNote;

  /// No description provided for @transactionSummaryTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملخّص المعاملة'**
  String get transactionSummaryTitle;

  /// No description provided for @transactionDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ المعاملة'**
  String get transactionDateLabel;

  /// No description provided for @transactionClosedDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإنهاء'**
  String get transactionClosedDateLabel;

  /// No description provided for @transactionProviderLabel.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد'**
  String get transactionProviderLabel;

  /// No description provided for @transactionPathTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسار المعاملة'**
  String get transactionPathTitle;

  /// No description provided for @transactionSucceeded.
  ///
  /// In ar, this message translates to:
  /// **'تمت المعاملة بنجاح'**
  String get transactionSucceeded;

  /// No description provided for @transactionFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم تُنجز المعاملة'**
  String get transactionFailed;

  /// No description provided for @transactionEventOrderSent.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال الطلب'**
  String get transactionEventOrderSent;

  /// No description provided for @transactionEventProviderReceived.
  ///
  /// In ar, this message translates to:
  /// **'استلم المزوّد الطلب'**
  String get transactionEventProviderReceived;

  /// No description provided for @transactionEventOfferWithPrice.
  ///
  /// In ar, this message translates to:
  /// **'قدّم المزوّد عرض السعر ({price} {currency})'**
  String transactionEventOfferWithPrice(String price, String currency);

  /// No description provided for @transactionEventOfferConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد العرض'**
  String get transactionEventOfferConfirmed;

  /// No description provided for @transactionEventPriceChangeRequested.
  ///
  /// In ar, this message translates to:
  /// **'طلب المزوّد تعديل السعر بعد الكشف ({oldPrice} ← {newPrice} {currency})'**
  String transactionEventPriceChangeRequested(
    String oldPrice,
    String newPrice,
    String currency,
  );

  /// No description provided for @transactionEventPriceChangeAwaitingOwner.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار الرد على السعر الجديد'**
  String get transactionEventPriceChangeAwaitingOwner;

  /// No description provided for @transactionEventPriceChangeApproved.
  ///
  /// In ar, this message translates to:
  /// **'تمت الموافقة على السعر الجديد'**
  String get transactionEventPriceChangeApproved;

  /// No description provided for @transactionEventPriceChangeRejected.
  ///
  /// In ar, this message translates to:
  /// **'رُفض السعر الجديد'**
  String get transactionEventPriceChangeRejected;

  /// No description provided for @transactionEventPriceChangeExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة الرد — اعتُبر السعر الجديد مرفوضاً'**
  String get transactionEventPriceChangeExpired;

  /// No description provided for @transactionEventPriceChangeAwaitingProvider.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار قرار المزوّد: الإكمال بالسعر الأصلي أو الانسحاب'**
  String get transactionEventPriceChangeAwaitingProvider;

  /// No description provided for @transactionEventPriceChangeContinued.
  ///
  /// In ar, this message translates to:
  /// **'قرّر المزوّد الإكمال بالسعر الأصلي ({price} {currency})'**
  String transactionEventPriceChangeContinued(String price, String currency);

  /// No description provided for @transactionEventPriceChangeWithdrawn.
  ///
  /// In ar, this message translates to:
  /// **'انسحب المزوّد بعد رفض السعر الجديد'**
  String get transactionEventPriceChangeWithdrawn;

  /// No description provided for @transactionEventCompleted.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام المعاملة'**
  String get transactionEventCompleted;

  /// No description provided for @transactionEventRejectedByProvider.
  ///
  /// In ar, this message translates to:
  /// **'رفض المزوّد المعاملة'**
  String get transactionEventRejectedByProvider;

  /// No description provided for @transactionEventRejectedByOwner.
  ///
  /// In ar, this message translates to:
  /// **'رفض العميل عرض السعر'**
  String get transactionEventRejectedByOwner;

  /// No description provided for @transactionEventCancelledTimeout.
  ///
  /// In ar, this message translates to:
  /// **'أُلغي الطلب (انتهت مهلة الاستجابة)'**
  String get transactionEventCancelledTimeout;

  /// No description provided for @transactionFailureProvider.
  ///
  /// In ar, this message translates to:
  /// **'رفض من جهة المزوّد'**
  String get transactionFailureProvider;

  /// No description provided for @transactionFailureProviderWithdrawn.
  ///
  /// In ar, this message translates to:
  /// **'انسحاب المزوّد بعد رفض السعر الجديد'**
  String get transactionFailureProviderWithdrawn;

  /// No description provided for @transactionFailureOwner.
  ///
  /// In ar, this message translates to:
  /// **'رفض من جهة العميل'**
  String get transactionFailureOwner;

  /// No description provided for @transactionFailureAutoCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء تلقائي (انتهت مهلة الاستجابة)'**
  String get transactionFailureAutoCancel;

  /// No description provided for @orderTimelineTitle.
  ///
  /// In ar, this message translates to:
  /// **'تتبّع الطلب'**
  String get orderTimelineTitle;

  /// No description provided for @apply.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق'**
  String get apply;

  /// No description provided for @orderHistoryLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل السجل: {error}'**
  String orderHistoryLoadFailed(String error);

  /// No description provided for @selectTransactionDate.
  ///
  /// In ar, this message translates to:
  /// **'اختر تاريخ المعاملة'**
  String get selectTransactionDate;

  /// No description provided for @filterByDateAllDays.
  ///
  /// In ar, this message translates to:
  /// **'فلترة بحث بالتاريخ: كل الأيام'**
  String get filterByDateAllDays;

  /// No description provided for @ratingExperienceTitle.
  ///
  /// In ar, this message translates to:
  /// **'قيّم تجربتك مع المزوّد'**
  String get ratingExperienceTitle;

  /// No description provided for @ratingQualityPrompt.
  ///
  /// In ar, this message translates to:
  /// **'كيف كانت جودة الخدمة؟'**
  String get ratingQualityPrompt;

  /// No description provided for @ratingProviderPrompt.
  ///
  /// In ar, this message translates to:
  /// **'كيف كانت خدمة «{name}»؟'**
  String ratingProviderPrompt(String name);

  /// No description provided for @rateLater.
  ///
  /// In ar, this message translates to:
  /// **'التقييم لاحقاً'**
  String get rateLater;

  /// No description provided for @rpcErrorOrderNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الطلب غير موجود أو تم حذفه.'**
  String get rpcErrorOrderNotFound;

  /// No description provided for @rpcErrorNotOwner.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية للقيام بهذا الإجراء على هذا الطلب.'**
  String get rpcErrorNotOwner;

  /// No description provided for @rpcErrorOrderNotPending.
  ///
  /// In ar, this message translates to:
  /// **'لم يعد الطلب متاحاً، ربما تمت معالجته أو إلغاؤه.'**
  String get rpcErrorOrderNotPending;

  /// No description provided for @rpcErrorNotAssigned.
  ///
  /// In ar, this message translates to:
  /// **'الطلب لم يُسنَد لأي مزوّد بعد.'**
  String get rpcErrorNotAssigned;

  /// No description provided for @rpcErrorNotProvider.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك صلاحية للتعامل مع هذا الطلب.'**
  String get rpcErrorNotProvider;

  /// No description provided for @rpcErrorInvalidPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر المُدخل غير صالح، تأكد من إدخال مبلغ صحيح أكبر من صفر.'**
  String get rpcErrorInvalidPrice;

  /// No description provided for @rpcErrorNotPricedOrNotOwner.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد عرض سعر سارٍ لهذا الطلب، أو أنك لست صاحب الطلب.'**
  String get rpcErrorNotPricedOrNotOwner;

  /// No description provided for @rpcErrorNotConfirmedOrNotProvider.
  ///
  /// In ar, this message translates to:
  /// **'الطلب غير مؤكد، أو أنك لست المزوّد المسند للمهمة.'**
  String get rpcErrorNotConfirmedOrNotProvider;

  /// No description provided for @rpcErrorInvalidRating.
  ///
  /// In ar, this message translates to:
  /// **'قيمة التقييم غير صالحة (يجب أن تكون بين 1 و5).'**
  String get rpcErrorInvalidRating;

  /// No description provided for @rpcErrorOrderNotCompleted.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تقييم الطلب قبل اكتماله.'**
  String get rpcErrorOrderNotCompleted;

  /// No description provided for @rpcErrorAlreadyRated.
  ///
  /// In ar, this message translates to:
  /// **'تم تقييم هذا الطلب من قبل.'**
  String get rpcErrorAlreadyRated;

  /// No description provided for @rpcErrorOrderNotFoundOrForbidden.
  ///
  /// In ar, this message translates to:
  /// **'الطلب غير موجود، أو ليس لك صلاحية للوصول إليه.'**
  String get rpcErrorOrderNotFoundOrForbidden;

  /// No description provided for @rpcErrorOwnerNationalIdMissing.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب إضافة رقم قومي صحيح لإتمام الطلب. يرجى تحديث بياناتك الشخصية.'**
  String get rpcErrorOwnerNationalIdMissing;

  /// No description provided for @rpcErrorOwnerNationalIdInvalid.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي المسجّل في حسابك غير صحيح. يرجى تحديثه من البيانات الشخصية.'**
  String get rpcErrorOwnerNationalIdInvalid;

  /// No description provided for @rpcErrorDuplicatePendingOrder.
  ///
  /// In ar, this message translates to:
  /// **'لديك طلب قيد الانتظار بالفعل. يمكنك إلغاؤه أو انتظاره قبل إنشاء طلب جديد.'**
  String get rpcErrorDuplicatePendingOrder;

  /// No description provided for @rpcErrorProviderUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'لم يعد هذا المزوّد متاحاً لاستقبال الطلب. جرّب مزوّداً آخر.'**
  String get rpcErrorProviderUnavailable;

  /// No description provided for @rpcErrorProviderBusy.
  ///
  /// In ar, this message translates to:
  /// **'هذا المزوّد مشغول بطلب آخر الآن. جرّب مزوّداً آخر أو انتظره حتى ينهي طلبه الحالي.'**
  String get rpcErrorProviderBusy;

  /// No description provided for @rpcErrorOrderTaken.
  ///
  /// In ar, this message translates to:
  /// **'سبقك أحد سواقي المؤسسة إلى هذا الطلب. سيظهر لك طلب جديد قريباً.'**
  String get rpcErrorOrderTaken;

  /// No description provided for @rpcErrorTooManyAttachments.
  ///
  /// In ar, this message translates to:
  /// **'عدد الصور كبير جداً (الحد الأقصى 10 صور).'**
  String get rpcErrorTooManyAttachments;

  /// No description provided for @rpcErrorInvalidAttachmentUrl.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من إحدى الصور المرفقة. يرجى المحاولة مرة أخرى.'**
  String get rpcErrorInvalidAttachmentUrl;

  /// No description provided for @rpcErrorNotAuthenticated.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الجلسة، يرجى تسجيل الدخول من جديد.'**
  String get rpcErrorNotAuthenticated;

  /// No description provided for @rpcErrorPhoneNotVerified.
  ///
  /// In ar, this message translates to:
  /// **'يجب تأكيد رقم هاتفك أولًا لإتمام هذا الإجراء.'**
  String get rpcErrorPhoneNotVerified;

  /// No description provided for @rpcErrorPhoneChangeRequiresOtp.
  ///
  /// In ar, this message translates to:
  /// **'لتغيير رقم الهاتف يجب التحقق منه برمز SMS. استخدم زر تغيير الرقم.'**
  String get rpcErrorPhoneChangeRequiresOtp;

  /// No description provided for @rpcErrorGeneric.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ في الاتصال، حاول مرة أخرى.'**
  String get rpcErrorGeneric;

  /// No description provided for @otpErrorExpired.
  ///
  /// In ar, this message translates to:
  /// **'الرمز غير صحيح أو منتهي الصلاحية. حاول مرة أخرى.'**
  String get otpErrorExpired;

  /// No description provided for @otpErrorRateLimited.
  ///
  /// In ar, this message translates to:
  /// **'تم تجاوز عدد المحاولات. يرجى الانتظار قليلاً ثم إعادة المحاولة.'**
  String get otpErrorRateLimited;

  /// No description provided for @otpErrorSendFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال الرمز. حاول مرة أخرى لاحقاً.'**
  String get otpErrorSendFailed;

  /// No description provided for @otpErrorPhoneExists.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مسجّل بالفعل في حساب آخر.'**
  String get otpErrorPhoneExists;

  /// No description provided for @otpErrorPhoneNotConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم تأكيد رقم الهاتف بعد. حاول إدخال الرمز مرة أخرى.'**
  String get otpErrorPhoneNotConfirmed;

  /// No description provided for @otpErrorReauth.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تسجيل الدخول مرة أخرى للمتابعة.'**
  String get otpErrorReauth;

  /// No description provided for @otpErrorUserNotFound.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال رمز التحقق. تأكد من صحة رقم الهاتف ثم أعد المحاولة.'**
  String get otpErrorUserNotFound;

  /// No description provided for @otpErrorGeneric.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ ما. تحقق من اتصالك وحاول مرة أخرى.'**
  String get otpErrorGeneric;

  /// No description provided for @recoveryNeutralError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال رمز التحقق. تأكد من صحة رقم الهاتف ثم أعد المحاولة.'**
  String get recoveryNeutralError;

  /// No description provided for @changePhoneThrottleError.
  ///
  /// In ar, this message translates to:
  /// **'تم تجاوز عدد المحاولات. حاول مرة أخرى لاحقاً.'**
  String get changePhoneThrottleError;

  /// No description provided for @changePhoneLookupFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من رقم الهاتف. حاول مرة أخرى.'**
  String get changePhoneLookupFailed;

  /// No description provided for @signupGenericError.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء إنشاء الحساب، حاول مرة أخرى'**
  String get signupGenericError;

  /// No description provided for @signupMissingWorkshopName.
  ///
  /// In ar, this message translates to:
  /// **'من فضلك أدخل اسم الورشة'**
  String get signupMissingWorkshopName;

  /// No description provided for @signupMissingNationalId.
  ///
  /// In ar, this message translates to:
  /// **'من فضلك أدخل الرقم القومي'**
  String get signupMissingNationalId;

  /// No description provided for @signupMissingAddress.
  ///
  /// In ar, this message translates to:
  /// **'من فضلك أدخل العنوان'**
  String get signupMissingAddress;

  /// No description provided for @signupMissingLocation.
  ///
  /// In ar, this message translates to:
  /// **'من فضلك حدد موقعك على الخريطة'**
  String get signupMissingLocation;

  /// No description provided for @signupMissingSpecialization.
  ///
  /// In ar, this message translates to:
  /// **'من فضلك اختر تخصص واحد على الأقل'**
  String get signupMissingSpecialization;

  /// No description provided for @signupInvalidRole.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ في نوع الحساب، حاول التسجيل مرة أخرى'**
  String get signupInvalidRole;

  /// No description provided for @signupDuplicatePhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مسجّل بالفعل'**
  String get signupDuplicatePhone;

  /// No description provided for @signupDuplicateNationalId.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي مسجّل بالفعل'**
  String get signupDuplicateNationalId;

  /// No description provided for @signupUniqueViolation.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف أو الرقم القومي مسجّل بالفعل'**
  String get signupUniqueViolation;

  /// No description provided for @signupChecking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق…'**
  String get signupChecking;

  /// No description provided for @signupPhoneAvailable.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف متاح للتسجيل'**
  String get signupPhoneAvailable;

  /// No description provided for @signupNationalIdAvailable.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي متاح'**
  String get signupNationalIdAvailable;

  /// No description provided for @signupAccountExistsCustomer.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف أو الرقم القومي مسجّل بالفعل في حساب عميل. يرجى تسجيل الدخول من صفحة تسجيل دخول العميل.'**
  String get signupAccountExistsCustomer;

  /// No description provided for @signupAccountExistsProvider.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف أو الرقم القومي مسجّل بالفعل في حساب مزوّد. يرجى تسجيل الدخول من صفحة تسجيل دخول المزوّد.'**
  String get signupAccountExistsProvider;

  /// No description provided for @signupAccountExistsUnknown.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف أو الرقم القومي مسجّل بالفعل في حساب آخر. يرجى تسجيل الدخول بالحساب الموجود.'**
  String get signupAccountExistsUnknown;

  /// No description provided for @roleMismatchProvider.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحساب مسجّل كمزوّد. يرجى تسجيل الدخول من صفحة تسجيل دخول المزوّد.'**
  String get roleMismatchProvider;

  /// No description provided for @roleMismatchCustomer.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحساب مسجّل كعميل. يرجى تسجيل الدخول من صفحة تسجيل دخول العميل.'**
  String get roleMismatchCustomer;

  /// No description provided for @roleUnresolved.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد نوع الحساب بعد تسجيل الدخول. يرجى المحاولة مرة أخرى.'**
  String get roleUnresolved;

  /// No description provided for @signOutSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الخروج'**
  String get signOutSuccess;

  /// No description provided for @confirmAction.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get confirmAction;

  /// No description provided for @cancelAction.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get cancelAction;

  /// No description provided for @errorTitle.
  ///
  /// In ar, this message translates to:
  /// **'خطأ'**
  String get errorTitle;

  /// No description provided for @okButton.
  ///
  /// In ar, this message translates to:
  /// **'حسناً'**
  String get okButton;

  /// No description provided for @errPhoneDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مسجل بالفعل في حساب آخر. يرجى استخدام رقم هاتف مختلف أو تسجيل الدخول بالحساب الموجود.'**
  String get errPhoneDuplicate;

  /// No description provided for @errNationalIdDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'الرقم القومي مسجل بالفعل في حساب آخر. إذا كنت تملك حساباً سابقاً، يرجى تسجيل الدخول إليه.'**
  String get errNationalIdDuplicate;

  /// No description provided for @errEmailDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني مسجل بالفعل في حساب آخر. يرجى تسجيل الدخول بالحساب الموجود أو استخدام بريد إلكتروني مختلف.'**
  String get errEmailDuplicate;

  /// No description provided for @errInvalidCredentials.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف أو كلمة المرور غير صحيحة. يرجى التحقق من البيانات والمحاولة مرة أخرى.'**
  String get errInvalidCredentials;

  /// No description provided for @errUserBanned.
  ///
  /// In ar, this message translates to:
  /// **'تم حظرك من استخدام تطبيق محور. إذا كنت تعتقد أن هذا خطأ، يرجى التواصل مع الدعم الفني.'**
  String get errUserBanned;

  /// No description provided for @errEmailNotConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم تأكيد البريد الإلكتروني بعد. يرجى التحقق من بريدك الإلكتروني والضغط على رابط التأكيد.'**
  String get errEmailNotConfirmed;

  /// No description provided for @errTooManyRequests.
  ///
  /// In ar, this message translates to:
  /// **'لقد تجاوزت عدد المحاولات المسموح. يرجى الانتظار قليلاً ثم المحاولة مرة أخرى.'**
  String get errTooManyRequests;

  /// No description provided for @errUserNotFound.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد حساب مرتبط بهذا الرقم. يرجى التسجيل أولاً.'**
  String get errUserNotFound;

  /// No description provided for @errInvalidPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور غير صحيحة. يرجى المحاولة مرة أخرى.'**
  String get errInvalidPassword;

  /// No description provided for @authErrorUnexpected.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع، حاول مرة أخرى.'**
  String get authErrorUnexpected;

  /// No description provided for @authErrorNoAccount.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد حساب مرتبط بهذا الرقم'**
  String get authErrorNoAccount;

  /// No description provided for @authErrorNetwork.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت، تحقق من اتصالك وحاول مجددًا'**
  String get authErrorNetwork;

  /// No description provided for @authErrorTooManyLookups.
  ///
  /// In ar, this message translates to:
  /// **'محاولات دخول كثيرة على نفس الرقم خلال ساعة. استنى شوية وجرب تاني.'**
  String get authErrorTooManyLookups;

  /// No description provided for @authErrorSignOut.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء تسجيل الخروج'**
  String get authErrorSignOut;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'استعادة كلمة المرور'**
  String get resetPasswordTitle;

  /// No description provided for @forgotPhoneEntrySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم الهاتف المرتبط بحسابك وسنرسل إليه رمز تحقق'**
  String get forgotPhoneEntrySubtitle;

  /// No description provided for @enterValidEgyptianPhone.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم هاتف مصري صحيح'**
  String get enterValidEgyptianPhone;

  /// No description provided for @phoneAlreadyRegistered.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مسجل بالفعل لدى مستخدم آخر'**
  String get phoneAlreadyRegistered;

  /// No description provided for @changePhoneSameNumber.
  ///
  /// In ar, this message translates to:
  /// **'هذا هو رقمك الحالي بالفعل. أدخل رقمًا مختلفًا.'**
  String get changePhoneSameNumber;

  /// No description provided for @rejectOfferConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفض عرض السعر؟'**
  String get rejectOfferConfirmTitle;

  /// No description provided for @rejectOfferConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم رفض عرض المزوّد وإنهاء هذا الطلب.'**
  String get rejectOfferConfirmBody;

  /// No description provided for @rejectOfferConfirmLabel.
  ///
  /// In ar, this message translates to:
  /// **'نعم، رفض العرض'**
  String get rejectOfferConfirmLabel;

  /// No description provided for @rejectOfferShort.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get rejectOfferShort;

  /// No description provided for @acceptOfferConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد عرض السعر؟'**
  String get acceptOfferConfirmTitle;

  /// No description provided for @acceptOfferConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'بالموافقة يصبح العرض ملزماً للطرفين، ولا يمكن التراجع عن الطلب من التطبيق. إن تغيّر رأيك كلّم المزوّد مباشرة.'**
  String get acceptOfferConfirmBody;

  /// No description provided for @ownerAckOfferButton.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على ما ذكره المزوّد'**
  String get ownerAckOfferButton;

  /// No description provided for @ownerAckOfferDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل موافقتك على كلام المزوّد'**
  String get ownerAckOfferDone;

  /// No description provided for @acceptOfferConfirmLabel.
  ///
  /// In ar, this message translates to:
  /// **'نعم، أقبل العرض'**
  String get acceptOfferConfirmLabel;

  /// No description provided for @acceptOfferBindingHint.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد العرض — للتراجع كلّم المزوّد مباشرة.'**
  String get acceptOfferBindingHint;

  /// No description provided for @providerNotesLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات المزوّد'**
  String get providerNotesLabel;

  /// No description provided for @providerPhotosLabel.
  ///
  /// In ar, this message translates to:
  /// **'صور أرسلها المزوّد'**
  String get providerPhotosLabel;

  /// No description provided for @providerOfferConsentHint.
  ///
  /// In ar, this message translates to:
  /// **'بالقبول أنت توافق على ملاحظات وصور المزوّد كما أرسلها.'**
  String get providerOfferConsentHint;

  /// No description provided for @providerOfferAckNotes.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد أرسل ملاحظات مكتوبة.'**
  String get providerOfferAckNotes;

  /// No description provided for @providerOfferAckPhotos.
  ///
  /// In ar, this message translates to:
  /// **'أرسل المزوّد صورًا توضيحية مع ردّه.'**
  String get providerOfferAckPhotos;

  /// No description provided for @providerOfferAckLine.
  ///
  /// In ar, this message translates to:
  /// **'بالموافقة أنت توافق على ما أرسله المزوّد من ملاحظات وصور.'**
  String get providerOfferAckLine;

  /// No description provided for @providerLiveDistanceLabel.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد على بُعد'**
  String get providerLiveDistanceLabel;

  /// No description provided for @providerEtaLiveLabel.
  ///
  /// In ar, this message translates to:
  /// **'الوصول المتوقع'**
  String get providerEtaLiveLabel;

  /// No description provided for @providerEtaApproaching.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد قريب جدًا منك'**
  String get providerEtaApproaching;

  /// No description provided for @providerEtaWaiting.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار موقع المزوّد…'**
  String get providerEtaWaiting;

  /// No description provided for @providerEtaStale.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديث موقع المزوّد — تأكّد من تفعيل الموقع عنده.'**
  String get providerEtaStale;

  /// No description provided for @locationGateTitle.
  ///
  /// In ar, this message translates to:
  /// **'فعّل خدمة الموقع للمتابعة'**
  String get locationGateTitle;

  /// No description provided for @locationGateBodyServiceOff.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق محور يحتاج موقعك ليربطك بأقرب مزوّد ويتيح متابعة وصوله إليك. فعّل خدمة الموقع من إعدادات الجهاز ثم عُد.'**
  String get locationGateBodyServiceOff;

  /// No description provided for @locationGateBodyPermission.
  ///
  /// In ar, this message translates to:
  /// **'لمنح التطبيق إذن الوصول لموقعك اضغط «السماح بالموقع»، ثم وافق على طلب النظام.'**
  String get locationGateBodyPermission;

  /// No description provided for @locationGateBodyDeniedForever.
  ///
  /// In ar, this message translates to:
  /// **'إذن الموقع مرفوض لهذا التطبيق. افتح إعدادات التطبيق وفعّل «الموقع» ثم عُد.'**
  String get locationGateBodyDeniedForever;

  /// No description provided for @locationGateAllow.
  ///
  /// In ar, this message translates to:
  /// **'السماح بالموقع'**
  String get locationGateAllow;

  /// No description provided for @locationGateOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح إعدادات الموقع'**
  String get locationGateOpenSettings;

  /// No description provided for @locationGateOpenAppSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح إعدادات التطبيق'**
  String get locationGateOpenAppSettings;

  /// No description provided for @locationGateRetry.
  ///
  /// In ar, this message translates to:
  /// **'تحقّق مرة أخرى'**
  String get locationGateRetry;

  /// No description provided for @locationGateChecking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من الموقع…'**
  String get locationGateChecking;

  /// No description provided for @providerEtaStaleSince.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديث موقع المزوّد منذ {minutes} دقيقة — قد يكون التطبيق مغلقًا عنده.'**
  String providerEtaStaleSince(int minutes);

  /// No description provided for @providerEtaNoSignal.
  ///
  /// In ar, this message translates to:
  /// **'لم يصلنا أي تحديث لموقع المزوّد بعد التأكيد.'**
  String get providerEtaNoSignal;

  /// No description provided for @providerStallCallAction.
  ///
  /// In ar, this message translates to:
  /// **'اتصل بالمزوّد'**
  String get providerStallCallAction;

  /// No description provided for @ownerCancelStalled.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الطلب — المزوّد لا يستجيب'**
  String get ownerCancelStalled;

  /// No description provided for @ownerCancelStalledTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الطلب لعدم استجابة المزوّد؟'**
  String get ownerCancelStalledTitle;

  /// No description provided for @ownerCancelStalledBody.
  ///
  /// In ar, this message translates to:
  /// **'لم يصلنا أي تحديث لموقع المزوّد منذ 15 دقيقة. بإلغاء الطلب يُحرَّر أحد طلبيك النشطين ويُخطَر المزوّد.'**
  String get ownerCancelStalledBody;

  /// No description provided for @providerLocationBannerOff.
  ///
  /// In ar, this message translates to:
  /// **'خدمة الموقع متوقفة — لن تتمكّن من إتمام الطلب قبل تفعيلها.'**
  String get providerLocationBannerOff;

  /// No description provided for @providerLocationBannerStale.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث لموقعك منذ {minutes} دقيقة — لن تتمكّن من إتمام الطلب قبل تحديثه.'**
  String providerLocationBannerStale(int minutes);

  /// No description provided for @providerLocationBannerNoSignal.
  ///
  /// In ar, this message translates to:
  /// **'لم نستلم موقعك بعد — لن تتمكّن من إتمام الطلب قبل إرساله.'**
  String get providerLocationBannerNoSignal;

  /// No description provided for @providerLocationBannerAction.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الموقع'**
  String get providerLocationBannerAction;

  /// No description provided for @rpcErrorProviderNotStalled.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث لموقع المزوّد حديث — لا يمكن الإلغاء بهذا السبب الآن.'**
  String get rpcErrorProviderNotStalled;

  /// No description provided for @rpcErrorOrderNotConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'هذا الطلب لم يعد في حالة مؤكدة — حدّث الصفحة.'**
  String get rpcErrorOrderNotConfirmed;

  /// No description provided for @notificationTitleOrderLocationRequired.
  ///
  /// In ar, this message translates to:
  /// **'طلبك يحتاج موقعك'**
  String get notificationTitleOrderLocationRequired;

  /// No description provided for @notificationBodyOrderLocationRequired.
  ///
  /// In ar, this message translates to:
  /// **'الطلب مؤكد ولم يصلنا موقعك — افتح التطبيق وفعّل خدمة الموقع لإكمال الطلب.'**
  String get notificationBodyOrderLocationRequired;

  /// No description provided for @notificationTitleOrderCancelPending.
  ///
  /// In ar, this message translates to:
  /// **'العميل على وشك إلغاء الطلب'**
  String get notificationTitleOrderCancelPending;

  /// No description provided for @notificationBodyOrderCancelPending.
  ///
  /// In ar, this message translates to:
  /// **'لم يصلنا تحديث لموقعك منذ 15 دقيقة. افتح التطبيق الآن قبل أن يلغي العميل الطلب.'**
  String get notificationBodyOrderCancelPending;

  /// No description provided for @notificationTitleOrderProviderStationary.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد واقف في مكانه'**
  String get notificationTitleOrderProviderStationary;

  /// No description provided for @notificationBodyOrderProviderStationary.
  ///
  /// In ar, this message translates to:
  /// **'موقع المزوّد مش بيتحرك من {minutes} دقيقة. تقدر تتصل بيه تطمن أو تستنى شوية.'**
  String notificationBodyOrderProviderStationary(int minutes);

  /// No description provided for @notificationTitleOrderProviderWandering.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد مش بيقرب منك'**
  String get notificationTitleOrderProviderWandering;

  /// No description provided for @notificationBodyOrderProviderWandering.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد بيتحرك لكنه مش بيقرب من موقعك. تقدر تتصل بيه أو تلغي الطلب وتختار مزوّد تاني.'**
  String get notificationBodyOrderProviderWandering;

  /// No description provided for @notificationTitleOrderStationaryReminder.
  ///
  /// In ar, this message translates to:
  /// **'العميل مستني — لسه واقف في مكانك؟'**
  String get notificationTitleOrderStationaryReminder;

  /// No description provided for @notificationBodyOrderStationaryReminder.
  ///
  /// In ar, this message translates to:
  /// **'موقعك مش بيتحرك من {minutes} دقيقة والطلب لسه شغال. حرّك العربية أو اتصل بالعميل تطمنه.'**
  String notificationBodyOrderStationaryReminder(int minutes);

  /// No description provided for @notificationTitleOrderRouteReminder.
  ///
  /// In ar, this message translates to:
  /// **'تأكد إنك رايح للعميل'**
  String get notificationTitleOrderRouteReminder;

  /// No description provided for @notificationBodyOrderRouteReminder.
  ///
  /// In ar, this message translates to:
  /// **'تحركك مش بيقرّبك من موقع العميل. راجع الاتجاه قبل ما المشوار يطول.'**
  String get notificationBodyOrderRouteReminder;

  /// No description provided for @trackingStateApproaching.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد في طريقه إليك'**
  String get trackingStateApproaching;

  /// No description provided for @trackingStateArrived.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد وصل مكانك — استعد للاستلام'**
  String get trackingStateArrived;

  /// No description provided for @trackingStateStationary.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد واقف من {minutes} دقيقة'**
  String trackingStateStationary(int minutes);

  /// No description provided for @trackingStateWandering.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد بيتحرك لكن مش بيقرب منك'**
  String get trackingStateWandering;

  /// No description provided for @trackingStateProviderApproaching.
  ///
  /// In ar, this message translates to:
  /// **'في طريقك للعميل'**
  String get trackingStateProviderApproaching;

  /// No description provided for @trackingStateProviderStationary.
  ///
  /// In ar, this message translates to:
  /// **'موقعك مش بيتحرك من {minutes} دقيقة — حرّك العربية'**
  String trackingStateProviderStationary(int minutes);

  /// No description provided for @trackingStateProviderWandering.
  ///
  /// In ar, this message translates to:
  /// **'تحركك مش بيقرّبك من العميل — راجع الاتجاه'**
  String get trackingStateProviderWandering;

  /// No description provided for @trackingStateProviderSilent.
  ///
  /// In ar, this message translates to:
  /// **'موقعك مش بيتبعت — افتح التطبيق وفعّل الموقع'**
  String get trackingStateProviderSilent;

  /// No description provided for @orderAlarmTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبك محتاج متابعة'**
  String get orderAlarmTitle;

  /// No description provided for @orderAlarmBody.
  ///
  /// In ar, this message translates to:
  /// **'مفيش تحديث لموقع المزوّد — افتح محور تشوف الوضع وتقرر تكمل أو تلغي.'**
  String get orderAlarmBody;

  /// No description provided for @providerResponseWindowLabel.
  ///
  /// In ar, this message translates to:
  /// **'مهلة رد المزوّد'**
  String get providerResponseWindowLabel;

  /// No description provided for @autoCancelHint.
  ///
  /// In ar, this message translates to:
  /// **'سيُلغى الطلب تلقائياً عند انتهاء المهلة'**
  String get autoCancelHint;

  /// No description provided for @waitingProviderCompletion.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار المزوّد لإتمام الطلب'**
  String get waitingProviderCompletion;

  /// No description provided for @waitingProviderCompletionHint.
  ///
  /// In ar, this message translates to:
  /// **'تتابع موقعه ووصوله من شاشة الطلب'**
  String get waitingProviderCompletionHint;

  /// No description provided for @providerStayOnlineNotice.
  ///
  /// In ar, this message translates to:
  /// **'لازم تفضل متصل والموقع شغال — لو انقطع موقعك 7 دقايق، العميل بيتنبّه، وبعد 15 دقيقة يقدر يلغي الطلب.'**
  String get providerStayOnlineNotice;

  /// No description provided for @providerIosAlwaysLocationHint.
  ///
  /// In ar, this message translates to:
  /// **'على آيفون: من إعدادات الموقع اختار «دائماً» عشان الموقع يفضل شغال والتطبيق في الخلفية.'**
  String get providerIosAlwaysLocationHint;

  /// No description provided for @foregroundLocationTitle.
  ///
  /// In ar, this message translates to:
  /// **'محور — في طلب جاري'**
  String get foregroundLocationTitle;

  /// No description provided for @foregroundLocationBody.
  ///
  /// In ar, this message translates to:
  /// **'بنشارك موقعك مع الطرف الآخر لحد ما الطلب يخلص.'**
  String get foregroundLocationBody;

  /// No description provided for @orderActivityTitle.
  ///
  /// In ar, this message translates to:
  /// **'آخر الأحداث'**
  String get orderActivityTitle;

  /// No description provided for @activitySent.
  ///
  /// In ar, this message translates to:
  /// **'أُرسل الطلب'**
  String get activitySent;

  /// No description provided for @activityNotified.
  ///
  /// In ar, this message translates to:
  /// **'أُرسل التنبيه للمزوّد'**
  String get activityNotified;

  /// No description provided for @activityViewed.
  ///
  /// In ar, this message translates to:
  /// **'اطّلع المزوّد على الطلب'**
  String get activityViewed;

  /// No description provided for @activityPriced.
  ///
  /// In ar, this message translates to:
  /// **'قدّم المزوّد عرض سعر'**
  String get activityPriced;

  /// No description provided for @activityWaiting.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار رد المزوّد'**
  String get activityWaiting;

  /// No description provided for @activityAwaitingDecision.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار قرارك على العرض'**
  String get activityAwaitingDecision;

  /// No description provided for @activityConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد العرض'**
  String get activityConfirmed;

  /// No description provided for @activityCompleted.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام الطلب'**
  String get activityCompleted;

  /// No description provided for @activityRejectedProvider.
  ///
  /// In ar, this message translates to:
  /// **'انسحب المزوّد'**
  String get activityRejectedProvider;

  /// No description provided for @activityRejectedOwner.
  ///
  /// In ar, this message translates to:
  /// **'رفضت العرض'**
  String get activityRejectedOwner;

  /// No description provided for @activityCancelled.
  ///
  /// In ar, this message translates to:
  /// **'أُلغي الطلب'**
  String get activityCancelled;

  /// No description provided for @orderResultCompletedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام الطلب بنجاح'**
  String get orderResultCompletedTitle;

  /// No description provided for @orderResultCompletedBody.
  ///
  /// In ar, this message translates to:
  /// **'شكراً لاستخدامك محور — يمكنك تقييم المزوّد الآن.'**
  String get orderResultCompletedBody;

  /// No description provided for @orderResultProviderWithdrewTitle.
  ///
  /// In ar, this message translates to:
  /// **'انسحب المزوّد من الطلب'**
  String get orderResultProviderWithdrewTitle;

  /// No description provided for @orderResultRejectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفضت عرض السعر'**
  String get orderResultRejectedTitle;

  /// No description provided for @orderResultCancelledTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الطلب'**
  String get orderResultCancelledTitle;

  /// No description provided for @orderResultEndedTitle.
  ///
  /// In ar, this message translates to:
  /// **'انتهى الطلب'**
  String get orderResultEndedTitle;

  /// No description provided for @orderResultEndedBody.
  ///
  /// In ar, this message translates to:
  /// **'انتهت هذه المعاملة — يمكنك طلب مزوّد آخر في أي وقت.'**
  String get orderResultEndedBody;

  /// No description provided for @orderResultClosesIn.
  ///
  /// In ar, this message translates to:
  /// **'تُغلق هذه البطاقة بعد {seconds} ثوانٍ'**
  String orderResultClosesIn(String seconds);

  /// No description provided for @orderResultDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الطلب'**
  String get orderResultDetails;

  /// No description provided for @signupOwnerTitle.
  ///
  /// In ar, this message translates to:
  /// **'حساب مالك سيارة جديد'**
  String get signupOwnerTitle;

  /// No description provided for @signupOwnerSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل بياناتك وسيارتك لتتمكن من طلب خدمات الطوارئ'**
  String get signupOwnerSubtitle;

  /// No description provided for @signupProviderAccountTitle.
  ///
  /// In ar, this message translates to:
  /// **'حساب مقدم خدمة جديد'**
  String get signupProviderAccountTitle;

  /// No description provided for @signupProviderTitle.
  ///
  /// In ar, this message translates to:
  /// **'انضم لشبكة مزودي خدمة محور'**
  String get signupProviderTitle;

  /// No description provided for @signupProviderSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل بيانات ورشتك أو خدماتك لتلقي طلبات طوارئ الطرق في نطاقك المباشر'**
  String get signupProviderSubtitle;

  /// No description provided for @forgotPasswordSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم الهاتف المرتبط بحسابك. سنرسل إليه رمز تحقق عبر رسالة نصية (SMS).'**
  String get forgotPasswordSubtitle;

  /// No description provided for @sendVerificationCode.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رمز التحقق'**
  String get sendVerificationCode;

  /// No description provided for @errorWithDetail.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ: {error}'**
  String errorWithDetail(String error);

  /// No description provided for @errorSaving.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء الحفظ: {error}'**
  String errorSaving(String error);

  /// No description provided for @saveFailedRetry.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ البيانات، حاول مرة أخرى'**
  String get saveFailedRetry;

  /// No description provided for @chooseAvatarTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر صورتك الرمزية'**
  String get chooseAvatarTitle;

  /// No description provided for @chooseAvatarSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ستظهر هذه الصورة في ملفك الشخصي وطلباتك'**
  String get chooseAvatarSubtitle;

  /// No description provided for @saving.
  ///
  /// In ar, this message translates to:
  /// **'جاري الحفظ...'**
  String get saving;

  /// No description provided for @saveAvatar.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الصورة الرمزية'**
  String get saveAvatar;

  /// No description provided for @nameRequired.
  ///
  /// In ar, this message translates to:
  /// **'الاسم مطلوب'**
  String get nameRequired;

  /// No description provided for @phoneRequired.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف مطلوب'**
  String get phoneRequired;

  /// No description provided for @enterValidEgyptianPhoneNumber.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم هاتف مصري صحيح (01xxxxxxxxx)'**
  String get enterValidEgyptianPhoneNumber;

  /// No description provided for @selectSpecialtiesDesc.
  ///
  /// In ar, this message translates to:
  /// **'اختر التخصصات التي تقدمها ورشتك، وستظهر لمالكي السيارات عند البحث عن الخدمات'**
  String get selectSpecialtiesDesc;

  /// No description provided for @noSpecialtiesAvailable.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تخصصات متاحة حالياً'**
  String get noSpecialtiesAvailable;

  /// No description provided for @workshopNameRequired.
  ///
  /// In ar, this message translates to:
  /// **'اسم الورشة مطلوب'**
  String get workshopNameRequired;

  /// No description provided for @workshopAddressRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال عنوان الورشة'**
  String get workshopAddressRequired;

  /// No description provided for @vehicleSpecsHintEquipped.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ونش هيدروليك، سيارة مجهزة'**
  String get vehicleSpecsHintEquipped;

  /// No description provided for @deleteCarConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت متأكد من حذف هذه السيارة؟'**
  String get deleteCarConfirm;

  /// No description provided for @noCarsRegistered.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد سيارات مسجلة'**
  String get noCarsRegistered;

  /// No description provided for @tapToAddCar.
  ///
  /// In ar, this message translates to:
  /// **'اضغط + لإضافة سيارة'**
  String get tapToAddCar;

  /// No description provided for @addNewCar.
  ///
  /// In ar, this message translates to:
  /// **'إضافة سيارة جديدة'**
  String get addNewCar;

  /// No description provided for @selectCarMakeModelYear.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار ماركة وموديل وسنة السيارة'**
  String get selectCarMakeModelYear;

  /// No description provided for @add.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get add;

  /// No description provided for @appliedToAllDays.
  ///
  /// In ar, this message translates to:
  /// **'تم تطبيق الجدول على جميع الأيام'**
  String get appliedToAllDays;

  /// No description provided for @dailyExceptions.
  ///
  /// In ar, this message translates to:
  /// **'الأيام الاستثنائية'**
  String get dailyExceptions;

  /// No description provided for @dailyExceptionsHint.
  ///
  /// In ar, this message translates to:
  /// **'عطّل يوماً أو عدّل وقته — باقي الأيام تتبع الجدول الموحّد'**
  String get dailyExceptionsHint;

  /// No description provided for @oneScheduleForAllDays.
  ///
  /// In ar, this message translates to:
  /// **'الجدول الموحّد لجميع الأيام'**
  String get oneScheduleForAllDays;

  /// No description provided for @oneScheduleForAllDaysHint.
  ///
  /// In ar, this message translates to:
  /// **'حدّد موعداً واحداً وطبّقه على كل أيام الأسبوع، ثم استثنِ بعدها ما تريد'**
  String get oneScheduleForAllDaysHint;

  /// No description provided for @applyToAllDays.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق على جميع الأيام'**
  String get applyToAllDays;

  /// No description provided for @today.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get today;

  /// No description provided for @customLabel.
  ///
  /// In ar, this message translates to:
  /// **'خاص'**
  String get customLabel;

  /// No description provided for @dayOff.
  ///
  /// In ar, this message translates to:
  /// **'إجازة'**
  String get dayOff;

  /// No description provided for @available.
  ///
  /// In ar, this message translates to:
  /// **'متاح'**
  String get available;

  /// No description provided for @restoreUnifiedTime.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الجدول الموحّد'**
  String get restoreUnifiedTime;

  /// No description provided for @weekdaySunday.
  ///
  /// In ar, this message translates to:
  /// **'الأحد'**
  String get weekdaySunday;

  /// No description provided for @weekdayMonday.
  ///
  /// In ar, this message translates to:
  /// **'الاثنين'**
  String get weekdayMonday;

  /// No description provided for @weekdayTuesday.
  ///
  /// In ar, this message translates to:
  /// **'الثلاثاء'**
  String get weekdayTuesday;

  /// No description provided for @weekdayWednesday.
  ///
  /// In ar, this message translates to:
  /// **'الأربعاء'**
  String get weekdayWednesday;

  /// No description provided for @weekdayThursday.
  ///
  /// In ar, this message translates to:
  /// **'الخميس'**
  String get weekdayThursday;

  /// No description provided for @weekdayFriday.
  ///
  /// In ar, this message translates to:
  /// **'الجمعة'**
  String get weekdayFriday;

  /// No description provided for @weekdaySaturday.
  ///
  /// In ar, this message translates to:
  /// **'السبت'**
  String get weekdaySaturday;

  /// No description provided for @saveChanges.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التعديلات'**
  String get saveChanges;

  /// No description provided for @workingHoursAtLeastOneDay.
  ///
  /// In ar, this message translates to:
  /// **'افتح يوماً واحداً على الأقل حتى تظهر ورشتك في القوائم'**
  String get workingHoursAtLeastOneDay;

  /// No description provided for @myWorkshop.
  ///
  /// In ar, this message translates to:
  /// **'ورشتي'**
  String get myWorkshop;

  /// No description provided for @reviewYourData.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة بياناتك'**
  String get reviewYourData;

  /// No description provided for @profileReviewHint.
  ///
  /// In ar, this message translates to:
  /// **'راجع بياناتك كما هي الآن. إن كان كل شيء صحيحًا أكّد للمتابعة — يمكنك تعديل بياناتك في أي وقت من الإعدادات'**
  String get profileReviewHint;

  /// No description provided for @myPersonalData.
  ///
  /// In ar, this message translates to:
  /// **'بياناتي'**
  String get myPersonalData;

  /// No description provided for @confirmProfileData.
  ///
  /// In ar, this message translates to:
  /// **'البيانات صحيحة — ابدأ'**
  String get confirmProfileData;

  /// No description provided for @nextStep.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get nextStep;

  /// No description provided for @onboardingStepOf.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة {step} من 2'**
  String onboardingStepOf(int step);

  /// No description provided for @dataLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل بياناتك'**
  String get dataLoadFailed;

  /// No description provided for @notSet.
  ///
  /// In ar, this message translates to:
  /// **'—'**
  String get notSet;

  /// No description provided for @noSpecializationsSelected.
  ///
  /// In ar, this message translates to:
  /// **'لم تُحدَّد تخصصات'**
  String get noSpecializationsSelected;

  /// No description provided for @welcomeToMahwar.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بك في محور'**
  String get welcomeToMahwar;

  /// No description provided for @chooseAccountTypeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر نوع حسابك للبدء في استخدام التطبيق واستكشاف الخدمات المتاحة'**
  String get chooseAccountTypeSubtitle;

  /// No description provided for @needUrgentRoadsideHelp.
  ///
  /// In ar, this message translates to:
  /// **'هل تحتاج مساعدة عاجلة في الطريق؟'**
  String get needUrgentRoadsideHelp;

  /// No description provided for @supportTeamReady24_7.
  ///
  /// In ar, this message translates to:
  /// **'فريق الدعم الفني جاهز لمساعدتك 24 ساعة'**
  String get supportTeamReady24_7;

  /// No description provided for @mahwarHotlineAvailable.
  ///
  /// In ar, this message translates to:
  /// **'خط طوارئ محور: 19xxx جاهز في جميع المحافظات'**
  String get mahwarHotlineAvailable;

  /// No description provided for @callNow.
  ///
  /// In ar, this message translates to:
  /// **'اتصل الآن'**
  String get callNow;

  /// No description provided for @highlightLiveTracking.
  ///
  /// In ar, this message translates to:
  /// **'تتبع جغرافي حي'**
  String get highlightLiveTracking;

  /// No description provided for @highlightTransparentPricing.
  ///
  /// In ar, this message translates to:
  /// **'تسعير شفاف 100%'**
  String get highlightTransparentPricing;

  /// No description provided for @highlightFastResponse.
  ///
  /// In ar, this message translates to:
  /// **'نجدة سريعة 24/7'**
  String get highlightFastResponse;

  /// No description provided for @topRoadsideAssistance.
  ///
  /// In ar, this message translates to:
  /// **'شبكة طوارئ السيارات الأولى'**
  String get topRoadsideAssistance;

  /// No description provided for @fastSafeRoadside24_7.
  ///
  /// In ar, this message translates to:
  /// **'خدمة سريعة وآمنة على كافة الطرق 24/7'**
  String get fastSafeRoadside24_7;

  /// No description provided for @bannerHeadline.
  ///
  /// In ar, this message translates to:
  /// **'رفيقك الأول في الطريق'**
  String get bannerHeadline;

  /// No description provided for @betaVersionNotice.
  ///
  /// In ar, this message translates to:
  /// **'نسخة تجريبية — كل جديد يوصل قريب'**
  String get betaVersionNotice;

  /// No description provided for @betaBadge.
  ///
  /// In ar, this message translates to:
  /// **'نسخة تجريبية'**
  String get betaBadge;

  /// No description provided for @backLabel.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get backLabel;

  /// No description provided for @viewAll.
  ///
  /// In ar, this message translates to:
  /// **'عرض الكل'**
  String get viewAll;

  /// No description provided for @unknownServiceType.
  ///
  /// In ar, this message translates to:
  /// **'نوع الخدمة غير معروف، يرجى تحديث التطبيق'**
  String get unknownServiceType;

  /// No description provided for @preparingYourRequest.
  ///
  /// In ar, this message translates to:
  /// **'جاري تجهيز طلبك...'**
  String get preparingYourRequest;

  /// No description provided for @pleaseWaitDontClose.
  ///
  /// In ar, this message translates to:
  /// **'يرجى الانتظار، لا تغلق التطبيق'**
  String get pleaseWaitDontClose;

  /// No description provided for @additionalOptions.
  ///
  /// In ar, this message translates to:
  /// **'خيارات إضافية'**
  String get additionalOptions;

  /// No description provided for @locationTimeoutRetry.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد موقعك خلال 30 ثانية، تأكد من توافر GPS ثم أعد المحاولة'**
  String get locationTimeoutRetry;

  /// No description provided for @onboardingTitle1.
  ///
  /// In ar, this message translates to:
  /// **'أسرع نجدة لطوارئ السيارات'**
  String get onboardingTitle1;

  /// No description provided for @onboardingDesc1.
  ///
  /// In ar, this message translates to:
  /// **'محور يربطك بأقرب أونياش وفنيي طوارئ الطرق جغرافياً في ثوانٍ معدودة.'**
  String get onboardingDesc1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In ar, this message translates to:
  /// **'تسعير شفاف وبدون تعقيد'**
  String get onboardingTitle2;

  /// No description provided for @onboardingDesc2.
  ///
  /// In ar, this message translates to:
  /// **'استلم عرض السعر المباشر من مقدم الخدمة واقبل أو ارفض بضغطة زر.'**
  String get onboardingDesc2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In ar, this message translates to:
  /// **'خدمة شاملة لكافة الأعطال'**
  String get onboardingTitle3;

  /// No description provided for @onboardingDesc3.
  ///
  /// In ar, this message translates to:
  /// **'سواء احتجت ونش، أو تغير إطار، بنزين، بطارية، أو ميكانيكي طوارئ.'**
  String get onboardingDesc3;

  /// No description provided for @onboardingStart.
  ///
  /// In ar, this message translates to:
  /// **'يلا نبدأ'**
  String get onboardingStart;

  /// No description provided for @membershipSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'العضوية'**
  String get membershipSectionTitle;

  /// No description provided for @membershipTitle.
  ///
  /// In ar, this message translates to:
  /// **'عضوية محور'**
  String get membershipTitle;

  /// No description provided for @membershipFounderBadge.
  ///
  /// In ar, this message translates to:
  /// **'مؤسس'**
  String get membershipFounderBadge;

  /// No description provided for @membershipSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ظهورك وتفاعلك مجانًا في مرحلة التأسيس'**
  String get membershipSubtitle;

  /// No description provided for @membershipDialogTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنت من أول مزوّدين محور'**
  String get membershipDialogTitle;

  /// No description provided for @membershipDialogBody.
  ///
  /// In ar, this message translates to:
  /// **'كل حاجة في محور مجانية دلوقتي: ظهورك على الخريطة، اقتراحك للعملاء، والطلبات مفتوحة للجميع.\n\nنداء النجدة وسحب الطوارئ مجاني للأبد — في كل المراحل بلا استثناء.\n\nبعد فترة التأسيس: العضوية الاختيارية بتفتح ظهورك وورشتك على الخريطة واقتراحك للعملاء وأولوية الطلبات (وللمؤسسات: لكل سيارة خدمة). غير المشترك هيظهر في اختيار طلبات الطوارئ بس، وبترتيب أدنى. السعر والموعد هيتنشروا على موقع محور الأول، ومفيش رسوم على حد من غير موافقته.'**
  String get membershipDialogBody;

  /// No description provided for @membershipSiteLink.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل نظام الاشتراك'**
  String get membershipSiteLink;

  /// No description provided for @legalLastUpdated.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث: نوفمبر 2026'**
  String get legalLastUpdated;

  /// No description provided for @legalContactTitle.
  ///
  /// In ar, this message translates to:
  /// **'للتواصل معنا'**
  String get legalContactTitle;

  /// No description provided for @legalContactBody.
  ///
  /// In ar, this message translates to:
  /// **'إذا كان لديك أي استفسارات أو شكاوى، يرجى التواصل معنا عبر البريد الإلكتروني:\nsupport@mahwar.app'**
  String get legalContactBody;

  /// No description provided for @legalReadFullOnSite.
  ///
  /// In ar, this message translates to:
  /// **'اقرأ النص الكامل على الموقع'**
  String get legalReadFullOnSite;

  /// No description provided for @blockedLearnMore.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الإبلاغ والحظر'**
  String get blockedLearnMore;

  /// No description provided for @legalTermsIntro.
  ///
  /// In ar, this message translates to:
  /// **'مرحبًا بك في «محور»، منصة ربط مالكي السيارات بمزوّدي خدمات المساعدة على الطريق. تحكم هذه الشروط علاقتك بمنصة محور وتطبيقها وموقعها. النص الكامل منشور على mahwar.app/terms، والنسخة العربية هي المعتمدة. باستخدامك المنصة فأنت توافق على هذه الشروط وسياسة الخصوصية.'**
  String get legalTermsIntro;

  /// No description provided for @legalTermsSection1Title.
  ///
  /// In ar, this message translates to:
  /// **'قبول الشروط والأهلية'**
  String get legalTermsSection1Title;

  /// No description provided for @legalTermsSection1Body.
  ///
  /// In ar, this message translates to:
  /// **'باستخدامك المنصة أو إنشاء حساب فيها تُقرّ بأنك قرأت هذه الشروط وسياسة الخصوصية وفهمتهما ووافقت عليهما. المنصة مخصّصة لمن أتمّ الثامنة عشرة من عمره وأهل قانونًا لإبرام العقود وفق قوانين جمهورية مصر العربية، ومتاحة للعمل داخل مصر فقط. إن لم توافق على هذه الشروط فلا تستخدم المنصة.'**
  String get legalTermsSection1Body;

  /// No description provided for @legalTermsSection2Title.
  ///
  /// In ar, this message translates to:
  /// **'طبيعة الخدمة'**
  String get legalTermsSection2Title;

  /// No description provided for @legalTermsSection2Body.
  ///
  /// In ar, this message translates to:
  /// **'محور منصة رقمية للربط بين مالك السيارة ومزوّدي الخدمة القريبين جغرافيًا، وتتيح نشر الطلب وتلقّي العروض وقبول أحدها وتتبّع الطلب وتقييم الخدمة. محور ليست مزوّد خدمة ولا طرفًا في العقد بين مالك السيارة ومزوّد الخدمة، ولا تضمن توافر مزوّد في كل وقت أو مكان ولا زمن وصول أو سعرًا محددًا؛ أي زمن وصول معروض تقديري وليس التزامًا.'**
  String get legalTermsSection2Body;

  /// No description provided for @legalTermsSection3Title.
  ///
  /// In ar, this message translates to:
  /// **'الحساب والتسجيل'**
  String get legalTermsSection3Title;

  /// No description provided for @legalTermsSection3Body.
  ///
  /// In ar, this message translates to:
  /// **'التسجيل والدخول برقم هاتف مصري يُتحقق منه برمز يُرسل برسالة نصية (OTP)؛ لا توجد كلمة مرور. أنت مسؤول عن صحة رقمك وبياناتك — بما فيها الاسم والرقم القومي وبيانات السيارة — وعن حماية جهازك ورمز التحقق. حساب واحد للشخص الواحد بالدور الذي تختاره، ويُحظر إنشاء حسابات متعددة للتحايل على الحظر أو حدود الاستخدام. أبلغنا فورًا عن أي استخدام غير مصرّح به لحسابك.'**
  String get legalTermsSection3Body;

  /// No description provided for @legalTermsSection4Title.
  ///
  /// In ar, this message translates to:
  /// **'التزامات الطرفين'**
  String get legalTermsSection4Title;

  /// No description provided for @legalTermsSection4Body.
  ///
  /// In ar, this message translates to:
  /// **'على مالك السيارة وصف العطل والخدمة بدقة وإرفاق صور حقيقية وتحديد موقع صحيح، والتعاون مع مزوّد الخدمة وسداد السعر المتفق عليه بعد التنفيذ. يعمل مزوّد الخدمة مستقلًا ومسؤولًا عن أدواته وتراخيصه وتأمينه والتزاماته الضريبية، ويقدّم عروضًا صادقة دون رفع السعر بعد القبول، وينفّذ الخدمة بأمان. لا يجوز لمزوّد الخدمة استخدام بيانات مالك السيارة — الموقع أو رقم الهاتف الذي يظهر بعد التأكيد — لغير تنفيذ الطلب، ولا حفظها أو مشاركتها أو استخدامها في التسويق.'**
  String get legalTermsSection4Body;

  /// No description provided for @legalTermsSection5Title.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار والدفع والإلغاء'**
  String get legalTermsSection5Title;

  /// No description provided for @legalTermsSection5Body.
  ///
  /// In ar, this message translates to:
  /// **'يقدّم مزوّد الخدمة السعر ويعتمده مالك السيارة قبل بدء التنفيذ، ولا يتغيّر بعد الاعتماد إلا بموافقة صريحة من الطرفين داخل التطبيق. الدفع يتم مباشرةً بين الطرفين خارج التطبيق (نقدًا أو بأي وسيلة يتفقان عليها)؛ محور لا تتحصّل أي مبلغ أو عمولة ولا تتدخل في التحصيل أو الاسترداد. يمكن الإلغاء قبل قبول العرض، وبعد القبول يصبح الطلب ملزمًا للطرفين. قد يُلغى الطلب تلقائيًا عند انتهاء المهلة المحددة، وقد يؤدي الإلغاء أو عدم الاستجابة المتكرر إلى خفض أولوية الحساب أو إيقافه بعد التنبيه.'**
  String get legalTermsSection5Body;

  /// No description provided for @legalTermsSection6Title.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الاتصال والمحتوى العام'**
  String get legalTermsSection6Title;

  /// No description provided for @legalTermsSection6Body.
  ///
  /// In ar, this message translates to:
  /// **'رقم هاتف مالك السيارة لا يظهر لمزوّد الخدمة إلا بعد تأكيد الطلب ولغرض تنفيذه فقط. التقييمات والتعليقات تُعرض للعامة على بروفايل مزوّد الخدمة، ويبقى المستخدم مسؤولًا عن محتواه. يُحظر نشر محتوى مسيء أو تشهيري أو منتهك لخصوصية الغير أو يحتوي بيانات اتصال دعائية أو معلومات مضلّلة. يمكن الإبلاغ عن أي محتوى أو سلوك مسيء عبر زر الدعم داخل التطبيق أو على support@mahwar.app، وتراجع محور البلاغات وتتخذ إجراءً مناسبًا — يصل إلى إخفاء المحتوى أو إيقاف الحساب — خلال مدة لا تتجاوز 72 ساعة، مع إمكانية إخفاء المحتوى المسيء ومنع صاحبه من الظهور لك.'**
  String get legalTermsSection6Body;

  /// No description provided for @legalTermsSection7Title.
  ///
  /// In ar, this message translates to:
  /// **'الإيقاف والمسؤولية'**
  String get legalTermsSection7Title;

  /// No description provided for @legalTermsSection7Body.
  ///
  /// In ar, this message translates to:
  /// **'يجوز لمحور تعليق الحساب أو إيقافه عند مخالفة الشروط أو السلوك المسيء أو الاشتباه في الاحتيال أو الخطر على المستخدمين، مع إشعار المستخدم بالسبب عند الإمكان. تُقدَّم المنصة «كما هي» وبحسب التوافر، ولا تصدر محور شهادات مهنية لمزوّدي الخدمة ولا تضمن جودة عملهم — تتحقق من الهوية وتراجع التقييمات والبلاغات. المساعدة على الطريق قد تنطوي على مخاطر، ويلتزم المستخدم بتعليمات السلامة. لا تتجاوز المسؤولية الإجمالية لمحور ما دفعته فعليًا لاستخدام المنصة خلال الاثني عشر شهرًا السابقة للمطالبة، وذلك إلى الحد الذي يسمح به القانون.'**
  String get legalTermsSection7Body;

  /// No description provided for @legalTermsSection8Title.
  ///
  /// In ar, this message translates to:
  /// **'القانون والتعديلات والتواصل'**
  String get legalTermsSection8Title;

  /// No description provided for @legalTermsSection8Body.
  ///
  /// In ar, this message translates to:
  /// **'تخضع هذه الشروط لقوانين جمهورية مصر العربية، ونسعى لحل أي نزاع وديًا خلال 30 يومًا من إبلاغنا، وإلا تختص محاكم القاهرة دون الإخلال بحقوقك الإلزامية كمستهلك. قد نُعدّل الشروط لأسباب تشغيلية أو قانونية، وننشر النسخة المحدّثة داخل التطبيق وعلى mahwar.app/terms مع تاريخ التحديث ونُخطر بالتغييرات الجوهرية قبل نفاذها بوقت معقول. للتواصل: support@mahwar.app.'**
  String get legalTermsSection8Body;

  /// No description provided for @legalPrivacyIntro.
  ///
  /// In ar, this message translates to:
  /// **'في «محور» نجمع أقل قدر ممكن من البيانات اللازمة لتشغيل خدمة المساعدة على الطريق، ولا نبيعها ولا نستخدمها في الإعلانات أو التتبّع. توضّح هذه السياسة ما نجمعه ولماذا وكيف نحفظه وحقوقك في التحكم به. السياسة موجّهة لمن أتمّ الثامنة عشرة داخل مصر، والنص الكامل منشور على mahwar.app/privacy.'**
  String get legalPrivacyIntro;

  /// No description provided for @legalPrivacySection1Title.
  ///
  /// In ar, this message translates to:
  /// **'البيانات التي نجمعها'**
  String get legalPrivacySection1Title;

  /// No description provided for @legalPrivacySection1Body.
  ///
  /// In ar, this message translates to:
  /// **'بيانات تقدّمها بنفسك: رقم الهاتف المصري (إلزامي للمصادقة برمز OTP)، الاسم، البريد الإلكتروني (اختياري)، الرقم القومي (إلزامي قبل إرسال الطلب للتحقق من الهوية)، بيانات السيارة، وموقع السيارة ووصف العطل والصور عند إنشاء الطلب، وصورة ونص تذكرة الدعم، والتقييمات والتعليقات. وبيانات تُجمع تلقائيًا: تفاصيل الطلب وحالته وسعره، وموقع مزوّد الخدمة أثناء طلب نشط فقط، ورمز الإشعارات (FCM) ومعرّف الجهاز ونص الإشعارات، واسم الشاشة ومدة البقاء لتحسين التطبيق، وسجلات إرسال الرسائل النصية، وبيانات تقنية لأغراض الأمان. لا نجمع بيانات دفع (لا مدفوعات داخل التطبيق)، ولا جهات الاتصال، ولا رسائل SMS أو سجل المكالمات، ولا الصوت أو الفيديو، ولا الموقع في الخلفية، ولا معرّف الإعلانات.'**
  String get legalPrivacySection1Body;

  /// No description provided for @legalPrivacySection2Title.
  ///
  /// In ar, this message translates to:
  /// **'لماذا نستخدم بياناتك'**
  String get legalPrivacySection2Title;

  /// No description provided for @legalPrivacySection2Body.
  ///
  /// In ar, this message translates to:
  /// **'نستخدم بياناتك لإنشاء الحساب والمصادقة، وتشغيل السوق (نشر الطلب وإيجاد أقرب مزوّد وتلقّي العروض والتتبّع والتقييم)، والتحقق من الهوية ومكافحة الاحتيال، وأمان المنصة، والإشعارات التشغيلية، وتحسين التطبيق، ومعالجة تذاكر الدعم، والالتزام بالطلبات القانونية. لا نستخدم بياناتك في إعلانات ولا نبيعها ولا نتخذ قرارات آلية ذات أثر قانوني عليك بدون تدخل بشري.'**
  String get legalPrivacySection2Body;

  /// No description provided for @legalPrivacySection3Title.
  ///
  /// In ar, this message translates to:
  /// **'من يرى بياناتك'**
  String get legalPrivacySection3Title;

  /// No description provided for @legalPrivacySection3Body.
  ///
  /// In ar, this message translates to:
  /// **'الطرف الآخر في الطلب يرى ما يلزم لتنفيذه: مزوّد الخدمة يرى الوصف والموقع والصور واسم مالك السيارة، ورقم هاتف المالك لا يظهر إلا بعد تأكيد الطلب. تقييماتك وتعليقاتك تُعرض للعامة على بروفايل المزوّد دون أرقام هواتف أو أرقام قومية. نستعين بمعالجين بالنيابة عنا لتشغيل الخدمة فقط: Supabase (البيانات والمصادقة والتخزين)، Google Firebase (الإشعارات)، ZADX (الرسائل النصية)، Resend (بريد الدعم)، Cloudflare (DNS وتوجيه البريد)، وOpenStreetMap (بلاطات الخريطة). قد نُفصح عن البيانات عند طلب قانوني مُلزم أو لحماية حقوقنا وسلامة المستخدمين بالقدر الأدنى اللازم، وقد تنتقل البيانات إلى خلف عند بيع النشاط بنفس الالتزامات.'**
  String get legalPrivacySection3Body;

  /// No description provided for @legalPrivacySection4Title.
  ///
  /// In ar, this message translates to:
  /// **'الموقع والكاميرا والإشعارات'**
  String get legalPrivacySection4Title;

  /// No description provided for @legalPrivacySection4Body.
  ///
  /// In ar, this message translates to:
  /// **'نستخدم موقع السيارة لإيجاد المزوّدين القريبين وتتبّع الطلب، ولا نتابع موقعك خارج طلب نشط ولا في الخلفية ولا بعد انتهائه. نطلب الكاميرا لالتقاط صورة العطل أو صورة تذكرة الدعم، ومكتبة الصور لاختيار صورة موجودة، ولا نرفع شيئًا بدون اختيارك الصريح. نرسل إشعارات تشغيلية عن الطلب والحساب يمكنك ضبط أذونها من إعدادات جهازك، ولا نستخدم بياناتك لإرسال إعلانات أطراف ثالثة.'**
  String get legalPrivacySection4Body;

  /// No description provided for @legalPrivacySection5Title.
  ///
  /// In ar, this message translates to:
  /// **'أين تُخزَّن بياناتك ومدة الاحتفاظ'**
  String get legalPrivacySection5Title;

  /// No description provided for @legalPrivacySection5Body.
  ///
  /// In ar, this message translates to:
  /// **'تُخزَّن بياناتك على بنية Supabase السحابية وقد تكون خارج مصر مع ضمانات تعاقدية وتقنية مناسبة، وتُحمى أثناء النقل بالتشفير وبسياسات وصول على مستوى الصف (RLS) تمنع أي مستخدم من قراءة بيانات غيره. نحتفظ ببيانات الحساب طوال نشاطه وتُحذف عند إغلاقه. قد تبقى معلومات محدودة مجهولة الهوية بعد الحذف لسجل الخدمة ومنع إساءة الاستخدام والالتزامات القانونية: التقييمات والتعليقات العامة، وتذاكر الدعم، وسجلات إرسال الرسائل النصية — ولا يمكن ربطها بك بعد إزالة معرّفاتك. تُحذف صور ومرفقات الطلبات والتذاكر عند الحذف أو انتهاء الغرض.'**
  String get legalPrivacySection5Body;

  /// No description provided for @legalPrivacySection6Title.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب'**
  String get legalPrivacySection6Title;

  /// No description provided for @legalPrivacySection6Body.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك حذف حسابك في أي وقت من إعدادات التطبيق أو عبر mahwar.app/delete-account بلا حاجة لتثبيت التطبيق. للتأكد من ملكيتك للحساب نطلب رمز تحقق يُرسل إلى رقم هاتفك المسجّل — نفس آلية الدخول — ولا نطلب كلمة مرور. عند الحذف نزيل بيانات البروفايل والسيارة، وطلباتك وتفاصيلها، وإشعاراتك ورموز أجهزتك، وتفضيلاتك، ومرفقاتك المخزّنة، ونزيل حسابك من نظام المصادقة نهائيًا. قد نؤجل الحذف مؤقتًا إن كان هناك طلب نشط أو نزاع أو التزام قانوني، مع بيان السبب والمدة. الحذف نهائي في الغالب ولا يمكن التراجع عنه.'**
  String get legalPrivacySection6Body;

  /// No description provided for @legalPrivacySection7Title.
  ///
  /// In ar, this message translates to:
  /// **'حقوقك على بياناتك'**
  String get legalPrivacySection7Title;

  /// No description provided for @legalPrivacySection7Body.
  ///
  /// In ar, this message translates to:
  /// **'وفق قانون حماية البيانات الشخصية المصري رقم 151 لسنة 2020 واللوائح السارية، لك حق الاطلاع على بياناتك، وتصحيحها، وحذفها وإغلاق حسابك، وتقييد المعالجة أو الاعتراض عليها لأسباب خاصة بك، وسحب الموافقة حيث تُبنى المعالجة عليها دون أثر رجعي، ونقل البيانات التي قدّمتها حيث يسري ذلك، وتقديم شكوى إلينا ثم إلى الجهة المختصة. نرد على الطلبات عادةً خلال 30 يومًا وقد نطلب ما يثبت هويتك قبل التنفيذ، ولا نُفرّق في الخدمة بين من يمارس حقوقه ومن لا يمارسها.'**
  String get legalPrivacySection7Body;

  /// No description provided for @legalPrivacySection8Title.
  ///
  /// In ar, this message translates to:
  /// **'الأمان وتحديثات السياسة والتواصل'**
  String get legalPrivacySection8Title;

  /// No description provided for @legalPrivacySection8Body.
  ///
  /// In ar, this message translates to:
  /// **'نستخدم التشفير أثناء النقل، وسياسات وصول صارمة، وأقل امتياز ممكن، ومصادقة متعددة العوامل لحسابات المشرفين، وسجلات تدقيق للإجراءات الحساسة؛ ولا يمكن لأحد ضمان أمان مطلق، وإذا وقع خرق يمسّ بياناتك نُخطرك ونُخطر الجهة المختصة وفق القانون. قد نُحدّث هذه السياسة لتغيرات في الخدمة أو القانون، وننشر النسخة المحدّثة داخل التطبيق وعلى mahwar.app/privacy مع تاريخ التحديث ونُخطر بالتغييرات الجوهرية قبل نفاذها. للتواصل: privacy@mahwar.app أو support@mahwar.app.'**
  String get legalPrivacySection8Body;

  /// No description provided for @signOut.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get signOut;

  /// No description provided for @providerLogoutLastSessionTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get providerLogoutLastSessionTitle;

  /// No description provided for @providerLogoutLastSessionBody.
  ///
  /// In ar, this message translates to:
  /// **'نشاطك هيتوقف بعد ساعتين، سجّل دخول تاني عشان يرجع نشاطك'**
  String get providerLogoutLastSessionBody;

  /// No description provided for @providerOfflineAlertTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد غير متصل حاليًا'**
  String get providerOfflineAlertTitle;

  /// No description provided for @providerOfflineAlertBody.
  ///
  /// In ar, this message translates to:
  /// **'سجّل المزوّد خروجه قبل قليل. تحب نبعته له رسالة تنبيه على هاتفه؟'**
  String get providerOfflineAlertBody;

  /// No description provided for @providerOfflineAlertMonthlyUsed.
  ///
  /// In ar, this message translates to:
  /// **'تم استخدام رسالة التنبيه الشهرية لهذا المزوّد.'**
  String get providerOfflineAlertMonthlyUsed;

  /// No description provided for @providerOfflineAlertDailyCap.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال تنبيه إضافي الآن، حاول لاحقًا.'**
  String get providerOfflineAlertDailyCap;

  /// No description provided for @sendProviderAlertSms.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رسالة تنبيه'**
  String get sendProviderAlertSms;

  /// No description provided for @providerAlertSmsSent.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال التنبيه'**
  String get providerAlertSmsSent;

  /// No description provided for @providerAlertSmsSentBody.
  ///
  /// In ar, this message translates to:
  /// **'سنُخطر المزوّد برسالة نصية على هاتفه.'**
  String get providerAlertSmsSentBody;

  /// No description provided for @providerAlertSmsAlreadySent.
  ///
  /// In ar, this message translates to:
  /// **'سبق إرسال تنبيه لهذا الطلب.'**
  String get providerAlertSmsAlreadySent;

  /// No description provided for @providerAlertSmsFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال التنبيه، حاول مرة أخرى.'**
  String get providerAlertSmsFailed;

  /// No description provided for @connectionError.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ في الاتصال، حاول مرة أخرى.'**
  String get connectionError;

  /// No description provided for @noInternetTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت'**
  String get noInternetTitle;

  /// No description provided for @noInternetBody.
  ///
  /// In ar, this message translates to:
  /// **'تحقّق من اتصالك بالشبكة ثم أعد المحاولة'**
  String get noInternetBody;

  /// No description provided for @noConnectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال'**
  String get noConnectionTitle;

  /// No description provided for @noConnectionBody.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من الواي فاي أو بيانات الموبايل، وجرّب تاني.'**
  String get noConnectionBody;

  /// No description provided for @retryNow.
  ///
  /// In ar, this message translates to:
  /// **'أعد المحاولة'**
  String get retryNow;

  /// No description provided for @notificationsLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل الإشعارات'**
  String get notificationsLoadFailed;

  /// No description provided for @ordersLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل الطلبات'**
  String get ordersLoadFailed;

  /// No description provided for @needNationalIdFirst.
  ///
  /// In ar, this message translates to:
  /// **'لإرسال طلب خدمة يجب إضافة رقمك القومي الصحيح أولاً في بياناتك الشخصية.'**
  String get needNationalIdFirst;

  /// No description provided for @locationServiceDisabled.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تفعيل خدمة الموقع (GPS) من إعدادات جهازك'**
  String get locationServiceDisabled;

  /// No description provided for @locationPermissionPermanentlyDenied.
  ///
  /// In ar, this message translates to:
  /// **'إذن الموقع مرفوض بشكل دائم، يرجى تفعيله من إعدادات التطبيق'**
  String get locationPermissionPermanentlyDenied;

  /// No description provided for @serviceRequestErrorWithDetail.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ: {detail}'**
  String serviceRequestErrorWithDetail(String detail);

  /// No description provided for @locationTimeoutDelayed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد موقعك. اضغط على الخريطة لتحديد الموضع يدوياً أو أعد المحاولة'**
  String get locationTimeoutDelayed;

  /// No description provided for @selectVehicleTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختيار السيارة'**
  String get selectVehicleTitle;

  /// No description provided for @vehicleServicePickerTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختيار سيارة الخدمة'**
  String get vehicleServicePickerTitle;

  /// No description provided for @vehiclePopularBrands.
  ///
  /// In ar, this message translates to:
  /// **'الماركات الشائعة'**
  String get vehiclePopularBrands;

  /// No description provided for @vehicleAllBrands.
  ///
  /// In ar, this message translates to:
  /// **'كل الماركات'**
  String get vehicleAllBrands;

  /// No description provided for @vehicleSearchBrand.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن الماركة'**
  String get vehicleSearchBrand;

  /// No description provided for @vehicleSearchModel.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن الموديل'**
  String get vehicleSearchModel;

  /// No description provided for @vehicleNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج مطابقة'**
  String get vehicleNoResults;

  /// No description provided for @vehicleStepBrand.
  ///
  /// In ar, this message translates to:
  /// **'الماركة'**
  String get vehicleStepBrand;

  /// No description provided for @vehicleStepModel.
  ///
  /// In ar, this message translates to:
  /// **'الموديل'**
  String get vehicleStepModel;

  /// No description provided for @vehicleStepYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الصنع'**
  String get vehicleStepYear;

  /// No description provided for @vehicleStepTrim.
  ///
  /// In ar, this message translates to:
  /// **'الفئة'**
  String get vehicleStepTrim;

  /// No description provided for @vehicleStepColor.
  ///
  /// In ar, this message translates to:
  /// **'اللون'**
  String get vehicleStepColor;

  /// No description provided for @vehicleStepPlate.
  ///
  /// In ar, this message translates to:
  /// **'لوحة السيارة'**
  String get vehicleStepPlate;

  /// No description provided for @vehicleStepReview.
  ///
  /// In ar, this message translates to:
  /// **'المراجعة'**
  String get vehicleStepReview;

  /// No description provided for @vehicleReviewTitle.
  ///
  /// In ar, this message translates to:
  /// **'راجع بيانات سيارتك'**
  String get vehicleReviewTitle;

  /// No description provided for @vehicleReviewHint.
  ///
  /// In ar, this message translates to:
  /// **'تأكد من بيانات السيارة، ويمكنك تعديل أي بند على حدة قبل الحفظ.'**
  String get vehicleReviewHint;

  /// No description provided for @vehicleReviewAction.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة البيانات'**
  String get vehicleReviewAction;

  /// No description provided for @vehicleEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get vehicleEdit;

  /// No description provided for @vehiclePlateNone.
  ///
  /// In ar, this message translates to:
  /// **'لم تُضف (اختياري)'**
  String get vehiclePlateNone;

  /// No description provided for @vehicleYearHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر سنة الصنع، وسنحدد الجيل تلقائيًا'**
  String get vehicleYearHint;

  /// No description provided for @vehicleTrimHint.
  ///
  /// In ar, this message translates to:
  /// **'الفئة تعني المحرك ومستوى التجهيز. لو مش متأكد اختر «لا أعرف».'**
  String get vehicleTrimHint;

  /// No description provided for @vehicleTrimUnknown.
  ///
  /// In ar, this message translates to:
  /// **'لا أعرف'**
  String get vehicleTrimUnknown;

  /// No description provided for @vehicleTrimUnknownHint.
  ///
  /// In ar, this message translates to:
  /// **'سنختار الفئة الأساسية، ويمكنك تعديلها لاحقًا'**
  String get vehicleTrimUnknownHint;

  /// No description provided for @vehicleMatchedGeneration.
  ///
  /// In ar, this message translates to:
  /// **'الجيل المطابق: {range}'**
  String vehicleMatchedGeneration(String range);

  /// No description provided for @vehicleHorsepower.
  ///
  /// In ar, this message translates to:
  /// **'{count} حصان'**
  String vehicleHorsepower(int count);

  /// No description provided for @vehicleSeatsCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} مقاعد'**
  String vehicleSeatsCount(int count);

  /// No description provided for @vehicleBodySedan.
  ///
  /// In ar, this message translates to:
  /// **'سيدان'**
  String get vehicleBodySedan;

  /// No description provided for @vehicleBodyHatchback.
  ///
  /// In ar, this message translates to:
  /// **'هاتشباك'**
  String get vehicleBodyHatchback;

  /// No description provided for @vehicleBodySuv.
  ///
  /// In ar, this message translates to:
  /// **'SUV'**
  String get vehicleBodySuv;

  /// No description provided for @vehicleBodyCrossover.
  ///
  /// In ar, this message translates to:
  /// **'كروس أوفر'**
  String get vehicleBodyCrossover;

  /// No description provided for @vehicleBodyPickup.
  ///
  /// In ar, this message translates to:
  /// **'بيك أب'**
  String get vehicleBodyPickup;

  /// No description provided for @vehicleBodyVan.
  ///
  /// In ar, this message translates to:
  /// **'فان'**
  String get vehicleBodyVan;

  /// No description provided for @vehicleBodyTruck.
  ///
  /// In ar, this message translates to:
  /// **'شاحنة'**
  String get vehicleBodyTruck;

  /// No description provided for @vehicleBodyMpv.
  ///
  /// In ar, this message translates to:
  /// **'عائلية (MPV)'**
  String get vehicleBodyMpv;

  /// No description provided for @vehicleBodyCoupe.
  ///
  /// In ar, this message translates to:
  /// **'كوبيه'**
  String get vehicleBodyCoupe;

  /// No description provided for @vehicleBodyWagon.
  ///
  /// In ar, this message translates to:
  /// **'ستيشن'**
  String get vehicleBodyWagon;

  /// No description provided for @vehicleFuelPetrol.
  ///
  /// In ar, this message translates to:
  /// **'بنزين'**
  String get vehicleFuelPetrol;

  /// No description provided for @vehicleFuelDiesel.
  ///
  /// In ar, this message translates to:
  /// **'ديزل'**
  String get vehicleFuelDiesel;

  /// No description provided for @vehicleFuelHybrid.
  ///
  /// In ar, this message translates to:
  /// **'هايبرد'**
  String get vehicleFuelHybrid;

  /// No description provided for @vehicleFuelElectric.
  ///
  /// In ar, this message translates to:
  /// **'كهرباء'**
  String get vehicleFuelElectric;

  /// No description provided for @vehicleFuelCng.
  ///
  /// In ar, this message translates to:
  /// **'غاز طبيعي'**
  String get vehicleFuelCng;

  /// No description provided for @vehicleTransmissionManual.
  ///
  /// In ar, this message translates to:
  /// **'مانيوال'**
  String get vehicleTransmissionManual;

  /// No description provided for @vehicleTransmissionAutomatic.
  ///
  /// In ar, this message translates to:
  /// **'أوتوماتيك'**
  String get vehicleTransmissionAutomatic;

  /// No description provided for @vehicleTransmissionCvt.
  ///
  /// In ar, this message translates to:
  /// **'CVT'**
  String get vehicleTransmissionCvt;

  /// No description provided for @vehicleTransmissionDct.
  ///
  /// In ar, this message translates to:
  /// **'DCT'**
  String get vehicleTransmissionDct;

  /// No description provided for @vehiclePlateOptionalTitle.
  ///
  /// In ar, this message translates to:
  /// **'لوحة السيارة (اختياري)'**
  String get vehiclePlateOptionalTitle;

  /// No description provided for @vehiclePlateOptionalHint.
  ///
  /// In ar, this message translates to:
  /// **'إضافة اللوحة تساعد مزوّد الخدمة على تمييز سيارتك'**
  String get vehiclePlateOptionalHint;

  /// No description provided for @vehiclePlateEditableHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الأرقام داخل اللوحة، واختَر الحروف بالترتيب — الأول على اليمين. الحرف يتكرر عادي، والعدد غير ثابت'**
  String get vehiclePlateEditableHint;

  /// No description provided for @vehiclePlateSequenceHint.
  ///
  /// In ar, this message translates to:
  /// **'الحرف الأول الذي تنقره يظهر على يمين اللوحة'**
  String get vehiclePlateSequenceHint;

  /// No description provided for @vehiclePlateBackspace.
  ///
  /// In ar, this message translates to:
  /// **'حذف آخر حرف'**
  String get vehiclePlateBackspace;

  /// No description provided for @vehiclePlateLetters.
  ///
  /// In ar, this message translates to:
  /// **'الحروف'**
  String get vehiclePlateLetters;

  /// No description provided for @vehiclePlateDigitsHint.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام'**
  String get vehiclePlateDigitsHint;

  /// No description provided for @vehiclePlatePreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة اللوحة'**
  String get vehiclePlatePreview;

  /// No description provided for @vehiclePlateClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get vehiclePlateClear;

  /// No description provided for @vehiclePlateInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الحروف والأرقام معًا (حتى 5 حروف و7 أرقام)، أو امسح اللوحة'**
  String get vehiclePlateInvalid;

  /// No description provided for @vehicleSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ السيارة'**
  String get vehicleSave;

  /// No description provided for @vehicleCatalogLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل كتالوج السيارات، تحقق من الاتصال وحاول مرة أخرى'**
  String get vehicleCatalogLoadFailed;

  /// No description provided for @signupVehicleSection.
  ///
  /// In ar, this message translates to:
  /// **'سيارتك'**
  String get signupVehicleSection;

  /// No description provided for @signupVehicleRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار سيارتك لإكمال التسجيل'**
  String get signupVehicleRequired;

  /// No description provided for @defaultVehicle.
  ///
  /// In ar, this message translates to:
  /// **'السيارة الافتراضية'**
  String get defaultVehicle;

  /// No description provided for @setAsDefault.
  ///
  /// In ar, this message translates to:
  /// **'تعيين كافتراضية'**
  String get setAsDefault;

  /// No description provided for @editVehicle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل السيارة'**
  String get editVehicle;

  /// No description provided for @deleteCarTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف السيارة'**
  String get deleteCarTitle;

  /// No description provided for @vehicleSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ السيارة'**
  String get vehicleSaved;

  /// No description provided for @vehicleDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف السيارة'**
  String get vehicleDeleted;

  /// No description provided for @vehicleDefaultSet.
  ///
  /// In ar, this message translates to:
  /// **'تم تعيين السيارة كافتراضية'**
  String get vehicleDefaultSet;

  /// No description provided for @selectCarFirst.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار السيارة أولاً'**
  String get selectCarFirst;

  /// No description provided for @signupVehicleYearRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار سنة صنع السيارة'**
  String get signupVehicleYearRequired;

  /// No description provided for @signupVehicleColorRequired.
  ///
  /// In ar, this message translates to:
  /// **'يرجى اختيار لون السيارة'**
  String get signupVehicleColorRequired;

  /// No description provided for @signupInvalidVehicleData.
  ///
  /// In ar, this message translates to:
  /// **'بيانات السيارة المختارة غير صحيحة، يرجى اختيارها مرة أخرى'**
  String get signupInvalidVehicleData;

  /// No description provided for @rpcErrorVehicleNotFound.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على السيارة المختارة. ربما تم حذفها، اختر سيارة أخرى.'**
  String get rpcErrorVehicleNotFound;

  /// No description provided for @rpcErrorVehicleTrimNotFound.
  ///
  /// In ar, this message translates to:
  /// **'فئة السيارة المختارة غير متاحة. يرجى اختيار السيارة مرة أخرى.'**
  String get rpcErrorVehicleTrimNotFound;

  /// No description provided for @rpcErrorInvalidModelYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الصنع لا تتوافق مع الجيل المختار. يرجى مراجعة بيانات السيارة.'**
  String get rpcErrorInvalidModelYear;

  /// No description provided for @rpcErrorVehicleColorNotFound.
  ///
  /// In ar, this message translates to:
  /// **'اللون المختار غير متاح. يرجى اختيار اللون مرة أخرى.'**
  String get rpcErrorVehicleColorNotFound;

  /// No description provided for @rpcErrorInvalidPlate.
  ///
  /// In ar, this message translates to:
  /// **'بيانات اللوحة غير صحيحة. استخدم 3 حروف و3 أو 4 أرقام.'**
  String get rpcErrorInvalidPlate;

  /// No description provided for @providerPublicProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملف المزوّد'**
  String get providerPublicProfileTitle;

  /// No description provided for @providerMyProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملفي الحالي'**
  String get providerMyProfileTitle;

  /// No description provided for @openProviderProfileAction.
  ///
  /// In ar, this message translates to:
  /// **'عرض ملف المزوّد'**
  String get openProviderProfileAction;

  /// No description provided for @viewProviderProfileAndReviews.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي والتقييمات'**
  String get viewProviderProfileAndReviews;

  /// No description provided for @providerCompletedOrdersCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} طلب مكتمل'**
  String providerCompletedOrdersCount(int count);

  /// No description provided for @providerReviewsTitle.
  ///
  /// In ar, this message translates to:
  /// **'آراء العملاء'**
  String get providerReviewsTitle;

  /// No description provided for @providerReviewsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد آراء بعد'**
  String get providerReviewsEmpty;

  /// No description provided for @providerReviewsLoadMore.
  ///
  /// In ar, this message translates to:
  /// **'عرض المزيد'**
  String get providerReviewsLoadMore;

  /// No description provided for @providerReviewAnonymous.
  ///
  /// In ar, this message translates to:
  /// **'عميل محور'**
  String get providerReviewAnonymous;

  /// No description provided for @providerProfileLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل ملف المزوّد'**
  String get providerProfileLoadFailed;

  /// No description provided for @providerPublicProfileMenu.
  ///
  /// In ar, this message translates to:
  /// **'ملفي العام'**
  String get providerPublicProfileMenu;

  /// No description provided for @providerQrTitle.
  ///
  /// In ar, this message translates to:
  /// **'رمز QR الخاص بي'**
  String get providerQrTitle;

  /// No description provided for @providerQrBody.
  ///
  /// In ar, this message translates to:
  /// **'اطبع هذا الرمز ليتمكن العملاء من فتح ملفك العام وتقييمك.'**
  String get providerQrBody;

  /// No description provided for @providerQrShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة / حفظ الصورة'**
  String get providerQrShare;

  /// No description provided for @providerQrShareFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر مشاركة الصورة'**
  String get providerQrShareFailed;

  /// No description provided for @providerQrScanHint.
  ///
  /// In ar, this message translates to:
  /// **'امسح الرمز لعرض ملف الورشة والتقييمات'**
  String get providerQrScanHint;

  /// No description provided for @providerActivityStatusTitle.
  ///
  /// In ar, this message translates to:
  /// **'حالة النشاط'**
  String get providerActivityStatusTitle;

  /// No description provided for @providerOrdersEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'فعّل حالتك على «متاح» وحدّد مواعيد عملك وموقع ورشتك، والطلبات القريبة هتوصل على طول.'**
  String get providerOrdersEmptyHint;

  /// No description provided for @providerMapPreviewHint.
  ///
  /// In ar, this message translates to:
  /// **'شوف المزوّدين حواليك'**
  String get providerMapPreviewHint;

  /// No description provided for @providerReviewsEmptyAdviceTitle.
  ///
  /// In ar, this message translates to:
  /// **'خلي العملاء يلاقوك'**
  String get providerReviewsEmptyAdviceTitle;

  /// No description provided for @providerReviewsEmptyAdviceBody.
  ///
  /// In ar, this message translates to:
  /// **'كمّل أول طلب واطلب من العميل يقيّمك. التقييمات والتعليقات هي اللي بتخلي العميل الجديد يختارك.'**
  String get providerReviewsEmptyAdviceBody;

  /// No description provided for @providerReviewsLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل التقييمات'**
  String get providerReviewsLoadFailed;

  /// No description provided for @providerHowToReceiveTitle.
  ///
  /// In ar, this message translates to:
  /// **'إزاي تستقبل الطلبات؟'**
  String get providerHowToReceiveTitle;

  /// No description provided for @providerHowToReceiveStep1Title.
  ///
  /// In ar, this message translates to:
  /// **'خلّيك متاح'**
  String get providerHowToReceiveStep1Title;

  /// No description provided for @providerHowToReceiveStep1Body.
  ///
  /// In ar, this message translates to:
  /// **'شغّل مفتاح النشاط عشان الطلبات القريبة توصلك في نفس اللحظة.'**
  String get providerHowToReceiveStep1Body;

  /// No description provided for @providerHowToReceiveStep2Title.
  ///
  /// In ar, this message translates to:
  /// **'كمّل بياناتك'**
  String get providerHowToReceiveStep2Title;

  /// No description provided for @providerHowToReceiveStep2Body.
  ///
  /// In ar, this message translates to:
  /// **'موقع ورشتك ومواعيد العمل وتخصصاتك بيساعدوا العملاء يلاقوك ويختاروك.'**
  String get providerHowToReceiveStep2Body;

  /// No description provided for @providerHowToReceiveStep3Title.
  ///
  /// In ar, this message translates to:
  /// **'رد بسرعة وكمّل'**
  String get providerHowToReceiveStep3Title;

  /// No description provided for @providerHowToReceiveStep3Body.
  ///
  /// In ar, this message translates to:
  /// **'الوصول في الوقت والرد السريع بيكسبوك تقييمات، والتقييمات بتجيب زباين.'**
  String get providerHowToReceiveStep3Body;

  /// No description provided for @providerTourActivityTitle.
  ///
  /// In ar, this message translates to:
  /// **'حالة النشاط'**
  String get providerTourActivityTitle;

  /// No description provided for @providerTourActivityBody.
  ///
  /// In ar, this message translates to:
  /// **'المفتاح ده بيحدد إذا كنت جاهز تستقبل طلبات دلوقتي ولا لأ. خليه متاح في أوقات شغلك.'**
  String get providerTourActivityBody;

  /// No description provided for @providerTourOrdersTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلباتك الحالية'**
  String get providerTourOrdersTitle;

  /// No description provided for @providerTourOrdersBody.
  ///
  /// In ar, this message translates to:
  /// **'أي طلب جديد توصلك هنا أول ما يوصلك، وتتابع حالته لحد الإتمام.'**
  String get providerTourOrdersBody;

  /// No description provided for @providerTourMapTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزوّدين حواليك'**
  String get providerTourMapTitle;

  /// No description provided for @providerTourMapBody.
  ///
  /// In ar, this message translates to:
  /// **'شوف مين شغال في منطقتك — كل ما كنت أسرع وأقرب، كل ما فرصك أكتر.'**
  String get providerTourMapBody;

  /// No description provided for @providerTourReviewsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقييماتك وتعليقات العملاء'**
  String get providerTourReviewsTitle;

  /// No description provided for @providerTourReviewsBody.
  ///
  /// In ar, this message translates to:
  /// **'هنا بتشوف تقييمك وآراء العملاء. التقييم الحلو هو أقوى إعلان ليك.'**
  String get providerTourReviewsBody;

  /// No description provided for @supportInboxSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'رسالتك تصل لفريق الدعم داخل التطبيق، وتقدر تتابع الرد من «تذاكراتي».'**
  String get supportInboxSubtitle;

  /// No description provided for @supportLink.
  ///
  /// In ar, this message translates to:
  /// **'الدعم'**
  String get supportLink;

  /// No description provided for @supportNewMessage.
  ///
  /// In ar, this message translates to:
  /// **'رسالة جديدة'**
  String get supportNewMessage;

  /// No description provided for @supportMyTickets.
  ///
  /// In ar, this message translates to:
  /// **'تذاكراتي'**
  String get supportMyTickets;

  /// No description provided for @supportTicketsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد رسائل سابقة'**
  String get supportTicketsEmpty;

  /// No description provided for @supportTicketsLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل رسائلك السابقة'**
  String get supportTicketsLoadFailed;

  /// No description provided for @supportSendButton.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الرسالة'**
  String get supportSendButton;

  /// No description provided for @supportSendSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال رسالتك'**
  String get supportSendSuccess;

  /// No description provided for @supportTicketNumber.
  ///
  /// In ar, this message translates to:
  /// **'رقم التذكرة: {id}'**
  String supportTicketNumber(String id);

  /// No description provided for @supportFollowReplyHint.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تتابع رد فريق الدعم من «تذاكراتي» في أي وقت.'**
  String get supportFollowReplyHint;

  /// No description provided for @supportSendAnother.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رسالة أخرى'**
  String get supportSendAnother;

  /// No description provided for @supportAttachmentNeedsLogin.
  ///
  /// In ar, this message translates to:
  /// **'لإرفاق صورة، سجّل الدخول أولًا. يمكنك إرسال الرسالة بدون مرفق الآن.'**
  String get supportAttachmentNeedsLogin;

  /// No description provided for @supportAttachmentUploadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر رفع الصورة المرفقة. جرّب صورة أخرى أو أرسل بدون مرفق.'**
  String get supportAttachmentUploadFailed;

  /// No description provided for @supportAttachmentTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'حجم الصورة أكبر من 10 ميجابايت.'**
  String get supportAttachmentTooLarge;

  /// No description provided for @supportAttachmentUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'صيغة الصورة غير مدعومة. استخدم JPG أو PNG أو WebP.'**
  String get supportAttachmentUnsupported;

  /// No description provided for @supportStatusOpen.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get supportStatusOpen;

  /// No description provided for @supportStatusReplied.
  ///
  /// In ar, this message translates to:
  /// **'تم الرد'**
  String get supportStatusReplied;

  /// No description provided for @supportStatusClosed.
  ///
  /// In ar, this message translates to:
  /// **'مغلقة'**
  String get supportStatusClosed;

  /// No description provided for @supportReplyLabel.
  ///
  /// In ar, this message translates to:
  /// **'رد فريق الدعم'**
  String get supportReplyLabel;

  /// No description provided for @supportTicketTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل التذكرة'**
  String get supportTicketTitle;

  /// No description provided for @supportTicketLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل التذكرة. حاول مرة أخرى.'**
  String get supportTicketLoadFailed;

  /// No description provided for @supportTicketYourMessage.
  ///
  /// In ar, this message translates to:
  /// **'رسالتك'**
  String get supportTicketYourMessage;

  /// No description provided for @supportTicketAttachment.
  ///
  /// In ar, this message translates to:
  /// **'الصورة المرفقة'**
  String get supportTicketAttachment;

  /// No description provided for @supportTicketAttachmentFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الصورة المرفقة.'**
  String get supportTicketAttachmentFailed;

  /// No description provided for @supportTicketSentAt.
  ///
  /// In ar, this message translates to:
  /// **'أُرسلت في {date}'**
  String supportTicketSentAt(String date);

  /// No description provided for @supportTicketRepliedAt.
  ///
  /// In ar, this message translates to:
  /// **'تم الرد في {date}'**
  String supportTicketRepliedAt(String date);

  /// No description provided for @supportTicketAwaitingReply.
  ///
  /// In ar, this message translates to:
  /// **'رسالتك وصلت لفريق الدعم، وهنرد عليك في أقرب وقت.'**
  String get supportTicketAwaitingReply;

  /// No description provided for @supportTicketRetentionNotice.
  ///
  /// In ar, this message translates to:
  /// **'نحتفظ بالتذكرة 10 أيام بعد رد الإدارة عليها لعرض الرد، وبعدها تُحذف تلقائيًا.'**
  String get supportTicketRetentionNotice;

  /// No description provided for @rpcErrorSupportInvalidKind.
  ///
  /// In ar, this message translates to:
  /// **'نوع الرسالة غير صحيح.'**
  String get rpcErrorSupportInvalidKind;

  /// No description provided for @rpcErrorSupportInvalidSubject.
  ///
  /// In ar, this message translates to:
  /// **'عنوان الموضوع يجب أن يكون بين 3 و120 حرفًا.'**
  String get rpcErrorSupportInvalidSubject;

  /// No description provided for @rpcErrorSupportInvalidBody.
  ///
  /// In ar, this message translates to:
  /// **'نص الرسالة يجب أن يكون بين 10 و4000 حرف.'**
  String get rpcErrorSupportInvalidBody;

  /// No description provided for @rpcErrorSupportInvalidCategory.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف المختار طويل جدًا.'**
  String get rpcErrorSupportInvalidCategory;

  /// No description provided for @rpcErrorSupportInvalidContact.
  ///
  /// In ar, this message translates to:
  /// **'تحقق من الاسم ورقم الهاتف (11 رقمًا يبدأ بـ 01).'**
  String get rpcErrorSupportInvalidContact;

  /// No description provided for @rpcErrorSupportInvalidAttachment.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من الصورة المرفقة. أعد رفعها وحاول مجددًا.'**
  String get rpcErrorSupportInvalidAttachment;

  /// No description provided for @rpcErrorSupportRateLimited.
  ///
  /// In ar, this message translates to:
  /// **'وصلت للحد الأقصى من الرسائل اليوم. حاول مرة أخرى لاحقًا.'**
  String get rpcErrorSupportRateLimited;

  /// No description provided for @rpcErrorSupportTicketNotFound.
  ///
  /// In ar, this message translates to:
  /// **'التذكرة غير موجودة أو ليست لك.'**
  String get rpcErrorSupportTicketNotFound;

  /// No description provided for @rpcErrorWorkplaceLocationRequired.
  ///
  /// In ar, this message translates to:
  /// **'حدّد موقع ورشتك على الخريطة أولًا.'**
  String get rpcErrorWorkplaceLocationRequired;

  /// No description provided for @rpcErrorRatingNotFound.
  ///
  /// In ar, this message translates to:
  /// **'التقييم غير موجود أو تم حذفه.'**
  String get rpcErrorRatingNotFound;

  /// No description provided for @rpcErrorRatingNotPending.
  ///
  /// In ar, this message translates to:
  /// **'تمت مراجعة هذا التقييم بالفعل.'**
  String get rpcErrorRatingNotPending;

  /// No description provided for @rpcErrorInvalidRatingDecision.
  ///
  /// In ar, this message translates to:
  /// **'قرار المراجعة غير صحيح.'**
  String get rpcErrorInvalidRatingDecision;

  /// No description provided for @rpcErrorPriceRevisionExists.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلب تعديل سعر لهذا الطلب بالفعل، ولا يمكن إرسال طلب آخر.'**
  String get rpcErrorPriceRevisionExists;

  /// No description provided for @rpcErrorPriceRevisionNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تعديل السعر في حالة الطلب الحالية.'**
  String get rpcErrorPriceRevisionNotAllowed;

  /// No description provided for @rpcErrorPriceRevisionPending.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن إكمال الطلب قبل حسم طلب تعديل السعر المعلّق.'**
  String get rpcErrorPriceRevisionPending;

  /// No description provided for @rpcErrorInvalidRevisionReason.
  ///
  /// In ar, this message translates to:
  /// **'اكتب سببًا واضحًا للتعديل (3 أحرف على الأقل).'**
  String get rpcErrorInvalidRevisionReason;

  /// No description provided for @rpcErrorRevisionNotFoundOrForbidden.
  ///
  /// In ar, this message translates to:
  /// **'طلب تعديل السعر غير موجود أو ليس لك صلاحية الوصول إليه.'**
  String get rpcErrorRevisionNotFoundOrForbidden;

  /// No description provided for @rpcErrorRevisionAlreadyDecided.
  ///
  /// In ar, this message translates to:
  /// **'تم حسم طلب تعديل السعر بالفعل.'**
  String get rpcErrorRevisionAlreadyDecided;

  /// No description provided for @rpcErrorInvalidRevisionChoice.
  ///
  /// In ar, this message translates to:
  /// **'الخيار غير صحيح. اختر الإكمال بالسعر الأصلي أو الانسحاب.'**
  String get rpcErrorInvalidRevisionChoice;

  /// No description provided for @rpcErrorUnauthenticated.
  ///
  /// In ar, this message translates to:
  /// **'يلزم تسجيل الدخول لعرض رسائلك.'**
  String get rpcErrorUnauthenticated;

  /// No description provided for @notificationTitleSosRequest.
  ///
  /// In ar, this message translates to:
  /// **'نداء نجدة فوري'**
  String get notificationTitleSosRequest;

  /// No description provided for @notificationBodySosRequest.
  ///
  /// In ar, this message translates to:
  /// **'عميل قريب يحتاج {service} الآن. اقبل أو ارفض فوراً.'**
  String notificationBodySosRequest(String service);

  /// No description provided for @notificationTitleSosAccepted.
  ///
  /// In ar, this message translates to:
  /// **'مزوّد في طريقك'**
  String get notificationTitleSosAccepted;

  /// No description provided for @notificationBodySosAccepted.
  ///
  /// In ar, this message translates to:
  /// **'تم قبول طلب النجدة، سيتصل بك المزوّد.'**
  String get notificationBodySosAccepted;

  /// No description provided for @notificationTitleSosFailed.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّد متاح'**
  String get notificationTitleSosFailed;

  /// No description provided for @notificationBodySosFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم يرد أي مزوّد على نداء النجدة. جرّب الأرقام المقترحة.'**
  String get notificationBodySosFailed;

  /// No description provided for @notificationTitleSosCancelled.
  ///
  /// In ar, this message translates to:
  /// **'أُلغي طلب النجدة'**
  String get notificationTitleSosCancelled;

  /// No description provided for @notificationBodySosCancelled.
  ///
  /// In ar, this message translates to:
  /// **'ألغى العميل طلب النجدة.'**
  String get notificationBodySosCancelled;

  /// No description provided for @notificationTitleSosProviderWithdrew.
  ///
  /// In ar, this message translates to:
  /// **'انسحب المزوّد'**
  String get notificationTitleSosProviderWithdrew;

  /// No description provided for @notificationBodySosProviderWithdrew.
  ///
  /// In ar, this message translates to:
  /// **'اعتذر المزوّد عن طلب النجدة. جرّب مزوّداً آخر أو اتصل بالأرقام المقترحة.'**
  String get notificationBodySosProviderWithdrew;

  /// No description provided for @sosScreenTitle.
  ///
  /// In ar, this message translates to:
  /// **'نجدة فورية'**
  String get sosScreenTitle;

  /// No description provided for @sosConsentTitle.
  ///
  /// In ar, this message translates to:
  /// **'قبل الإرسال'**
  String get sosConsentTitle;

  /// No description provided for @sosConsentBody.
  ///
  /// In ar, this message translates to:
  /// **'عند الموافقة سيرسل التطبيق موقعك ورقم هاتفك لأقرب مزوّد طوارئ مناسب لحالتك، ليتصل بك ويتأكد منها. التطبيق لا يتقاضى أي رسوم — السعر يُتفق عليه بينك وبين المزوّد.'**
  String get sosConsentBody;

  /// No description provided for @sosConsentAgree.
  ///
  /// In ar, this message translates to:
  /// **'موافق، ابحث عن مزوّد'**
  String get sosConsentAgree;

  /// No description provided for @sosGuideTitle.
  ///
  /// In ar, this message translates to:
  /// **'إزاي بتشتغل نجدة فورية؟'**
  String get sosGuideTitle;

  /// No description provided for @sosGuideIntro.
  ///
  /// In ar, this message translates to:
  /// **'نجدة فورية مش طلب عادي — هي أسرع طريق لونش وقتي في لحظة انك محتاجه فعلًا.'**
  String get sosGuideIntro;

  /// No description provided for @sosGuidePoint1.
  ///
  /// In ar, this message translates to:
  /// **'بتوافق إن التطبيق يبعت موقعك ورقمك، والموقع لازم يكون حديث عشان الونش يلاقيك على الطريق.'**
  String get sosGuidePoint1;

  /// No description provided for @sosGuidePoint2.
  ///
  /// In ar, this message translates to:
  /// **'الخادم يختار أقرب ونش مناسب ويبعتله الطلب — مش انت اللي بتدور على حد.'**
  String get sosGuidePoint2;

  /// No description provided for @sosGuidePoint3.
  ///
  /// In ar, this message translates to:
  /// **'لو مردّش خلال دقيقتين، الطلب يروح تلقائي لمزوّد تاني، ومحاولتين قبل ما يظهرلك أرقام أوناش مسجّلة.'**
  String get sosGuidePoint3;

  /// No description provided for @sosGuidePoint4.
  ///
  /// In ar, this message translates to:
  /// **'أول ما حد يقبل: اسمه ورقمه يظهروا وتكلمه على طول. السعر يتفق عليه بينكم — التطبيق مش بياخد رسوم.'**
  String get sosGuidePoint4;

  /// No description provided for @sosGuideClose.
  ///
  /// In ar, this message translates to:
  /// **'فهمت'**
  String get sosGuideClose;

  /// No description provided for @sosLocatingBody.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحديد موقعك بدقة…'**
  String get sosLocatingBody;

  /// No description provided for @sosLocationRequired.
  ///
  /// In ar, this message translates to:
  /// **'لازم تفعيل الموقع لإرسال النجدة. فعّل خدمة الموقع ثم أعد المحاولة.'**
  String get sosLocationRequired;

  /// No description provided for @sosOpenLocationSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح إعدادات الموقع'**
  String get sosOpenLocationSettings;

  /// No description provided for @sosProblemTitle.
  ///
  /// In ar, this message translates to:
  /// **'ما المشكلة؟'**
  String get sosProblemTitle;

  /// No description provided for @sosProblemFlatTire.
  ///
  /// In ar, this message translates to:
  /// **'عجلة مفرغة'**
  String get sosProblemFlatTire;

  /// No description provided for @sosProblemBattery.
  ///
  /// In ar, this message translates to:
  /// **'بطارية'**
  String get sosProblemBattery;

  /// No description provided for @sosProblemEngine.
  ///
  /// In ar, this message translates to:
  /// **'عطل موتور'**
  String get sosProblemEngine;

  /// No description provided for @sosProblemAccident.
  ///
  /// In ar, this message translates to:
  /// **'حادث'**
  String get sosProblemAccident;

  /// No description provided for @sosProblemOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get sosProblemOther;

  /// No description provided for @sosPreviewTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الإرسال'**
  String get sosPreviewTitle;

  /// No description provided for @sosPreviewBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُرسل الطلب الآن إلى هذا المزوّد. لو لم يرد خلال دقيقتين سنرسله تلقائياً لمزوّد آخر.'**
  String get sosPreviewBody;

  /// No description provided for @sosPreviewProvider.
  ///
  /// In ar, this message translates to:
  /// **'أفضل مزوّد مناسب لك'**
  String get sosPreviewProvider;

  /// المسافة منسّقة مسبقاً بالوحدة (م/كم) عبر formatApproxDistance.
  ///
  /// In ar, this message translates to:
  /// **'{distance}'**
  String sosPreviewDistance(String distance);

  /// No description provided for @sosPreviewEta.
  ///
  /// In ar, this message translates to:
  /// **'وصول تقديري ~{minutes} دقيقة'**
  String sosPreviewEta(String minutes);

  /// No description provided for @sosPreviewRating.
  ///
  /// In ar, this message translates to:
  /// **'{rating} ({count} تقييم)'**
  String sosPreviewRating(String rating, String count);

  /// No description provided for @sosPreviewCompleted.
  ///
  /// In ar, this message translates to:
  /// **'{count} طلب مكتمل'**
  String sosPreviewCompleted(String count);

  /// No description provided for @sosConfirmSend.
  ///
  /// In ar, this message translates to:
  /// **'أرسل النجدة'**
  String get sosConfirmSend;

  /// No description provided for @sosBack.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get sosBack;

  /// No description provided for @sosSearchingTitle.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ إرسال نداء النجدة…'**
  String get sosSearchingTitle;

  /// No description provided for @sosSearchingBody.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار رد المزوّد. المحاولة {attempt} من {total}.'**
  String sosSearchingBody(String attempt, String total);

  /// No description provided for @sosSearchingSeconds.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {seconds} ثانية'**
  String sosSearchingSeconds(String seconds);

  /// No description provided for @sosCancelRequest.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الطلب'**
  String get sosCancelRequest;

  /// No description provided for @sosCancelTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء نداء النجدة؟'**
  String get sosCancelTitle;

  /// No description provided for @sosCancelBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتوقف البحث عن مزوّد الآن.'**
  String get sosCancelBody;

  /// No description provided for @sosCancelYes.
  ///
  /// In ar, this message translates to:
  /// **'نعم، ألغِ'**
  String get sosCancelYes;

  /// No description provided for @sosCancelKeep.
  ///
  /// In ar, this message translates to:
  /// **'استمرار البحث'**
  String get sosCancelKeep;

  /// No description provided for @sosNoProvidersTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّد متاح الآن'**
  String get sosNoProvidersTitle;

  /// No description provided for @sosNoProvidersBody.
  ///
  /// In ar, this message translates to:
  /// **'جرّب الاتصال بأحد الأرقام المسجّلة في التطبيق، أو أعد المحاولة بعد قليل.'**
  String get sosNoProvidersBody;

  /// No description provided for @sosFallbackTitle.
  ///
  /// In ar, this message translates to:
  /// **'أرقام أوناش مسجّلة'**
  String get sosFallbackTitle;

  /// No description provided for @sosCall.
  ///
  /// In ar, this message translates to:
  /// **'اتصال'**
  String get sosCall;

  /// No description provided for @sosCallFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح تطبيق الاتصال على جهازك'**
  String get sosCallFailed;

  /// No description provided for @sosRetry.
  ///
  /// In ar, this message translates to:
  /// **'أعد المحاولة'**
  String get sosRetry;

  /// No description provided for @sosAcceptedTitle.
  ///
  /// In ar, this message translates to:
  /// **'اطمّن، مزوّد في طريقه إليك'**
  String get sosAcceptedTitle;

  /// No description provided for @sosAcceptedBody.
  ///
  /// In ar, this message translates to:
  /// **'تم إبلاغ المزوّد بموقعك. يمكنك الاتصال به للتأكد ومتابعة وصوله.'**
  String get sosAcceptedBody;

  /// No description provided for @sosEta.
  ///
  /// In ar, this message translates to:
  /// **'يصل خلال ~{minutes} دقيقة'**
  String sosEta(String minutes);

  /// No description provided for @sosEtaUnknown.
  ///
  /// In ar, this message translates to:
  /// **'وقت الوصول غير محدد'**
  String get sosEtaUnknown;

  /// No description provided for @sosCallProvider.
  ///
  /// In ar, this message translates to:
  /// **'اتصال بالمزوّد'**
  String get sosCallProvider;

  /// No description provided for @sosOpenTracking.
  ///
  /// In ar, this message translates to:
  /// **'متابعة الطلب'**
  String get sosOpenTracking;

  /// No description provided for @sosLocationSharingOn.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة موقعك مع المزوّد مفعّلة أثناء الرحلة.'**
  String get sosLocationSharingOn;

  /// No description provided for @sosActiveTitle.
  ///
  /// In ar, this message translates to:
  /// **'لديك طلب نجدة نشط'**
  String get sosActiveTitle;

  /// No description provided for @sosActiveSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لمتابعة الطلب'**
  String get sosActiveSubtitle;

  /// No description provided for @sosProviderFallbackName.
  ///
  /// In ar, this message translates to:
  /// **'مزوّد نجدة'**
  String get sosProviderFallbackName;

  /// No description provided for @sosIncomingTitle.
  ///
  /// In ar, this message translates to:
  /// **'نداء نجدة فوري'**
  String get sosIncomingTitle;

  /// No description provided for @sosIncomingDistance.
  ///
  /// In ar, this message translates to:
  /// **'{distance} عنك'**
  String sosIncomingDistance(String distance);

  /// No description provided for @sosIncomingProblem.
  ///
  /// In ar, this message translates to:
  /// **'المشكلة: {problem}'**
  String sosIncomingProblem(String problem);

  /// No description provided for @sosIncomingNoProblem.
  ///
  /// In ar, this message translates to:
  /// **'العميل في حاجة لنجدة فورية'**
  String get sosIncomingNoProblem;

  /// No description provided for @sosIncomingAccept.
  ///
  /// In ar, this message translates to:
  /// **'قبول والتحرك فوراً'**
  String get sosIncomingAccept;

  /// No description provided for @sosIncomingDecline.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get sosIncomingDecline;

  /// No description provided for @sosEtaChooseTitle.
  ///
  /// In ar, this message translates to:
  /// **'وقت الوصول المتوقع'**
  String get sosEtaChooseTitle;

  /// No description provided for @sosEtaChip.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String sosEtaChip(String minutes);

  /// No description provided for @sosIncomingHint.
  ///
  /// In ar, this message translates to:
  /// **'بعد القبول يتاح لك رقم العميل، ويرى هو أنك في الطريق إليه.'**
  String get sosIncomingHint;

  /// No description provided for @sosIncomingOfferExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مدة هذا العرض'**
  String get sosIncomingOfferExpired;

  /// No description provided for @sosIncomingAcceptedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم القبول — العميل في انتظارك'**
  String get sosIncomingAcceptedTitle;

  /// No description provided for @sosIncomingOwnerPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم العميل'**
  String get sosIncomingOwnerPhone;

  /// No description provided for @sosIncomingOpenMap.
  ///
  /// In ar, this message translates to:
  /// **'فتح المسار'**
  String get sosIncomingOpenMap;

  /// No description provided for @sosIncomingDone.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get sosIncomingDone;

  /// No description provided for @sosIncomingCardSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نداء نجدة — اقبل أو ارفض فوراً'**
  String get sosIncomingCardSubtitle;

  /// No description provided for @sosIncomingCardOpen.
  ///
  /// In ar, this message translates to:
  /// **'عرض النداء'**
  String get sosIncomingCardOpen;

  /// No description provided for @sosProviderWithdrawAction.
  ///
  /// In ar, this message translates to:
  /// **'الانسحاب من الطلب'**
  String get sosProviderWithdrawAction;

  /// No description provided for @sosProviderWithdrawTitle.
  ///
  /// In ar, this message translates to:
  /// **'الانسحاب من نداء النجدة؟'**
  String get sosProviderWithdrawTitle;

  /// No description provided for @sosProviderWithdrawBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُخطَر العميل فوراً ويستمر في البحث عن مزوّد آخر. لا يمكن التراجع.'**
  String get sosProviderWithdrawBody;

  /// No description provided for @sosProviderWithdrawConfirm.
  ///
  /// In ar, this message translates to:
  /// **'نعم، انسحب'**
  String get sosProviderWithdrawConfirm;

  /// No description provided for @sosProviderWithdrawDone.
  ///
  /// In ar, this message translates to:
  /// **'تم الانسحاب — أُخطر العميل'**
  String get sosProviderWithdrawDone;

  /// No description provided for @sosLiveLocationLabel.
  ///
  /// In ar, this message translates to:
  /// **'موقع العميل الآن'**
  String get sosLiveLocationLabel;

  /// No description provided for @sosLiveUpdatedNow.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث الآن'**
  String get sosLiveUpdatedNow;

  /// No description provided for @sosLiveUpdatedMinutes.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث قبل {minutes} دقيقة'**
  String sosLiveUpdatedMinutes(Object minutes);

  /// No description provided for @sosAutoUpdating.
  ///
  /// In ar, this message translates to:
  /// **'الحالة تتحدّث تلقائياً كل ثانية'**
  String get sosAutoUpdating;

  /// No description provided for @sosTrackingTitle.
  ///
  /// In ar, this message translates to:
  /// **'متابعة نداء النجدة'**
  String get sosTrackingTitle;

  /// No description provided for @sosTrackingLive.
  ///
  /// In ar, this message translates to:
  /// **'مباشر'**
  String get sosTrackingLive;

  /// No description provided for @sosTrackingEnded.
  ///
  /// In ar, this message translates to:
  /// **'انتهى'**
  String get sosTrackingEnded;

  /// No description provided for @sosTrackingDone.
  ///
  /// In ar, this message translates to:
  /// **'مكتمل'**
  String get sosTrackingDone;

  /// No description provided for @sosTrackingSearchingTitle.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ البحث عن مزوّد نجدة'**
  String get sosTrackingSearchingTitle;

  /// No description provided for @sosTrackingSearchingBody.
  ///
  /// In ar, this message translates to:
  /// **'نوزّع النداء على أقرب مزوّد متاح، ونحدّث هذه الصفحة فور ردّه.'**
  String get sosTrackingSearchingBody;

  /// No description provided for @sosTrackingSentTitle.
  ///
  /// In ar, this message translates to:
  /// **'النداء عند مزوّد نجدة'**
  String get sosTrackingSentTitle;

  /// No description provided for @sosTrackingSentBody.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار ردّه الآن. لو لم يرد ينتقل النداء تلقائياً لمزوّد آخر.'**
  String get sosTrackingSentBody;

  /// No description provided for @sosTrackingOnWayTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد في طريقه إليك'**
  String get sosTrackingOnWayTitle;

  /// No description provided for @sosTrackingOnWayBody.
  ///
  /// In ar, this message translates to:
  /// **'موقعك يُشارك مع المزوّد أثناء الطريق، ويمكنك الاتصال به من هنا.'**
  String get sosTrackingOnWayBody;

  /// No description provided for @sosTrackingWithdrawnTitle.
  ///
  /// In ar, this message translates to:
  /// **'انسحب المزوّد من النداء'**
  String get sosTrackingWithdrawnTitle;

  /// No description provided for @sosTrackingWithdrawnBody.
  ///
  /// In ar, this message translates to:
  /// **'اعتذر المزوّد بعد قبول النداء. أرسل نداءً جديداً أو تواصل بالأرقام المسجّلة.'**
  String get sosTrackingWithdrawnBody;

  /// No description provided for @sosTrackingCancelledTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء النداء'**
  String get sosTrackingCancelledTitle;

  /// No description provided for @sosTrackingCancelledBody.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّد نشط على هذا النداء الآن.'**
  String get sosTrackingCancelledBody;

  /// No description provided for @sosTrackingCompletedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام نداء النجدة'**
  String get sosTrackingCompletedTitle;

  /// No description provided for @sosTrackingCompletedBody.
  ///
  /// In ar, this message translates to:
  /// **'نتمنى أن تكون بخير. يمكنك تقييم تجربتك مع المزوّد من صفحة الطلب.'**
  String get sosTrackingCompletedBody;

  /// No description provided for @sosTrackingStepSent.
  ///
  /// In ar, this message translates to:
  /// **'إرسال النداء'**
  String get sosTrackingStepSent;

  /// No description provided for @sosTrackingStepAccepted.
  ///
  /// In ar, this message translates to:
  /// **'قبول المزوّد'**
  String get sosTrackingStepAccepted;

  /// No description provided for @sosTrackingStepDone.
  ///
  /// In ar, this message translates to:
  /// **'إتمام الخدمة'**
  String get sosTrackingStepDone;

  /// No description provided for @sosTrackingProviderLabel.
  ///
  /// In ar, this message translates to:
  /// **'مزوّد النجدة'**
  String get sosTrackingProviderLabel;

  /// No description provided for @sosTrackingNewCall.
  ///
  /// In ar, this message translates to:
  /// **'أرسل نداء نجدة جديد'**
  String get sosTrackingNewCall;

  /// No description provided for @sosOrderProblemLabel.
  ///
  /// In ar, this message translates to:
  /// **'المشكلة'**
  String get sosOrderProblemLabel;

  /// No description provided for @sosOrderLocationLabel.
  ///
  /// In ar, this message translates to:
  /// **'الموقع'**
  String get sosOrderLocationLabel;

  /// No description provided for @sosOrderVehicleLabel.
  ///
  /// In ar, this message translates to:
  /// **'السيارة'**
  String get sosOrderVehicleLabel;

  /// No description provided for @rpcErrorActiveOrderExists.
  ///
  /// In ar, this message translates to:
  /// **'لديك طلب نشط بالفعل. تابع طلبك الحالي قبل إرسال نجدة جديدة.'**
  String get rpcErrorActiveOrderExists;

  /// No description provided for @rpcErrorActiveOrderLimit.
  ///
  /// In ar, this message translates to:
  /// **'لديك طلبان نشطان بالفعل — تابع أحدهما قبل إرسال طلب جديد.'**
  String get rpcErrorActiveOrderLimit;

  /// No description provided for @activeOrderBusyTitle.
  ///
  /// In ar, this message translates to:
  /// **'عندك طلب شغّال دلوقتي'**
  String get activeOrderBusyTitle;

  /// No description provided for @activeOrderBusyBody.
  ///
  /// In ar, this message translates to:
  /// **'فيه طلب نشط على الحساب ده. تابع الطلب الحالي، أو ابدأ طلب جديد لو المشكلة في عربية تانية.'**
  String get activeOrderBusyBody;

  /// No description provided for @activeOrderBusyFollow.
  ///
  /// In ar, this message translates to:
  /// **'متابعة الطلب'**
  String get activeOrderBusyFollow;

  /// No description provided for @activeOrderBusyProceed.
  ///
  /// In ar, this message translates to:
  /// **'طلب جديد'**
  String get activeOrderBusyProceed;

  /// No description provided for @activeOrderSameVehicleTitle.
  ///
  /// In ar, this message translates to:
  /// **'العربية دي عليها طلب نشط'**
  String get activeOrderSameVehicleTitle;

  /// No description provided for @activeOrderSameVehicleBody.
  ///
  /// In ar, this message translates to:
  /// **'ما ينفعش يتبعت لنفس العربية طلبين في نفس الوقت — تابع الطلب الشغّال لحد ما يخلص.'**
  String get activeOrderSameVehicleBody;

  /// No description provided for @activeOrderLimitTitle.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لحد الطلبات النشطة'**
  String get activeOrderLimitTitle;

  /// No description provided for @activeOrderOk.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get activeOrderOk;

  /// No description provided for @rpcErrorProviderLocationStale.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن إتمام الطلب: فعّل خدمة الموقع واترك التطبيق مفتوحًا حتى يتحدّث موقعك ثم أعد المحاولة.'**
  String get rpcErrorProviderLocationStale;

  /// No description provided for @rpcErrorOwnerLocationStale.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن إتمام الطلب الآن لأن العميل لا يشارك موقعه. تواصل معه لتفعيل الموقع ثم أعد المحاولة.'**
  String get rpcErrorOwnerLocationStale;

  /// No description provided for @rpcErrorSosNoProviders.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مزوّد متاح الآن في نطاقك. جرّب الاتصال بأحد الأرقام المقترحة.'**
  String get rpcErrorSosNoProviders;

  /// No description provided for @rpcErrorSosOfferExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مدة هذا العرض. سيُرسل الطلب لمزوّد آخر تلقائياً.'**
  String get rpcErrorSosOfferExpired;

  /// No description provided for @rpcErrorInvalidEta.
  ///
  /// In ar, this message translates to:
  /// **'وقت الوصول غير صالح. اختر أحد الخيارات المتاحة.'**
  String get rpcErrorInvalidEta;

  /// No description provided for @rpcErrorNotSosOrder.
  ///
  /// In ar, this message translates to:
  /// **'هذا الطلب ليس طلب نجدة فورية.'**
  String get rpcErrorNotSosOrder;

  /// No description provided for @rpcErrorInvalidLatitude.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد موقعك بدقة. فعّل الموقع وأعد المحاولة.'**
  String get rpcErrorInvalidLatitude;

  /// No description provided for @rpcErrorInvalidLongitude.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد موقعك بدقة. فعّل الموقع وأعد المحاولة.'**
  String get rpcErrorInvalidLongitude;

  /// No description provided for @rpcErrorServiceUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'خدمة النجدة غير متاحة حالياً. حاول بعد قليل.'**
  String get rpcErrorServiceUnavailable;

  /// No description provided for @rpcErrorOfferNotAcknowledged.
  ///
  /// In ar, this message translates to:
  /// **'أقرّ أولاً بما ذكره المزوّد قبل قبول السعر.'**
  String get rpcErrorOfferNotAcknowledged;

  /// No description provided for @rpcErrorReportAlreadySubmitted.
  ///
  /// In ar, this message translates to:
  /// **'سبق أن أرسلت بلاغًا عن هذا الطلب، وهو قيد المراجعة.'**
  String get rpcErrorReportAlreadySubmitted;

  /// No description provided for @rpcErrorReportBodyTooShort.
  ///
  /// In ar, this message translates to:
  /// **'اكتب تفاصيل أوضح للمشكلة (10 أحرف على الأقل).'**
  String get rpcErrorReportBodyTooShort;

  /// No description provided for @rpcErrorOrderNotReportable.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن الإبلاغ عن هذا الطلب في حالته الحالية.'**
  String get rpcErrorOrderNotReportable;

  /// No description provided for @rpcErrorNotReportParticipant.
  ///
  /// In ar, this message translates to:
  /// **'هذا الطلب ليس لك، لا يمكنك الإبلاغ عنه.'**
  String get rpcErrorNotReportParticipant;

  /// No description provided for @rpcErrorRejectReasonInvalid.
  ///
  /// In ar, this message translates to:
  /// **'سبب الرفض غير صالح. اختر أحد الأسباب أو ارفض بدون سبب.'**
  String get rpcErrorRejectReasonInvalid;

  /// No description provided for @rpcErrorRejectionNotFound.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد رفض مسجَّل لهذا الطلب، أو ليس لك صلاحية عرض سببه.'**
  String get rpcErrorRejectionNotFound;

  /// No description provided for @rejectReasonTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفض عرض السعر؟'**
  String get rejectReasonTitle;

  /// No description provided for @rejectReasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'سبب الرفض (اختياري)'**
  String get rejectReasonLabel;

  /// No description provided for @rejectReasonPriceHigh.
  ///
  /// In ar, this message translates to:
  /// **'السعر غالي'**
  String get rejectReasonPriceHigh;

  /// No description provided for @rejectReasonRatingsLow.
  ///
  /// In ar, this message translates to:
  /// **'تقييمات المزوّد قليلة'**
  String get rejectReasonRatingsLow;

  /// No description provided for @rejectReasonDurationLong.
  ///
  /// In ar, this message translates to:
  /// **'المدة طويلة'**
  String get rejectReasonDurationLong;

  /// No description provided for @rejectReasonDistanceFar.
  ///
  /// In ar, this message translates to:
  /// **'المسافة بعيدة'**
  String get rejectReasonDistanceFar;

  /// No description provided for @rejectReasonOther.
  ///
  /// In ar, this message translates to:
  /// **'سبب آخر'**
  String get rejectReasonOther;

  /// No description provided for @rejectReasonNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب السبب في سطرين، بيساعد المزوّد يفهم.'**
  String get rejectReasonNoteHint;

  /// No description provided for @rejectReasonOptionalHint.
  ///
  /// In ar, this message translates to:
  /// **'مش إلزامي، لكن لما تكتب السبب المزوّد يعرف يظبّط عرضه بعد كده.'**
  String get rejectReasonOptionalHint;

  /// No description provided for @rejectReasonConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الرفض'**
  String get rejectReasonConfirm;

  /// No description provided for @rejectReasonSkip.
  ///
  /// In ar, this message translates to:
  /// **'رفض بدون سبب'**
  String get rejectReasonSkip;

  /// No description provided for @providerRejectionReason.
  ///
  /// In ar, this message translates to:
  /// **'سبب رفض العميل'**
  String get providerRejectionReason;

  /// No description provided for @splashSessionCheckFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من جلستك بسبب مشكلة في الاتصال. جلستك محفوظة — جرّب تاني.'**
  String get splashSessionCheckFailed;

  /// No description provided for @reportOrderAction.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن مشكلة في هذا الطلب'**
  String get reportOrderAction;

  /// No description provided for @reportSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن مشكلة'**
  String get reportSheetTitle;

  /// No description provided for @reportSheetSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بلاغك يصل لإدارة محور فقط. الطرف الآخر لا يعرف بيه إلا بعد ما الإدارة تراجع البلاغ وتتأكد منه.'**
  String get reportSheetSubtitle;

  /// No description provided for @reportCategoryLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع المشكلة'**
  String get reportCategoryLabel;

  /// No description provided for @reportBodyLabel.
  ///
  /// In ar, this message translates to:
  /// **'اكتب ما حدث بالتفصيل'**
  String get reportBodyLabel;

  /// No description provided for @reportBodyHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: المزوّد طلب مبلغ أكبر من السعر المتفق عليه عند الوصول.'**
  String get reportBodyHint;

  /// No description provided for @reportSubmit.
  ///
  /// In ar, this message translates to:
  /// **'إرسال البلاغ'**
  String get reportSubmit;

  /// No description provided for @reportSending.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ إرسال البلاغ…'**
  String get reportSending;

  /// No description provided for @reportSentTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال بلاغك'**
  String get reportSentTitle;

  /// No description provided for @reportSentBody.
  ///
  /// In ar, this message translates to:
  /// **'الإدارة هتراجع البلاغ وتتخذ الإجراء المناسب، ومش هيتم إبلاغ الطرف الآخر قبل التأكد منه.'**
  String get reportSentBody;

  /// No description provided for @reportCategoryNoShow.
  ///
  /// In ar, this message translates to:
  /// **'عدم الحضور في الميعاد'**
  String get reportCategoryNoShow;

  /// No description provided for @reportCategoryPriceMismatch.
  ///
  /// In ar, this message translates to:
  /// **'السعر مختلف عن المتفق عليه'**
  String get reportCategoryPriceMismatch;

  /// No description provided for @reportCategoryWrongService.
  ///
  /// In ar, this message translates to:
  /// **'خدمة مختلفة عن المطلوب'**
  String get reportCategoryWrongService;

  /// No description provided for @reportCategoryRude.
  ///
  /// In ar, this message translates to:
  /// **'تعامل غير لائق'**
  String get reportCategoryRude;

  /// No description provided for @reportCategorySafety.
  ///
  /// In ar, this message translates to:
  /// **'خطر على السلامة'**
  String get reportCategorySafety;

  /// No description provided for @reportCategoryFraud.
  ///
  /// In ar, this message translates to:
  /// **'نصب أو احتيال'**
  String get reportCategoryFraud;

  /// No description provided for @reportCategoryOther.
  ///
  /// In ar, this message translates to:
  /// **'مشكلة أخرى'**
  String get reportCategoryOther;

  /// No description provided for @standardsAction.
  ///
  /// In ar, this message translates to:
  /// **'معايير الاستخدام'**
  String get standardsAction;

  /// No description provided for @termsAcceptanceTitle.
  ///
  /// In ar, this message translates to:
  /// **'قواعد استخدام محور'**
  String get termsAcceptanceTitle;

  /// No description provided for @termsAcceptanceBody.
  ///
  /// In ar, this message translates to:
  /// **'قبل ما تبدأ، اطّلع على شروط الاستخدام وسياسة الخصوصية ومعايير الاستخدام. ضغطك على «موافق» معناه إنك قرأتها وبتلتزم بيها.'**
  String get termsAcceptanceBody;

  /// No description provided for @termsAcceptancePoint1.
  ///
  /// In ar, this message translates to:
  /// **'تعامل باحترام مع الطرف الآخر، والبلاغات الكاذبة ليها إجراء.'**
  String get termsAcceptancePoint1;

  /// No description provided for @termsAcceptancePoint2.
  ///
  /// In ar, this message translates to:
  /// **'اكتب بيانات صحيحة عن العربية والعطل — الإدارة بتوثّق التقييمات والطلبات.'**
  String get termsAcceptancePoint2;

  /// No description provided for @termsAcceptancePoint3.
  ///
  /// In ar, this message translates to:
  /// **'الأدمن بيراجع الشكاوى والتقييمات، وبياناتك محفوظة حسب سياسة الخصوصية.'**
  String get termsAcceptancePoint3;

  /// No description provided for @termsAcceptanceAgree.
  ///
  /// In ar, this message translates to:
  /// **'موافق على القواعد'**
  String get termsAcceptanceAgree;

  /// No description provided for @termsAcceptedCta.
  ///
  /// In ar, this message translates to:
  /// **'تم الإقرار، يلا نبدأ'**
  String get termsAcceptedCta;

  /// No description provided for @standardsTitle.
  ///
  /// In ar, this message translates to:
  /// **'معايير الاستخدام'**
  String get standardsTitle;

  /// No description provided for @standardsOwnerIntro.
  ///
  /// In ar, this message translates to:
  /// **'أنت مالك سيارة بتستخدم محور لطلب مساعدة على الطريق. المعايير دي التزاماتك الأساسية، ومخالفتها ممكن تؤدي لتحذير ثم حظر مؤقت أو دائم.'**
  String get standardsOwnerIntro;

  /// No description provided for @standardsOwnerRule1Title.
  ///
  /// In ar, this message translates to:
  /// **'وصف صادق للمشكلة'**
  String get standardsOwnerRule1Title;

  /// No description provided for @standardsOwnerRule1Body.
  ///
  /// In ar, this message translates to:
  /// **'اكتب وصفًا حقيقيًا للمشكلة والموقع. البلاغات الكاذبة تضر المزوّدين وتعرّض حسابك للتحذير.'**
  String get standardsOwnerRule1Body;

  /// No description provided for @standardsOwnerRule2Title.
  ///
  /// In ar, this message translates to:
  /// **'التزام بالميعاد'**
  String get standardsOwnerRule2Title;

  /// No description provided for @standardsOwnerRule2Body.
  ///
  /// In ar, this message translates to:
  /// **'خلّي هاتفك متاحًا للرد على المزوّد، ولو مش هتقدر تستقبله ألغِ الطلب قبل تأكيد السعر.'**
  String get standardsOwnerRule2Body;

  /// No description provided for @standardsOwnerRule3Title.
  ///
  /// In ar, this message translates to:
  /// **'حدود الطلبات النشطة'**
  String get standardsOwnerRule3Title;

  /// No description provided for @standardsOwnerRule3Body.
  ///
  /// In ar, this message translates to:
  /// **'التزم بحدود الطلبات النشطة. الطلبات الزائدة في نفس الوقت بتمنع مزوّدين حقيقيين من خدمة غيرك.'**
  String get standardsOwnerRule3Body;

  /// No description provided for @standardsOwnerRule4Title.
  ///
  /// In ar, this message translates to:
  /// **'الالتزام بالسعر المتفق عليه'**
  String get standardsOwnerRule4Title;

  /// No description provided for @standardsOwnerRule4Body.
  ///
  /// In ar, this message translates to:
  /// **'بعد ما توافق على عرض السعر، السعر ملزم. مطالبة المزوّد بسعر أقل عند الوصول مخالفة.'**
  String get standardsOwnerRule4Body;

  /// No description provided for @standardsOwnerRule5Title.
  ///
  /// In ar, this message translates to:
  /// **'الدفع المباشر'**
  String get standardsOwnerRule5Title;

  /// No description provided for @standardsOwnerRule5Body.
  ///
  /// In ar, this message translates to:
  /// **'الدفع بيتم بينك وبين المزوّد بعد إتمام الخدمة. التطبيق لا يتحصل رسومًا منك.'**
  String get standardsOwnerRule5Body;

  /// No description provided for @standardsOwnerRule6Title.
  ///
  /// In ar, this message translates to:
  /// **'تعامل محترم'**
  String get standardsOwnerRule6Title;

  /// No description provided for @standardsOwnerRule6Body.
  ///
  /// In ar, this message translates to:
  /// **'الاختلاف في السعر أو وقت الوصول يُحل بالحوار. السب أو التهديد أو الإيذاء ممنوع تمامًا.'**
  String get standardsOwnerRule6Body;

  /// No description provided for @standardsProviderIntro.
  ///
  /// In ar, this message translates to:
  /// **'أنت مقدّم خدمة على محور، والعميل بيعتمد عليك في موقف صعب. المعايير دي التزاماتك الأساسية، ومخالفتها ممكن تؤدي لتحذير ثم حظر مؤقت أو دائم.'**
  String get standardsProviderIntro;

  /// No description provided for @standardsProviderRule1Title.
  ///
  /// In ar, this message translates to:
  /// **'سعر صادق'**
  String get standardsProviderRule1Title;

  /// No description provided for @standardsProviderRule1Body.
  ///
  /// In ar, this message translates to:
  /// **'اذكر في عرض السعر كل التكاليف المتوقعة. تغيير السعر عند الوصول بعد التأكيد مخالفة.'**
  String get standardsProviderRule1Body;

  /// No description provided for @standardsProviderRule2Title.
  ///
  /// In ar, this message translates to:
  /// **'حضور في الميعاد'**
  String get standardsProviderRule2Title;

  /// No description provided for @standardsProviderRule2Body.
  ///
  /// In ar, this message translates to:
  /// **'اقبل الطلبات اللي تقدر توصلها في الميعاد اللي كتبته. الرفض بعد القبول أو عدم الحضور يضر العميل.'**
  String get standardsProviderRule2Body;

  /// No description provided for @standardsProviderRule3Title.
  ///
  /// In ar, this message translates to:
  /// **'موقعك محدّث'**
  String get standardsProviderRule3Title;

  /// No description provided for @standardsProviderRule3Body.
  ///
  /// In ar, this message translates to:
  /// **'سيب التطبيق مفتوحًا وخدمة الموقع شغالة وأنت متصل، عشان الطلبات توصلك بدقة.'**
  String get standardsProviderRule3Body;

  /// No description provided for @standardsProviderRule4Title.
  ///
  /// In ar, this message translates to:
  /// **'مطابقة العرض للخدمة'**
  String get standardsProviderRule4Title;

  /// No description provided for @standardsProviderRule4Body.
  ///
  /// In ar, this message translates to:
  /// **'الصور والملاحظات لازم تعكس الحالة الحقيقية للمشكلة والخدمة اللي هتقدمها.'**
  String get standardsProviderRule4Body;

  /// No description provided for @standardsProviderRule5Title.
  ///
  /// In ar, this message translates to:
  /// **'احترام العميل'**
  String get standardsProviderRule5Title;

  /// No description provided for @standardsProviderRule5Body.
  ///
  /// In ar, this message translates to:
  /// **'ممنوع السب أو التهديد أو الإلحاح خارج نطاق الطلب.'**
  String get standardsProviderRule5Body;

  /// No description provided for @standardsProviderRule6Title.
  ///
  /// In ar, this message translates to:
  /// **'خصوصية بيانات العميل'**
  String get standardsProviderRule6Title;

  /// No description provided for @standardsProviderRule6Body.
  ///
  /// In ar, this message translates to:
  /// **'رقم العميل وبياناته تُستخدم لتنفيذ الطلب فقط، وممنوع حفظها أو مشاركتها أو مراسلته بعد انتهاء الطلب.'**
  String get standardsProviderRule6Body;

  /// No description provided for @standardsProviderRule7Title.
  ///
  /// In ar, this message translates to:
  /// **'توثيق الخدمة داخل الطلب'**
  String get standardsProviderRule7Title;

  /// No description provided for @standardsProviderRule7Body.
  ///
  /// In ar, this message translates to:
  /// **'نفّذ الخدمة داخل الطلب المسجّل في محور. إلغاء الطلب وتحويله لاتفاق خارج المنصة يمنع حماية الطرفين.'**
  String get standardsProviderRule7Body;

  /// No description provided for @standardsReviewTitle.
  ///
  /// In ar, this message translates to:
  /// **'المراجعة والإجراءات'**
  String get standardsReviewTitle;

  /// No description provided for @standardsReviewNote.
  ///
  /// In ar, this message translates to:
  /// **'إدارة محور تراجع كل بلاغ بنفسها قبل أي إجراء، والتحذير لا يُرسل إلا بعد تأكيد البلاغ.'**
  String get standardsReviewNote;

  /// No description provided for @warningsSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحذيرات الحساب'**
  String get warningsSectionTitle;

  /// No description provided for @warningCardLabel.
  ///
  /// In ar, this message translates to:
  /// **'تحذير'**
  String get warningCardLabel;

  /// No description provided for @warningsReviewHint.
  ///
  /// In ar, this message translates to:
  /// **'راجع معايير الاستخدام والتزم بها لتجنّب حظر الحساب.'**
  String get warningsReviewHint;

  /// No description provided for @warningsLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل التحذيرات.'**
  String get warningsLoadFailed;

  /// No description provided for @blockProviderAction.
  ///
  /// In ar, this message translates to:
  /// **'حظر هذا المزوّد'**
  String get blockProviderAction;

  /// No description provided for @blockProviderDone.
  ///
  /// In ar, this message translates to:
  /// **'تم حظر المزوّد'**
  String get blockProviderDone;

  /// No description provided for @blockProviderFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حظر المزوّد. حاول مرة أخرى.'**
  String get blockProviderFailed;

  /// No description provided for @errCannotBlockSelf.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكنك حظر نفسك.'**
  String get errCannotBlockSelf;

  /// No description provided for @blockedProvidersTitle.
  ///
  /// In ar, this message translates to:
  /// **'المحظورون'**
  String get blockedProvidersTitle;

  /// No description provided for @blockedProvidersEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حد محظور'**
  String get blockedProvidersEmptyTitle;

  /// No description provided for @blockedProvidersEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'لو حظرت مزوّدًا هيختفي من القوائم والخريطة، وتقدر تلغي الحظر من هنا في أي وقت.'**
  String get blockedProvidersEmptyBody;

  /// No description provided for @blockedProvidersLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل قائمة المحظورين.'**
  String get blockedProvidersLoadFailed;

  /// No description provided for @unblockAction.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الحظر'**
  String get unblockAction;

  /// No description provided for @unblockConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء حظر المزوّد؟'**
  String get unblockConfirmTitle;

  /// No description provided for @unblockConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'هيظهر لك تاني في القوائم والخريطة.'**
  String get unblockConfirmBody;

  /// No description provided for @unblockDone.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الحظر'**
  String get unblockDone;

  /// No description provided for @unblockFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إلغاء الحظر. حاول مرة أخرى.'**
  String get unblockFailed;

  /// No description provided for @notificationImageUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الصورة'**
  String get notificationImageUnavailable;

  /// No description provided for @openLink.
  ///
  /// In ar, this message translates to:
  /// **'فتح الرابط'**
  String get openLink;

  /// No description provided for @notificationTitleAccountWarning.
  ///
  /// In ar, this message translates to:
  /// **'تحذير من إدارة محور'**
  String get notificationTitleAccountWarning;

  /// No description provided for @notificationBodyAccountWarning.
  ///
  /// In ar, this message translates to:
  /// **'تلقّيت تحذيرًا بسبب مخالفة معايير الاستخدام في أحد طلباتك. راجع معايير الاستخدام والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب.'**
  String get notificationBodyAccountWarning;

  /// No description provided for @notificationTitleReportReviewed.
  ///
  /// In ar, this message translates to:
  /// **'تمت مراجعة بلاغك'**
  String get notificationTitleReportReviewed;

  /// No description provided for @notificationBodyReportReviewedConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'راجعت الإدارة بلاغك وتأكدت منه، وتم اتخاذ الإجراء المناسب. شكرًا لمساعدتك في الحفاظ على محور.'**
  String get notificationBodyReportReviewedConfirmed;

  /// No description provided for @notificationBodyReportReviewedDismissed.
  ///
  /// In ar, this message translates to:
  /// **'راجعت الإدارة بلاغك ولم يتأكد وجود مخالفة تستدعي إجراءً. شكرًا لتواصلك.'**
  String get notificationBodyReportReviewedDismissed;

  /// No description provided for @notificationTitleSupportReply.
  ///
  /// In ar, this message translates to:
  /// **'رد على تذكرتك'**
  String get notificationTitleSupportReply;

  /// No description provided for @notificationBodySupportReply.
  ///
  /// In ar, this message translates to:
  /// **'ردّت الإدارة على تذكرتك «{subject}». اضغط لعرض الرد.'**
  String notificationBodySupportReply(String subject);

  /// No description provided for @notificationBodySupportReplyNoSubject.
  ///
  /// In ar, this message translates to:
  /// **'ردّت الإدارة على تذكرتك. اضغط لعرض الرد.'**
  String get notificationBodySupportReplyNoSubject;

  /// No description provided for @notificationTitleJoinRequest.
  ///
  /// In ar, this message translates to:
  /// **'طلب انضمام سواق'**
  String get notificationTitleJoinRequest;

  /// No description provided for @notificationBodyJoinRequest.
  ///
  /// In ar, this message translates to:
  /// **'{driverName} يطلب الانضمام لمؤسستك.'**
  String notificationBodyJoinRequest(String driverName);

  /// No description provided for @notificationBodyJoinRequestGeneric.
  ///
  /// In ar, this message translates to:
  /// **'سواق يطلب الانضمام لمؤسستك.'**
  String get notificationBodyJoinRequestGeneric;

  /// No description provided for @notificationTitleJoinApproved.
  ///
  /// In ar, this message translates to:
  /// **'تم قبول انضمامك'**
  String get notificationTitleJoinApproved;

  /// No description provided for @notificationBodyJoinApproved.
  ///
  /// In ar, this message translates to:
  /// **'وافقت {orgName} على انضمامك — وحدتك: {unitLabel}.'**
  String notificationBodyJoinApproved(String orgName, String unitLabel);

  /// No description provided for @notificationBodyJoinApprovedGeneric.
  ///
  /// In ar, this message translates to:
  /// **'تمت الموافقة على طلب انضمامك — أصبحت ضمن الفريق.'**
  String get notificationBodyJoinApprovedGeneric;

  /// No description provided for @notificationTitleJoinRejected.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض طلب الانضمام'**
  String get notificationTitleJoinRejected;

  /// No description provided for @notificationBodyJoinRejected.
  ///
  /// In ar, this message translates to:
  /// **'اعتذرت {orgName} عن قبول طلب انضمامك.'**
  String notificationBodyJoinRejected(String orgName);

  /// No description provided for @notificationBodyJoinRejectedGeneric.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض طلب انضمامك.'**
  String get notificationBodyJoinRejectedGeneric;

  /// No description provided for @notificationTitleUnitAssigned.
  ///
  /// In ar, this message translates to:
  /// **'تم إسناد وحدة إليك'**
  String get notificationTitleUnitAssigned;

  /// No description provided for @notificationBodyUnitAssigned.
  ///
  /// In ar, this message translates to:
  /// **'أضافتك {orgName} إلى إحدى وحداتها.'**
  String notificationBodyUnitAssigned(String orgName);

  /// No description provided for @notificationBodyUnitAssignedGeneric.
  ///
  /// In ar, this message translates to:
  /// **'تمت إضافتك إلى إحدى وحدات المؤسسة.'**
  String get notificationBodyUnitAssignedGeneric;

  /// No description provided for @notificationTitleRemovedFromOrg.
  ///
  /// In ar, this message translates to:
  /// **'تم إنهاء ارتباطك بالمؤسسة'**
  String get notificationTitleRemovedFromOrg;

  /// No description provided for @notificationBodyRemovedFromOrg.
  ///
  /// In ar, this message translates to:
  /// **'أنهت {orgName} ارتباطك بوحداتها.'**
  String notificationBodyRemovedFromOrg(String orgName);

  /// No description provided for @notificationBodyRemovedFromOrgGeneric.
  ///
  /// In ar, this message translates to:
  /// **'تم إنهاء ارتباطك بوحدات المؤسسة.'**
  String get notificationBodyRemovedFromOrgGeneric;

  /// No description provided for @notificationTitleDriverLeft.
  ///
  /// In ar, this message translates to:
  /// **'انسحب سواق من مؤسستك'**
  String get notificationTitleDriverLeft;

  /// No description provided for @notificationBodyDriverLeft.
  ///
  /// In ar, this message translates to:
  /// **'{driverName} انسحب من مؤسستك.'**
  String notificationBodyDriverLeft(String driverName);

  /// No description provided for @notificationBodyDriverLeftGeneric.
  ///
  /// In ar, this message translates to:
  /// **'انسحب أحد سواقي مؤسستك.'**
  String get notificationBodyDriverLeftGeneric;

  /// No description provided for @notificationTitleNewDeviceLogin.
  ///
  /// In ar, this message translates to:
  /// **'دخول من جهاز جديد'**
  String get notificationTitleNewDeviceLogin;

  /// No description provided for @notificationBodyNewDeviceLogin.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الدخول إلى حسابك من جهاز جديد. الطلبات تُدار من الجهاز الذي أنشأها.'**
  String get notificationBodyNewDeviceLogin;

  /// No description provided for @notificationTitleProviderVerified.
  ///
  /// In ar, this message translates to:
  /// **'مبروك — ورشتك بقت موثّقة في محور'**
  String get notificationTitleProviderVerified;

  /// No description provided for @notificationBodyProviderVerified.
  ///
  /// In ar, this message translates to:
  /// **'حصلت على علامة التوثيق وعضوية محور من أول يوم — أنت دلوقتي مزوّد موثّق وعضو مؤسس، وأي طلب قريب منك هيوصلّك على طول. يارب دايماً في الشغل.'**
  String get notificationBodyProviderVerified;

  /// No description provided for @deviceLoginDetailsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل تسجيل الدخول'**
  String get deviceLoginDetailsTitle;

  /// No description provided for @deviceLoginDeviceRow.
  ///
  /// In ar, this message translates to:
  /// **'الجهاز'**
  String get deviceLoginDeviceRow;

  /// No description provided for @deviceLoginDeviceIdRow.
  ///
  /// In ar, this message translates to:
  /// **'معرّف الجهاز'**
  String get deviceLoginDeviceIdRow;

  /// No description provided for @deviceLoginTimeRow.
  ///
  /// In ar, this message translates to:
  /// **'وقت الدخول'**
  String get deviceLoginTimeRow;

  /// No description provided for @deviceLoginLocationSection.
  ///
  /// In ar, this message translates to:
  /// **'مكان الدخول'**
  String get deviceLoginLocationSection;

  /// No description provided for @deviceLoginLocationUnknown.
  ///
  /// In ar, this message translates to:
  /// **'مكان التسجيل غير متاح — صلاحية الموقع كانت مقفولة وقت الدخول.'**
  String get deviceLoginLocationUnknown;

  /// No description provided for @deviceLoginPlatformAndroid.
  ///
  /// In ar, this message translates to:
  /// **'أندرويد'**
  String get deviceLoginPlatformAndroid;

  /// No description provided for @deviceLoginPlatformIos.
  ///
  /// In ar, this message translates to:
  /// **'آيفون'**
  String get deviceLoginPlatformIos;

  /// No description provided for @deviceLoginPlatformWeb.
  ///
  /// In ar, this message translates to:
  /// **'متصفح'**
  String get deviceLoginPlatformWeb;

  /// No description provided for @deviceLoginSignOutDevice.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل خروج هذا الجهاز'**
  String get deviceLoginSignOutDevice;

  /// No description provided for @deviceLoginSignOutConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل خروج الجهاز؟'**
  String get deviceLoginSignOutConfirmTitle;

  /// No description provided for @deviceLoginSignOutConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'هيتم إنهاء الجلسة على الجهاز التاني خلال دقيقة. الطلبات اللي اتعملت من الجهاز ده هتفضل مربوطة بيه.'**
  String get deviceLoginSignOutConfirmBody;

  /// No description provided for @deviceLoginSignOutConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get deviceLoginSignOutConfirm;

  /// No description provided for @deviceLoginSignedOut.
  ///
  /// In ar, this message translates to:
  /// **'تم إنهاء الجلسة على الجهاز الآخر'**
  String get deviceLoginSignedOut;

  /// No description provided for @deviceLoginThisDevice.
  ///
  /// In ar, this message translates to:
  /// **'الدخول ده حصل من نفس الجهاز اللي بتستخدمه دلوقتي.'**
  String get deviceLoginThisDevice;

  /// No description provided for @deviceLoginIfUnknown.
  ///
  /// In ar, this message translates to:
  /// **'لو مش عارف الجهاز ده، غيّر كلمة المرور على طول وسجّل خروجه.'**
  String get deviceLoginIfUnknown;

  /// No description provided for @deviceLoginChangePassword.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة المرور'**
  String get deviceLoginChangePassword;

  /// No description provided for @deviceLoginLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل تفاصيل الدخول. حاول مرة أخرى.'**
  String get deviceLoginLoadFailed;

  /// No description provided for @roleMismatchDriver.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحساب مسجّل كسائق. يرجى تسجيل الدخول من صفحة تسجيل دخول السائق.'**
  String get roleMismatchDriver;

  /// No description provided for @driverLabel.
  ///
  /// In ar, this message translates to:
  /// **'السائق'**
  String get driverLabel;

  /// No description provided for @driverDesc.
  ///
  /// In ar, this message translates to:
  /// **'انضم لمؤسسة مزوّدي الخدمة واستقبل طلباتها على وحدتك.'**
  String get driverDesc;

  /// No description provided for @driverSignupAccountTitle.
  ///
  /// In ar, this message translates to:
  /// **'حساب سائق جديد'**
  String get driverSignupAccountTitle;

  /// No description provided for @driverSignupHeaderTitle.
  ///
  /// In ar, this message translates to:
  /// **'انضم كسائق إلى مؤسستك'**
  String get driverSignupHeaderTitle;

  /// No description provided for @driverSignupSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ حسابك أولًا، ثم أدخل كود المؤسسة من شاشة رئيسية السائق لتنضم إليها بعد موافقتها.'**
  String get driverSignupSubtitle;

  /// No description provided for @driverSignupTerms.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على الشروط والأحكام وسياسة السائقين'**
  String get driverSignupTerms;

  /// No description provided for @driverSignupNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الرباعي (السائق)'**
  String get driverSignupNameLabel;

  /// No description provided for @driverSignupNationalIdHelper.
  ///
  /// In ar, this message translates to:
  /// **'إجباري للسائقين لتوثيق الحساب والأمان'**
  String get driverSignupNationalIdHelper;

  /// No description provided for @driverHomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'رئيسية السائق'**
  String get driverHomeTitle;

  /// No description provided for @driverJoinTitle.
  ///
  /// In ar, this message translates to:
  /// **'انضم إلى مؤسسة'**
  String get driverJoinTitle;

  /// No description provided for @driverJoinSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل كود المؤسسة الذي حصلت عليه من مسؤولها للانضمام إليها.'**
  String get driverJoinSubtitle;

  /// No description provided for @driverOrgCodeLabel.
  ///
  /// In ar, this message translates to:
  /// **'كود المؤسسة'**
  String get driverOrgCodeLabel;

  /// No description provided for @driverOrgCodeHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: A1B2C3'**
  String get driverOrgCodeHint;

  /// No description provided for @driverOrgSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث'**
  String get driverOrgSearch;

  /// No description provided for @driverOrgNotFound.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مؤسسة بهذا الكود. تأكد من الكود وحاول مرة أخرى.'**
  String get driverOrgNotFound;

  /// No description provided for @driverOrgNotAccepting.
  ///
  /// In ar, this message translates to:
  /// **'هذه المؤسسة فردية ولا تستقبل انضمام سائقين.'**
  String get driverOrgNotAccepting;

  /// No description provided for @driverOrgRequestJoin.
  ///
  /// In ar, this message translates to:
  /// **'إرسال طلب انضمام'**
  String get driverOrgRequestJoin;

  /// No description provided for @driverOrgPreviewTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم العثور على المؤسسة'**
  String get driverOrgPreviewTitle;

  /// No description provided for @driverOrgUnitsLabel.
  ///
  /// In ar, this message translates to:
  /// **'الوحدات النشطة'**
  String get driverOrgUnitsLabel;

  /// No description provided for @driverOrgServicesLabel.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات'**
  String get driverOrgServicesLabel;

  /// No description provided for @driverJoinPendingTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبك تحت المراجعة'**
  String get driverJoinPendingTitle;

  /// No description provided for @driverJoinPendingBody.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار موافقة {orgName}. سيصلك إشعار عند القبول.'**
  String driverJoinPendingBody(String orgName);

  /// No description provided for @driverJoinCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الطلب'**
  String get driverJoinCancel;

  /// No description provided for @driverJoinCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء طلب الانضمام.'**
  String get driverJoinCancelled;

  /// No description provided for @driverOrgSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'مؤسستك'**
  String get driverOrgSectionTitle;

  /// No description provided for @driverUnitSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'وحدتك'**
  String get driverUnitSectionTitle;

  /// No description provided for @driverUnitNoVehicle.
  ///
  /// In ar, this message translates to:
  /// **'لم تُحدد مركبة للوحدة.'**
  String get driverUnitNoVehicle;

  /// No description provided for @driverUnitPaused.
  ///
  /// In ar, this message translates to:
  /// **'وحدتك موقوفة حاليًا من المؤسسة. تواصل معها لإعادة تفعيلها.'**
  String get driverUnitPaused;

  /// No description provided for @driverPricingByOrg.
  ///
  /// In ar, this message translates to:
  /// **'السعر تحدده المؤسسة'**
  String get driverPricingByOrg;

  /// No description provided for @driverPricingByDriver.
  ///
  /// In ar, this message translates to:
  /// **'أنت من يحدد السعر'**
  String get driverPricingByDriver;

  /// No description provided for @driverDispatchManual.
  ///
  /// In ar, this message translates to:
  /// **'توزيع الطلبات: يدوي من المؤسسة'**
  String get driverDispatchManual;

  /// No description provided for @driverDispatchBroadcast.
  ///
  /// In ar, this message translates to:
  /// **'توزيع الطلبات: عام لكل سواقين المؤسسة'**
  String get driverDispatchBroadcast;

  /// No description provided for @driverIdentityQrHint.
  ///
  /// In ar, this message translates to:
  /// **'أرِ هذا الكود للعميل للتحقق من هويتك.'**
  String get driverIdentityQrHint;

  /// No description provided for @driverLeaveOrg.
  ///
  /// In ar, this message translates to:
  /// **'مغادرة المؤسسة'**
  String get driverLeaveOrg;

  /// No description provided for @driverLeaveConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'مغادرة المؤسسة'**
  String get driverLeaveConfirmTitle;

  /// No description provided for @driverLeaveConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إخلاء وحدتك من المؤسسة، وتحتاج لطلب انضمام جديد للعودة.'**
  String get driverLeaveConfirmBody;

  /// No description provided for @driverLeaveDone.
  ///
  /// In ar, this message translates to:
  /// **'تمت مغادرة المؤسسة.'**
  String get driverLeaveDone;

  /// No description provided for @driverOrgPhoneLabel.
  ///
  /// In ar, this message translates to:
  /// **'هاتف المؤسسة'**
  String get driverOrgPhoneLabel;

  /// No description provided for @driverLoadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل بيانات حسابك. حاول التحديث مرة أخرى.'**
  String get driverLoadError;

  /// No description provided for @driverRefresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get driverRefresh;

  /// No description provided for @driverSettings.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الحساب'**
  String get driverSettings;

  /// No description provided for @orgSignupTypeTitle.
  ///
  /// In ar, this message translates to:
  /// **'نوع الحساب'**
  String get orgSignupTypeTitle;

  /// No description provided for @orgTypeIndividual.
  ///
  /// In ar, this message translates to:
  /// **'مزوّد فردي'**
  String get orgTypeIndividual;

  /// No description provided for @orgTypeIndividualDesc.
  ///
  /// In ar, this message translates to:
  /// **'حساب فردي بوحدة واحدة، بدون انضمام سواقين.'**
  String get orgTypeIndividualDesc;

  /// No description provided for @orgTypeCompany.
  ///
  /// In ar, this message translates to:
  /// **'مؤسسة'**
  String get orgTypeCompany;

  /// No description provided for @orgTypeCompanyDesc.
  ///
  /// In ar, this message translates to:
  /// **'مؤسسة تدير عدة وحدات وسواقين ينضمون بكود.'**
  String get orgTypeCompanyDesc;

  /// No description provided for @orgCommercialRegLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم السجل التجاري'**
  String get orgCommercialRegLabel;

  /// No description provided for @orgCommercialRegHint.
  ///
  /// In ar, this message translates to:
  /// **'رقم السجل التجاري للمؤسسة'**
  String get orgCommercialRegHint;

  /// No description provided for @signupInvalidOrgType.
  ///
  /// In ar, this message translates to:
  /// **'نوع الحساب غير صالح. اختر فردي أو مؤسسة.'**
  String get signupInvalidOrgType;

  /// No description provided for @signupMissingCommercialReg.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم السجل التجاري للمؤسسة.'**
  String get signupMissingCommercialReg;

  /// No description provided for @signupInvalidWorkMode.
  ///
  /// In ar, this message translates to:
  /// **'طريقة العمل المختارة غير صحيحة. جرّب تختار تاني.'**
  String get signupInvalidWorkMode;

  /// No description provided for @signupWorkModeRequiresVehicle.
  ///
  /// In ar, this message translates to:
  /// **'طريقة عمل «عندي عربية» بتحتاج تختار ماركة وموديل العربية.'**
  String get signupWorkModeRequiresVehicle;

  /// No description provided for @providerWorkModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'طريقة عملك'**
  String get providerWorkModeTitle;

  /// No description provided for @providerWorkModeBody.
  ///
  /// In ar, this message translates to:
  /// **'وضّح إزاي هتشتغل — ده اللي بيحدد ظهورك للعملاء.'**
  String get providerWorkModeBody;

  /// No description provided for @providerWorkModeOwn.
  ///
  /// In ar, this message translates to:
  /// **'عندي عربية خدمة ملكي'**
  String get providerWorkModeOwn;

  /// No description provided for @providerWorkModeOwnDesc.
  ///
  /// In ar, this message translates to:
  /// **'هتظهر للعملاء بعربيتك المسجلة اللي هتختارها تحت.'**
  String get providerWorkModeOwnDesc;

  /// No description provided for @providerWorkModeRental.
  ///
  /// In ar, this message translates to:
  /// **'بستعير أو بستأجر حسب الطلب'**
  String get providerWorkModeRental;

  /// No description provided for @providerWorkModeRentalDesc.
  ///
  /// In ar, this message translates to:
  /// **'هتظهر للعملاء، والعربية بتتنسق عند تأكيد الطلب.'**
  String get providerWorkModeRentalDesc;

  /// No description provided for @providerWorkModeWorkshop.
  ///
  /// In ar, this message translates to:
  /// **'مفيش عربية خدمة — شغل ورشة/معدات'**
  String get providerWorkModeWorkshop;

  /// No description provided for @providerWorkModeWorkshopDesc.
  ///
  /// In ar, this message translates to:
  /// **'ظهورك بموقع الورشة فقط، ومش هتستلم طلبات طوارئ.'**
  String get providerWorkModeWorkshopDesc;

  /// No description provided for @providerWorkModeWorkshopLockedNote.
  ///
  /// In ar, this message translates to:
  /// **'طبيعة العمل هتتقفل على «ورشة فقط».'**
  String get providerWorkModeWorkshopLockedNote;

  /// No description provided for @providerWorkModeNoVehicleNote.
  ///
  /// In ar, this message translates to:
  /// **'من غير تسجيل عربية خدمة، حسابك مش هيظهر للعملاء في الطلبات القريبة.'**
  String get providerWorkModeNoVehicleNote;

  /// No description provided for @providerWorkModeRequired.
  ///
  /// In ar, this message translates to:
  /// **'حدد طريقة عملك الأول عشان نكمل التسجيل.'**
  String get providerWorkModeRequired;

  /// No description provided for @providerOrgUnitsNoticeTitle.
  ///
  /// In ar, this message translates to:
  /// **'وحدات المؤسسة'**
  String get providerOrgUnitsNoticeTitle;

  /// No description provided for @providerOrgUnitsNoticeBody.
  ///
  /// In ar, this message translates to:
  /// **'حساب المؤسسة بيظهر للعملاء من خلال وحداته: كل وحدة عربية + سواق + تخصص. ضيف أول وحدة من لوحة المؤسسة بعد التسجيل — من غير وحدات مفعّلة، الحساب مش هيستلم طلبات.'**
  String get providerOrgUnitsNoticeBody;

  /// No description provided for @readinessVisibleLabel.
  ///
  /// In ar, this message translates to:
  /// **'ظاهر للعملاء'**
  String get readinessVisibleLabel;

  /// No description provided for @verifiedBadgeLabel.
  ///
  /// In ar, this message translates to:
  /// **'مزوّد موثّق'**
  String get verifiedBadgeLabel;

  /// No description provided for @readinessVisibleBody.
  ///
  /// In ar, this message translates to:
  /// **'حسابك جاهز ومتاح — هيظهر في الطلبات القريبة اللي تخص تخصصاتك.'**
  String get readinessVisibleBody;

  /// No description provided for @readinessVisibleWorkshopBody.
  ///
  /// In ar, this message translates to:
  /// **'حسابك جاهز — ظهورك بموقع الورشة على الخريطة، وطلبات الطوارئ والطريق مش بتوصلك لأنك بدون عربية خدمة.'**
  String get readinessVisibleWorkshopBody;

  /// No description provided for @readinessReadyOfflineLabel.
  ///
  /// In ar, this message translates to:
  /// **'جاهز، لكن غير متاح'**
  String get readinessReadyOfflineLabel;

  /// No description provided for @readinessReadyOfflineBody.
  ///
  /// In ar, this message translates to:
  /// **'كل حاجة جاهزة — فعّل «متاح» من الصفحة الرئيسية عشان تستقبل الطلبات.'**
  String get readinessReadyOfflineBody;

  /// No description provided for @readinessMissingTitle.
  ///
  /// In ar, this message translates to:
  /// **'ناقصك عشان تظهر للعملاء'**
  String get readinessMissingTitle;

  /// No description provided for @readinessMissingDeclare.
  ///
  /// In ar, this message translates to:
  /// **'أعلن طريقة عملك: عندك عربية خدمة، مستعير، ولا ورشة بس.'**
  String get readinessMissingDeclare;

  /// No description provided for @readinessMissingAddUnit.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أول وحدة (عربية + سواق + تخصص).'**
  String get readinessMissingAddUnit;

  /// No description provided for @readinessMissingAssignDriver.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة من غير سواق — شير «كود الورشة» مع سواق، وأول ما يطلب الانضمام اقبله من «طلبات الانضمام».'**
  String get readinessMissingAssignDriver;

  /// No description provided for @readinessMissingUnitVehicle.
  ///
  /// In ar, this message translates to:
  /// **'في وحدة من غير عربية مسجلة (ماركة وموديل).'**
  String get readinessMissingUnitVehicle;

  /// No description provided for @readinessMissingUnitServices.
  ///
  /// In ar, this message translates to:
  /// **'في وحدة من غير تخصصات — حدد اللي بتقدمه.'**
  String get readinessMissingUnitServices;

  /// No description provided for @readinessCtaDeclare.
  ///
  /// In ar, this message translates to:
  /// **'أعلن طريقة عملك'**
  String get readinessCtaDeclare;

  /// No description provided for @readinessCtaAddUnit.
  ///
  /// In ar, this message translates to:
  /// **'أضف أول وحدة'**
  String get readinessCtaAddUnit;

  /// No description provided for @readinessCtaAssignDriver.
  ///
  /// In ar, this message translates to:
  /// **'اجلب سواق بكود الورشة'**
  String get readinessCtaAssignDriver;

  /// No description provided for @readinessCtaEditUnit.
  ///
  /// In ar, this message translates to:
  /// **'عدّل الوحدة'**
  String get readinessCtaEditUnit;

  /// No description provided for @readinessCtaOpenUnits.
  ///
  /// In ar, this message translates to:
  /// **'افتح الورشة'**
  String get readinessCtaOpenUnits;

  /// No description provided for @workModeSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ طريقة عملك.'**
  String get workModeSaved;

  /// No description provided for @workModeThanksTitle.
  ///
  /// In ar, this message translates to:
  /// **'شكرًا لك'**
  String get workModeThanksTitle;

  /// No description provided for @workModeThanksBody.
  ///
  /// In ar, this message translates to:
  /// **'طريقة عملك اتسجلت، وظهورك للعملاء بقى مطابق لاختيارك. تقدر تعدّلها في أي وقت من «ورشتي».'**
  String get workModeThanksBody;

  /// No description provided for @workModeRentalVehicleNote.
  ///
  /// In ar, this message translates to:
  /// **'العربية تُنسّق عند تأكيد الطلب'**
  String get workModeRentalVehicleNote;

  /// No description provided for @workModeWorkshopVehicleValue.
  ///
  /// In ar, this message translates to:
  /// **'ورشة/معدات — بدون عربية خدمة'**
  String get workModeWorkshopVehicleValue;

  /// No description provided for @rpcErrorNotIndividualAccount.
  ///
  /// In ar, this message translates to:
  /// **'طريقة العمل بتتحدد لحسابات المزوّد الفردي فقط.'**
  String get rpcErrorNotIndividualAccount;

  /// No description provided for @rpcErrorInvalidOrgCode.
  ///
  /// In ar, this message translates to:
  /// **'كود المؤسسة غير صحيح.'**
  String get rpcErrorInvalidOrgCode;

  /// No description provided for @rpcErrorOrgNotAccepting.
  ///
  /// In ar, this message translates to:
  /// **'هذه المؤسسة لا تقبل انضمام سائقين.'**
  String get rpcErrorOrgNotAccepting;

  /// No description provided for @rpcErrorAlreadyInOrg.
  ///
  /// In ar, this message translates to:
  /// **'أنت منضم إلى مؤسسة بالفعل.'**
  String get rpcErrorAlreadyInOrg;

  /// No description provided for @rpcErrorRequestPending.
  ///
  /// In ar, this message translates to:
  /// **'لديك طلب انضمام قيد المراجعة بالفعل.'**
  String get rpcErrorRequestPending;

  /// No description provided for @rpcErrorRequestNotFound.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد طلب انضمام مطابق.'**
  String get rpcErrorRequestNotFound;

  /// No description provided for @rpcErrorNotInOrg.
  ///
  /// In ar, this message translates to:
  /// **'أنت غير منضم لأي مؤسسة حاليًا.'**
  String get rpcErrorNotInOrg;

  /// No description provided for @rpcErrorNotDriver.
  ///
  /// In ar, this message translates to:
  /// **'هذا الإجراء متاح لحسابات السائقين فقط.'**
  String get rpcErrorNotDriver;

  /// No description provided for @rpcErrorAccountFrozen.
  ///
  /// In ar, this message translates to:
  /// **'حسابك مجمّد حاليًا. تواصل مع الدعم لإعادة تفعيله.'**
  String get rpcErrorAccountFrozen;

  /// No description provided for @rpcErrorUnitBusy.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة مشغولة بطلب مؤكد. أنهِ الطلب أولًا.'**
  String get rpcErrorUnitBusy;

  /// No description provided for @rpcErrorUnitNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة غير موجودة.'**
  String get rpcErrorUnitNotFound;

  /// No description provided for @rpcErrorUnitNotActive.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة غير مفعّلة.'**
  String get rpcErrorUnitNotActive;

  /// No description provided for @rpcErrorUnitNoDriver.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سائق مسند لهذه الوحدة.'**
  String get rpcErrorUnitNoDriver;

  /// No description provided for @rpcErrorUnitOccupied.
  ///
  /// In ar, this message translates to:
  /// **'هذه الوحدة مشغولة بسائق آخر.'**
  String get rpcErrorUnitOccupied;

  /// No description provided for @rpcErrorUnitExists.
  ///
  /// In ar, this message translates to:
  /// **'المؤسسة الفردية لها وحدة واحدة بالفعل.'**
  String get rpcErrorUnitExists;

  /// No description provided for @rpcErrorDriverBusy.
  ///
  /// In ar, this message translates to:
  /// **'هذا السائق منضم لمؤسسة أخرى بالفعل.'**
  String get rpcErrorDriverBusy;

  /// No description provided for @rpcErrorInvalidDriver.
  ///
  /// In ar, this message translates to:
  /// **'حساب السائق غير صالح أو غير متاح.'**
  String get rpcErrorInvalidDriver;

  /// No description provided for @rpcErrorCannotRemoveOwner.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن إزالة صاحب الحساب من وحدته.'**
  String get rpcErrorCannotRemoveOwner;

  /// No description provided for @rpcErrorInvalidDispatchMode.
  ///
  /// In ar, this message translates to:
  /// **'وضع توزيع الطلبات غير صالح.'**
  String get rpcErrorInvalidDispatchMode;

  /// No description provided for @rpcErrorInvalidPricingMode.
  ///
  /// In ar, this message translates to:
  /// **'وضع التسعير غير صالح.'**
  String get rpcErrorInvalidPricingMode;

  /// No description provided for @rpcErrorInvalidOrgName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المؤسسة لا يمكن أن يكون فارغًا.'**
  String get rpcErrorInvalidOrgName;

  /// No description provided for @rpcErrorInvalidOrgAddress.
  ///
  /// In ar, this message translates to:
  /// **'عنوان المؤسسة لا يمكن أن يكون فارغًا.'**
  String get rpcErrorInvalidOrgAddress;

  /// No description provided for @rpcErrorInvalidCommercialReg.
  ///
  /// In ar, this message translates to:
  /// **'رقم السجل التجاري غير صالح.'**
  String get rpcErrorInvalidCommercialReg;

  /// No description provided for @rpcErrorInvalidSupportScope.
  ///
  /// In ar, this message translates to:
  /// **'نطاق الخدمة غير صالح.'**
  String get rpcErrorInvalidSupportScope;

  /// No description provided for @rpcErrorInvalidUnitStatus.
  ///
  /// In ar, this message translates to:
  /// **'حالة الوحدة غير صالحة.'**
  String get rpcErrorInvalidUnitStatus;

  /// No description provided for @rpcErrorInvalidSpecialization.
  ///
  /// In ar, this message translates to:
  /// **'أحد التخصصات المختارة غير متاح.'**
  String get rpcErrorInvalidSpecialization;

  /// No description provided for @rpcErrorOrgCodeGenerationFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر توليد كود جديد. حاول مرة أخرى.'**
  String get rpcErrorOrgCodeGenerationFailed;

  /// No description provided for @orgDashboardTitle.
  ///
  /// In ar, this message translates to:
  /// **'لوحة المؤسسة'**
  String get orgDashboardTitle;

  /// No description provided for @orgOverviewTab.
  ///
  /// In ar, this message translates to:
  /// **'نظرة عامة'**
  String get orgOverviewTab;

  /// No description provided for @orgUnitsTab.
  ///
  /// In ar, this message translates to:
  /// **'الوحدات'**
  String get orgUnitsTab;

  /// No description provided for @orgRequestsTab.
  ///
  /// In ar, this message translates to:
  /// **'طلبات الانضمام'**
  String get orgRequestsTab;

  /// No description provided for @orgCodeTitle.
  ///
  /// In ar, this message translates to:
  /// **'كود انضمام السواق'**
  String get orgCodeTitle;

  /// No description provided for @orgCodeHint.
  ///
  /// In ar, this message translates to:
  /// **'شارك هذا الكود مع السواقين للانضمام إلى مؤسستك بعد موافقتك.'**
  String get orgCodeHint;

  /// No description provided for @orgCodeCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get orgCodeCopy;

  /// No description provided for @orgCodeCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ الكود.'**
  String get orgCodeCopied;

  /// No description provided for @orgCodeRegenerate.
  ///
  /// In ar, this message translates to:
  /// **'تجديد الكود'**
  String get orgCodeRegenerate;

  /// No description provided for @orgCodeRegenerateConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيتوقف الكود الحالي عن قبول انضمامات جديدة. السواقون الحاليون لا يتأثرون. تجديد الكود؟'**
  String get orgCodeRegenerateConfirm;

  /// No description provided for @orgCodeRegenerated.
  ///
  /// In ar, this message translates to:
  /// **'تم تجديد كود الانضمام.'**
  String get orgCodeRegenerated;

  /// No description provided for @orgSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات التوزيع والتسعير'**
  String get orgSettingsTitle;

  /// No description provided for @orgDispatchModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'توزيع الطلبات'**
  String get orgDispatchModeTitle;

  /// No description provided for @orgDispatchManual.
  ///
  /// In ar, this message translates to:
  /// **'يدوي'**
  String get orgDispatchManual;

  /// No description provided for @orgDispatchManualDesc.
  ///
  /// In ar, this message translates to:
  /// **'أنت تسند كل طلب لوحدة بنفسك.'**
  String get orgDispatchManualDesc;

  /// No description provided for @orgDispatchBroadcast.
  ///
  /// In ar, this message translates to:
  /// **'عام'**
  String get orgDispatchBroadcast;

  /// No description provided for @orgDispatchBroadcastDesc.
  ///
  /// In ar, this message translates to:
  /// **'الطلب يظهر لكل وحدات المؤسسة.'**
  String get orgDispatchBroadcastDesc;

  /// No description provided for @orgPricingModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'من يحدد السعر؟'**
  String get orgPricingModeTitle;

  /// No description provided for @orgPricingDriver.
  ///
  /// In ar, this message translates to:
  /// **'السائق'**
  String get orgPricingDriver;

  /// No description provided for @orgPricingDriverDesc.
  ///
  /// In ar, this message translates to:
  /// **'كل سائق يسعّر الطلب بنفسه.'**
  String get orgPricingDriverDesc;

  /// No description provided for @orgPricingOrg.
  ///
  /// In ar, this message translates to:
  /// **'المؤسسة'**
  String get orgPricingOrg;

  /// No description provided for @orgPricingOrgDesc.
  ///
  /// In ar, this message translates to:
  /// **'أنت تسعّر الطلبات نيابة عن السواق.'**
  String get orgPricingOrgDesc;

  /// No description provided for @orgSettingsSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الإعدادات.'**
  String get orgSettingsSaved;

  /// No description provided for @orgStatUnits.
  ///
  /// In ar, this message translates to:
  /// **'الوحدات'**
  String get orgStatUnits;

  /// No description provided for @orgStatActive.
  ///
  /// In ar, this message translates to:
  /// **'النشطة'**
  String get orgStatActive;

  /// No description provided for @orgStatAvailable.
  ///
  /// In ar, this message translates to:
  /// **'المتاحة'**
  String get orgStatAvailable;

  /// No description provided for @orgStatRequests.
  ///
  /// In ar, this message translates to:
  /// **'طلبات معلّقة'**
  String get orgStatRequests;

  /// No description provided for @orgUnitAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة وحدة'**
  String get orgUnitAdd;

  /// No description provided for @orgUnitAddTitle.
  ///
  /// In ar, this message translates to:
  /// **'وحدة جديدة'**
  String get orgUnitAddTitle;

  /// No description provided for @orgUnitEditTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الوحدة'**
  String get orgUnitEditTitle;

  /// No description provided for @orgUnitLabelField.
  ///
  /// In ar, this message translates to:
  /// **'اسم الوحدة'**
  String get orgUnitLabelField;

  /// No description provided for @orgUnitLabelHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ورشة المعادي'**
  String get orgUnitLabelHint;

  /// No description provided for @orgUnitMake.
  ///
  /// In ar, this message translates to:
  /// **'الماركة'**
  String get orgUnitMake;

  /// No description provided for @orgUnitModel.
  ///
  /// In ar, this message translates to:
  /// **'الموديل'**
  String get orgUnitModel;

  /// No description provided for @orgUnitYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الصنع'**
  String get orgUnitYear;

  /// No description provided for @orgUnitPlate.
  ///
  /// In ar, this message translates to:
  /// **'رقم اللوحة'**
  String get orgUnitPlate;

  /// No description provided for @orgUnitColor.
  ///
  /// In ar, this message translates to:
  /// **'اللون'**
  String get orgUnitColor;

  /// No description provided for @orgUnitCreated.
  ///
  /// In ar, this message translates to:
  /// **'تمت إضافة الوحدة.'**
  String get orgUnitCreated;

  /// No description provided for @orgUnitUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث الوحدة.'**
  String get orgUnitUpdated;

  /// No description provided for @orgUnitPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get orgUnitPause;

  /// No description provided for @orgUnitActivate.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get orgUnitActivate;

  /// No description provided for @orgUnitDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف الوحدة'**
  String get orgUnitDelete;

  /// No description provided for @orgUnitDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيتم حذف الوحدة نهائيًا. هل أنت متأكد؟'**
  String get orgUnitDeleteConfirm;

  /// No description provided for @orgUnitDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الوحدة.'**
  String get orgUnitDeleted;

  /// No description provided for @orgUnitRemoveDriver.
  ///
  /// In ar, this message translates to:
  /// **'إزالة السائق'**
  String get orgUnitRemoveDriver;

  /// No description provided for @orgUnitRemoveDriverConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيخرج السائق من الوحدة دون حذفها. متابعة؟'**
  String get orgUnitRemoveDriverConfirm;

  /// No description provided for @orgUnitDriverRemoved.
  ///
  /// In ar, this message translates to:
  /// **'تمت إزالة السائق.'**
  String get orgUnitDriverRemoved;

  /// No description provided for @orgUnitVacant.
  ///
  /// In ar, this message translates to:
  /// **'وحدة شاغرة'**
  String get orgUnitVacant;

  /// No description provided for @orgUnitStatusPaused.
  ///
  /// In ar, this message translates to:
  /// **'مؤقوفة'**
  String get orgUnitStatusPaused;

  /// No description provided for @orgUnitStatusActive.
  ///
  /// In ar, this message translates to:
  /// **'نشطة'**
  String get orgUnitStatusActive;

  /// No description provided for @orgUnitBusy.
  ///
  /// In ar, this message translates to:
  /// **'مشغولة بطلب'**
  String get orgUnitBusy;

  /// No description provided for @orgUnitOnline.
  ///
  /// In ar, this message translates to:
  /// **'متصل'**
  String get orgUnitOnline;

  /// No description provided for @orgUnitOffline.
  ///
  /// In ar, this message translates to:
  /// **'غير متصل'**
  String get orgUnitOffline;

  /// No description provided for @orgUnitSpecializations.
  ///
  /// In ar, this message translates to:
  /// **'التخصصات'**
  String get orgUnitSpecializations;

  /// No description provided for @orgUnitSpecializationsSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التخصصات.'**
  String get orgUnitSpecializationsSaved;

  /// No description provided for @orgUnitSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get orgUnitSave;

  /// No description provided for @orgIndividualSingleUnitHint.
  ///
  /// In ar, this message translates to:
  /// **'المؤسسة الفردية لها وحدة واحدة فقط، وتُدار من حساب المزوّد.'**
  String get orgIndividualSingleUnitHint;

  /// No description provided for @orgUpgradeToCompany.
  ///
  /// In ar, this message translates to:
  /// **'التحويل إلى مؤسسة'**
  String get orgUpgradeToCompany;

  /// No description provided for @orgUpgradeBody.
  ///
  /// In ar, this message translates to:
  /// **'ستتمكن من إضافة وحدات وسواقين ينضمون بكود المؤسسة بعد موافقتك. يتطلب رقم السجل التجاري.'**
  String get orgUpgradeBody;

  /// No description provided for @orgUpgradeDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تحويل حسابك إلى مؤسسة.'**
  String get orgUpgradeDone;

  /// No description provided for @orgDowngradeToIndividual.
  ///
  /// In ar, this message translates to:
  /// **'التحويل إلى مزوّد فردي'**
  String get orgDowngradeToIndividual;

  /// No description provided for @orgDowngradeBody.
  ///
  /// In ar, this message translates to:
  /// **'يعود الحساب لوحدة واحدة بلا سواقين. أزل السواقين من الوحدات واحتفظ بوحدة واحدة فقط قبل التحويل، وستُرفض طلبات الانضمام المعلّقة. متابعة؟'**
  String get orgDowngradeBody;

  /// No description provided for @orgDowngradeDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تحويل حسابك إلى مزوّد فردي.'**
  String get orgDowngradeDone;

  /// No description provided for @rpcErrorOrgHasUnits.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن التحويل إلى مزوّد فردي الآن: أزل السواقين من الوحدات واحتفظ بوحدة واحدة فقط، ثم أعد المحاولة.'**
  String get rpcErrorOrgHasUnits;

  /// No description provided for @rpcErrorOrderOtherDevice.
  ///
  /// In ar, this message translates to:
  /// **'هذا الطلب مربوط بالجهاز اللي أنشأه. كمّل عليه من نفس الجهاز، أو استنى لحد ما الطلب يخلص.'**
  String get rpcErrorOrderOtherDevice;

  /// No description provided for @rpcErrorDeviceNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الجهاز ده مش متسجّل على حسابك بالفعل.'**
  String get rpcErrorDeviceNotFound;

  /// No description provided for @rpcErrorDeviceSelf.
  ///
  /// In ar, this message translates to:
  /// **'ده نفس الجهاز اللي بتستخدمه دلوقتي.'**
  String get rpcErrorDeviceSelf;

  /// No description provided for @orgNoUnits.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد وحدات بعد — من غير وحدات الحساب مش هيظهر للعملاء.'**
  String get orgNoUnits;

  /// No description provided for @orgNoRequests.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات انضمام معلّقة.'**
  String get orgNoRequests;

  /// No description provided for @orgRequestApprove.
  ///
  /// In ar, this message translates to:
  /// **'قبول'**
  String get orgRequestApprove;

  /// No description provided for @orgRequestReject.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get orgRequestReject;

  /// No description provided for @orgRequestApproved.
  ///
  /// In ar, this message translates to:
  /// **'تم قبول الطلب وإنشاء وحدة للسائق.'**
  String get orgRequestApproved;

  /// No description provided for @orgRequestRejected.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب.'**
  String get orgRequestRejected;

  /// No description provided for @orgLoadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل بيانات المؤسسة. حاول التحديث مرة أخرى.'**
  String get orgLoadError;

  /// No description provided for @blockReasonTitle.
  ///
  /// In ar, this message translates to:
  /// **'حظر المزوّد'**
  String get blockReasonTitle;

  /// No description provided for @blockReasonSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'هيختفي المزوّد من القوائم والخريطة. السبب اختياري ويوصل الإدارة فقط.'**
  String get blockReasonSubtitle;

  /// No description provided for @blockReasonPrompt.
  ///
  /// In ar, this message translates to:
  /// **'السبب (اختياري)'**
  String get blockReasonPrompt;

  /// No description provided for @blockReasonBehavior.
  ///
  /// In ar, this message translates to:
  /// **'تعامل غير لائق'**
  String get blockReasonBehavior;

  /// No description provided for @blockReasonNoShow.
  ///
  /// In ar, this message translates to:
  /// **'عدم الالتزام بالمواعيد'**
  String get blockReasonNoShow;

  /// No description provided for @blockReasonPriceDispute.
  ///
  /// In ar, this message translates to:
  /// **'سعر مختلف عن المتفق عليه'**
  String get blockReasonPriceDispute;

  /// No description provided for @blockReasonQuality.
  ///
  /// In ar, this message translates to:
  /// **'جودة غير مرضية'**
  String get blockReasonQuality;

  /// No description provided for @blockReasonSpam.
  ///
  /// In ar, this message translates to:
  /// **'رسائل متكررة أو إزعاج'**
  String get blockReasonSpam;

  /// No description provided for @blockReasonSafety.
  ///
  /// In ar, this message translates to:
  /// **'خطر على السلامة'**
  String get blockReasonSafety;

  /// No description provided for @blockReasonOther.
  ///
  /// In ar, this message translates to:
  /// **'سبب آخر'**
  String get blockReasonOther;

  /// No description provided for @blockReasonNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة (اختياري)'**
  String get blockReasonNoteLabel;

  /// No description provided for @blockReasonNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب ملاحظتك باختصار.'**
  String get blockReasonNoteHint;

  /// No description provided for @blockReasonConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حظر المزوّد'**
  String get blockReasonConfirm;

  /// No description provided for @blockReasonCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get blockReasonCancel;

  /// No description provided for @rpcErrorInvalidBlockReason.
  ///
  /// In ar, this message translates to:
  /// **'سبب الحظر غير صالح. اختر سببًا من القائمة.'**
  String get rpcErrorInvalidBlockReason;

  /// No description provided for @rpcErrorBlockReasonTooLong.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل السبب طويلة. اختصرها في 300 حرف.'**
  String get rpcErrorBlockReasonTooLong;

  /// No description provided for @accountExitTitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الحساب'**
  String get accountExitTitle;

  /// No description provided for @accountExitBody.
  ///
  /// In ar, this message translates to:
  /// **'اختار الطريقة اللي تناسبك.'**
  String get accountExitBody;

  /// No description provided for @accountExitFreezeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجميد مؤقت'**
  String get accountExitFreezeTitle;

  /// No description provided for @accountExitFreezeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك وتقييماتك تفضل زي ما هي، وترجع في أي وقت.'**
  String get accountExitFreezeSubtitle;

  /// No description provided for @accountExitDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب نهائيًا'**
  String get accountExitDeleteTitle;

  /// No description provided for @accountExitCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get accountExitCancel;

  /// No description provided for @accountReasonFreezeTitle.
  ///
  /// In ar, this message translates to:
  /// **'قبل التجميد'**
  String get accountReasonFreezeTitle;

  /// No description provided for @accountReasonDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'قبل الحذف النهائي'**
  String get accountReasonDeleteTitle;

  /// No description provided for @accountReasonFreezeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'السبب اختياري ويوصل إدارة محور فقط.'**
  String get accountReasonFreezeSubtitle;

  /// No description provided for @accountReasonDeleteSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'السبب اختياري ويوصل إدارة محور فقط. الحذف نهائي.'**
  String get accountReasonDeleteSubtitle;

  /// No description provided for @accountReasonPrompt.
  ///
  /// In ar, this message translates to:
  /// **'السبب (اختياري)'**
  String get accountReasonPrompt;

  /// No description provided for @accountReasonNotUsing.
  ///
  /// In ar, this message translates to:
  /// **'لم أعد أحتاج الخدمة'**
  String get accountReasonNotUsing;

  /// No description provided for @accountReasonTooExpensive.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار مرتفعة'**
  String get accountReasonTooExpensive;

  /// No description provided for @accountReasonBadExperience.
  ///
  /// In ar, this message translates to:
  /// **'تجربة غير مرضية'**
  String get accountReasonBadExperience;

  /// No description provided for @accountReasonPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'مخاوف على الخصوصية'**
  String get accountReasonPrivacy;

  /// No description provided for @accountReasonDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'لدي حساب آخر'**
  String get accountReasonDuplicate;

  /// No description provided for @accountReasonOther.
  ///
  /// In ar, this message translates to:
  /// **'سبب آخر'**
  String get accountReasonOther;

  /// No description provided for @accountReasonNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة (اختياري)'**
  String get accountReasonNoteLabel;

  /// No description provided for @accountReasonNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب ملاحظتك باختصار.'**
  String get accountReasonNoteHint;

  /// No description provided for @accountExitFreezeCta.
  ///
  /// In ar, this message translates to:
  /// **'جمّد حسابي'**
  String get accountExitFreezeCta;

  /// No description provided for @accountExitDeleteCta.
  ///
  /// In ar, this message translates to:
  /// **'متابعة الحذف'**
  String get accountExitDeleteCta;

  /// No description provided for @freezeAccountTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجميد الحساب مؤقتًا'**
  String get freezeAccountTitle;

  /// No description provided for @freezeOtpIntro.
  ///
  /// In ar, this message translates to:
  /// **'حسابك هيتجمّد ومش هيظهر في القوائم لحد ما ترجع. بياناتك وتقييماتك وتاريخك هتفضل محفوظة، وتقدر ترجع في أي وقت بنفس الرقم.'**
  String get freezeOtpIntro;

  /// No description provided for @freezeOtpPrompt.
  ///
  /// In ar, this message translates to:
  /// **'لتأكيد التجميد سنرسل رمز تحقق إلى رقم هاتفك المسجّل.'**
  String get freezeOtpPrompt;

  /// No description provided for @freezeSubmit.
  ///
  /// In ar, this message translates to:
  /// **'تجميد الحساب'**
  String get freezeSubmit;

  /// No description provided for @freezeDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تجميد حسابك — نورّيك في أي وقت'**
  String get freezeDone;

  /// No description provided for @freezeFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجميد الحساب. حاول مرة أخرى.'**
  String get freezeFailed;

  /// No description provided for @freezeAlreadyFrozen.
  ///
  /// In ar, this message translates to:
  /// **'الحساب متجمّد بالفعل.'**
  String get freezeAlreadyFrozen;

  /// No description provided for @freezeBlockedBody.
  ///
  /// In ar, this message translates to:
  /// **'عندك طلب لسه مخلصش — خلّصه الأول وبعدها تقدر تجمّد حسابك في أي وقت.'**
  String get freezeBlockedBody;

  /// No description provided for @freezeInvalidReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب المختار غير صالح.'**
  String get freezeInvalidReason;

  /// No description provided for @freezeReasonTooLong.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل السبب طويلة. اختصرها في 300 حرف.'**
  String get freezeReasonTooLong;

  /// No description provided for @verificationUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من الرمز دلوقتي. حاول تاني بعد شوية.'**
  String get verificationUnavailable;

  /// No description provided for @sessionExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الجلسة. سجّل الدخول من جديد.'**
  String get sessionExpired;

  /// No description provided for @frozenGateTitle.
  ///
  /// In ar, this message translates to:
  /// **'حسابك متجمّد مؤقتًا'**
  String get frozenGateTitle;

  /// No description provided for @frozenGateBody.
  ///
  /// In ar, this message translates to:
  /// **'جمّدت حسابك بنفسك. بياناتك وتقييماتك وتاريخك محفوظة زي ما هي — اضغط «رجّع حسابي» عشان ترجع تستخدم محور تاني.'**
  String get frozenGateBody;

  /// No description provided for @frozenGateReactivate.
  ///
  /// In ar, this message translates to:
  /// **'رجّع حسابي'**
  String get frozenGateReactivate;

  /// No description provided for @frozenGateReactivateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تفعيل الحساب. حاول مرة أخرى.'**
  String get frozenGateReactivateFailed;

  /// No description provided for @frozenGateSuccess.
  ///
  /// In ar, this message translates to:
  /// **'أهلًا بيك تاني في محور'**
  String get frozenGateSuccess;

  /// No description provided for @frozenGateSignOut.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get frozenGateSignOut;

  /// No description provided for @providerSetupTitle.
  ///
  /// In ar, this message translates to:
  /// **'إكمال بيانات المزوّد'**
  String get providerSetupTitle;

  /// No description provided for @providerSetupSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'حسابك اتحوّل لمقدم خدمة. بياناتك الأساسية محفوظة — كمّل بيانات الورشة والخدمة عشان تبدأ تستقبل طلبات.'**
  String get providerSetupSubtitle;

  /// No description provided for @providerSetupBasicDataTitle.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك الأساسية'**
  String get providerSetupBasicDataTitle;

  /// No description provided for @providerSetupFullNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم بالكامل'**
  String get providerSetupFullNameLabel;

  /// No description provided for @providerSetupPhoneLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get providerSetupPhoneLabel;

  /// No description provided for @providerSetupNationalIdLocked.
  ///
  /// In ar, this message translates to:
  /// **'مسجّل في حسابك — للتغيير من البيانات الشخصية'**
  String get providerSetupNationalIdLocked;

  /// No description provided for @providerSetupNationalIdRequired.
  ///
  /// In ar, this message translates to:
  /// **'مطلوب لإكمال حساب المزوّد'**
  String get providerSetupNationalIdRequired;

  /// No description provided for @providerSetupTermsNote.
  ///
  /// In ar, this message translates to:
  /// **'الموافقة على الشروط والأحكام مسجّلة من تسجيل الحساب.'**
  String get providerSetupTermsNote;

  /// No description provided for @providerSetupStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ التشغيل'**
  String get providerSetupStart;

  /// No description provided for @providerSetupSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم إكمال بيانات المزوّد. حسابك جاهز — فعّل «متاح» عشان تستقبل الطلبات.'**
  String get providerSetupSuccess;

  /// No description provided for @incomingOrderScreenTitle.
  ///
  /// In ar, this message translates to:
  /// **'محور | طلب جديد'**
  String get incomingOrderScreenTitle;

  /// No description provided for @incomingOrderHeading.
  ///
  /// In ar, this message translates to:
  /// **'وصلك طلب قريب منك'**
  String get incomingOrderHeading;

  /// No description provided for @incomingOrderKeepRingingHint.
  ///
  /// In ar, this message translates to:
  /// **'المنبّه هيفضل رانّ لحد ما تفتح تفاصيل الطلب.'**
  String get incomingOrderKeepRingingHint;

  /// No description provided for @incomingOrderServiceLabel.
  ///
  /// In ar, this message translates to:
  /// **'الخدمة'**
  String get incomingOrderServiceLabel;

  /// No description provided for @incomingOrderCarLabel.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get incomingOrderCarLabel;

  /// No description provided for @incomingOrderAddressLabel.
  ///
  /// In ar, this message translates to:
  /// **'الموقع'**
  String get incomingOrderAddressLabel;

  /// No description provided for @incomingOrderNotesLabel.
  ///
  /// In ar, this message translates to:
  /// **'وصف العطل'**
  String get incomingOrderNotesLabel;

  /// No description provided for @incomingOrderOpenDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الطلب'**
  String get incomingOrderOpenDetails;

  /// No description provided for @incomingOrderCloseAlarm.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق المنبه'**
  String get incomingOrderCloseAlarm;

  /// No description provided for @incomingOrderAlarmClosedHint.
  ///
  /// In ar, this message translates to:
  /// **'المنبه اتقفل. الطلب لسه مستنيك — افتح تفاصيله لما تكون جاهز.'**
  String get incomingOrderAlarmClosedHint;

  /// No description provided for @incomingOrderMapFallback.
  ///
  /// In ar, this message translates to:
  /// **'الموقع على الخريطة — التفاصيل الكاملة في الطلب'**
  String get incomingOrderMapFallback;

  /// No description provided for @alarmIntroTitle.
  ///
  /// In ar, this message translates to:
  /// **'منبّه الطلبات'**
  String get alarmIntroTitle;

  /// No description provided for @alarmIntroBody.
  ///
  /// In ar, this message translates to:
  /// **'لما يوصلك طلب، يفتح على شاشتك منبّه بصوت عالي واهتزاز، ويفضل رانّ لحد ما تفتح تفاصيل الطلب.\n\nالصوت عالي عن قصد: الطلب ممكن يكون عميل واقف على الطريق، واللي بيرد الأول بياخده.'**
  String get alarmIntroBody;

  /// No description provided for @alarmIntroEnable.
  ///
  /// In ar, this message translates to:
  /// **'فعّل المنبّه'**
  String get alarmIntroEnable;

  /// No description provided for @alarmIntroLater.
  ///
  /// In ar, this message translates to:
  /// **'بعدين'**
  String get alarmIntroLater;

  /// No description provided for @rpcErrorOfferNotFound.
  ///
  /// In ar, this message translates to:
  /// **'العرض مش موجود — حدّث الصفحة وحاول تاني.'**
  String get rpcErrorOfferNotFound;

  /// No description provided for @rpcErrorNotOfferDriver.
  ///
  /// In ar, this message translates to:
  /// **'العرض ده مش ليك.'**
  String get rpcErrorNotOfferDriver;

  /// No description provided for @rpcErrorOfferNotOpen.
  ///
  /// In ar, this message translates to:
  /// **'العرض اتقفل — يمكن الطلب اتحوّل لوحدة تانية.'**
  String get rpcErrorOfferNotOpen;

  /// No description provided for @rpcErrorOfferExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة العرض — هيتحوّل لوحدة تانية تلقائيًا.'**
  String get rpcErrorOfferExpired;

  /// No description provided for @rpcErrorOrderNotPriced.
  ///
  /// In ar, this message translates to:
  /// **'الطلب لسه من غير سعر من المؤسسة — كلّم المدير يحدده الأول.'**
  String get rpcErrorOrderNotPriced;

  /// No description provided for @rpcErrorUnitNotAssigned.
  ///
  /// In ar, this message translates to:
  /// **'الطلب لسه مش متسنّد لوحدة — استنى الإسناد.'**
  String get rpcErrorUnitNotAssigned;

  /// No description provided for @rpcErrorUnitNotAvailable.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة مش متاحة دلوقتي (أوفلاين أو موقوفة).'**
  String get rpcErrorUnitNotAvailable;

  /// No description provided for @rpcErrorUnitServiceMismatch.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة دي مش متخصصة في الخدمة المطلوبة.'**
  String get rpcErrorUnitServiceMismatch;

  /// No description provided for @rpcErrorPriceFixedByOrg.
  ///
  /// In ar, this message translates to:
  /// **'السعر محدد من المؤسسة — اقبل العرض أو ارفضه بس.'**
  String get rpcErrorPriceFixedByOrg;

  /// No description provided for @rpcErrorOfferRequired.
  ///
  /// In ar, this message translates to:
  /// **'المؤسسة بتوزّع الطلبات بعروض — لازم يوصلك إسناد الأول.'**
  String get rpcErrorOfferRequired;

  /// No description provided for @rpcErrorOfferAlreadyOpen.
  ///
  /// In ar, this message translates to:
  /// **'فيه عرض مفتوح بالفعل للطلب ده.'**
  String get rpcErrorOfferAlreadyOpen;

  /// No description provided for @rpcErrorInvalidSource.
  ///
  /// In ar, this message translates to:
  /// **'نوع العرض غير صالح.'**
  String get rpcErrorInvalidSource;

  /// No description provided for @notificationTitleOrderOffer.
  ///
  /// In ar, this message translates to:
  /// **'طلب جديد ينتظر ردّك'**
  String get notificationTitleOrderOffer;

  /// No description provided for @notificationBodyOrderOfferWithService.
  ///
  /// In ar, this message translates to:
  /// **'طلب {service} — عندك دقيقتين للقبول أو الرفض.'**
  String notificationBodyOrderOfferWithService(String service);

  /// No description provided for @notificationBodyOrderOffer.
  ///
  /// In ar, this message translates to:
  /// **'عندك طلب جديد — دقيقتين للقبول أو الرفض.'**
  String get notificationBodyOrderOffer;

  /// No description provided for @notificationTitleOfferRejected.
  ///
  /// In ar, this message translates to:
  /// **'السواق رفض الطلب'**
  String get notificationTitleOfferRejected;

  /// No description provided for @notificationBodyOfferRejected.
  ///
  /// In ar, this message translates to:
  /// **'رفض أحد السواقين العرض — أعد إسناده لوحدة تانية أو ارفضه.'**
  String get notificationBodyOfferRejected;

  /// No description provided for @notificationBodyOfferRejectedWithDriver.
  ///
  /// In ar, this message translates to:
  /// **'{driver} رفض العرض — أعد إسناده لوحدة تانية أو ارفضه.'**
  String notificationBodyOfferRejectedWithDriver(String driver);

  /// No description provided for @notificationTitleOfferExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة عرض الطلب'**
  String get notificationTitleOfferExpired;

  /// No description provided for @notificationBodyOfferExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت مهلة الرد على العرض — أعد الإسناد لوحدة تانية.'**
  String get notificationBodyOfferExpired;

  /// No description provided for @notificationBodyOfferExpiredWithUnit.
  ///
  /// In ar, this message translates to:
  /// **'{unit} ما ردّتش في الوقت — أعد الإسناد لوحدة تانية.'**
  String notificationBodyOfferExpiredWithUnit(String unit);

  /// No description provided for @notificationTitleOfferExhausted.
  ///
  /// In ar, this message translates to:
  /// **'مفيش وحدة استلمت الطلب'**
  String get notificationTitleOfferExhausted;

  /// No description provided for @notificationBodyOfferExhaustedWithService.
  ///
  /// In ar, this message translates to:
  /// **'مفيش وحدة متاحة لطلب {service} — راجع الوحدات أو اسنده يدويًا.'**
  String notificationBodyOfferExhaustedWithService(String service);

  /// No description provided for @notificationBodyOfferExhausted.
  ///
  /// In ar, this message translates to:
  /// **'مفيش وحدة متاحة للطلب — راجع الوحدات أو اسنده يدويًا.'**
  String get notificationBodyOfferExhausted;

  /// No description provided for @driverOffersTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبات واردة'**
  String get driverOffersTitle;

  /// No description provided for @driverOfferTitleFallback.
  ///
  /// In ar, this message translates to:
  /// **'طلب خدمة'**
  String get driverOfferTitleFallback;

  /// No description provided for @driverOfferBadgeAuto.
  ///
  /// In ar, this message translates to:
  /// **'توزيع تلقائي'**
  String get driverOfferBadgeAuto;

  /// No description provided for @driverOfferBadgeManual.
  ///
  /// In ar, this message translates to:
  /// **'إسناد من المؤسسة'**
  String get driverOfferBadgeManual;

  /// No description provided for @driverOfferWindowLabel.
  ///
  /// In ar, this message translates to:
  /// **'مهلة الرد'**
  String get driverOfferWindowLabel;

  /// No description provided for @driverOfferAccept.
  ///
  /// In ar, this message translates to:
  /// **'قبول'**
  String get driverOfferAccept;

  /// No description provided for @driverOfferReject.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get driverOfferReject;

  /// No description provided for @driverOfferAcceptAtOrgPrice.
  ///
  /// In ar, this message translates to:
  /// **'قبول بالسعر المحدد'**
  String get driverOfferAcceptAtOrgPrice;

  /// No description provided for @driverOfferOrgPriceLine.
  ///
  /// In ar, this message translates to:
  /// **'سعر المؤسسة: {price} {currency} · الوصول {eta} دقيقة'**
  String driverOfferOrgPriceLine(String price, String currency, int eta);

  /// No description provided for @driverOfferDriverModeHint.
  ///
  /// In ar, this message translates to:
  /// **'أنت اللي بتحدد السعر ووقت الوصول — اكتبهم وابعت.'**
  String get driverOfferDriverModeHint;

  /// No description provided for @driverOfferPriceLabel.
  ///
  /// In ar, this message translates to:
  /// **'سعرك (ج.م)'**
  String get driverOfferPriceLabel;

  /// No description provided for @driverOfferEtaLabel.
  ///
  /// In ar, this message translates to:
  /// **'وقت الوصول (دقيقة)'**
  String get driverOfferEtaLabel;

  /// No description provided for @driverOfferPriceInvalid.
  ///
  /// In ar, this message translates to:
  /// **'اكتب سعر صحيح أكبر من صفر.'**
  String get driverOfferPriceInvalid;

  /// No description provided for @driverOfferEtaInvalid.
  ///
  /// In ar, this message translates to:
  /// **'اكتب وقت وصول صحيح (من 1 إلى 180 دقيقة).'**
  String get driverOfferEtaInvalid;

  /// No description provided for @driverOfferSubmit.
  ///
  /// In ar, this message translates to:
  /// **'قبول وإرسال السعر'**
  String get driverOfferSubmit;

  /// No description provided for @driverOfferRejectReasonTitle.
  ///
  /// In ar, this message translates to:
  /// **'سبب الرفض (اختياري)'**
  String get driverOfferRejectReasonTitle;

  /// No description provided for @driverOfferRejectReasonHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: بعيد عني، أو العربية مش جاهزة'**
  String get driverOfferRejectReasonHint;

  /// No description provided for @driverOfferRejectConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الرفض'**
  String get driverOfferRejectConfirm;

  /// No description provided for @driverOfferAcceptedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم قبول الطلب — بانتظار تأكيد العميل.'**
  String get driverOfferAcceptedToast;

  /// No description provided for @driverOfferRejectedToast.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض الطلب.'**
  String get driverOfferRejectedToast;

  /// No description provided for @driverOrdersTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلباتك'**
  String get driverOrdersTitle;

  /// No description provided for @driverOrdersActive.
  ///
  /// In ar, this message translates to:
  /// **'شغّالة الآن'**
  String get driverOrdersActive;

  /// No description provided for @driverOrdersRecent.
  ///
  /// In ar, this message translates to:
  /// **'آخر الطلبات'**
  String get driverOrdersRecent;

  /// No description provided for @driverOrdersEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش طلبات لسه — أول ما يوصلك طلب هيظهر هنا.'**
  String get driverOrdersEmpty;

  /// No description provided for @orgManualBannerTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع التوزيع اليدوي شغّال'**
  String get orgManualBannerTitle;

  /// No description provided for @orgManualBannerBody.
  ///
  /// In ar, this message translates to:
  /// **'خليك قريب من التطبيق واسند الطلبات لوحدة بنفسك — أول ما يوصلك طلب هتلاقيه هنا.'**
  String get orgManualBannerBody;

  /// No description provided for @orgAssignAction.
  ///
  /// In ar, this message translates to:
  /// **'إسناد لوحدة'**
  String get orgAssignAction;

  /// No description provided for @orgReassignAction.
  ///
  /// In ar, this message translates to:
  /// **'إعادة إسناد لوحدة تانية'**
  String get orgReassignAction;

  /// No description provided for @orgAssignSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'اسند الطلب لوحدة'**
  String get orgAssignSheetTitle;

  /// No description provided for @orgAssignSheetSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الوحدات المتاحة للخدمة دي — العرض بيوصل للسواق لمدة دقيقتين.'**
  String get orgAssignSheetSubtitle;

  /// No description provided for @orgAssignNoUnits.
  ///
  /// In ar, this message translates to:
  /// **'مفيش وحدة متاحة دلوقتي — دقق على إعدادات وحداتك في «ورشتي».'**
  String get orgAssignNoUnits;

  /// No description provided for @orgAssignDriverFallback.
  ///
  /// In ar, this message translates to:
  /// **'السواق'**
  String get orgAssignDriverFallback;

  /// No description provided for @orgAssignBusyLabel.
  ///
  /// In ar, this message translates to:
  /// **'مشغولة'**
  String get orgAssignBusyLabel;

  /// No description provided for @orgAssignOfflineLabel.
  ///
  /// In ar, this message translates to:
  /// **'أوفلاين'**
  String get orgAssignOfflineLabel;

  /// No description provided for @orgAssignNoDriverLabel.
  ///
  /// In ar, this message translates to:
  /// **'من غير سواق'**
  String get orgAssignNoDriverLabel;

  /// No description provided for @orgAssignSpecMismatchLabel.
  ///
  /// In ar, this message translates to:
  /// **'تخصص مختلف'**
  String get orgAssignSpecMismatchLabel;

  /// No description provided for @orgAssignConfirm.
  ///
  /// In ar, this message translates to:
  /// **'إسناد وإرسال العرض'**
  String get orgAssignConfirm;

  /// No description provided for @orgAssignPriceRequiredHint.
  ///
  /// In ar, this message translates to:
  /// **'حدد السعر ووقت الوصول الأول — العرض بيوصل للسواق بالسعر ده.'**
  String get orgAssignPriceRequiredHint;

  /// No description provided for @orgAssignPriceLabel.
  ///
  /// In ar, this message translates to:
  /// **'السعر (ج.م)'**
  String get orgAssignPriceLabel;

  /// No description provided for @orgAssignEtaLabel.
  ///
  /// In ar, this message translates to:
  /// **'وقت الوصول (دقيقة)'**
  String get orgAssignEtaLabel;

  /// No description provided for @orgAssignNotesLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات للسواق (اختياري)'**
  String get orgAssignNotesLabel;

  /// No description provided for @orgAssignSentToast.
  ///
  /// In ar, this message translates to:
  /// **'العرض اتبعت للسواق — عنده دقيقتين للرد.'**
  String get orgAssignSentToast;

  /// No description provided for @orgOfferRejectedNotice.
  ///
  /// In ar, this message translates to:
  /// **'السواق رفض العرض — اسند لوحدة تانية.'**
  String get orgOfferRejectedNotice;

  /// No description provided for @orgOfferExpiredNotice.
  ///
  /// In ar, this message translates to:
  /// **'السواق ماردّش في الوقت — جرب وحدة تانية.'**
  String get orgOfferExpiredNotice;

  /// No description provided for @orgOfferExhaustedNotice.
  ///
  /// In ar, this message translates to:
  /// **'مفيش وحدة قبلت العرض — اسند يدوياً.'**
  String get orgOfferExhaustedNotice;

  /// No description provided for @orgManualAssignFallbackLabel.
  ///
  /// In ar, this message translates to:
  /// **'إسناد يدوي'**
  String get orgManualAssignFallbackLabel;

  /// No description provided for @orgAssignShowAll.
  ///
  /// In ar, this message translates to:
  /// **'اعرض الوحدات غير المناسبة برضه'**
  String get orgAssignShowAll;

  /// No description provided for @orgUnitAnalyticsOpen.
  ///
  /// In ar, this message translates to:
  /// **'أداء الوحدة'**
  String get orgUnitAnalyticsOpen;

  /// No description provided for @orgUnitAnalyticsTitle.
  ///
  /// In ar, this message translates to:
  /// **'أداء {label}'**
  String orgUnitAnalyticsTitle(String label);

  /// No description provided for @orgUnitAnalyticsPrevMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر السابق'**
  String get orgUnitAnalyticsPrevMonth;

  /// No description provided for @orgUnitAnalyticsNextMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر التالي'**
  String get orgUnitAnalyticsNextMonth;

  /// No description provided for @orgUnitAnalyticsLoadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل إحصاءات الوحدة. حاول تاني.'**
  String get orgUnitAnalyticsLoadError;

  /// No description provided for @orgUnitAnalyticsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حركة على الوحدة دي في الشهر ده.'**
  String get orgUnitAnalyticsEmpty;

  /// No description provided for @orgUnitAnalyticsOffers.
  ///
  /// In ar, this message translates to:
  /// **'العروض اللي وصلتها'**
  String get orgUnitAnalyticsOffers;

  /// No description provided for @orgUnitAnalyticsAuto.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي'**
  String get orgUnitAnalyticsAuto;

  /// No description provided for @orgUnitAnalyticsManual.
  ///
  /// In ar, this message translates to:
  /// **'يدوي'**
  String get orgUnitAnalyticsManual;

  /// No description provided for @orgUnitAnalyticsAccepted.
  ///
  /// In ar, this message translates to:
  /// **'قبلها'**
  String get orgUnitAnalyticsAccepted;

  /// No description provided for @orgUnitAnalyticsRejected.
  ///
  /// In ar, this message translates to:
  /// **'رفضها'**
  String get orgUnitAnalyticsRejected;

  /// No description provided for @orgUnitAnalyticsExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت من غير رد'**
  String get orgUnitAnalyticsExpired;

  /// No description provided for @orgUnitAnalyticsAcceptance.
  ///
  /// In ar, this message translates to:
  /// **'نسبة القبول'**
  String get orgUnitAnalyticsAcceptance;

  /// No description provided for @orgUnitAnalyticsCompleted.
  ///
  /// In ar, this message translates to:
  /// **'طلبات خلّصها'**
  String get orgUnitAnalyticsCompleted;

  /// No description provided for @orgUnitAnalyticsRevenue.
  ///
  /// In ar, this message translates to:
  /// **'الإيراد'**
  String get orgUnitAnalyticsRevenue;

  /// No description provided for @orgUnitAnalyticsCancelled.
  ///
  /// In ar, this message translates to:
  /// **'طلبات اتلغت'**
  String get orgUnitAnalyticsCancelled;

  /// No description provided for @rpcErrorInvalidMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر المطلوب غير صالح — جرّب تاني.'**
  String get rpcErrorInvalidMonth;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
