// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Mahwar';

  @override
  String get version => 'Version 1.0.0';

  @override
  String get carOwner => 'Car Owner';

  @override
  String get carOwnerDesc =>
      'Request nearby emergency roadside assistance easily';

  @override
  String get serviceProvider => 'Service Provider';

  @override
  String get serviceProviderDesc =>
      'Receive emergency requests and provide services';

  @override
  String get selectUserType => 'Select User Type';

  @override
  String get login => 'Login';

  @override
  String get signup => 'Create Account';

  @override
  String get skip => 'Skip';

  @override
  String get next => 'Next';

  @override
  String get termsAndConditions => 'Terms & Conditions';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get phoneOrEmail => 'Phone or Email';

  @override
  String get password => 'Password';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get fullName => 'Full Name';

  @override
  String get phoneNumber => 'Phone Number';

  @override
  String get email => 'Email (Optional)';

  @override
  String get nationalId => 'National ID';

  @override
  String get nationalIdOptionalHint =>
      'Optional on registration, required for orders';

  @override
  String get nationalIdRequiredHint =>
      'National ID is required to create service orders';

  @override
  String get carMake => 'Car Make';

  @override
  String get carModel => 'Model';

  @override
  String get carYear => 'Year';

  @override
  String get agreeToTerms => 'I agree to Terms & Conditions and Privacy Policy';

  @override
  String get workshopName => 'Workshop / Agency Name';

  @override
  String get address => 'Address';

  @override
  String get specialization => 'Specialization';

  @override
  String get supportScope => 'Support Scope';

  @override
  String get hasVehicle => 'Do you have a service vehicle?';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get vehicleSpecs => 'Vehicle Specifications';

  @override
  String get loginMethod => 'Login Method';

  @override
  String get phoneTab => 'Phone';

  @override
  String get emailTab => 'Email';

  @override
  String get emailLabel => 'Email';

  @override
  String get enterPhonePrompt => 'Please enter your phone number';

  @override
  String get enterEmailPrompt => 'Please enter your email';

  @override
  String get invalidPhoneShort =>
      'Invalid Egyptian phone number (e.g. 01012345678)';

  @override
  String get invalidEmailFormat => 'Invalid email format';

  @override
  String get enterPasswordPrompt => 'Please enter your password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get returnToAccount => 'Back to your account';

  @override
  String get dontHaveAccount => 'Don\'t have an account? ';

  @override
  String get loginHeaderTitle => 'Login';

  @override
  String get loginWelcome =>
      'Welcome back! Please enter your account credentials to continue.';

  @override
  String get specTowTruck => 'Tow Truck Crane S.O.S';

  @override
  String get specTire => 'Tire Services';

  @override
  String get specBattery => 'Battery & Electrical';

  @override
  String get specFuel => 'Fuel Delivery';

  @override
  String get specMechanical => 'Emergency Mechanic';

  @override
  String get signupFullNameLabel => 'Full Name (Required)';

  @override
  String get signupFullNameRequired => 'Please enter your full name';

  @override
  String get signupPhoneLabel => 'Phone Number (Required)';

  @override
  String get signupInvalidPhone =>
      'Invalid Egyptian phone number (e.g. 01012345678)';

  @override
  String get signupEmailLabel => 'Email Address (Optional)';

  @override
  String get signupNationalIdLabel => 'National ID (Optional)';

  @override
  String get signupNationalIdHint =>
      'Optional at registration, required to complete a service request';

  @override
  String get signupInvalidNationalId => 'Invalid national ID (14 digits)';

  @override
  String get signupPasswordMismatch => 'Passwords do not match';

  @override
  String get signupAgreeTerms =>
      'I agree to the Terms of Use and Privacy Policy';

  @override
  String get signupAgreeTermsRequired =>
      'You must agree to the Terms of Use and Privacy Policy to continue';

  @override
  String get providerEnableLocationService =>
      'Please enable location services (GPS)';

  @override
  String get providerLocationDenied => 'Location permission denied';

  @override
  String get providerLocationDeniedForever =>
      'Location permission permanently denied, please enable it in app settings';

  @override
  String get providerLocationFilled =>
      'Location pinned and address filled, you can edit it';

  @override
  String get providerLocationDetectFailed =>
      'Could not determine current location';

  @override
  String get providerSelectSpecPrompt => 'يرجى اختيار تخصص واحد على الأقل';

  @override
  String get providerAgreeTermsPrompt =>
      'يجب الموافقة على الشروط والأحكام وميثاق الخدمة';

  @override
  String get providerFullNameRequired => 'Please enter full name';

  @override
  String get providerNameAtLeast3 => 'Please enter at least 3 names';

  @override
  String get providerEnterPhone => 'Please enter phone number';

  @override
  String get providerInvalidPhone =>
      'Invalid Egyptian phone number (11 digits)';

  @override
  String get providerNationalIdHint => '14 رقم قومي مدون في البطاقة';

  @override
  String get providerNationalIdHelper =>
      'Mandatory for service providers for security verification';

  @override
  String get providerNationalIdRequired => 'National ID is mandatory';

  @override
  String get providerWorkshopSectionTitle => 'Workshop & Service Details';

  @override
  String get providerWorkshopRequired => 'Please enter workshop name';

  @override
  String get providerAddressHint => 'Use auto-location or type your address';

  @override
  String get providerLocateTooltip => 'Use my current location';

  @override
  String get providerAddressRequired => 'Please enter detailed address';

  @override
  String get providerAutoFillHint =>
      'Tap the location icon to auto-fill the address, then edit if needed';

  @override
  String get providerScopeRoadside => 'Roadside';

  @override
  String get providerScopeOnSite => 'On-site';

  @override
  String get providerVehicleMakeLabel => 'Vehicle Make';

  @override
  String get providerVehicleMakeHint => 'e.g. Toyota';

  @override
  String get providerVehicleMakeRequired => 'Please enter vehicle make';

  @override
  String get providerVehicleModelLabel => 'Vehicle Model';

  @override
  String get providerVehicleModelHint => 'e.g. Corolla';

  @override
  String get providerVehicleModelRequired => 'Please enter vehicle model';

  @override
  String get providerVehicleYearLabel => 'Year';

  @override
  String get providerVehicleYearRequired => 'Required';

  @override
  String get providerVehicleColorLabel => 'Color';

  @override
  String get providerVehicleColorHint => 'White';

  @override
  String get providerVehiclePlateLabel => 'Plate Number';

  @override
  String get providerVehiclePlateRequired => 'Please enter plate number';

  @override
  String get providerVehiclePlateHint => 'A B C 1234';

  @override
  String get providerVehicleSpecsHint => 'e.g. Hydraulic crane';

  @override
  String get providerServiceVehiclePick => 'Select service vehicle';

  @override
  String get providerServiceVehicleBody =>
      'Pick your vehicle\'s brand, model and year from the service vehicle library';

  @override
  String get providerServiceVehicleRequired =>
      'Pick a service vehicle from the library, or change your work mode.';

  @override
  String get providerEnterPassword => 'Please enter password';

  @override
  String get providerPasswordTooShort =>
      'Password must be at least 6 characters';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get setNewPasswordTitle => 'Set a New Password';

  @override
  String get setNewPasswordSubtitle =>
      'Enter a new password for your account (min 6 characters).';

  @override
  String get setNewPasswordFieldLabel => 'New password';

  @override
  String get setNewPasswordConfirmLabel => 'Confirm password';

  @override
  String get setNewPasswordConfirmPrompt => 'Please confirm your password';

  @override
  String get setNewPasswordSuccess =>
      'Password changed successfully. Log in with your new password.';

  @override
  String get setNewPasswordInvalidLink => 'Invalid or expired link';

  @override
  String get setNewPasswordInvalidLinkHint =>
      'Request a fresh reset link via \"Forgot password?\" on the login screen.';

  @override
  String get setNewPasswordBackToLogin => 'Back to Login';

  @override
  String get setNewPasswordLinkExpired =>
      'انتهت صلاحية رابط استعادة كلمة المرور. يرجى طلب رابط جديد.';

  @override
  String get setNewPasswordFailed =>
      'حدث خطأ في تعيين كلمة المرور. حاول مرة أخرى.';

  @override
  String get otpTitle => 'Verify Phone Number';

  @override
  String get otpLoginTitle => 'Sign in with a verification code';

  @override
  String get otpLoginSubtitle =>
      'Enter the phone number registered with your account and we\'ll text you a sign-in code';

  @override
  String get otpSubTitle => 'Enter the 6-digit verification code';

  @override
  String otpCodeSentTo(String phone) {
    return 'Enter the 6-digit code sent to $phone';
  }

  @override
  String get resendCode => 'Resend code';

  @override
  String resendCodeIn(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get useAnotherNumber => 'Use another number';

  @override
  String get didNotReceiveCode => 'Didn\'t receive the code?';

  @override
  String get changeNumberTitle => 'Change phone number';

  @override
  String get changeNumberSubTitle =>
      'Enter the new number and we\'ll send a verification code to it';

  @override
  String get phoneChangeRequiresOtp =>
      'Changing your phone number requires SMS verification. Use the Change number button.';

  @override
  String get sendCode => 'Send code';

  @override
  String get verify => 'Verify';

  @override
  String get home => 'Home';

  @override
  String get services => 'Services';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsPermissionDenied =>
      'System notifications are off — enable them in app settings to receive order alerts';

  @override
  String get settings => 'Settings';

  @override
  String get history => 'Order History';

  @override
  String get aboutApp => 'About App';

  @override
  String get crane => 'Tow Truck Crane';

  @override
  String get tire => 'Tire Repair';

  @override
  String get fuel => 'Fuel Delivery';

  @override
  String get battery => 'Battery & Electrical';

  @override
  String get mechanical => 'Emergency Mechanic';

  @override
  String get requestService => 'Request Service';

  @override
  String get offerPrice => 'Offer Price';

  @override
  String get acceptPrice => 'Accept Price';

  @override
  String get rejectPrice => 'Reject Price';

  @override
  String get cancelOrder => 'Cancel Order';

  @override
  String get priceOffered => 'Offered Price';

  @override
  String get egp => 'EGP';

  @override
  String get nearestProviders => 'Nearest Available Providers';

  @override
  String get km => 'km';

  @override
  String get orderStatusPending => 'Sending to provider';

  @override
  String get orderStatusPriced => 'Price quoted';

  @override
  String get orderStatusConfirmed => 'Order Confirmed';

  @override
  String get orderStatusRejectedProvider => 'Rejected by provider';

  @override
  String get orderStatusRejectedOwner => 'Quote rejected by owner';

  @override
  String get orderStatusCancelled => 'Cancelled';

  @override
  String get lightTheme => 'Light theme';

  @override
  String get darkTheme => 'Dark theme';

  @override
  String get switchToEnglish => 'Switch to English';

  @override
  String get switchToArabic => 'Switch to Arabic';

  @override
  String get policyPlaceholder =>
      'The full content will be shown on a dedicated screen soon.';

  @override
  String get profile => 'Profile';

  @override
  String get editPersonalInfo => 'Edit Personal Info';

  @override
  String get manageCars => 'Manage Cars';

  @override
  String get addCar => 'Add a car';

  @override
  String get profilePhoto => 'Profile photo';

  @override
  String get languageLabel => 'Language';

  @override
  String get currentLanguage => 'English';

  @override
  String get lightMode => 'Light Mode';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get termsOfUse => 'Terms of Use';

  @override
  String get logout => 'Logout';

  @override
  String get logoutConfirmTitle => 'Log out?';

  @override
  String get logoutConfirmBody =>
      'You\'ll need to sign in again with the same number next time.';

  @override
  String get logoutConfirmAction => 'Log out';

  @override
  String get logoutFailedMessage =>
      'Couldn\'t log out. Check your connection and try again.';

  @override
  String get retry => 'Retry';

  @override
  String get profileLoadFailed => 'Couldn\'t load your profile';

  @override
  String get carDataRequired => 'Car Details (Required)';

  @override
  String get selectMakeFirst => 'Select car make first';

  @override
  String get selectModelFirst => 'Select model first';

  @override
  String get carMakeRequired => 'Please select car make';

  @override
  String get carModelRequired => 'Please select car model';

  @override
  String get carYearRequired => 'Please select year';

  @override
  String get myAccount => 'My Account';

  @override
  String get orders => 'Orders';

  @override
  String get noNewNotifications => 'No new notifications';

  @override
  String get welcomeUser => 'Hello,';

  @override
  String get setLocation => 'Set location...';

  @override
  String get sosEmergency => 'S.O.S Emergency';

  @override
  String get sosTapForHelp => 'Tap for immediate assistance';

  @override
  String get emergencyServices => 'Emergency Services';

  @override
  String get homeTourSosTitle => 'Instant rescue';

  @override
  String get homeTourSosBody =>
      'If your car stops somewhere worrying, this button requests the nearest tow truck right away. No price haggling and no picking from a list — the server offers it to the five closest drivers, and the first to accept comes to you and calls.';

  @override
  String get homeTourServicesTitle => 'Emergency services';

  @override
  String get homeTourServicesBody =>
      'These are the services that rescue you on the road: S.O.S tow, tire change, fuel delivery, battery and electric, and an emergency mechanic. Pick any service and you see the nearest providers and their prices before you confirm.';

  @override
  String get homeTourMapTitle => 'Providers map';

  @override
  String get homeTourMapBody =>
      'This window shows your location and the workshops and providers near you on the map, so you know who is closest before you order. It updates by itself as you move.';

  @override
  String get homeTourSkip => 'Skip';

  @override
  String get homeTourNext => 'Next';

  @override
  String get homeTourDone => 'Got it';

  @override
  String get providerLabel => 'Provider:';

  @override
  String get orderHistory => 'Order History';

  @override
  String get noOrdersCurrently => 'No orders yet';

  @override
  String get faultLocation => 'Breakdown Location';

  @override
  String get faultDescription => 'Breakdown description / notes';

  @override
  String get faultHint => 'Write a brief description of the fault...';

  @override
  String get createOrderStepLabel => 'Step 1 of 2';

  @override
  String get createOrderPageLabel => 'New request';

  @override
  String get chooseProviderStepLabel => 'Step 2 of 2';

  @override
  String get chooseProviderPageLabel => 'Choose a provider';

  @override
  String get createOrderHeaderSubtitle =>
      'Set the location, your car and the fault so we can reach the nearest provider';

  @override
  String get requiredLabel => 'Required';

  @override
  String get faultGuidanceTitle =>
      'A clear description = a faster, accurate provider';

  @override
  String get faultGuidanceTip1 =>
      'Describe exactly what happens: a sound, vibration, a dashboard light...';

  @override
  String get faultGuidanceTip2 =>
      'Mention when it started and whether it happened before';

  @override
  String get faultGuidanceTip3 =>
      'Clear photos help the provider bring the right tools';

  @override
  String get faultDescriptionRequiredError =>
      'Write at least two words so the provider understands the problem';

  @override
  String get faultDescriptionPencilHint =>
      'Write at least two words about the problem...';

  @override
  String faultDescriptionWordsProgress(int count, int min) {
    return '$count of $min words';
  }

  @override
  String get faultDescriptionWordsDone => 'Great, that\'s enough detail';

  @override
  String get orderCreatedTitle => 'Order created';

  @override
  String get orderCreatedBody => 'Now pick the provider that suits you best.';

  @override
  String get reportReceivedTitle => 'We received your report';

  @override
  String get reportReceivedBody =>
      'We\'ll review it calmly and let you know the outcome. The other party won\'t be told before it\'s verified.';

  @override
  String get carColorSectionTitle => 'Pick the car color';

  @override
  String get addPhotosOptional => 'Add photos (optional)';

  @override
  String get howToOrderTitle => 'How do you place an order?';

  @override
  String get howToOrderStep1Title => 'Set your location on the map';

  @override
  String get howToOrderStep1Body =>
      'Tap the map or the locate button to pin your car\'s exact spot';

  @override
  String get howToOrderStep2Title => 'Pick your car and describe the fault';

  @override
  String get howToOrderStep2Body =>
      'A clear description and photos help the provider bring the right tools first time';

  @override
  String get howToOrderStep3Title => 'Send and pick your provider';

  @override
  String get howToOrderStep3Body =>
      'You\'ll see nearby providers and pick who comes — then their price arrives';

  @override
  String get sendRequest => 'Send Request';

  @override
  String get selectLocationOnMap => 'Please select car location on the map';

  @override
  String get tapMapToSetLocation => 'Tap the map to set location';

  @override
  String get brokenDownCar => 'Broken-down Car';

  @override
  String get noCarAdded =>
      'You haven\'t added a car yet. Add one from your profile first.';

  @override
  String get selectCar => 'Select Car';

  @override
  String get trackOrder => 'Track Order';

  @override
  String get searchingProvider => 'Searching for nearest available provider...';

  @override
  String get backToHome => 'Back to Home';

  @override
  String get searchingProviderTitle => 'Searching for provider...';

  @override
  String get orderSentToProviderTitle =>
      'Your request was sent to the provider';

  @override
  String get orderSentToProviderSub =>
      'The provider is reviewing your request and will reply with a price offer — you\'ll be notified as soon as they respond.';

  @override
  String get selectedProviderLabel => 'Selected provider';

  @override
  String get priceOfferReceived => 'Price offer received!';

  @override
  String get orderConfirmed => 'Order Confirmed';

  @override
  String get rejectedByProvider => 'Rejected by provider';

  @override
  String get priceRejected => 'Price rejected';

  @override
  String get orderCancelled => 'Order Cancelled';

  @override
  String get searchingProviderSub =>
      'Looking for nearest available provider to help you';

  @override
  String get reviewPriceOfferSub =>
      'You can review the price offer and accept or reject';

  @override
  String get providerOnWaySub => 'The provider is on their way to you now';

  @override
  String get resendOrChooseOther =>
      'You can resend the request or choose another provider';

  @override
  String get orderCancelledSub => 'This order has been cancelled';

  @override
  String get priceOfferLabel => 'Price Offer';

  @override
  String get reject => 'Reject';

  @override
  String get call => 'Call';

  @override
  String get message => 'Message';

  @override
  String get confirmedLabel => 'Confirmed';

  @override
  String get noNotifications => 'No notifications';

  @override
  String get noOrders => 'No orders';

  @override
  String get noOrdersHint =>
      'Your orders will appear here as soon as activity starts';

  @override
  String get allTab => 'All';

  @override
  String get activeTab => 'Active';

  @override
  String get completedTab => 'Completed';

  @override
  String get cancelledTab => 'Cancelled';

  @override
  String get cancelledAutoCaption => 'Response window expired — auto-cancelled';

  @override
  String get cancelledManualCaption => 'Cancelled manually';

  @override
  String get cancelledUnresponsiveCaption =>
      'Provider unreachable — auto-closed';

  @override
  String get historyLoadingMore => 'Loading more…';

  @override
  String get historyLoadMoreFailed => 'Couldn\'t load more — tap to retry';

  @override
  String get serviceLabel => 'Service:';

  @override
  String get orderDetails => 'Order details';

  @override
  String get orderDetailsLoadFailed => 'Couldn\'t load order details';

  @override
  String get customerRating => 'Customer rating';

  @override
  String get customerRatingEmpty => 'The customer hasn\'t rated this order yet';

  @override
  String get carLabel => 'Car:';

  @override
  String get addressLabel => 'Address:';

  @override
  String get notesLabel => 'Notes:';

  @override
  String get notificationLoadFailed => 'Couldn\'t load the notification';

  @override
  String get notificationNotFound => 'Notification not found';

  @override
  String get orderConfirmedShort => 'Confirmed';

  @override
  String get pendingLabel => 'Pending';

  @override
  String get offerReceivedLabel => 'Offer received';

  @override
  String get cancelledShortLabel => 'Cancelled';

  @override
  String get min => 'min';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get markAllReadHint => 'Mark as read';

  @override
  String get markAllReadDone => 'All notifications marked as read';

  @override
  String get markAllReadFailed => 'Couldn\'t mark notifications as read';

  @override
  String get notificationDetails => 'Notification details';

  @override
  String get notificationSentAt => 'Sent at';

  @override
  String get notificationBroadcast => 'Broadcast';

  @override
  String get nearbyRequests => 'Nearby Requests';

  @override
  String get offlineMessage => 'You are currently offline';

  @override
  String get offlineHint => 'Enable availability to receive requests';

  @override
  String get noNearbyRequests => 'No nearby requests at the moment';

  @override
  String get workshopInfo => 'Workshop Info';

  @override
  String get mySpecializations => 'My Specializations';

  @override
  String get attachImages => 'Attach Images (Optional)';

  @override
  String get camera => 'Camera';

  @override
  String get gallery => 'Gallery';

  @override
  String get deleteAccount => 'Delete Account';

  @override
  String appVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get deleteAccountConfirm =>
      'Are you sure you want to permanently delete your account? This cannot be undone.';

  @override
  String get cancel => 'Cancel';

  @override
  String get savedSuccessfully => 'Saved Successfully';

  @override
  String get avatarSaveFailed => 'Couldn\'t save the photo. Please try again.';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsSectionWorkshop => 'My profile & workshop';

  @override
  String get settingsSectionApp => 'App';

  @override
  String get settingsSectionSupportLegal => 'Support & legal';

  @override
  String get reviewReportAction => 'Report';

  @override
  String get reviewReportMenuItem => 'Report this review';

  @override
  String get reviewActionsTooltip => 'Review options';

  @override
  String get reviewReported => 'Reported';

  @override
  String get reviewReportTitle => 'Report a review';

  @override
  String get reviewReportSubtitle =>
      'Your report goes only to the Mahwar team. Neither the reviewer nor the provider will know, and the team decides.';

  @override
  String get reviewReportReasonLabel => 'Reason';

  @override
  String get reviewReasonAbuse => 'Abuse or insult';

  @override
  String get reviewReasonSpam => 'Spam or repetition';

  @override
  String get reviewReasonFalseInfo => 'Misleading information';

  @override
  String get reviewReasonContactInfo => 'Contact details shared';

  @override
  String get reviewReasonOther => 'Something else';

  @override
  String get reviewReportNoteLabel => 'More details (optional)';

  @override
  String get reviewReportNoteHint =>
      'e.g. the review shares a WhatsApp number to move customers off the app.';

  @override
  String get reviewReportSubmit => 'Send report';

  @override
  String get reviewReportSentTitle => 'Report received';

  @override
  String get reviewReportSentBody =>
      'We\'ll review it quietly and the decision will show soon. The reviewer won\'t know who reported.';

  @override
  String get rpcErrorReviewNotFound =>
      'This review isn\'t available to report (it may have been removed).';

  @override
  String get rpcErrorCannotReportOwnReview =>
      'You can\'t report your own review.';

  @override
  String get rpcErrorReviewReportAlreadySubmitted =>
      'You already reported this review and it\'s with the team.';

  @override
  String get autoCancelTitle => 'Auto-cancel order after 5 minutes';

  @override
  String get autoCancelSubtitle =>
      'If your request is not completed within 5 minutes it will be cancelled automatically (enabled by default)';

  @override
  String get workingHours => 'Working Hours';

  @override
  String get workingHoursHint =>
      'Set your working hours — outside these hours you won\'t appear in the available providers list';

  @override
  String get closed => 'Closed';

  @override
  String get openAt => 'Opens at';

  @override
  String get closeAt => 'Closes at';

  @override
  String get workingHoursSetTimes => 'Please set both open and close times';

  @override
  String get workingHoursInvalidRange => 'Open time must be before close time';

  @override
  String get searchProviderHint => 'Search provider by name';

  @override
  String get noProvidersMatch => 'No providers match your search';

  @override
  String get nationalIdInvalid =>
      'Invalid national ID. Make sure it is 14 digits matching your ID card.';

  @override
  String get nationalIdValid => 'National ID is valid';

  @override
  String get nationalIdRequiredToOrderTitle => 'National ID required';

  @override
  String get nationalIdRequiredToOrderBody =>
      'To submit a service request, add your valid national ID in your personal info first.';

  @override
  String get goToPersonalInfo => 'Go to personal info';

  @override
  String get sharePhoneConsent =>
      'Your phone will be shared with the provider until the request ends.';

  @override
  String get m => 'm';

  @override
  String get locationAccuracyLabel => 'Location accuracy';

  @override
  String get approximateLocationWarning =>
      'Approximate location, may not be precise';

  @override
  String get locatingNow => 'Locating you…';

  @override
  String get preciseLocationOffHint =>
      'Precise location is off in system settings — location will stay approximate until you enable it';

  @override
  String get openSettingsButton => 'Open settings';

  @override
  String get refineLocation => 'Refine location';

  @override
  String get providerListUpdateFailed => 'Couldn\'t refresh the list';

  @override
  String providerLastSeen(String time) {
    return 'Last seen: $time';
  }

  @override
  String get changePassword => 'Change Password';

  @override
  String get changePasswordSubtitle =>
      'Enter your current password then choose a new one (at least 6 characters).';

  @override
  String get currentPasswordLabel => 'Current Password';

  @override
  String get newPasswordLabel => 'New Password';

  @override
  String get confirmNewPasswordLabel => 'Confirm New Password';

  @override
  String get passwordChangedSuccess => 'Password changed successfully';

  @override
  String get passwordTooShort => 'Password must be at least 6 characters';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get enterCurrentPassword => 'Please enter your current password';

  @override
  String get enterNewPassword => 'Please enter a new password';

  @override
  String get enterConfirmPassword => 'Please confirm your new password';

  @override
  String get currentPasswordIncorrect => 'Current password is incorrect';

  @override
  String get newPasswordSameAsCurrent =>
      'New password must be different from the current one';

  @override
  String get reauthenticationRequired =>
      'For your security, please sign in again before changing your password';

  @override
  String get changePasswordNoEmail =>
      'Cannot change the password because no email is linked to this account';

  @override
  String get changePasswordFailed =>
      'Could not change your password. Please try again.';

  @override
  String get deleteAccountOtpPrompt =>
      'To confirm deletion we\'ll send a verification code to your registered phone number.';

  @override
  String get deleteAccountSendOtp => 'Send verification code';

  @override
  String deleteAccountOtpSentTo(String phone) {
    return 'Enter the 6-digit code sent to $phone';
  }

  @override
  String get deleteAccountOtpLabel => 'Verification code';

  @override
  String get deleteAccountOtpIncomplete =>
      'Enter the 6-digit verification code';

  @override
  String get deleteAccountInvalidOtp =>
      'The verification code is incorrect or expired. Request a new one.';

  @override
  String get deleteAccountRateLimited =>
      'Too many attempts in a short time. Try again shortly.';

  @override
  String get deleteAccountPhoneMissing =>
      'No phone number is linked to this account. Contact support to delete it.';

  @override
  String get deleteAccountFailed =>
      'Could not delete your account. Please try again.';

  @override
  String get changePasswordRateLimited =>
      'Too many attempts, try again shortly';

  @override
  String get delete => 'Delete';

  @override
  String get notificationTitleNewOrder => 'New order';

  @override
  String get notificationTitlePriceOffer => 'New price offer';

  @override
  String get notificationTitleOrderConfirmed => 'Order confirmed';

  @override
  String get notificationTitleOrderRejected => 'Order rejected';

  @override
  String get notificationTitleOrderRejectedForProvider =>
      'Your offer was rejected';

  @override
  String get notificationTitleOrderCancelled => 'Order cancelled';

  @override
  String get notificationTitleOrderCompleted => 'Order completed';

  @override
  String get notificationTitleCompletionRequest => 'Confirm order closure';

  @override
  String get notificationTitleCompletionReminder =>
      'Your order is still pending';

  @override
  String get notificationTitleShiftStarted => 'Work hours started';

  @override
  String get notificationTitleShiftEnded => 'Work hours ended';

  @override
  String get notificationTitleRatingReceived => 'New rating';

  @override
  String get notificationTitleNewMessage => 'New message';

  @override
  String get notificationTitleBroadcast => 'Notification';

  @override
  String get notificationTitleDefault => 'New notification';

  @override
  String notificationBodyNewOrderWithService(String service) {
    return 'You have a new order: $service';
  }

  @override
  String get notificationBodyNewOrder => 'You have a new order';

  @override
  String notificationBodyPriceOfferWithService(
    String provider,
    String price,
    String currency,
    String service,
  ) {
    return '$provider offered a price of $price $currency for $service';
  }

  @override
  String notificationBodyPriceOffer(
    String provider,
    String price,
    String currency,
  ) {
    return '$provider offered a price of $price $currency';
  }

  @override
  String get notificationBodyPriceOfferReceived =>
      'A new price offer was received';

  @override
  String get notificationBodyOrderConfirmedForProvider =>
      'The customer accepted your offer — you can start the job';

  @override
  String notificationBodyOrderRejectedWithProvider(String provider) {
    return 'The order was rejected by $provider';
  }

  @override
  String get notificationBodyOrderRejected => 'The order was rejected';

  @override
  String get notificationBodyOrderRejectedForProvider =>
      'The customer rejected your offer';

  @override
  String get notificationBodyOrderCancelled => 'This order was cancelled';

  @override
  String get notificationBodyOrderCancelledForProvider =>
      'The customer cancelled the order';

  @override
  String get notificationBodyOrderCompleted =>
      'The order service was completed successfully';

  @override
  String get notificationBodyCompletionRequest =>
      'The provider says the service is done. Confirm the closure, or report a problem — the order stays pending until you respond.';

  @override
  String get notificationBodyCompletionReminder =>
      'Please confirm the closure of your order — you can\'t request a new service until it\'s closed.';

  @override
  String get notificationBodyShiftStarted =>
      'Your working hours have started — you are now available to customers';

  @override
  String get notificationBodyShiftEnded =>
      'Your working hours have ended — you are now unavailable';

  @override
  String notificationBodyRatingWithValue(String rating) {
    return 'You received a rating of $rating out of 5';
  }

  @override
  String get notificationBodyRating => 'You received a new rating';

  @override
  String get notificationBodyNewMessage => 'You received a new message';

  @override
  String get notificationBodyDefault => 'There is a new update for Mahwar';

  @override
  String get notificationTitlePriceChangeRequest => 'Price change request';

  @override
  String notificationBodyPriceChangeRequest(
    String oldPrice,
    String newPrice,
    String currency,
  ) {
    return 'The provider asked to change the price from $oldPrice $currency to $newPrice $currency. Review the reason and decide within 10 minutes.';
  }

  @override
  String get notificationTitlePriceChangeApproved => 'Price change approved';

  @override
  String notificationBodyPriceChangeApproved(String newPrice, String currency) {
    return 'The customer approved the new price of $newPrice $currency — continue the job';
  }

  @override
  String get notificationTitlePriceChangeRejected => 'Price change rejected';

  @override
  String notificationBodyPriceChangeRejected(String newPrice, String currency) {
    return 'The customer rejected the new price of $newPrice $currency. Choose: continue at the original price or withdraw.';
  }

  @override
  String get notificationTitlePriceChangeContinued => 'Provider will continue';

  @override
  String notificationBodyPriceChangeContinued(String price, String currency) {
    return 'The provider confirmed they will continue at the original price of $price $currency';
  }

  @override
  String get notificationTitlePriceChangeExpired => 'Price change expired';

  @override
  String get notificationBodyPriceChangeExpired =>
      'The response window for the price change expired — the provider can continue at the original price or withdraw.';

  @override
  String get notificationTitleOrderWithdrawnAfterInspection =>
      'Provider withdrew';

  @override
  String get notificationBodyOrderWithdrawnAfterInspection =>
      'The provider withdrew after inspecting the problem. You can choose another provider to complete the order.';

  @override
  String get priceChangeRequestTitle => 'Price change request';

  @override
  String priceChangeCurrentPrice(String price, String currency) {
    return 'Current price: $price $currency';
  }

  @override
  String get priceChangeNewPriceLabel => 'New price';

  @override
  String get priceChangeReasonLabel => 'Reason for the change';

  @override
  String get priceChangeReasonHint =>
      'Example: the problem is bigger than described and needs extra parts';

  @override
  String get priceChangePhotosHint =>
      'Add photos of the problem (optional, up to 5)';

  @override
  String get priceChangeSubmit => 'Send change request';

  @override
  String get priceChangeSent =>
      'Change request sent — waiting for the customer';

  @override
  String get priceChangeOnlyOnce =>
      'A change request already exists for this order; a second one is not allowed.';

  @override
  String get priceChangeInvalidNewPrice =>
      'Enter a valid price that differs from the current one.';

  @override
  String get priceChangePendingHint =>
      'You requested a price change — waiting for the customer';

  @override
  String get priceChangeRejectedTitle => 'The customer rejected the new price';

  @override
  String get priceChangeContinueOriginal => 'Continue at the original price';

  @override
  String get priceChangeWithdraw => 'Withdraw from the order';

  @override
  String get priceChangeWithdrawConfirmTitle => 'Withdraw from the order?';

  @override
  String get priceChangeWithdrawConfirmBody =>
      'The order will be closed and the customer will choose another provider. This cannot be undone.';

  @override
  String get priceChangeWithdrawConfirmLabel => 'Yes, withdraw';

  @override
  String get priceChangeContinuedToast =>
      'Done — the order continues at the original price';

  @override
  String get priceChangeWithdrawnToast => 'You withdrew from the order';

  @override
  String get priceChangeRequest => 'Request a price change';

  @override
  String get priceRevisionPendingTitle =>
      'The provider requested a price change';

  @override
  String priceRevisionFromTo(
    String oldPrice,
    String newPrice,
    String currency,
  ) {
    return 'From $oldPrice $currency to $newPrice $currency';
  }

  @override
  String get priceRevisionReasonLabel => 'Reason';

  @override
  String get priceRevisionApprove => 'Approve the new price';

  @override
  String get priceRevisionReject => 'Reject the new price';

  @override
  String priceRevisionTimeLeft(String time) {
    return 'Response window left: $time';
  }

  @override
  String get priceRevisionExpiredHint =>
      'The response window expired — the change is treated as rejected and the provider decides.';

  @override
  String get priceRevisionApprovedHint =>
      'You approved the new price. The order continues.';

  @override
  String get priceRevisionRejectedHint =>
      'You rejected the new price — the provider chooses between continuing at the original price or withdrawing.';

  @override
  String get priceRevisionAwaitProvider =>
      'Waiting for the provider\'s decision.';

  @override
  String get priceRevisionContinued =>
      'The provider will continue at the original price.';

  @override
  String get chooseAnotherProvider => 'Choose another provider';

  @override
  String providersAvailableNow(int count) {
    return 'Available now: $count';
  }

  @override
  String providersBusyNow(int count) {
    return 'Busy: $count';
  }

  @override
  String get providersHeaderHint =>
      'Pick a provider nearby — prices differ between them';

  @override
  String get notificationTimeNow => 'Just now';

  @override
  String notificationTimeMinutes(int count) {
    return '$count minutes ago';
  }

  @override
  String notificationTimeHours(int count) {
    return '$count hours ago';
  }

  @override
  String notificationTimeDays(int count) {
    return '$count days ago';
  }

  @override
  String get notificationRatingLabel => 'Rating';

  @override
  String notificationRatingOfFive(String rating) {
    return '$rating out of 5';
  }

  @override
  String get notificationFromCustomer => 'From customer';

  @override
  String get notificationCustomerFallback => 'Customer';

  @override
  String get notificationRatingDate => 'Rating date';

  @override
  String get notificationCommentLabel => 'Comment';

  @override
  String get viewTransactionDetails => 'View transaction details';

  @override
  String get availabilityOnlineTitle => 'I\'m available now';

  @override
  String get availabilityOfflineTitle => 'Currently unavailable';

  @override
  String get availabilityOnlineHint =>
      'You\'ll receive requests near your location';

  @override
  String get availabilityOfflineHint =>
      'You won\'t receive any requests right now';

  @override
  String get stepAssigned => 'Assigned';

  @override
  String get stepPriceOffer => 'Price offer';

  @override
  String get stepConfirmation => 'Confirmation';

  @override
  String get stepCompletion => 'Completion';

  @override
  String get ownerStepSent => 'Sent';

  @override
  String get ownerStepProviderResponse => 'Provider response';

  @override
  String get acceptOffer => 'Accept offer';

  @override
  String get rejectOffer => 'Reject offer';

  @override
  String get providerRespondedWithOffer =>
      'The provider responded to your request with a price';

  @override
  String get agreedPrice => 'Agreed price';

  @override
  String get completeOrder => 'Complete order';

  @override
  String get acceptOrder => 'Accept request';

  @override
  String get waitingYourResponse => 'Waiting for your response to the request';

  @override
  String get waitingCustomerConfirmation =>
      'Waiting for the customer to confirm the offer';

  @override
  String get locationUnavailable => 'Location unavailable';

  @override
  String autoCancelCountdown(String time) {
    return 'Provider response window — the order auto-cancels in $time';
  }

  @override
  String get tapToViewFullMap => 'Tap to view the full map';

  @override
  String get orderStatusCompletedTitle => 'Order completed';

  @override
  String get orderStatusCompletedSubtitle =>
      'Service completed successfully, we hope you had a good experience';

  @override
  String get imagePickError => 'An error occurred while picking the image';

  @override
  String get orderLoadFailed => 'Couldn\'t load order data';

  @override
  String get orderNoLongerAvailable =>
      'Sorry, this request is no longer available (it may have expired)';

  @override
  String get enterPrice => 'Please enter the proposed price';

  @override
  String get enterValidPrice => 'Please enter a valid price';

  @override
  String get offerSentSuccess => 'Price offer sent successfully';

  @override
  String get offerSendingPleaseWait =>
      'Sending the offer… please don\'t close the app';

  @override
  String get rejectSendingPleaseWait =>
      'Rejecting the order… please don\'t close the app';

  @override
  String get rejectOrder => 'Reject request';

  @override
  String get rejectOrderConfirm =>
      'Are you sure you want to reject this request?';

  @override
  String get orderRejectedToast => 'Request rejected';

  @override
  String get customerPhotos => 'Photos from customer';

  @override
  String get customerLocationMap => 'Customer location map';

  @override
  String get proposedPriceEgp => 'Proposed price (EGP)';

  @override
  String get priceHintExample => 'e.g. 350';

  @override
  String get etaMinutesLabel => 'Estimated time of arrival (min)';

  @override
  String get etaHintExample => 'e.g. 15';

  @override
  String get notesToOwnerOptional => 'Notes to the owner (optional)';

  @override
  String get notesHint => 'Write any extra details about the service...';

  @override
  String yourAttachedPhotos(int count) {
    return 'Photos attached by you ($count)';
  }

  @override
  String get submitOffer => 'Submit offer';

  @override
  String get cancelOrderConfirmTitle => 'Cancel request?';

  @override
  String get cancelOrderConfirmBody =>
      'The current request will be cancelled and the provider will be notified (if assigned).';

  @override
  String get goBack => 'Go back';

  @override
  String get providerPhoneUnavailable => 'Provider\'s number is unavailable';

  @override
  String get selectRatingPrompt => 'Please select a rating from 1 to 5';

  @override
  String get ratingSubmittedThanks =>
      'Thank you! Your rating has been submitted';

  @override
  String get providerRated => 'Provider rated';

  @override
  String get ratingExperiencePrompt =>
      'How was your experience with the provider?';

  @override
  String get addCommentOptionalHint => 'Add a comment (optional)...';

  @override
  String get submitRating => 'Submit rating';

  @override
  String get providerRejectOrderConfirmTitle => 'Reject request?';

  @override
  String get providerRejectOrderConfirmBody =>
      'The customer will be notified and this request will be cancelled.';

  @override
  String get providerRejectOrderConfirmLabel => 'Yes, reject request';

  @override
  String get providerOrderNoLongerAvailable =>
      'This request is no longer available (it may have expired)';

  @override
  String get completeOrderTitle => 'Complete request?';

  @override
  String get completeOrderConfirmBody =>
      'The service will be marked complete and the customer will be able to rate you afterwards.';

  @override
  String get orderCompletedToast => 'Request completed successfully';

  @override
  String get currentOrdersTitle => 'Your current requests';

  @override
  String get providerNewOrderBadge => 'New order';

  @override
  String get providerViewOrder => 'View order';

  @override
  String get providePriceOffer => 'Make a price offer';

  @override
  String get locatingLocation => 'Locating...';

  @override
  String get openingBrowser => 'Opening browser...';

  @override
  String get providerDataUnavailable => 'Provider data unavailable';

  @override
  String get providerLoadFailed =>
      'Couldn\'t load the provider\'s details. Check your connection and try again.';

  @override
  String get mustLoginToSend => 'You must log in to send the request';

  @override
  String get requestDataNotFound =>
      'Couldn\'t find the request data, please re-enter it';

  @override
  String get phoneUnavailable => 'Phone number unavailable';

  @override
  String get cannotCallNumber => 'Cannot call this number';

  @override
  String get providerDetailsTitle => 'Provider details';

  @override
  String get requestSummaryTitle => 'Your request';

  @override
  String get editRequestAction => 'Edit';

  @override
  String get summaryServiceLabel => 'Service type';

  @override
  String get summaryCarLabel => 'Car';

  @override
  String get summaryPhotosLabel => 'Attached photos';

  @override
  String get providerContactSection => 'Contact details';

  @override
  String get providerServiceSection => 'Service details';

  @override
  String get providerActionsSection => 'Actions';

  @override
  String get providerCompletedStat => 'Completed orders';

  @override
  String get providerRatingsStat => 'Ratings';

  @override
  String get fileComplaintAction => 'File a complaint';

  @override
  String get complaintTicketTitle => 'Provider complaint ticket';

  @override
  String get complaintTicketSubtitle =>
      'Your complaint goes straight to the Mahwar team. You can follow up from “My tickets”.';

  @override
  String get complaintTicketStamp => 'COMPLAINT';

  @override
  String get complaintReasonSection => 'Reason for the complaint';

  @override
  String get complaintReasonNoShow => 'Late or didn\'t show up';

  @override
  String get complaintReasonOvercharge => 'Asked for more than agreed';

  @override
  String get complaintReasonBehavior => 'Inappropriate behavior';

  @override
  String get complaintReasonPoorService => 'Poor or incomplete service';

  @override
  String get complaintReasonRefused => 'Refused to finish the job';

  @override
  String get complaintReasonSafety => 'Safety or service-vehicle issue';

  @override
  String get complaintReasonOther => 'Other reason';

  @override
  String get complaintReasonRequired => 'Pick a reason first';

  @override
  String get complaintDetailsSection => 'Complaint details';

  @override
  String get complaintDetailsHint =>
      'Describe what happened: when, where, and what you agreed on beforehand.';

  @override
  String get complaintDetailsTooShort =>
      'Write at least 15 characters so our team can understand the issue.';

  @override
  String get complaintNotice =>
      'False or repeated complaints without a clear reason may lead to account suspension.';

  @override
  String get complaintSubmit => 'Send complaint';

  @override
  String get complaintSuccessTitle => 'Complaint received';

  @override
  String get complaintSuccessBody =>
      'The Mahwar team will review it. You can follow up from “My tickets” anytime.';

  @override
  String get complaintDone => 'Done';

  @override
  String get viewProviderProfile => 'View profile';

  @override
  String get serviceVehicle => 'Service vehicle';

  @override
  String get hasServiceVehicle => 'Has a service vehicle';

  @override
  String get noServiceVehicle => 'No service vehicle';

  @override
  String get availableNow => 'Available now';

  @override
  String get providerBusyNow => 'Busy with an order';

  @override
  String get filterProvidersTitle => 'Filter providers';

  @override
  String get filterAvailability => 'Availability';

  @override
  String get filterAvailableOnly => 'Available only';

  @override
  String get filterMinRating => 'Minimum rating';

  @override
  String get filterMaxDistance => 'Maximum distance';

  @override
  String get filterClear => 'Clear filter';

  @override
  String get sendRequestToProvider => 'Send request to this provider';

  @override
  String get sendRequestNote =>
      'The request goes only to this provider, who has a short window to respond before it auto-cancels.';

  @override
  String providersLoadFailed(String error) {
    return 'Couldn\'t load providers: $error';
  }

  @override
  String get selectProvider => 'Select provider';

  @override
  String get noNearbyProviders => 'No providers available nearby';

  @override
  String get nearbyMapEntryTitle => 'Providers around you on the map';

  @override
  String get nearbyMapEntrySubtitle =>
      'See the workshops and providers available around your location';

  @override
  String get ownerMapPreviewHint => 'Tap to see the services around you';

  @override
  String get comingSoonMoreServices => 'More services coming soon';

  @override
  String get moreServicesBetaTitle => 'The app is in beta';

  @override
  String get moreServicesBetaBody => 'New services are announced on Instagram.';

  @override
  String get moreServicesFollowAction => 'Follow @mahwar_app';

  @override
  String get moreServicesVisitSite => 'Visit our website';

  @override
  String get homeHowItWorksTitle => 'How Mahwar works';

  @override
  String get homeHowItWorksStep1Title => 'Request your service';

  @override
  String get homeHowItWorksStep1Body =>
      'Tell us what you need, where you are, and pick your provider';

  @override
  String get homeHowItWorksStep2Title => 'Get the price and approve';

  @override
  String get homeHowItWorksStep2Body =>
      'The provider sends a price — you accept or reject freely';

  @override
  String get homeHowItWorksStep3Title => 'Track and rate';

  @override
  String get homeHowItWorksStep3Body =>
      'Follow the provider\'s arrival, then rate the service';

  @override
  String get homeSupportTitle => 'Need help?';

  @override
  String get homeSupportSubtitle =>
      'Our support team is ready whenever you need';

  @override
  String get currentLocationLabel => 'Your current location';

  @override
  String get faultLocationOnMap => 'The fault location is shown on the map';

  @override
  String get providersMapTitle => 'Providers around you';

  @override
  String providersMapCount(int count) {
    return 'Available now: $count providers';
  }

  @override
  String get providersMapEmpty =>
      'No providers are available right now — try refreshing the map in a moment';

  @override
  String get providersMapLocationFailed =>
      'Could not determine your location. Enable location services and try again.';

  @override
  String get providersMapLoadFailed => 'Could not load providers on the map.';

  @override
  String get providersMapRefresh => 'Refresh';

  @override
  String get providersMapRecenter => 'Back to my location';

  @override
  String get providersMapViewProfile => 'View details';

  @override
  String get providersMapDirections => 'Directions';

  @override
  String get providersMapFilterAll => 'All';

  @override
  String get providersMapListView => 'List';

  @override
  String get providersMapMapView => 'Map';

  @override
  String get providersMapZoomIn => 'Zoom in';

  @override
  String get providersMapZoomOut => 'Zoom out';

  @override
  String get providersMapSelfWorkshop => 'Your workshop';

  @override
  String get providerMapSettingsTooltip => 'Map settings';

  @override
  String get providerMapSettingsTitle => 'Map settings';

  @override
  String get providerMapSettingsSubtitle =>
      'These settings apply to your device only — customers still see the standard look. Extra prominence and map animations are coming in the paid visibility plan.';

  @override
  String get providerMapVisibilityTitle => 'Your visibility';

  @override
  String get providerMapVisibilityHint =>
      'A score based on your current data — complete these items to appear to more customers.';

  @override
  String get providerMapVisibilityFailed =>
      'Could not calculate your visibility';

  @override
  String get providerMapFactorOnline => 'Your account is online';

  @override
  String get providerMapFactorWorkplace => 'Workshop location is set';

  @override
  String get providerMapFactorAvatar => 'Profile photo';

  @override
  String get providerMapFactorServices => 'Registered specializations';

  @override
  String get providerMapFactorRatings => 'Customer ratings';

  @override
  String get providerMapProminenceTitle => 'Your pin prominence';

  @override
  String get providerMapProminenceHint =>
      'How your pin looks on your screen — customers do not see this change yet.';

  @override
  String get providerMapProminenceCalm => 'Calm';

  @override
  String get providerMapProminenceBalanced => 'Balanced';

  @override
  String get providerMapProminenceBold => 'Bold';

  @override
  String get providerMapPreviewNote => 'Preview on your device only';

  @override
  String get providerMapSettingsDone => 'Done';

  @override
  String mapLoadFailed(String error) {
    return 'Couldn\'t load map data: $error';
  }

  @override
  String get mapTilesUnavailable => 'Couldn\'t load the map';

  @override
  String get noMapAppsAvailable => 'No map apps available on your device';

  @override
  String get navigateToCustomerTitle =>
      'The customer approved the price — head to them now';

  @override
  String get navigateToCustomerAction => 'Navigate to customer';

  @override
  String get enableLocationService =>
      'Please enable location services (GPS) in your device settings';

  @override
  String get locationPermissionDenied =>
      'Location access permission was denied';

  @override
  String get locationPermissionDeniedForever =>
      'Location permission is permanently denied, please enable it from the app settings';

  @override
  String get locationDetectFailed => 'Couldn\'t determine the current location';

  @override
  String get accessMapTitle => 'Access map';

  @override
  String get customerLocationLabel => 'Customer location';

  @override
  String get yourLocationLabel => 'Your location';

  @override
  String approxDistanceToCustomer(String distance) {
    return 'Approximate distance to customer: $distance';
  }

  @override
  String approxDistance(String distance) {
    return 'Approximate distance: $distance';
  }

  @override
  String get openRouteInMaps => 'Open route in maps';

  @override
  String get locateCurrentPositionTooltip => 'Locate my current position';

  @override
  String get orderStatusCompleted => 'Completed';

  @override
  String get orderStatusAwaitingCompletion => 'Awaiting closure confirmation';

  @override
  String get orderAwaitingCompletionSub =>
      'The provider finished the service — the order closes after the closure is confirmed.';

  @override
  String get rpcErrorOrderClosureRequired =>
      'You have a pending order from the provider. Confirm its closure before requesting a new service.';

  @override
  String get rpcErrorOrderNotAwaiting =>
      'This order is not awaiting closure — refresh the page.';

  @override
  String get rpcErrorComplaintTooEarly =>
      'The closure-stall complaint is available one hour after the closure request.';

  @override
  String get rpcErrorInvalidReportContext =>
      'Invalid report type for this case.';

  @override
  String get rpcErrorNoProvider =>
      'No provider is linked to this order yet — refresh and try again.';

  @override
  String get rpcErrorInvalidReportCategory =>
      'Invalid report category. Pick one from the list.';

  @override
  String get rpcErrorInvalidReportReason =>
      'Invalid report reason. Pick one from the list.';

  @override
  String get rpcErrorReportBodyTooLong =>
      'The report details are too long. Shorten them and try again.';

  @override
  String get rpcErrorNoCounterparty =>
      'No provider is linked to this order yet.';

  @override
  String get rpcErrorTooManyIds => 'Too many account ids were requested.';

  @override
  String get rpcErrorInvalidAccuracy =>
      'Invalid location reading — try again in a moment.';

  @override
  String get rpcErrorInvalidBody =>
      'Invalid message body — check its length and try again.';

  @override
  String get rpcErrorOrderNotActive =>
      'This action is only available while the order is confirmed — refresh.';

  @override
  String get rpcErrorProviderNotFound =>
      'Provider account not found. Sign in again and retry.';

  @override
  String get rpcErrorUserNotFound => 'Account not found.';

  @override
  String get exactAlarmPromptTitle => 'Get the alarm on time';

  @override
  String get exactAlarmPromptBody =>
      'So the follow-up alarm reaches you if the provider goes silent, Mahwar needs the \"Alarms & reminders\" permission from Android settings. We\'ll open it once — enable it and come back to the app.';

  @override
  String get exactAlarmPromptEnable => 'Open settings';

  @override
  String get exactAlarmPromptLater => 'Not now';

  @override
  String get completionChoiceTitle => 'The provider says the service is done';

  @override
  String get completionChoiceBody =>
      'The order closes after your response. Confirm the closure if the service was done, or report a problem — the report goes to the admin only.';

  @override
  String get completionChoiceGood => 'Completed satisfactorily';

  @override
  String get completionChoiceProblem => 'I have a problem';

  @override
  String get completionConfirmTitle => 'Confirm the service is done?';

  @override
  String get completionConfirmBody =>
      'The order closes once you confirm, and the closure can\'t be undone.';

  @override
  String get completionConfirmLabel => 'Yes, it\'s done';

  @override
  String get completionClosedToast => 'Order closed successfully';

  @override
  String get completionPendingBadge => 'Awaiting your response';

  @override
  String get completionPendingSectionTitle => 'Awaiting closure confirmation';

  @override
  String get completionArchiveTab => 'Archive';

  @override
  String get completionArchiveEmpty => 'No orders in the archive';

  @override
  String get closureComplaintTitle => 'Report the problem';

  @override
  String get closureComplaintSubtitle =>
      'The order closes once the report is sent, and the report goes to the Mahwar admin only — the provider learns about it only after the admin confirms.';

  @override
  String get closureComplaintSubmit => 'Send report and close order';

  @override
  String get closureComplaintReceivedTitle => 'Order closed';

  @override
  String get closureComplaintReceivedBody =>
      'We received your report and will review it calmly. Thanks for helping keep Mahwar\'s quality high.';

  @override
  String get orderClosureRequiredTitle => 'You have a pending order';

  @override
  String get orderClosureRequiredBody =>
      'The provider finished a previous order and is waiting for your closure confirmation. You can\'t request a new service (or SOS) until you close it.';

  @override
  String get orderClosureRequiredOpen => 'Open the pending order';

  @override
  String get providerCompleteSheetTitle => 'Finished the service?';

  @override
  String get providerCompleteSheetBody =>
      'The owner will get a closure confirmation request. The order closes when they respond — follow up with them, and the job counts for you after closure.';

  @override
  String get providerCompleteSheetConfirm =>
      'Done — request owner confirmation';

  @override
  String get providerCompleteSheetReport =>
      'Report a problem with the customer';

  @override
  String get providerCompletionRequestedToast =>
      'Owner notified — the order awaits their closure confirmation';

  @override
  String get providerAwaitingClosureTitle => 'Awaiting owner confirmation';

  @override
  String get providerAwaitingClosureBody =>
      'Closing is in the owner\'s hands — follow up so the job counts for you. If they don\'t respond within an hour you can file a complaint and the admin will act.';

  @override
  String get activityAwaitingClosure => 'Awaiting closure confirmation';

  @override
  String get activityCompletionRequested =>
      'Provider finished the service and requested closure';

  @override
  String get waitingOwnerClosure =>
      'The provider finished the service — needs your confirmation';

  @override
  String get waitingOwnerClosureHint =>
      'Confirm the closure or report a problem from the order screen';

  @override
  String get providerStallComplaint =>
      'Owner isn\'t responding — file a complaint';

  @override
  String get noRatingsYet => 'No ratings yet';

  @override
  String ratingSummary(String avg, int count) {
    return '$avg ($count ratings)';
  }

  @override
  String get supportScopeEmergency => 'Roadside emergency';

  @override
  String get supportScopeOnSite => 'At the workshop';

  @override
  String get supportScopeBoth => 'Both';

  @override
  String get supportScopeBothDetailed => 'In the workshop and on the road';

  @override
  String get providerServiceModeTitle => 'How you work';

  @override
  String get providerServiceModeBody =>
      'Roadside only means you travel to the customer with no fixed workshop. Workshop means the customer comes to you. Pick honestly so customers find you correctly.';

  @override
  String get providerServiceModeEmergency => 'Roadside only';

  @override
  String get providerServiceModeOnSite => 'Workshop only';

  @override
  String get providerServiceModeBoth => 'Workshop and roadside';

  @override
  String get providerWorkplaceTitle => 'Workshop location';

  @override
  String get providerWorkplaceBody =>
      'This is the place shown on the services map and where customers head to.';

  @override
  String get providerWorkplaceRequired =>
      'Pick your workshop location on the map first (required if you serve customers from a workshop).';

  @override
  String get providerWorkplacePick => 'Pick the workshop location on the map';

  @override
  String get providerWorkplaceConfirm => 'Confirm workshop location';

  @override
  String get providerWorkplaceChange => 'Change workshop location';

  @override
  String get providerWorkplaceSaved => 'Workshop location saved.';

  @override
  String get providerWorkplaceMissingTitle =>
      'Your workshop location is missing';

  @override
  String get providerWorkplaceMissingBody =>
      'Customers on the services map cannot see you because your workshop location is not set. Set it to appear on the map.';

  @override
  String get providerWorkplaceMissingCta => 'Set your workshop location';

  @override
  String get mapEmergencyProvidersNote =>
      'The services map shows workshops only — roadside providers appear when you request roadside help.';

  @override
  String get transactionSummaryTitle => 'Transaction summary';

  @override
  String get transactionDateLabel => 'Transaction date';

  @override
  String get transactionClosedDateLabel => 'Completion date';

  @override
  String get transactionProviderLabel => 'Provider';

  @override
  String get transactionPathTitle => 'Transaction path';

  @override
  String get transactionSucceeded => 'Transaction completed successfully';

  @override
  String get transactionFailed => 'Transaction not completed';

  @override
  String get transactionEventOrderSent => 'Order sent';

  @override
  String get transactionEventProviderReceived => 'Provider received the order';

  @override
  String transactionEventOfferWithPrice(String price, String currency) {
    return 'Provider submitted a price offer ($price $currency)';
  }

  @override
  String get transactionEventOfferConfirmed => 'Offer confirmed';

  @override
  String transactionEventPriceChangeRequested(
    String oldPrice,
    String newPrice,
    String currency,
  ) {
    return 'Provider requested a price change after inspection ($oldPrice → $newPrice $currency)';
  }

  @override
  String get transactionEventPriceChangeAwaitingOwner =>
      'Waiting for the response to the new price';

  @override
  String get transactionEventPriceChangeApproved => 'New price approved';

  @override
  String get transactionEventPriceChangeRejected => 'New price rejected';

  @override
  String get transactionEventPriceChangeExpired =>
      'Response window expired — the new price is treated as rejected';

  @override
  String get transactionEventPriceChangeAwaitingProvider =>
      'Waiting for the provider to continue at the original price or withdraw';

  @override
  String transactionEventPriceChangeContinued(String price, String currency) {
    return 'Provider chose to continue at the original price ($price $currency)';
  }

  @override
  String get transactionEventPriceChangeWithdrawn =>
      'Provider withdrew after the new price was rejected';

  @override
  String get transactionEventCompleted => 'Transaction completed';

  @override
  String get transactionEventRejectedByProvider =>
      'Provider rejected the transaction';

  @override
  String get transactionEventRejectedByOwner =>
      'Customer rejected the price offer';

  @override
  String get transactionEventCancelledTimeout =>
      'Order cancelled (response timeout)';

  @override
  String get transactionFailureProvider => 'Rejected by the provider';

  @override
  String get transactionFailureProviderWithdrawn =>
      'Provider withdrew after the new price was rejected';

  @override
  String get transactionFailureOwner => 'Rejected by the customer';

  @override
  String get transactionFailureAutoCancel =>
      'Auto-cancelled (response timeout)';

  @override
  String get orderTimelineTitle => 'Order timeline';

  @override
  String get apply => 'Apply';

  @override
  String orderHistoryLoadFailed(String error) {
    return 'Failed to load history: $error';
  }

  @override
  String get selectTransactionDate => 'Select transaction date';

  @override
  String get filterByDateAllDays => 'Filter by date: all days';

  @override
  String get ratingExperienceTitle => 'Rate your experience with the provider';

  @override
  String get ratingQualityPrompt => 'How was the service quality?';

  @override
  String ratingProviderPrompt(String name) {
    return 'How was the service from \"$name\"?';
  }

  @override
  String get rateLater => 'Rate later';

  @override
  String get rpcErrorOrderNotFound => 'This request no longer exists.';

  @override
  String get rpcErrorNotOwner =>
      'You do not have permission to perform this action on this request.';

  @override
  String get rpcErrorOrderNotPending =>
      'This request is no longer available; it may have been processed or cancelled.';

  @override
  String get rpcErrorNotAssigned =>
      'This request has not been assigned to a provider yet.';

  @override
  String get rpcErrorNotProvider =>
      'You do not have permission to handle this request.';

  @override
  String get rpcErrorInvalidPrice =>
      'Invalid price. Enter an amount greater than zero.';

  @override
  String get rpcErrorNotPricedOrNotOwner =>
      'There is no valid quote for this request, or you are not its owner.';

  @override
  String get rpcErrorNotConfirmedOrNotProvider =>
      'The request is not confirmed, or you are not the assigned provider.';

  @override
  String get rpcErrorInvalidRating =>
      'Invalid rating value (must be between 1 and 5).';

  @override
  String get rpcErrorOrderNotCompleted =>
      'You can only rate a request after it is completed.';

  @override
  String get rpcErrorAlreadyRated => 'This request has already been rated.';

  @override
  String get rpcErrorOrderNotFoundOrForbidden =>
      'The request does not exist, or you do not have access to it.';

  @override
  String get rpcErrorOwnerNationalIdMissing =>
      'A valid national ID is required to complete the request. Please update your profile.';

  @override
  String get rpcErrorOwnerNationalIdInvalid =>
      'The national ID on your account is invalid. Please update it in your profile.';

  @override
  String get rpcErrorDuplicatePendingOrder =>
      'You already have a pending request. Cancel it or wait for it before creating a new one.';

  @override
  String get rpcErrorProviderUnavailable =>
      'This provider is no longer available for this request. Please try another provider.';

  @override
  String get rpcErrorProviderBusy =>
      'This provider is currently working on another order. Please try another provider or wait until they finish the current one.';

  @override
  String get rpcErrorOrderTaken =>
      'Another driver from this organization already took this order. A new request will appear soon.';

  @override
  String get rpcErrorTooManyAttachments => 'Too many photos (maximum is 10).';

  @override
  String get rpcErrorInvalidAttachmentUrl =>
      'One of the attached photos could not be verified. Please try again.';

  @override
  String get rpcErrorNotAuthenticated =>
      'Your session has expired. Please sign in again.';

  @override
  String get rpcErrorPhoneNotVerified =>
      'Please verify your phone number first to complete this action.';

  @override
  String get rpcErrorPhoneChangeRequiresOtp =>
      'Changing your phone number requires SMS verification. Use the Change number button.';

  @override
  String get rpcErrorGeneric => 'Something went wrong. Please try again.';

  @override
  String get otpErrorExpired =>
      'The code is incorrect or has expired. Try again.';

  @override
  String get otpErrorRateLimited =>
      'Too many attempts. Wait a moment and try again.';

  @override
  String get otpErrorSendFailed =>
      'We couldn\'t send the code. Try again later.';

  @override
  String get otpErrorPhoneExists =>
      'This phone number is already registered to another account.';

  @override
  String get otpErrorPhoneNotConfirmed =>
      'The phone number is not confirmed. Try the code again.';

  @override
  String get otpErrorReauth => 'Please sign in again to continue.';

  @override
  String get otpErrorUserNotFound =>
      'We couldn\'t send a code. Check the phone number and try again.';

  @override
  String get otpErrorGeneric =>
      'Something went wrong. Check your connection and try again.';

  @override
  String get recoveryNeutralError =>
      'We couldn\'t send a code. Check the phone number and try again.';

  @override
  String get changePhoneThrottleError =>
      'Too many attempts. Please try again later.';

  @override
  String get changePhoneLookupFailed =>
      'Couldn\'t verify the phone number. Please try again.';

  @override
  String get signupGenericError =>
      'Something went wrong while creating your account. Please try again.';

  @override
  String get signupMissingWorkshopName => 'Please enter the workshop name.';

  @override
  String get signupMissingNationalId => 'Please enter your national ID.';

  @override
  String get signupMissingAddress => 'Please enter the address.';

  @override
  String get signupMissingLocation => 'Please set your location on the map.';

  @override
  String get signupMissingSpecialization =>
      'Please choose at least one specialization.';

  @override
  String get signupInvalidRole =>
      'There was an error with the account type. Please try signing up again.';

  @override
  String get signupDuplicatePhone => 'This phone number is already registered.';

  @override
  String get signupDuplicateNationalId =>
      'This national ID is already registered.';

  @override
  String get signupUniqueViolation =>
      'The phone number or national ID is already registered.';

  @override
  String get signupChecking => 'Checking…';

  @override
  String get signupPhoneAvailable => 'Phone number is available';

  @override
  String get signupNationalIdAvailable => 'National ID is available';

  @override
  String get signupAccountExistsCustomer =>
      'The phone number or national ID is already registered to a customer account. Please sign in from the customer login page.';

  @override
  String get signupAccountExistsProvider =>
      'The phone number or national ID is already registered to a provider account. Please sign in from the provider login page.';

  @override
  String get signupAccountExistsUnknown =>
      'The phone number or national ID is already registered to another account. Please sign in with the existing account.';

  @override
  String get roleMismatchProvider =>
      'This account is registered as a provider. Please sign in from the provider login page.';

  @override
  String get roleMismatchCustomer =>
      'This account is registered as a customer. Please sign in from the customer login page.';

  @override
  String get roleUnresolved =>
      'Could not determine the account type after signing in. Please try again.';

  @override
  String get signOutSuccess => 'Signed out';

  @override
  String get confirmAction => 'Confirm';

  @override
  String get cancelAction => 'Back';

  @override
  String get errorTitle => 'Error';

  @override
  String get okButton => 'OK';

  @override
  String get errPhoneDuplicate =>
      'This phone number is already registered to another account. Please use a different number or sign in to the existing account.';

  @override
  String get errNationalIdDuplicate =>
      'This national ID is already registered to another account. If you already have an account, please sign in to it.';

  @override
  String get errEmailDuplicate =>
      'This email is already registered to another account. Please sign in to the existing account or use a different email.';

  @override
  String get errInvalidCredentials =>
      'Incorrect phone number or password. Please check your details and try again.';

  @override
  String get errUserBanned =>
      'You have been banned from using Mahwar. If you believe this is a mistake, please contact support.';

  @override
  String get errEmailNotConfirmed =>
      'Your email has not been confirmed yet. Please check your inbox and click the confirmation link.';

  @override
  String get errTooManyRequests =>
      'You have exceeded the allowed number of attempts. Please wait a moment and try again.';

  @override
  String get errUserNotFound =>
      'No account is linked to this number. Please sign up first.';

  @override
  String get errInvalidPassword => 'Incorrect password. Please try again.';

  @override
  String get authErrorUnexpected =>
      'An unexpected error occurred. Please try again.';

  @override
  String get authErrorNoAccount => 'No account is linked to this number.';

  @override
  String get authErrorNetwork =>
      'No internet connection. Check your connection and try again.';

  @override
  String get authErrorTooManyLookups =>
      'Too many sign-in attempts for this number within an hour. Please wait a bit and try again.';

  @override
  String get authErrorSignOut => 'An error occurred while signing out.';

  @override
  String get resetPasswordTitle => 'Reset Password';

  @override
  String get forgotPhoneEntrySubtitle =>
      'Enter the phone number linked to your account and we will send a verification code to it';

  @override
  String get enterValidEgyptianPhone => 'Enter a valid Egyptian phone number';

  @override
  String get phoneAlreadyRegistered =>
      'This phone number is already registered to another user';

  @override
  String get changePhoneSameNumber =>
      'This is already your current number. Enter a different number.';

  @override
  String get rejectOfferConfirmTitle => 'Reject the price offer?';

  @override
  String get rejectOfferConfirmBody =>
      'The provider offer will be rejected and this order will be closed.';

  @override
  String get rejectOfferConfirmLabel => 'Yes, reject offer';

  @override
  String get rejectOfferShort => 'Reject';

  @override
  String get acceptOfferConfirmTitle => 'Accept the price offer?';

  @override
  String get acceptOfferConfirmBody =>
      'Accepting binds both sides and the order can no longer be withdrawn from the app. If you change your mind, call the provider directly.';

  @override
  String get ownerAckOfferButton => 'I agree with what the provider said';

  @override
  String get ownerAckOfferDone =>
      'Your agreement to the provider\'s notes has been recorded';

  @override
  String get acceptOfferConfirmLabel => 'Yes, accept offer';

  @override
  String get acceptOfferBindingHint =>
      'Offer confirmed — to back out, call the provider directly.';

  @override
  String get providerNotesLabel => 'Provider notes';

  @override
  String get providerPhotosLabel => 'Photos from the provider';

  @override
  String get providerOfferConsentHint =>
      'By accepting you agree to the provider\'s notes and photos as sent.';

  @override
  String get providerOfferAckNotes => 'The provider sent written notes.';

  @override
  String get providerOfferAckPhotos =>
      'The provider attached explanatory photos to the offer.';

  @override
  String get providerOfferAckLine =>
      'By accepting you agree to the notes and photos the provider sent.';

  @override
  String get providerLiveDistanceLabel => 'Provider is';

  @override
  String get providerEtaLiveLabel => 'Estimated arrival';

  @override
  String get providerEtaApproaching => 'The provider is almost there';

  @override
  String get providerEtaWaiting => 'Waiting for the provider\'s location…';

  @override
  String get providerEtaStale =>
      'The provider\'s location could not be refreshed — make sure location is on for them.';

  @override
  String get locationGateTitle => 'Turn on location to continue';

  @override
  String get locationGateBodyServiceOff =>
      'Mahwar needs your location to connect you with the nearest provider and track their arrival. Turn on location in your device settings, then come back.';

  @override
  String get locationGateBodyPermission =>
      'Tap “Allow location” and accept the system prompt to share your location with the app.';

  @override
  String get locationGateBodyDeniedForever =>
      'Location permission is denied for this app. Open the app settings, enable “Location”, then come back.';

  @override
  String get locationGateAllow => 'Allow location';

  @override
  String get locationGateOpenSettings => 'Open location settings';

  @override
  String get locationGateOpenAppSettings => 'Open app settings';

  @override
  String get locationGateRetry => 'Check again';

  @override
  String get locationGateChecking => 'Checking location…';

  @override
  String providerEtaStaleSince(int minutes) {
    return 'The provider\'s location has not updated for $minutes minutes — their app may be closed.';
  }

  @override
  String get providerEtaNoSignal =>
      'We have not received any provider location update since confirmation.';

  @override
  String get providerStallCallAction => 'Call the provider';

  @override
  String get ownerCancelStalled => 'Cancel — provider not responding';

  @override
  String get ownerCancelStalledTitle =>
      'Cancel because the provider is not responding?';

  @override
  String get ownerCancelStalledBody =>
      'We have not received a provider location update for 15 minutes. Cancelling frees one of your active orders and notifies the provider.';

  @override
  String get providerLocationBannerOff =>
      'Location is off — you cannot complete the order until it is enabled.';

  @override
  String providerLocationBannerStale(int minutes) {
    return 'Your location last updated $minutes minutes ago — you cannot complete the order until it updates.';
  }

  @override
  String get providerLocationBannerNoSignal =>
      'We have not received your location yet — you cannot complete the order before it is sent.';

  @override
  String get providerLocationBannerAction => 'Turn on location';

  @override
  String get rpcErrorProviderNotStalled =>
      'The provider\'s location is recent — the order cannot be cancelled for this reason right now.';

  @override
  String get rpcErrorOrderNotConfirmed =>
      'This order is no longer confirmed — refresh the page.';

  @override
  String get notificationTitleOrderLocationRequired =>
      'Your order needs your location';

  @override
  String get notificationBodyOrderLocationRequired =>
      'The order is confirmed but we have no location from you — open the app and turn on location to complete it.';

  @override
  String get notificationTitleOrderCancelPending =>
      'The customer is about to cancel';

  @override
  String get notificationBodyOrderCancelPending =>
      'We have not received a location update from you for 15 minutes. Open the app now before the customer cancels.';

  @override
  String get notificationTitleOrderProviderStationary =>
      'The provider has stopped';

  @override
  String notificationBodyOrderProviderStationary(int minutes) {
    return 'The provider\'s location has not moved for $minutes minutes. You can call them or wait a little longer.';
  }

  @override
  String get notificationTitleOrderProviderWandering =>
      'The provider is not getting closer';

  @override
  String get notificationBodyOrderProviderWandering =>
      'The provider is moving but not towards your location. Call them, or cancel the order and choose another provider.';

  @override
  String get notificationTitleOrderStationaryReminder =>
      'The customer is waiting — still parked?';

  @override
  String notificationBodyOrderStationaryReminder(int minutes) {
    return 'Your location has not moved for $minutes minutes and the order is still active. Start moving or call the customer.';
  }

  @override
  String get notificationTitleOrderRouteReminder =>
      'Check your route to the customer';

  @override
  String get notificationBodyOrderRouteReminder =>
      'Your movement is not getting you closer to the customer. Check the route before the trip takes longer.';

  @override
  String get trackingStateApproaching => 'The provider is on the way to you';

  @override
  String get trackingStateArrived => 'The provider has arrived — get ready';

  @override
  String trackingStateStationary(int minutes) {
    return 'The provider has been stopped for $minutes minutes';
  }

  @override
  String get trackingStateWandering =>
      'The provider is moving but not getting closer';

  @override
  String get trackingStateProviderApproaching =>
      'You are on the way to the customer';

  @override
  String trackingStateProviderStationary(int minutes) {
    return 'Your location has not moved for $minutes minutes — start moving';
  }

  @override
  String get trackingStateProviderWandering =>
      'Your movement is not getting you closer — check your route';

  @override
  String get trackingStateProviderSilent =>
      'Your location is not being sent — open the app and turn on location';

  @override
  String get orderAlarmTitle => 'Your order needs a check';

  @override
  String get orderAlarmBody =>
      'We have not received a location update from the provider — open Mahwar to see the latest state and decide whether to continue or cancel.';

  @override
  String get providerResponseWindowLabel => 'Provider response window';

  @override
  String get autoCancelHint =>
      'The request is cancelled automatically when the window ends';

  @override
  String get waitingProviderCompletion =>
      'Waiting for the provider to finish the job';

  @override
  String get waitingProviderCompletionHint =>
      'Track their location from the order screen';

  @override
  String get providerStayOnlineNotice =>
      'Stay connected with location on — if your location is lost for 7 minutes the customer is alerted, and after 15 minutes they can cancel the order.';

  @override
  String get providerIosAlwaysLocationHint =>
      'On iPhone: set Location to \"Always\" in Settings so tracking keeps working while the app is in the background.';

  @override
  String get foregroundLocationTitle => 'Mahwar — order in progress';

  @override
  String get foregroundLocationBody =>
      'Your location is shared with the other side until the order ends.';

  @override
  String get orderActivityTitle => 'Latest activity';

  @override
  String get activitySent => 'Request sent';

  @override
  String get activityNotified => 'Provider notified';

  @override
  String get activityViewed => 'Provider viewed the request';

  @override
  String get activityPriced => 'Provider sent a price offer';

  @override
  String get activityWaiting => 'Waiting for the provider';

  @override
  String get activityAwaitingDecision => 'Waiting for your decision';

  @override
  String get activityConfirmed => 'Offer confirmed';

  @override
  String get activityCompleted => 'Order completed';

  @override
  String get activityRejectedProvider => 'Provider withdrew';

  @override
  String get activityRejectedOwner => 'You rejected the offer';

  @override
  String get activityCancelled => 'Order cancelled';

  @override
  String get orderResultCompletedTitle => 'Order completed';

  @override
  String get orderResultCompletedBody =>
      'Thanks for using Mahwar — you can rate the provider now.';

  @override
  String get orderResultProviderWithdrewTitle => 'The provider withdrew';

  @override
  String get orderResultRejectedTitle => 'You rejected the price offer';

  @override
  String get orderResultCancelledTitle => 'Order cancelled';

  @override
  String get orderResultEndedTitle => 'Order ended';

  @override
  String get orderResultEndedBody =>
      'This transaction has ended — you can request another provider anytime.';

  @override
  String orderResultClosesIn(String seconds) {
    return 'This card closes in ${seconds}s';
  }

  @override
  String get orderResultDetails => 'Order details';

  @override
  String get signupOwnerTitle => 'New Car Owner Account';

  @override
  String get signupOwnerSubtitle =>
      'Register your details and car to request emergency services';

  @override
  String get signupProviderAccountTitle => 'New Service Provider Account';

  @override
  String get signupProviderTitle => 'Join Mahwar Provider Network';

  @override
  String get signupProviderSubtitle =>
      'Register your workshop or service details to receive roadside emergency requests in your area';

  @override
  String get forgotPasswordSubtitle =>
      'Enter the phone number linked to your account. We will send a verification code via SMS.';

  @override
  String get sendVerificationCode => 'Send Code';

  @override
  String errorWithDetail(String error) {
    return 'Error: $error';
  }

  @override
  String errorSaving(String error) {
    return 'Error saving: $error';
  }

  @override
  String get saveFailedRetry =>
      'Couldn\'t save your changes. Please try again.';

  @override
  String get chooseAvatarTitle => 'Choose your avatar';

  @override
  String get chooseAvatarSubtitle =>
      'This will appear on your profile and orders';

  @override
  String get saving => 'Saving...';

  @override
  String get saveAvatar => 'Save Avatar';

  @override
  String get nameRequired => 'Name is required';

  @override
  String get phoneRequired => 'Phone number is required';

  @override
  String get enterValidEgyptianPhoneNumber =>
      'Enter a valid Egyptian phone number (01xxxxxxxxx)';

  @override
  String get selectSpecialtiesDesc =>
      'Select the specialties your workshop offers. They appear to car owners when searching for services.';

  @override
  String get noSpecialtiesAvailable => 'No specialties available right now';

  @override
  String get workshopNameRequired => 'Workshop name is required';

  @override
  String get workshopAddressRequired => 'Please enter workshop address';

  @override
  String get vehicleSpecsHintEquipped =>
      'e.g. Hydraulic crane, equipped vehicle';

  @override
  String get deleteCarConfirm => 'Are you sure you want to delete this car?';

  @override
  String get noCarsRegistered => 'No cars registered';

  @override
  String get tapToAddCar => 'Tap + to add a car';

  @override
  String get addNewCar => 'Add New Car';

  @override
  String get selectCarMakeModelYear =>
      'Please select car make, model, and year';

  @override
  String get add => 'Add';

  @override
  String get appliedToAllDays => 'Applied to all days';

  @override
  String get dailyExceptions => 'Daily exceptions';

  @override
  String get dailyExceptionsHint =>
      'Turn a day off or edit its time — the rest follow the unified schedule';

  @override
  String get oneScheduleForAllDays => 'One schedule for all days';

  @override
  String get oneScheduleForAllDaysHint =>
      'Set a single time and apply it to every day, then adjust exceptions below';

  @override
  String get applyToAllDays => 'Apply to all days';

  @override
  String get today => 'Today';

  @override
  String get customLabel => 'Custom';

  @override
  String get dayOff => 'Day off';

  @override
  String get available => 'Available';

  @override
  String get restoreUnifiedTime => 'Restore unified time';

  @override
  String get weekdaySunday => 'Sunday';

  @override
  String get weekdayMonday => 'Monday';

  @override
  String get weekdayTuesday => 'Tuesday';

  @override
  String get weekdayWednesday => 'Wednesday';

  @override
  String get weekdayThursday => 'Thursday';

  @override
  String get weekdayFriday => 'Friday';

  @override
  String get weekdaySaturday => 'Saturday';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get workingHoursAtLeastOneDay =>
      'Open at least one day so customers can find your workshop';

  @override
  String get myWorkshop => 'My workshop';

  @override
  String get reviewYourData => 'Review your details';

  @override
  String get profileReviewHint =>
      'Review your details as they are now. If everything is correct, confirm to continue — you can edit them anytime from settings.';

  @override
  String get myPersonalData => 'My details';

  @override
  String get confirmProfileData => 'Details are correct — start';

  @override
  String get nextStep => 'Next';

  @override
  String onboardingStepOf(int step) {
    return 'Step $step of 2';
  }

  @override
  String get dataLoadFailed => 'Couldn\'t load your details';

  @override
  String get notSet => '—';

  @override
  String get noSpecializationsSelected => 'No specializations selected';

  @override
  String get welcomeToMahwar => 'Welcome to Mahwar';

  @override
  String get chooseAccountTypeSubtitle =>
      'Choose your account type to start using the app and exploring available services';

  @override
  String get needUrgentRoadsideHelp => 'Need urgent roadside help?';

  @override
  String get supportTeamReady24_7 =>
      'Our support team is ready to assist you 24 hours';

  @override
  String get mahwarHotlineAvailable =>
      'Mahwar hotline: 19xxx available in all governorates';

  @override
  String get callNow => 'Call Now';

  @override
  String get highlightLiveTracking => 'Live GPS tracking';

  @override
  String get highlightTransparentPricing => '100% transparent pricing';

  @override
  String get highlightFastResponse => 'Fast response 24/7';

  @override
  String get topRoadsideAssistance => 'The leading roadside emergency network';

  @override
  String get fastSafeRoadside24_7 => 'Fast and safe service on all roads 24/7';

  @override
  String get bannerHeadline => 'Your first companion on the road';

  @override
  String get betaVersionNotice => 'Beta version — more coming soon';

  @override
  String get betaBadge => 'Beta';

  @override
  String get backLabel => 'Back';

  @override
  String get viewAll => 'View all';

  @override
  String get unknownServiceType =>
      'Unknown service type, please update the app';

  @override
  String get preparingYourRequest => 'Preparing your request...';

  @override
  String get pleaseWaitDontClose => 'Please wait, don\'t close the app';

  @override
  String get additionalOptions => 'Additional options';

  @override
  String get locationTimeoutRetry =>
      'Couldn\'t locate you within 30 seconds, make sure GPS is available and try again';

  @override
  String get onboardingTitle1 => 'Fastest roadside emergency help';

  @override
  String get onboardingDesc1 =>
      'Mahwar connects you to the nearest tow trucks and roadside technicians by location in seconds.';

  @override
  String get onboardingTitle2 => 'Transparent, hassle-free pricing';

  @override
  String get onboardingDesc2 =>
      'Receive a direct price offer from the provider and accept or reject with one tap.';

  @override
  String get onboardingTitle3 => 'All-in-one breakdown service';

  @override
  String get onboardingDesc3 =>
      'Whether you need a tow truck, tire change, fuel, battery, or an emergency mechanic.';

  @override
  String get onboardingStart => 'Let\'s start';

  @override
  String get membershipSectionTitle => 'Membership';

  @override
  String get membershipTitle => 'Mahwar membership';

  @override
  String get membershipFounderBadge => 'Founding';

  @override
  String get membershipSubtitle =>
      'Your visibility and engagement are free during the founding phase';

  @override
  String get membershipDialogTitle =>
      'You\'re one of Mahwar\'s first providers';

  @override
  String get membershipDialogBody =>
      'Everything on Mahwar is free right now: your map visibility, being suggested to customers, and open requests for everyone.\n\nRescue calls and emergency towing are free forever — in every phase, without exception.\n\nAfter the founding phase: an optional membership opens your visibility and workshop on the map, suggestions to customers, and ranking priority (for companies: per service vehicle). Without it, you appear only in emergency provider selection, ranked lower. The price and date will be published on Mahwar\'s website first, and no one is charged without their approval.';

  @override
  String get membershipSiteLink => 'Subscription details';

  @override
  String get legalLastUpdated => 'Last Updated: November 2026';

  @override
  String get legalContactTitle => 'Contact Us';

  @override
  String get legalContactBody =>
      'If you have any questions or complaints, please contact us at:\nsupport@mahwar.app';

  @override
  String get legalReadFullOnSite => 'Read the full text on the website';

  @override
  String get blockedLearnMore => 'Reporting and blocking details';

  @override
  String get legalTermsIntro =>
      'Welcome to Mahwar, a marketplace connecting car owners with roadside-assistance providers. These Terms govern your relationship with the Mahwar platform, its app and its website. The full text is published at mahwar.app/terms, and the Arabic version is authoritative. By using the Platform you agree to these Terms and the Privacy Policy.';

  @override
  String get legalTermsSection1Title => 'Acceptance & Eligibility';

  @override
  String get legalTermsSection1Body =>
      'By using the Platform or creating an account you confirm that you have read and understood these Terms and the Privacy Policy and agree to them. The Platform is for persons who are at least eighteen (18) and legally able to contract under the laws of Egypt, and operates inside Egypt only. If you do not agree, do not use the Platform.';

  @override
  String get legalTermsSection2Title => 'Nature of the Service';

  @override
  String get legalTermsSection2Body =>
      'Mahwar is a digital marketplace connecting a Car Owner with geographically nearby Service Providers. It enables posting a Request, receiving Offers, accepting one, tracking the Request and rating the Service. Mahwar is not a service provider and not a party to the contract between the Car Owner and the Service Provider, and does not guarantee provider availability, any arrival time or any price; a displayed arrival time is an estimate, not a commitment.';

  @override
  String get legalTermsSection3Title => 'Account & Registration';

  @override
  String get legalTermsSection3Body =>
      'Registration and sign-in use an Egyptian mobile number verified by a one-time code (OTP) sent by SMS; there is no password. You are responsible for the accuracy of your number and data — including your name, national ID and vehicle data — and for protecting your device and verification code. One account per person in the role chosen at registration; creating multiple accounts to evade a ban or usage limits is prohibited. Report any unauthorised use of your account immediately.';

  @override
  String get legalTermsSection4Title => 'Obligations of Both Parties';

  @override
  String get legalTermsSection4Body =>
      'A Car Owner must describe the fault and Service accurately, attach genuine photos, provide an accurate location, cooperate with the provider and pay the agreed price after performance. A Service Provider acts as an independent contractor responsible for tools, licences, insurance and tax obligations, submits honest Offers without raising the price after acceptance, and performs the Service safely. A Service Provider may not use Car Owner data — location or the phone number revealed after confirmation — for anything other than performing the Request, nor store, share or use it for marketing.';

  @override
  String get legalTermsSection5Title => 'Pricing, Payment & Cancellation';

  @override
  String get legalTermsSection5Body =>
      'The Service Provider sets the price and the Car Owner approves it before work begins; it may not change after approval except with the express consent of both parties in the app. Payment is made directly between the parties outside the app (cash or any method they agree); Mahwar collects no amount or commission and does not handle collection or refunds. A Request may be cancelled before an Offer is accepted; after acceptance it is binding on both parties. A Request may be cancelled automatically at the in-app deadline, and repeated cancellations or non-response may lower account priority or lead to suspension after a warning.';

  @override
  String get legalTermsSection6Title => 'Contact Data & Public Content';

  @override
  String get legalTermsSection6Body =>
      'The Car Owner\'s phone number is shown to the Service Provider only after the Request is confirmed and solely to perform it. Ratings and comments are public on the provider\'s profile, and users remain responsible for their content. Abusive, defamatory, privacy-violating, advertising or misleading content is prohibited. You may report any abusive content or behaviour via the in-app support button or support@mahwar.app; Mahwar reviews reports and takes appropriate action — up to removing content or suspending the account — within a period not exceeding 72 hours, and may hide abusive content and prevent its author from appearing to you.';

  @override
  String get legalTermsSection7Title => 'Suspension & Liability';

  @override
  String get legalTermsSection7Body =>
      'Mahwar may suspend or terminate an account for breach of these Terms, abusive behaviour, suspected fraud or danger to other users, notifying the user of the reason where possible. The Platform is provided \"as is\" and subject to availability; Mahwar does not certify Service Providers professionally or guarantee the quality of their work, but verifies identity and reviews ratings and reports. Roadside assistance can involve risk, and users must follow safety instructions. Mahwar\'s total liability shall not exceed the amount you actually paid to use the Platform in the twelve months preceding the claim, to the extent permitted by law.';

  @override
  String get legalTermsSection8Title => 'Governing Law, Changes & Contact';

  @override
  String get legalTermsSection8Body =>
      'These Terms are governed by the laws of Egypt. We will first seek amicable resolution of any dispute within 30 days of notice; failing that, the courts of Cairo have jurisdiction, without prejudice to your mandatory consumer rights. We may amend these Terms for operational or legal reasons, publish the updated version in the app and at mahwar.app/terms with the update date, and give reasonable notice of material changes before they take effect. Contact: support@mahwar.app.';

  @override
  String get legalPrivacyIntro =>
      'At Mahwar we collect the minimum data needed to operate a roadside-assistance service, and we do not sell it or use it for advertising or tracking. This Policy explains what we collect, why, how we store it and your rights of control. It is directed at persons aged 18 or over in Egypt; the full text is published at mahwar.app/privacy.';

  @override
  String get legalPrivacySection1Title => 'Data We Collect';

  @override
  String get legalPrivacySection1Body =>
      'Data you provide: Egyptian phone number (mandatory for OTP authentication), name, email (optional), national ID (mandatory before sending a Request, for identity verification), vehicle data, vehicle location, fault description and photos when creating a Request, support-ticket image and text, and ratings and comments. Data collected automatically: Request details, status and price, Service Provider location during an active Request only, FCM notification token, device identifier and notification text, screen name and dwell time to improve the app, SMS send logs, and basic technical data for security. We never collect payment data (no in-app payments), contacts, SMS messages or call logs, audio or video, background location, or the advertising identifier.';

  @override
  String get legalPrivacySection2Title => 'Why We Use Your Data';

  @override
  String get legalPrivacySection2Body =>
      'We use your data to create and authenticate accounts; operate the marketplace (posting Requests, finding the nearest provider, offers, tracking, ratings); verify identity and prevent fraud; secure the Platform; send operational notifications; improve the app; handle support tickets; and comply with lawful requests. We do not use your data for advertising, do not sell it, and do not make automated decisions with legal effects on you without human intervention.';

  @override
  String get legalPrivacySection3Title => 'Who Sees Your Data';

  @override
  String get legalPrivacySection3Body =>
      'The other party to a Request sees what is needed to perform it: the Service Provider sees the description, location, photos and the Car Owner\'s name, while the Car Owner\'s phone number is revealed only after the Request is confirmed. Your ratings and comments are public on the provider\'s profile without phone numbers or national IDs. We use processors acting on our behalf only to operate the service: Supabase (data, authentication, storage), Google Firebase (notifications), ZADX (SMS), Resend (support email), Cloudflare (DNS and email routing) and OpenStreetMap (map tiles). We may disclose data under a binding legal request or to protect our rights and users\' safety to the minimum extent necessary, and data may transfer to a successor on a business sale under the same obligations.';

  @override
  String get legalPrivacySection4Title => 'Location, Camera & Notifications';

  @override
  String get legalPrivacySection4Body =>
      'We use vehicle location to find nearby providers and track the Request; we do not follow your location outside an active Request, in the background, or after it ends. We request camera access to capture a fault photo or support-ticket image, and photo-library access to choose an existing photo, and we upload nothing without your explicit selection. We send operational notifications about Requests and your account, adjustable in your device settings, and do not use your data to send third-party advertising.';

  @override
  String get legalPrivacySection5Title => 'Where Data Is Stored & Retention';

  @override
  String get legalPrivacySection5Body =>
      'Data is stored on Supabase cloud infrastructure and may be outside Egypt under appropriate contractual and technical safeguards, protected in transit by encryption and by row-level security (RLS) policies preventing any user from reading another user\'s data. Account data is kept for the life of the account and deleted when it is closed. Limited anonymised information may remain after deletion for service records, abuse prevention and legal obligations: public ratings and comments, support tickets and SMS send logs — unlinkable to you once your identifiers are removed. Request and support photos and attachments are deleted on deletion or when the purpose ends.';

  @override
  String get legalPrivacySection6Title => 'Deleting Your Account';

  @override
  String get legalPrivacySection6Body =>
      'You can delete your account at any time from the in-app settings or via mahwar.app/delete-account without installing the app. To confirm you own the account we ask for a code sent to your registered phone number — the same sign-in mechanism — and never for a password. On deletion we remove your profile and vehicle data, your Requests and their details, your notifications and device tokens, your preferences, your stored attachments, and permanently remove your account from authentication. We may temporarily delay deletion if an active Request, a dispute or a legal obligation applies, explaining the reason and delay. Deletion is usually permanent and cannot be undone.';

  @override
  String get legalPrivacySection7Title => 'Your Rights';

  @override
  String get legalPrivacySection7Body =>
      'Under Egypt\'s Personal Data Protection Law No. 151 of 2020 and applicable regulations you may access your data, rectify it, delete it and close your account, restrict or object to processing for reasons specific to you, withdraw consent where processing is based on it without retroactive effect, port data you provided where applicable, and complain to us and then to the competent authority. We usually respond within 30 days and may ask for proof of identity before acting, and we do not treat users differently for exercising their rights.';

  @override
  String get legalPrivacySection8Title => 'Security, Policy Updates & Contact';

  @override
  String get legalPrivacySection8Body =>
      'We use encryption in transit, strict access policies, least privilege, multi-factor authentication for administrator accounts and audit logs for sensitive actions; no one can guarantee absolute security, and if a breach affects your data we notify you and the competent authority as required by law. We may update this Policy for service or legal changes, publish the updated version in the app and at mahwar.app/privacy with the update date, and give reasonable notice of material changes before they take effect. Contact: privacy@mahwar.app or support@mahwar.app.';

  @override
  String get signOut => 'Sign out';

  @override
  String get providerLogoutLastSessionTitle => 'Sign out';

  @override
  String get providerLogoutLastSessionBody =>
      'Your activity will stop after 2 hours. Sign in again to reactivate it.';

  @override
  String get providerOfflineAlertTitle => 'Provider is offline';

  @override
  String get providerOfflineAlertBody =>
      'The provider just signed out. Send them a text alert?';

  @override
  String get providerOfflineAlertMonthlyUsed =>
      'The monthly alert for this provider has already been used.';

  @override
  String get providerOfflineAlertDailyCap =>
      'No more alerts can be sent right now. Try again later.';

  @override
  String get sendProviderAlertSms => 'Send text alert';

  @override
  String get providerAlertSmsSent => 'Alert sent';

  @override
  String get providerAlertSmsSentBody =>
      'We\'ll notify the provider by text message.';

  @override
  String get providerAlertSmsAlreadySent =>
      'An alert was already sent for this order.';

  @override
  String get providerAlertSmsFailed =>
      'Couldn\'t send the alert. Please try again.';

  @override
  String get connectionError => 'Connection error, please try again.';

  @override
  String get noInternetTitle => 'No internet connection';

  @override
  String get noInternetBody => 'Check your network connection and try again';

  @override
  String get noConnectionTitle => 'No connection';

  @override
  String get noConnectionBody =>
      'Check your Wi-Fi or mobile data, then try again.';

  @override
  String get retryNow => 'Try again';

  @override
  String get notificationsLoadFailed => 'Couldn\'t load notifications';

  @override
  String get ordersLoadFailed => 'Couldn\'t load orders';

  @override
  String get needNationalIdFirst =>
      'To submit a service request, you must add your valid national ID to your personal data first.';

  @override
  String get locationServiceDisabled =>
      'Please enable location services (GPS) from your device settings';

  @override
  String get locationPermissionPermanentlyDenied =>
      'Location permission is permanently denied, please enable it from app settings';

  @override
  String serviceRequestErrorWithDetail(String detail) {
    return 'Error: $detail';
  }

  @override
  String get locationTimeoutDelayed =>
      'Could not determine your location. Tap the map to set it manually or try again';

  @override
  String get selectVehicleTitle => 'Select vehicle';

  @override
  String get vehicleServicePickerTitle => 'Select service vehicle';

  @override
  String get vehiclePopularBrands => 'Popular brands';

  @override
  String get vehicleAllBrands => 'All brands';

  @override
  String get vehicleSearchBrand => 'Search brands';

  @override
  String get vehicleSearchModel => 'Search models';

  @override
  String get vehicleNoResults => 'No matching results';

  @override
  String get vehicleStepBrand => 'Brand';

  @override
  String get vehicleStepModel => 'Model';

  @override
  String get vehicleStepYear => 'Model year';

  @override
  String get vehicleStepTrim => 'Trim';

  @override
  String get vehicleStepColor => 'Color';

  @override
  String get vehicleStepPlate => 'Plate';

  @override
  String get vehicleStepReview => 'Review';

  @override
  String get vehicleReviewTitle => 'Review your car';

  @override
  String get vehicleReviewHint =>
      'Check the details — you can edit any item before saving.';

  @override
  String get vehicleReviewAction => 'Review details';

  @override
  String get vehicleEdit => 'Edit';

  @override
  String get vehiclePlateNone => 'Not added (optional)';

  @override
  String get vehicleYearHint =>
      'Pick the model year — we\'ll match the generation for you';

  @override
  String get vehicleTrimHint =>
      'A trim is the engine and equipment level. Pick \"Not sure\" if you don\'t know.';

  @override
  String get vehicleTrimUnknown => 'Not sure';

  @override
  String get vehicleTrimUnknownHint =>
      'We\'ll pick the base trim — you can change it later';

  @override
  String vehicleMatchedGeneration(String range) {
    return 'Matched generation: $range';
  }

  @override
  String vehicleHorsepower(int count) {
    return '$count hp';
  }

  @override
  String vehicleSeatsCount(int count) {
    return '$count seats';
  }

  @override
  String get vehicleBodySedan => 'Sedan';

  @override
  String get vehicleBodyHatchback => 'Hatchback';

  @override
  String get vehicleBodySuv => 'SUV';

  @override
  String get vehicleBodyCrossover => 'Crossover';

  @override
  String get vehicleBodyPickup => 'Pickup';

  @override
  String get vehicleBodyVan => 'Van';

  @override
  String get vehicleBodyTruck => 'Truck';

  @override
  String get vehicleBodyMpv => 'MPV';

  @override
  String get vehicleBodyCoupe => 'Coupe';

  @override
  String get vehicleBodyWagon => 'Wagon';

  @override
  String get vehicleFuelPetrol => 'Petrol';

  @override
  String get vehicleFuelDiesel => 'Diesel';

  @override
  String get vehicleFuelHybrid => 'Hybrid';

  @override
  String get vehicleFuelElectric => 'Electric';

  @override
  String get vehicleFuelCng => 'CNG';

  @override
  String get vehicleTransmissionManual => 'Manual';

  @override
  String get vehicleTransmissionAutomatic => 'Automatic';

  @override
  String get vehicleTransmissionCvt => 'CVT';

  @override
  String get vehicleTransmissionDct => 'DCT';

  @override
  String get vehiclePlateOptionalTitle => 'Plate number (optional)';

  @override
  String get vehiclePlateOptionalHint =>
      'Adding the plate helps the provider identify your car';

  @override
  String get vehiclePlateEditableHint =>
      'Type the digits on the plate, then pick the letters in order — first letter on the right. Repeats are fine and the count is not fixed';

  @override
  String get vehiclePlateSequenceHint =>
      'The first letter you tap appears on the right of the plate';

  @override
  String get vehiclePlateBackspace => 'Delete last letter';

  @override
  String get vehiclePlateLetters => 'Letters';

  @override
  String get vehiclePlateDigitsHint => 'Digits';

  @override
  String get vehiclePlatePreview => 'Plate preview';

  @override
  String get vehiclePlateClear => 'Clear';

  @override
  String get vehiclePlateInvalid =>
      'Enter both letters and digits (up to 5 letters and 7 digits), or clear the plate';

  @override
  String get vehicleSave => 'Save vehicle';

  @override
  String get vehicleCatalogLoadFailed =>
      'Could not load the vehicle catalog. Check your connection and try again.';

  @override
  String get signupVehicleSection => 'Your car';

  @override
  String get signupVehicleRequired => 'Please select your car to continue';

  @override
  String get defaultVehicle => 'Default vehicle';

  @override
  String get setAsDefault => 'Set as default';

  @override
  String get editVehicle => 'Edit vehicle';

  @override
  String get deleteCarTitle => 'Delete vehicle';

  @override
  String get vehicleSaved => 'Vehicle saved';

  @override
  String get vehicleDeleted => 'Vehicle deleted';

  @override
  String get vehicleDefaultSet => 'Default vehicle updated';

  @override
  String get selectCarFirst => 'Please select your car first';

  @override
  String get signupVehicleYearRequired => 'Please select your car model year';

  @override
  String get signupVehicleColorRequired => 'Please select your car color';

  @override
  String get signupInvalidVehicleData =>
      'The selected vehicle data is invalid, please pick it again';

  @override
  String get rpcErrorVehicleNotFound =>
      'The selected vehicle was not found. Pick another car.';

  @override
  String get rpcErrorVehicleTrimNotFound =>
      'The selected trim is unavailable. Please pick the car again.';

  @override
  String get rpcErrorInvalidModelYear =>
      'The model year does not match the selected generation. Check the car details.';

  @override
  String get rpcErrorVehicleColorNotFound =>
      'The selected color is unavailable. Please pick the color again.';

  @override
  String get rpcErrorInvalidPlate =>
      'Invalid plate details. Use 3 letters and 3 or 4 digits.';

  @override
  String get providerPublicProfileTitle => 'Provider profile';

  @override
  String get providerMyProfileTitle => 'My profile';

  @override
  String get openProviderProfileAction => 'View provider profile';

  @override
  String get viewProviderProfileAndReviews => 'Profile & reviews';

  @override
  String providerCompletedOrdersCount(int count) {
    return '$count completed orders';
  }

  @override
  String get providerReviewsTitle => 'Customer reviews';

  @override
  String get providerReviewsEmpty => 'No reviews yet';

  @override
  String get providerReviewsLoadMore => 'Show more';

  @override
  String get providerReviewAnonymous => 'Mahwar customer';

  @override
  String get providerProfileLoadFailed => 'Could not load the provider profile';

  @override
  String get providerPublicProfileMenu => 'My public profile';

  @override
  String get providerQrTitle => 'My QR code';

  @override
  String get providerQrBody =>
      'Print this code so customers can open your public profile and rate you.';

  @override
  String get providerQrShare => 'Share / save image';

  @override
  String get providerQrShareFailed => 'Could not share the image';

  @override
  String get providerQrScanHint =>
      'Scan the code to open the workshop profile and reviews';

  @override
  String get providerActivityStatusTitle => 'Activity status';

  @override
  String get providerOrdersEmptyHint =>
      'Turn availability on and set your working hours and workshop location — nearby requests will reach you right away.';

  @override
  String get providerMapPreviewHint => 'See providers around you';

  @override
  String get providerReviewsEmptyAdviceTitle => 'Get discovered by customers';

  @override
  String get providerReviewsEmptyAdviceBody =>
      'Complete your first order and ask the customer to rate you. Ratings and comments are what make new customers choose you.';

  @override
  String get providerReviewsLoadFailed => 'Could not load ratings';

  @override
  String get providerHowToReceiveTitle => 'How do you receive requests?';

  @override
  String get providerHowToReceiveStep1Title => 'Stay available';

  @override
  String get providerHowToReceiveStep1Body =>
      'Turn on availability so nearby requests reach you instantly.';

  @override
  String get providerHowToReceiveStep2Title => 'Complete your profile';

  @override
  String get providerHowToReceiveStep2Body =>
      'Your workshop location, working hours and specializations help customers find and pick you.';

  @override
  String get providerHowToReceiveStep3Title => 'Respond fast and finish';

  @override
  String get providerHowToReceiveStep3Body =>
      'Quick responses and on-time arrival earn you ratings — and ratings bring customers.';

  @override
  String get providerTourActivityTitle => 'Activity status';

  @override
  String get providerTourActivityBody =>
      'This switch decides whether you are ready to receive requests right now. Keep it on during your working hours.';

  @override
  String get providerTourOrdersTitle => 'Your current requests';

  @override
  String get providerTourOrdersBody =>
      'New requests appear here as soon as they arrive, and you can track each one to completion.';

  @override
  String get providerTourMapTitle => 'Providers around you';

  @override
  String get providerTourMapBody =>
      'See who is working in your area — the faster and closer you are, the better your chances.';

  @override
  String get providerTourReviewsTitle => 'Your ratings and comments';

  @override
  String get providerTourReviewsBody =>
      'Here you see your rating and customer feedback. Good ratings are your strongest advertisement.';

  @override
  String get supportInboxSubtitle =>
      'Your message reaches our support team inside the app, and you can follow the reply from \"My tickets\".';

  @override
  String get supportLink => 'Support';

  @override
  String get supportNewMessage => 'New message';

  @override
  String get supportMyTickets => 'My tickets';

  @override
  String get supportTicketsEmpty => 'No previous messages yet';

  @override
  String get supportTicketsLoadFailed =>
      'Could not load your previous messages';

  @override
  String get supportSendButton => 'Send message';

  @override
  String get supportSendSuccess => 'Your message was sent';

  @override
  String supportTicketNumber(String id) {
    return 'Ticket number: $id';
  }

  @override
  String get supportFollowReplyHint =>
      'You can follow the support team\'s reply from \"My tickets\" at any time.';

  @override
  String get supportSendAnother => 'Send another message';

  @override
  String get supportAttachmentNeedsLogin =>
      'Sign in to attach an image. You can still send the message without an attachment now.';

  @override
  String get supportAttachmentUploadFailed =>
      'Could not upload the attached image. Try another image or send without an attachment.';

  @override
  String get supportAttachmentTooLarge => 'The image is larger than 10 MB.';

  @override
  String get supportAttachmentUnsupported =>
      'Unsupported image format. Use JPG, PNG, or WebP.';

  @override
  String get supportStatusOpen => 'Under review';

  @override
  String get supportStatusReplied => 'Replied';

  @override
  String get supportStatusClosed => 'Closed';

  @override
  String get supportReplyLabel => 'Support team reply';

  @override
  String get supportTicketTitle => 'Ticket details';

  @override
  String get supportTicketLoadFailed =>
      'Could not load the ticket. Please try again.';

  @override
  String get supportTicketYourMessage => 'Your message';

  @override
  String get supportTicketAttachment => 'Attachment';

  @override
  String get supportTicketAttachmentFailed => 'Could not open the attachment.';

  @override
  String supportTicketSentAt(String date) {
    return 'Sent $date';
  }

  @override
  String supportTicketRepliedAt(String date) {
    return 'Replied $date';
  }

  @override
  String get supportTicketAwaitingReply =>
      'Your message reached the team — we\'ll reply as soon as we can.';

  @override
  String get supportTicketRetentionNotice =>
      'Tickets are kept for 10 days after the team replies, then removed automatically.';

  @override
  String get rpcErrorSupportInvalidKind => 'Invalid message type.';

  @override
  String get rpcErrorSupportInvalidSubject =>
      'The subject must be between 3 and 120 characters.';

  @override
  String get rpcErrorSupportInvalidBody =>
      'The message must be between 10 and 4000 characters.';

  @override
  String get rpcErrorSupportInvalidCategory =>
      'The selected category is too long.';

  @override
  String get rpcErrorSupportInvalidContact =>
      'Check the name and phone number (11 digits starting with 01).';

  @override
  String get rpcErrorSupportInvalidAttachment =>
      'Could not verify the attached image. Upload it again and retry.';

  @override
  String get rpcErrorSupportRateLimited =>
      'You reached today\'s message limit. Try again later.';

  @override
  String get rpcErrorSupportTicketNotFound =>
      'That ticket does not exist or is not yours.';

  @override
  String get rpcErrorWorkplaceLocationRequired =>
      'Pick your workshop location on the map first.';

  @override
  String get rpcErrorRatingNotFound =>
      'That rating does not exist or was removed.';

  @override
  String get rpcErrorRatingNotPending =>
      'This rating has already been reviewed.';

  @override
  String get rpcErrorInvalidRatingDecision =>
      'That review decision is not valid.';

  @override
  String get rpcErrorPriceRevisionExists =>
      'A price change request was already sent for this order and a second one is not allowed.';

  @override
  String get rpcErrorPriceRevisionNotAllowed =>
      'The price cannot be changed in the order\'s current state.';

  @override
  String get rpcErrorPriceRevisionPending =>
      'The order cannot be completed while a price change request is pending.';

  @override
  String get rpcErrorInvalidRevisionReason =>
      'Write a clear reason for the change (at least 3 characters).';

  @override
  String get rpcErrorRevisionNotFoundOrForbidden =>
      'The price change request was not found, or you cannot access it.';

  @override
  String get rpcErrorRevisionAlreadyDecided =>
      'This price change request was already decided.';

  @override
  String get rpcErrorInvalidRevisionChoice =>
      'Invalid choice. Select continue at the original price or withdraw.';

  @override
  String get rpcErrorUnauthenticated => 'Sign in to view your messages.';

  @override
  String get notificationTitleSosRequest => 'Instant rescue call';

  @override
  String notificationBodySosRequest(String service) {
    return 'A nearby owner needs $service now. Accept or decline immediately.';
  }

  @override
  String get notificationTitleSosAccepted => 'A provider is on the way';

  @override
  String get notificationBodySosAccepted =>
      'Your rescue request was accepted. The provider will call you.';

  @override
  String get notificationTitleSosFailed => 'No provider available';

  @override
  String get notificationBodySosFailed =>
      'No provider answered the rescue call. Try the suggested numbers.';

  @override
  String get notificationTitleSosCancelled => 'Rescue request cancelled';

  @override
  String get notificationBodySosCancelled =>
      'The owner cancelled the rescue request.';

  @override
  String get notificationTitleSosProviderWithdrew => 'Provider withdrew';

  @override
  String get notificationBodySosProviderWithdrew =>
      'The provider withdrew from the rescue request. Try another provider or call one of the suggested numbers.';

  @override
  String get sosScreenTitle => 'Instant rescue';

  @override
  String get sosConsentTitle => 'Before dispatch';

  @override
  String get sosConsentBody =>
      'If you agree, the app will send your location and phone number to the nearest emergency provider matching your situation so they can call you and check on you. The app charges no fees — the price is agreed directly between you and the provider.';

  @override
  String get sosConsentAgree => 'Agree, find a provider';

  @override
  String get sosGuideTitle => 'How instant rescue works';

  @override
  String get sosGuideIntro =>
      'Instant rescue is not a regular order — it is the fastest path to a tow truck when you actually need one.';

  @override
  String get sosGuidePoint1 =>
      'You agree to share your location and phone number, and the location must be fresh so the driver can find you on the road.';

  @override
  String get sosGuidePoint2 =>
      'The server picks the nearest suitable tow truck and offers it the request — you never have to hunt for someone.';

  @override
  String get sosGuidePoint3 =>
      'If they do not respond within two minutes, the request automatically moves to a second provider, and after two attempts you get registered tow numbers.';

  @override
  String get sosGuidePoint4 =>
      'Once someone accepts, their name and phone appear so you can call right away. The price is agreed between you — the app charges no fees.';

  @override
  String get sosGuideClose => 'Got it';

  @override
  String get sosLocatingBody => 'Getting your precise location…';

  @override
  String get sosLocationRequired =>
      'Location must be on to send a rescue request. Turn on location services and try again.';

  @override
  String get sosOpenLocationSettings => 'Open location settings';

  @override
  String get sosProblemTitle => 'What is the problem?';

  @override
  String get sosProblemFlatTire => 'Flat tire';

  @override
  String get sosProblemBattery => 'Battery';

  @override
  String get sosProblemEngine => 'Engine trouble';

  @override
  String get sosProblemAccident => 'Accident';

  @override
  String get sosProblemOther => 'Other';

  @override
  String get sosPreviewTitle => 'Confirm dispatch';

  @override
  String get sosPreviewBody =>
      'The request will be sent to this provider now. If they do not respond within two minutes, it is sent automatically to another provider.';

  @override
  String get sosPreviewProvider => 'Best provider for you';

  @override
  String sosPreviewDistance(String distance) {
    return '$distance';
  }

  @override
  String sosPreviewEta(String minutes) {
    return 'Estimated arrival ~$minutes min';
  }

  @override
  String sosPreviewRating(String rating, String count) {
    return '$rating ($count ratings)';
  }

  @override
  String sosPreviewCompleted(String count) {
    return '$count completed orders';
  }

  @override
  String get sosConfirmSend => 'Send rescue';

  @override
  String get sosBack => 'Back';

  @override
  String get sosSearchingTitle => 'Sending the rescue call…';

  @override
  String sosSearchingBody(String attempt, String total) {
    return 'Waiting for the provider. Attempt $attempt of $total.';
  }

  @override
  String sosSearchingSeconds(String seconds) {
    return '$seconds seconds left';
  }

  @override
  String get sosCancelRequest => 'Cancel request';

  @override
  String get sosCancelTitle => 'Cancel the rescue call?';

  @override
  String get sosCancelBody => 'The search for a provider will stop now.';

  @override
  String get sosCancelYes => 'Yes, cancel';

  @override
  String get sosCancelKeep => 'Keep searching';

  @override
  String get sosNoProvidersTitle => 'No provider available now';

  @override
  String get sosNoProvidersBody =>
      'Try calling one of the numbers registered in the app, or try again shortly.';

  @override
  String get sosFallbackTitle => 'Registered tow numbers';

  @override
  String get sosCall => 'Call';

  @override
  String get sosCallFailed => 'Could not open the phone app on your device';

  @override
  String get sosRetry => 'Try again';

  @override
  String get sosAcceptedTitle => 'Relax — a provider is on the way';

  @override
  String get sosAcceptedBody =>
      'The provider has your location. You can call them to confirm and follow their arrival.';

  @override
  String sosEta(String minutes) {
    return 'Arrives in ~$minutes min';
  }

  @override
  String get sosEtaUnknown => 'Arrival time not specified';

  @override
  String get sosCallProvider => 'Call provider';

  @override
  String get sosOpenTracking => 'Track order';

  @override
  String get sosLocationSharingOn =>
      'Live location sharing with the provider is on during the trip.';

  @override
  String get sosActiveTitle => 'You have an active rescue request';

  @override
  String get sosActiveSubtitle => 'Tap to follow your request';

  @override
  String get sosProviderFallbackName => 'Emergency provider';

  @override
  String get sosIncomingTitle => 'Instant rescue call';

  @override
  String sosIncomingDistance(String distance) {
    return '$distance away';
  }

  @override
  String sosIncomingProblem(String problem) {
    return 'Problem: $problem';
  }

  @override
  String get sosIncomingNoProblem => 'The owner needs immediate rescue';

  @override
  String get sosIncomingAccept => 'Accept and move now';

  @override
  String get sosIncomingDecline => 'Decline';

  @override
  String get sosEtaChooseTitle => 'Estimated arrival';

  @override
  String sosEtaChip(String minutes) {
    return '$minutes min';
  }

  @override
  String get sosIncomingHint =>
      'After accepting, the owner\'s phone number is available to you and they see you are on the way.';

  @override
  String get sosIncomingOfferExpired => 'This offer has expired';

  @override
  String get sosIncomingAcceptedTitle => 'Accepted — the owner is waiting';

  @override
  String get sosIncomingOwnerPhone => 'Owner phone';

  @override
  String get sosIncomingOpenMap => 'Open route';

  @override
  String get sosIncomingDone => 'Done';

  @override
  String get sosIncomingCardSubtitle => 'Rescue call — accept or decline now';

  @override
  String get sosIncomingCardOpen => 'View call';

  @override
  String get sosProviderWithdrawAction => 'Withdraw from order';

  @override
  String get sosProviderWithdrawTitle => 'Withdraw from the rescue call?';

  @override
  String get sosProviderWithdrawBody =>
      'The customer is notified immediately and keeps looking for another provider. This cannot be undone.';

  @override
  String get sosProviderWithdrawConfirm => 'Yes, withdraw';

  @override
  String get sosProviderWithdrawDone => 'Withdrawn — the customer was notified';

  @override
  String get sosLiveLocationLabel => 'Customer location now';

  @override
  String get sosLiveUpdatedNow => 'Updated just now';

  @override
  String sosLiveUpdatedMinutes(Object minutes) {
    return 'Last update $minutes min ago';
  }

  @override
  String get sosAutoUpdating => 'The status updates automatically every second';

  @override
  String get sosTrackingTitle => 'Rescue call tracking';

  @override
  String get sosTrackingLive => 'Live';

  @override
  String get sosTrackingEnded => 'Ended';

  @override
  String get sosTrackingDone => 'Completed';

  @override
  String get sosTrackingSearchingTitle => 'Looking for an emergency provider';

  @override
  String get sosTrackingSearchingBody =>
      'We are reaching the nearest available provider and will update this page as soon as they respond.';

  @override
  String get sosTrackingSentTitle => 'Call sent to an emergency provider';

  @override
  String get sosTrackingSentBody =>
      'Waiting for their response now. If they don\'t answer, the call moves to another provider automatically.';

  @override
  String get sosTrackingOnWayTitle => 'The provider is on the way';

  @override
  String get sosTrackingOnWayBody =>
      'Your location is shared with the provider during the trip, and you can call them from here.';

  @override
  String get sosTrackingWithdrawnTitle => 'The provider withdrew from the call';

  @override
  String get sosTrackingWithdrawnBody =>
      'The provider apologised after accepting. Send a new call or reach out to the registered numbers.';

  @override
  String get sosTrackingCancelledTitle => 'The call was cancelled';

  @override
  String get sosTrackingCancelledBody =>
      'There is no active provider on this call right now.';

  @override
  String get sosTrackingCompletedTitle => 'Rescue call completed';

  @override
  String get sosTrackingCompletedBody =>
      'We hope you are well. You can rate your experience with the provider from the order page.';

  @override
  String get sosTrackingStepSent => 'Call sent';

  @override
  String get sosTrackingStepAccepted => 'Provider accepted';

  @override
  String get sosTrackingStepDone => 'Service completed';

  @override
  String get sosTrackingProviderLabel => 'Emergency provider';

  @override
  String get sosTrackingNewCall => 'Send a new rescue call';

  @override
  String get sosOrderProblemLabel => 'Problem';

  @override
  String get sosOrderLocationLabel => 'Location';

  @override
  String get sosOrderVehicleLabel => 'Vehicle';

  @override
  String get rpcErrorActiveOrderExists =>
      'You already have an active order. Follow it before sending a new rescue request.';

  @override
  String get rpcErrorActiveOrderLimit =>
      'You already have two active orders — follow one of them before sending a new order.';

  @override
  String get activeOrderBusyTitle => 'You have a running order';

  @override
  String get activeOrderBusyBody =>
      'There is an active order on this account. Follow the current one, or start a new request if the problem is with another car.';

  @override
  String get activeOrderBusyFollow => 'Follow order';

  @override
  String get activeOrderBusyProceed => 'New request';

  @override
  String get activeOrderSameVehicleTitle =>
      'This car already has an active order';

  @override
  String get activeOrderSameVehicleBody =>
      'You can\'t send two active requests for the same car — follow the running order first.';

  @override
  String get activeOrderLimitTitle => 'Active order limit reached';

  @override
  String get activeOrderOk => 'OK';

  @override
  String get rpcErrorProviderLocationStale =>
      'You cannot complete the order yet: turn on location and keep the app open until your location updates, then try again.';

  @override
  String get rpcErrorOwnerLocationStale =>
      'You cannot complete the order now because the customer is not sharing their location. Ask them to turn on location and try again.';

  @override
  String get rpcErrorSosNoProviders =>
      'No provider is available in your area right now. Try one of the suggested numbers.';

  @override
  String get rpcErrorSosOfferExpired =>
      'This offer expired. The request is sent to another provider automatically.';

  @override
  String get rpcErrorInvalidEta =>
      'Invalid arrival time. Pick one of the available options.';

  @override
  String get rpcErrorNotSosOrder =>
      'This order is not an instant rescue request.';

  @override
  String get rpcErrorInvalidLatitude =>
      'Could not determine your location precisely. Turn on location and try again.';

  @override
  String get rpcErrorInvalidLongitude =>
      'Could not determine your location precisely. Turn on location and try again.';

  @override
  String get rpcErrorServiceUnavailable =>
      'The rescue service is unavailable right now. Try again shortly.';

  @override
  String get rpcErrorOfferNotAcknowledged =>
      'Please acknowledge the provider\'s notes before accepting the price.';

  @override
  String get rpcErrorReportAlreadySubmitted =>
      'You already reported this order. It is under review.';

  @override
  String get rpcErrorReportBodyTooShort =>
      'Please describe the problem in more detail (at least 10 characters).';

  @override
  String get rpcErrorOrderNotReportable =>
      'This order cannot be reported in its current state.';

  @override
  String get rpcErrorNotReportParticipant =>
      'This order is not yours, so you cannot report it.';

  @override
  String get rpcErrorRejectReasonInvalid =>
      'That rejection reason is not valid. Pick one of the reasons or reject without one.';

  @override
  String get rpcErrorRejectionNotFound =>
      'No rejection is recorded for this order, or you cannot view its reason.';

  @override
  String get rejectReasonTitle => 'Reject the price offer?';

  @override
  String get rejectReasonLabel => 'Rejection reason (optional)';

  @override
  String get rejectReasonPriceHigh => 'Price is high';

  @override
  String get rejectReasonRatingsLow => 'Provider has few ratings';

  @override
  String get rejectReasonDurationLong => 'Duration is long';

  @override
  String get rejectReasonDistanceFar => 'Distance is far';

  @override
  String get rejectReasonOther => 'Other reason';

  @override
  String get rejectReasonNoteHint =>
      'Write the reason in a line or two — it helps the provider.';

  @override
  String get rejectReasonOptionalHint =>
      'Optional, but a reason helps the provider adjust their next offer.';

  @override
  String get rejectReasonConfirm => 'Confirm rejection';

  @override
  String get rejectReasonSkip => 'Reject without a reason';

  @override
  String get providerRejectionReason => 'Why the owner rejected';

  @override
  String get splashSessionCheckFailed =>
      'Could not verify your session because of a connection problem. Your session is kept — try again.';

  @override
  String get reportOrderAction => 'Report a problem with this order';

  @override
  String get reportSheetTitle => 'Report a problem';

  @override
  String get reportSheetSubtitle =>
      'Your report goes to the Mahwar team only. The other party will not know about it unless the team reviews and confirms it.';

  @override
  String get reportCategoryLabel => 'Problem type';

  @override
  String get reportBodyLabel => 'Tell us what happened';

  @override
  String get reportBodyHint =>
      'Example: the provider asked for more than the agreed price on arrival.';

  @override
  String get reportSubmit => 'Send report';

  @override
  String get reportSending => 'Sending report…';

  @override
  String get reportSentTitle => 'Your report was sent';

  @override
  String get reportSentBody =>
      'The team will review it and take the appropriate action. The other party will not be notified before it is confirmed.';

  @override
  String get reportCategoryNoShow => 'Did not show up on time';

  @override
  String get reportCategoryPriceMismatch =>
      'Price differs from what was agreed';

  @override
  String get reportCategoryWrongService => 'Different service than requested';

  @override
  String get reportCategoryRude => 'Inappropriate behaviour';

  @override
  String get reportCategorySafety => 'Safety risk';

  @override
  String get reportCategoryFraud => 'Fraud or scam attempt';

  @override
  String get reportCategoryOther => 'Other problem';

  @override
  String get standardsAction => 'Usage standards';

  @override
  String get termsAcceptanceTitle => 'Mahwar usage rules';

  @override
  String get termsAcceptanceBody =>
      'Before you start, review the terms of use, privacy policy and usage standards. Tapping “Agree” means you have read them and will follow them.';

  @override
  String get termsAcceptancePoint1 =>
      'Treat the other party with respect — false reports have consequences.';

  @override
  String get termsAcceptancePoint2 =>
      'Give accurate details about your car and the fault — the team verifies orders and ratings.';

  @override
  String get termsAcceptancePoint3 =>
      'The team reviews reports and ratings, and your data is kept under the privacy policy.';

  @override
  String get termsAcceptanceAgree => 'I agree to the rules';

  @override
  String get termsAcceptedCta => 'Accepted, let\'s start';

  @override
  String get standardsTitle => 'Usage standards';

  @override
  String get standardsOwnerIntro =>
      'You use Mahwar as a car owner requesting roadside help. These are your core obligations; breaking them may lead to a warning and then a temporary or permanent block.';

  @override
  String get standardsOwnerRule1Title => 'Honest problem description';

  @override
  String get standardsOwnerRule1Body =>
      'Describe the real problem and location. False reports harm providers and put your account at risk.';

  @override
  String get standardsOwnerRule2Title => 'Be reachable';

  @override
  String get standardsOwnerRule2Body =>
      'Keep your phone available for the provider. If you cannot receive the service, cancel before confirming the price.';

  @override
  String get standardsOwnerRule3Title => 'Active order limits';

  @override
  String get standardsOwnerRule3Body =>
      'Respect the active order limit. Extra simultaneous orders keep real providers away from other customers.';

  @override
  String get standardsOwnerRule4Title => 'Honour the agreed price';

  @override
  String get standardsOwnerRule4Body =>
      'Once you accept an offer, the price is binding. Asking for a lower price on arrival is a violation.';

  @override
  String get standardsOwnerRule5Title => 'Direct payment';

  @override
  String get standardsOwnerRule5Body =>
      'Payment happens directly with the provider after the service. The app charges you no fees.';

  @override
  String get standardsOwnerRule6Title => 'Respectful conduct';

  @override
  String get standardsOwnerRule6Body =>
      'Disagreements about price or arrival time are resolved by talking. Insults, threats, or harm are strictly forbidden.';

  @override
  String get standardsProviderIntro =>
      'You provide service on Mahwar, and the customer relies on you in a difficult moment. These are your core obligations; breaking them may lead to a warning and then a temporary or permanent block.';

  @override
  String get standardsProviderRule1Title => 'Honest pricing';

  @override
  String get standardsProviderRule1Body =>
      'Include all expected costs in your offer. Changing the price on arrival after confirmation is a violation.';

  @override
  String get standardsProviderRule2Title => 'Arrive on time';

  @override
  String get standardsProviderRule2Body =>
      'Accept only orders you can reach within the ETA you stated. Withdrawing after acceptance or not showing up harms the customer.';

  @override
  String get standardsProviderRule3Title => 'Keep your location fresh';

  @override
  String get standardsProviderRule3Body =>
      'Keep the app open and location on while online so orders reach you accurately.';

  @override
  String get standardsProviderRule4Title => 'Offer matches the service';

  @override
  String get standardsProviderRule4Body =>
      'Photos and notes must reflect the real fault and the service you will actually deliver.';

  @override
  String get standardsProviderRule5Title => 'Respect the customer';

  @override
  String get standardsProviderRule5Body =>
      'Insults, threats, or pressure outside the order are forbidden.';

  @override
  String get standardsProviderRule6Title => 'Customer data privacy';

  @override
  String get standardsProviderRule6Body =>
      'The customer\'s number and data are for fulfilling the order only. Storing, sharing, or contacting them after the order is forbidden.';

  @override
  String get standardsProviderRule7Title => 'Keep it on the record';

  @override
  String get standardsProviderRule7Body =>
      'Deliver the service inside the order recorded on Mahwar. Cancelling to move the deal off-platform removes protection for both sides.';

  @override
  String get standardsReviewTitle => 'Review and actions';

  @override
  String get standardsReviewNote =>
      'The Mahwar team reviews every report itself before acting, and a warning is only sent after the report is confirmed.';

  @override
  String get warningsSectionTitle => 'Account warnings';

  @override
  String get warningCardLabel => 'Warning';

  @override
  String get warningsReviewHint =>
      'Review the usage standards and comply to avoid a block.';

  @override
  String get warningsLoadFailed => 'Could not load warnings.';

  @override
  String get blockProviderAction => 'Block this provider';

  @override
  String get blockProviderDone => 'Provider blocked';

  @override
  String get blockProviderFailed => 'Could not block this provider. Try again.';

  @override
  String get errCannotBlockSelf => 'You cannot block yourself.';

  @override
  String get blockedProvidersTitle => 'Blocked providers';

  @override
  String get blockedProvidersEmptyTitle => 'No one is blocked';

  @override
  String get blockedProvidersEmptyBody =>
      'If you block a provider they disappear from your lists and map, and you can unblock them here at any time.';

  @override
  String get blockedProvidersLoadFailed => 'Could not load the blocked list.';

  @override
  String get unblockAction => 'Unblock';

  @override
  String get unblockConfirmTitle => 'Unblock this provider?';

  @override
  String get unblockConfirmBody =>
      'They will appear in your lists and on the map again.';

  @override
  String get unblockDone => 'Provider unblocked';

  @override
  String get unblockFailed => 'Could not unblock this provider. Try again.';

  @override
  String get notificationImageUnavailable => 'Could not load the image';

  @override
  String get openLink => 'Open link';

  @override
  String get notificationTitleAccountWarning => 'Warning from the Mahwar team';

  @override
  String get notificationBodyAccountWarning =>
      'You received a warning for violating the usage standards on one of your orders. Review the standards and comply; repeated violations may lead to a block.';

  @override
  String get notificationTitleReportReviewed => 'Your report was reviewed';

  @override
  String get notificationBodyReportReviewedConfirmed =>
      'The team reviewed and confirmed your report and took the appropriate action. Thank you for helping keep Mahwar safe.';

  @override
  String get notificationBodyReportReviewedDismissed =>
      'The team reviewed your report and found no violation that requires action. Thank you for reaching out.';

  @override
  String get notificationTitleSupportReply => 'Reply to your ticket';

  @override
  String notificationBodySupportReply(String subject) {
    return 'The team replied to your ticket “$subject”. Tap to see the reply.';
  }

  @override
  String get notificationBodySupportReplyNoSubject =>
      'The team replied to your ticket. Tap to see the reply.';

  @override
  String get notificationTitleJoinRequest => 'Driver join request';

  @override
  String notificationBodyJoinRequest(String driverName) {
    return '$driverName wants to join your organization.';
  }

  @override
  String get notificationBodyJoinRequestGeneric =>
      'A driver wants to join your organization.';

  @override
  String get notificationTitleJoinApproved => 'You joined the organization';

  @override
  String notificationBodyJoinApproved(String orgName, String unitLabel) {
    return '$orgName approved your request — your vehicle is $unitLabel.';
  }

  @override
  String get notificationBodyJoinApprovedGeneric =>
      'Your join request was approved — you are now part of the team.';

  @override
  String get notificationTitleJoinRejected => 'Join request rejected';

  @override
  String notificationBodyJoinRejected(String orgName) {
    return '$orgName rejected your join request.';
  }

  @override
  String get notificationBodyJoinRejectedGeneric =>
      'Your join request was rejected.';

  @override
  String get notificationTitleUnitAssigned => 'A vehicle was assigned to you';

  @override
  String notificationBodyUnitAssigned(String orgName) {
    return '$orgName added you to one of its vehicles.';
  }

  @override
  String get notificationBodyUnitAssignedGeneric =>
      'You were added to one of the organization\'s vehicles.';

  @override
  String get notificationTitleRemovedFromOrg =>
      'You were removed from the organization';

  @override
  String notificationBodyRemovedFromOrg(String orgName) {
    return '$orgName ended your association with its vehicles.';
  }

  @override
  String get notificationBodyRemovedFromOrgGeneric =>
      'Your association with the organization\'s vehicles has ended.';

  @override
  String get notificationTitleDriverLeft => 'A driver left your organization';

  @override
  String notificationBodyDriverLeft(String driverName) {
    return '$driverName left your organization.';
  }

  @override
  String get notificationBodyDriverLeftGeneric =>
      'A driver left your organization.';

  @override
  String get notificationTitleNewDeviceLogin => 'New device sign-in';

  @override
  String get notificationBodyNewDeviceLogin =>
      'Your account was signed in from a new device. Orders are managed from the device that created them.';

  @override
  String get notificationTitleProviderVerified =>
      'Congrats — your workshop is verified on Mahwar';

  @override
  String get notificationBodyProviderVerified =>
      'You\'ve earned the verification badge and Mahwar founding membership — you\'re now a verified provider and a founding member, and nearby orders will reach you right away.';

  @override
  String get deviceLoginDetailsTitle => 'Sign-in details';

  @override
  String get deviceLoginDeviceRow => 'Device';

  @override
  String get deviceLoginDeviceIdRow => 'Device ID';

  @override
  String get deviceLoginTimeRow => 'Sign-in time';

  @override
  String get deviceLoginLocationSection => 'Sign-in location';

  @override
  String get deviceLoginLocationUnknown =>
      'Sign-in location is unavailable — location permission was off on that device at sign-in.';

  @override
  String get deviceLoginPlatformAndroid => 'Android';

  @override
  String get deviceLoginPlatformIos => 'iPhone';

  @override
  String get deviceLoginPlatformWeb => 'Browser';

  @override
  String get deviceLoginSignOutDevice => 'Sign out this device';

  @override
  String get deviceLoginSignOutConfirmTitle => 'Sign out the device?';

  @override
  String get deviceLoginSignOutConfirmBody =>
      'The other device will be signed out within a minute. Orders created from that device stay locked to it.';

  @override
  String get deviceLoginSignOutConfirm => 'Sign out';

  @override
  String get deviceLoginSignedOut => 'The other device has been signed out';

  @override
  String get deviceLoginThisDevice =>
      'This sign-in came from the device you are using now.';

  @override
  String get deviceLoginIfUnknown =>
      'If you don\'t recognize this device, change your password and sign it out now.';

  @override
  String get deviceLoginChangePassword => 'Change password';

  @override
  String get deviceLoginLoadFailed =>
      'Couldn\'t load the sign-in details. Try again.';

  @override
  String get roleMismatchDriver =>
      'This account is registered as a driver. Please sign in from the driver login page.';

  @override
  String get driverLabel => 'Driver';

  @override
  String get driverDesc =>
      'Join a service provider organization and receive its orders on your unit.';

  @override
  String get driverSignupAccountTitle => 'New Driver Account';

  @override
  String get driverSignupHeaderTitle => 'Join your organization as a driver';

  @override
  String get driverSignupSubtitle =>
      'Create your account first, then enter the organization code from the driver home screen to join after its approval.';

  @override
  String get driverSignupTerms =>
      'I agree to the Terms & Conditions and the Driver Policy';

  @override
  String get driverSignupNameLabel => 'Full Name (Driver)';

  @override
  String get driverSignupNationalIdHelper =>
      'Required for drivers to verify the account and security';

  @override
  String get driverHomeTitle => 'Driver Home';

  @override
  String get driverJoinTitle => 'Join an organization';

  @override
  String get driverJoinSubtitle =>
      'Enter the organization code you got from its manager to join it.';

  @override
  String get driverOrgCodeLabel => 'Organization code';

  @override
  String get driverOrgCodeHint => 'e.g. A1B2C3';

  @override
  String get driverOrgSearch => 'Search';

  @override
  String get driverOrgNotFound =>
      'No organization found with this code. Check the code and try again.';

  @override
  String get driverOrgNotAccepting =>
      'This is an individual provider and does not accept driver joins.';

  @override
  String get driverOrgRequestJoin => 'Send join request';

  @override
  String get driverOrgPreviewTitle => 'Organization found';

  @override
  String get driverOrgUnitsLabel => 'Active units';

  @override
  String get driverOrgServicesLabel => 'Services';

  @override
  String get driverJoinPendingTitle => 'Your request is under review';

  @override
  String driverJoinPendingBody(String orgName) {
    return 'Waiting for $orgName to approve. You will be notified when accepted.';
  }

  @override
  String get driverJoinCancel => 'Cancel request';

  @override
  String get driverJoinCancelled => 'Join request cancelled.';

  @override
  String get driverOrgSectionTitle => 'Your organization';

  @override
  String get driverUnitSectionTitle => 'Your unit';

  @override
  String get driverUnitNoVehicle => 'No vehicle has been set for this unit.';

  @override
  String get driverUnitPaused =>
      'Your unit is paused by the organization. Contact them to reactivate it.';

  @override
  String get driverPricingByOrg => 'Pricing is set by the organization';

  @override
  String get driverPricingByDriver => 'You set the price';

  @override
  String get driverDispatchManual =>
      'Order dispatch: manual by the organization';

  @override
  String get driverDispatchBroadcast =>
      'Order dispatch: open to all organization drivers';

  @override
  String get driverIdentityQrHint =>
      'Show this code to the customer to verify your identity.';

  @override
  String get driverLeaveOrg => 'Leave organization';

  @override
  String get driverLeaveConfirmTitle => 'Leave organization';

  @override
  String get driverLeaveConfirmBody =>
      'Your unit will be cleared from the organization, and you will need a new join request to return.';

  @override
  String get driverLeaveDone => 'You left the organization.';

  @override
  String get driverOrgPhoneLabel => 'Organization phone';

  @override
  String get driverLoadError =>
      'Could not load your account data. Try refreshing again.';

  @override
  String get driverRefresh => 'Refresh';

  @override
  String get driverSettings => 'Account settings';

  @override
  String get orgSignupTypeTitle => 'Account type';

  @override
  String get orgTypeIndividual => 'Individual provider';

  @override
  String get orgTypeIndividualDesc =>
      'An individual account with one unit, without driver joins.';

  @override
  String get orgTypeCompany => 'Organization';

  @override
  String get orgTypeCompanyDesc =>
      'An organization managing multiple units and drivers joining by code.';

  @override
  String get orgCommercialRegLabel => 'Commercial registration number';

  @override
  String get orgCommercialRegHint =>
      'The organization\'s commercial registration number';

  @override
  String get signupInvalidOrgType =>
      'Invalid account type. Choose individual or organization.';

  @override
  String get signupMissingCommercialReg =>
      'Enter the organization\'s commercial registration number.';

  @override
  String get signupInvalidWorkMode =>
      'The selected work mode is invalid. Please choose again.';

  @override
  String get signupWorkModeRequiresVehicle =>
      'The \"I own a vehicle\" mode requires a vehicle brand and model.';

  @override
  String get providerWorkModeTitle => 'How you work';

  @override
  String get providerWorkModeBody =>
      'Declare how you operate — this determines whether customers can see you.';

  @override
  String get providerWorkModeOwn => 'I own a service vehicle';

  @override
  String get providerWorkModeOwnDesc =>
      'You appear to customers with the registered vehicle you pick below.';

  @override
  String get providerWorkModeRental => 'I rent or borrow as needed';

  @override
  String get providerWorkModeRentalDesc =>
      'You appear to customers; the vehicle is arranged once the order is confirmed.';

  @override
  String get providerWorkModeWorkshop =>
      'No service vehicle — workshop/equipment';

  @override
  String get providerWorkModeWorkshopDesc =>
      'You appear by your workshop location only, and receive no emergency requests.';

  @override
  String get providerWorkModeWorkshopLockedNote =>
      'Service mode will be locked to \"Workshop only\".';

  @override
  String get providerWorkModeNoVehicleNote =>
      'Without a registered service vehicle, your account will not appear to customers in nearby requests.';

  @override
  String get providerWorkModeRequired =>
      'Choose how you work to continue signup.';

  @override
  String get providerOrgUnitsNoticeTitle => 'Organization units';

  @override
  String get providerOrgUnitsNoticeBody =>
      'An organization account appears to customers through its units: every unit is a vehicle + driver + specialization. Add your first unit from the organization dashboard after signup — with no active units, the account receives no requests.';

  @override
  String get readinessVisibleLabel => 'Visible to customers';

  @override
  String get verifiedBadgeLabel => 'Verified provider';

  @override
  String get readinessVisibleBody =>
      'Your account is ready and available — it will appear in nearby requests matching your specializations.';

  @override
  String get readinessVisibleWorkshopBody =>
      'Your account is ready — you appear at your workshop location on the map. Roadside and emergency requests cannot reach you because you have no service vehicle.';

  @override
  String get readinessReadyOfflineLabel => 'Ready, but not available';

  @override
  String get readinessReadyOfflineBody =>
      'Everything is ready — turn on \"Available\" from the home page to receive requests.';

  @override
  String get readinessMissingTitle => 'Missing steps to appear to customers';

  @override
  String get readinessMissingDeclare =>
      'Declare how you work: own vehicle, rental, or workshop only.';

  @override
  String get readinessMissingAddUnit =>
      'Add your first unit (vehicle + driver + specialization).';

  @override
  String get readinessMissingAssignDriver =>
      'A unit has no driver — share the workshop code with a driver; once they request to join, approve them under Join requests.';

  @override
  String get readinessMissingUnitVehicle =>
      'A unit has no registered vehicle (brand and model).';

  @override
  String get readinessMissingUnitServices =>
      'A unit has no specializations — set what it offers.';

  @override
  String get readinessCtaDeclare => 'Declare how you work';

  @override
  String get readinessCtaAddUnit => 'Add your first unit';

  @override
  String get readinessCtaAssignDriver =>
      'Invite a driver with the workshop code';

  @override
  String get readinessCtaEditUnit => 'Edit the unit';

  @override
  String get readinessCtaOpenUnits => 'Open workshop';

  @override
  String get workModeSaved => 'Your work mode was saved.';

  @override
  String get workModeThanksTitle => 'Thank you';

  @override
  String get workModeThanksBody =>
      'Your work mode is saved, and how you appear to customers now matches your choice. You can change it anytime from your workshop page.';

  @override
  String get workModeRentalVehicleNote =>
      'Vehicle is arranged once the order is confirmed';

  @override
  String get workModeWorkshopVehicleValue =>
      'Workshop/equipment — no service vehicle';

  @override
  String get rpcErrorNotIndividualAccount =>
      'Work mode applies to individual provider accounts only.';

  @override
  String get rpcErrorInvalidOrgCode => 'Invalid organization code.';

  @override
  String get rpcErrorOrgNotAccepting =>
      'This organization does not accept driver joins.';

  @override
  String get rpcErrorAlreadyInOrg => 'You already belong to an organization.';

  @override
  String get rpcErrorRequestPending =>
      'You already have a join request under review.';

  @override
  String get rpcErrorRequestNotFound => 'No matching join request found.';

  @override
  String get rpcErrorNotInOrg =>
      'You do not currently belong to any organization.';

  @override
  String get rpcErrorNotDriver =>
      'This action is available to driver accounts only.';

  @override
  String get rpcErrorAccountFrozen =>
      'Your account is currently frozen. Contact support to reactivate it.';

  @override
  String get rpcErrorUnitBusy =>
      'The unit is busy with a confirmed order. Finish it first.';

  @override
  String get rpcErrorUnitNotFound => 'Unit not found.';

  @override
  String get rpcErrorUnitNotActive => 'The unit is not active.';

  @override
  String get rpcErrorUnitNoDriver => 'No driver is assigned to this unit.';

  @override
  String get rpcErrorUnitOccupied => 'This unit is occupied by another driver.';

  @override
  String get rpcErrorUnitExists =>
      'An individual provider already has one unit.';

  @override
  String get rpcErrorDriverBusy =>
      'This driver already belongs to another organization.';

  @override
  String get rpcErrorInvalidDriver =>
      'The driver account is invalid or unavailable.';

  @override
  String get rpcErrorCannotRemoveOwner =>
      'The account owner cannot be removed from their unit.';

  @override
  String get rpcErrorInvalidDispatchMode => 'Invalid order dispatch mode.';

  @override
  String get rpcErrorInvalidPricingMode => 'Invalid pricing mode.';

  @override
  String get rpcErrorInvalidOrgName => 'The organization name cannot be empty.';

  @override
  String get rpcErrorInvalidOrgAddress =>
      'The organization address cannot be empty.';

  @override
  String get rpcErrorInvalidCommercialReg =>
      'Invalid commercial registration number.';

  @override
  String get rpcErrorInvalidSupportScope => 'Invalid service scope.';

  @override
  String get rpcErrorInvalidUnitStatus => 'Invalid unit status.';

  @override
  String get rpcErrorInvalidSpecialization =>
      'One of the selected specializations is unavailable.';

  @override
  String get rpcErrorOrgCodeGenerationFailed =>
      'Could not generate a new code. Try again.';

  @override
  String get orgDashboardTitle => 'Organization dashboard';

  @override
  String get orgOverviewTab => 'Overview';

  @override
  String get orgUnitsTab => 'Units';

  @override
  String get orgRequestsTab => 'Join requests';

  @override
  String get orgCodeTitle => 'Driver join code';

  @override
  String get orgCodeHint =>
      'Share this code with drivers so they can join your organization after your approval.';

  @override
  String get orgCodeCopy => 'Copy';

  @override
  String get orgCodeCopied => 'Code copied.';

  @override
  String get orgCodeRegenerate => 'Regenerate code';

  @override
  String get orgCodeRegenerateConfirm =>
      'The current code will stop accepting new joins. Existing drivers are not affected. Regenerate the code?';

  @override
  String get orgCodeRegenerated => 'Join code regenerated.';

  @override
  String get orgSettingsTitle => 'Dispatch & pricing settings';

  @override
  String get orgDispatchModeTitle => 'Order dispatch';

  @override
  String get orgDispatchManual => 'Manual';

  @override
  String get orgDispatchManualDesc =>
      'You assign every order to a unit yourself.';

  @override
  String get orgDispatchBroadcast => 'Broadcast';

  @override
  String get orgDispatchBroadcastDesc =>
      'Each order appears to all organization units.';

  @override
  String get orgPricingModeTitle => 'Who sets the price?';

  @override
  String get orgPricingDriver => 'Driver';

  @override
  String get orgPricingDriverDesc => 'Each driver prices the order himself.';

  @override
  String get orgPricingOrg => 'Organization';

  @override
  String get orgPricingOrgDesc => 'You price orders on behalf of your drivers.';

  @override
  String get orgSettingsSaved => 'Settings saved.';

  @override
  String get orgStatUnits => 'Units';

  @override
  String get orgStatActive => 'Active';

  @override
  String get orgStatAvailable => 'Available';

  @override
  String get orgStatRequests => 'Pending requests';

  @override
  String get orgUnitAdd => 'Add unit';

  @override
  String get orgUnitAddTitle => 'New unit';

  @override
  String get orgUnitEditTitle => 'Edit unit';

  @override
  String get orgUnitLabelField => 'Unit name';

  @override
  String get orgUnitLabelHint => 'e.g. Maadi workshop';

  @override
  String get orgUnitMake => 'Make';

  @override
  String get orgUnitModel => 'Model';

  @override
  String get orgUnitYear => 'Model year';

  @override
  String get orgUnitPlate => 'Plate number';

  @override
  String get orgUnitColor => 'Color';

  @override
  String get orgUnitCreated => 'Unit added.';

  @override
  String get orgUnitUpdated => 'Unit updated.';

  @override
  String get orgUnitPause => 'Pause';

  @override
  String get orgUnitActivate => 'Activate';

  @override
  String get orgUnitDelete => 'Delete unit';

  @override
  String get orgUnitDeleteConfirm =>
      'The unit will be permanently deleted. Are you sure?';

  @override
  String get orgUnitDeleted => 'Unit deleted.';

  @override
  String get orgUnitRemoveDriver => 'Remove driver';

  @override
  String get orgUnitRemoveDriverConfirm =>
      'The driver will leave the unit without deleting it. Continue?';

  @override
  String get orgUnitDriverRemoved => 'Driver removed.';

  @override
  String get orgUnitVacant => 'Vacant unit';

  @override
  String get orgUnitStatusPaused => 'Paused';

  @override
  String get orgUnitStatusActive => 'Active';

  @override
  String get orgUnitBusy => 'Busy with an order';

  @override
  String get orgUnitOnline => 'Online';

  @override
  String get orgUnitOffline => 'Offline';

  @override
  String get orgUnitSpecializations => 'Specializations';

  @override
  String get orgUnitSpecializationsSaved => 'Specializations saved.';

  @override
  String get orgUnitSave => 'Save';

  @override
  String get orgIndividualSingleUnitHint =>
      'An individual provider has only one unit, managed from the provider account.';

  @override
  String get orgUpgradeToCompany => 'Convert to organization';

  @override
  String get orgUpgradeBody =>
      'You will be able to add units and drivers who join with your organization code after approval. A commercial registration number is required.';

  @override
  String get orgUpgradeDone => 'Your account was converted to an organization.';

  @override
  String get orgDowngradeToIndividual => 'Convert to individual provider';

  @override
  String get orgDowngradeBody =>
      'The account returns to a single unit with no drivers. Remove drivers from units and keep one unit only before converting; pending join requests will be rejected. Continue?';

  @override
  String get orgDowngradeDone =>
      'Your account was converted to an individual provider.';

  @override
  String get rpcErrorOrgHasUnits =>
      'Can\'t convert to an individual provider now: remove drivers from units and keep one unit only, then try again.';

  @override
  String get rpcErrorOrderOtherDevice =>
      'This order is managed from the device that created it. Continue on that device, or wait until the order ends.';

  @override
  String get rpcErrorDeviceNotFound =>
      'That device is no longer registered on your account.';

  @override
  String get rpcErrorDeviceSelf =>
      'That is the device you are using right now.';

  @override
  String get orgNoUnits =>
      'No units yet — without units this account will not appear to customers.';

  @override
  String get orgNoRequests => 'No pending join requests.';

  @override
  String get orgRequestApprove => 'Approve';

  @override
  String get orgRequestReject => 'Reject';

  @override
  String get orgRequestApproved =>
      'Request approved and a unit was created for the driver.';

  @override
  String get orgRequestRejected => 'Request rejected.';

  @override
  String get orgLoadError =>
      'Could not load organization data. Try refreshing again.';

  @override
  String get blockReasonTitle => 'Block provider';

  @override
  String get blockReasonSubtitle =>
      'This provider disappears from your lists and the map. The reason is optional and goes to Mahwar\'s team only.';

  @override
  String get blockReasonPrompt => 'Reason (optional)';

  @override
  String get blockReasonBehavior => 'Rude or unprofessional';

  @override
  String get blockReasonNoShow => 'Missed appointments';

  @override
  String get blockReasonPriceDispute => 'Price differed from what was agreed';

  @override
  String get blockReasonQuality => 'Unsatisfactory quality';

  @override
  String get blockReasonSpam => 'Repeated messages or nuisance';

  @override
  String get blockReasonSafety => 'Safety risk';

  @override
  String get blockReasonOther => 'Something else';

  @override
  String get blockReasonNoteLabel => 'Note (optional)';

  @override
  String get blockReasonNoteHint => 'Write a brief note.';

  @override
  String get blockReasonConfirm => 'Block provider';

  @override
  String get blockReasonCancel => 'Cancel';

  @override
  String get rpcErrorInvalidBlockReason =>
      'That block reason isn\'t valid. Pick one from the list.';

  @override
  String get rpcErrorBlockReasonTooLong =>
      'The reason details are too long. Keep them within 300 characters.';

  @override
  String get accountExitTitle => 'Manage account';

  @override
  String get accountExitBody => 'Choose what works for you.';

  @override
  String get accountExitFreezeTitle => 'Freeze temporarily';

  @override
  String get accountExitFreezeSubtitle =>
      'Your data and ratings stay as they are. Come back any time.';

  @override
  String get accountExitDeleteTitle => 'Delete account permanently';

  @override
  String get accountExitCancel => 'Cancel';

  @override
  String get accountReasonFreezeTitle => 'Before freezing';

  @override
  String get accountReasonDeleteTitle => 'Before deleting';

  @override
  String get accountReasonFreezeSubtitle =>
      'The reason is optional and goes to Mahwar\'s team only.';

  @override
  String get accountReasonDeleteSubtitle =>
      'The reason is optional and goes to Mahwar\'s team only. Deletion is permanent.';

  @override
  String get accountReasonPrompt => 'Reason (optional)';

  @override
  String get accountReasonNotUsing => 'I no longer need the service';

  @override
  String get accountReasonTooExpensive => 'Prices are too high';

  @override
  String get accountReasonBadExperience => 'Unsatisfactory experience';

  @override
  String get accountReasonPrivacy => 'Privacy concerns';

  @override
  String get accountReasonDuplicate => 'I have another account';

  @override
  String get accountReasonOther => 'Something else';

  @override
  String get accountReasonNoteLabel => 'Note (optional)';

  @override
  String get accountReasonNoteHint => 'Write a brief note.';

  @override
  String get accountExitFreezeCta => 'Freeze my account';

  @override
  String get accountExitDeleteCta => 'Continue deleting';

  @override
  String get freezeAccountTitle => 'Freeze account temporarily';

  @override
  String get freezeOtpIntro =>
      'Your account will be frozen and hidden from lists until you come back. Your data, ratings and history stay saved, and you can return any time with the same number.';

  @override
  String get freezeOtpPrompt =>
      'To confirm the freeze we\'ll send a verification code to your registered phone.';

  @override
  String get freezeSubmit => 'Freeze account';

  @override
  String get freezeDone => 'Your account is frozen — see you any time';

  @override
  String get freezeFailed => 'Could not freeze the account. Try again.';

  @override
  String get freezeAlreadyFrozen => 'The account is already frozen.';

  @override
  String get freezeBlockedBody =>
      'You have an order that isn\'t finished — wrap it up first, then you can freeze your account any time.';

  @override
  String get freezeInvalidReason => 'The selected reason isn\'t valid.';

  @override
  String get freezeReasonTooLong =>
      'The reason details are too long. Keep them within 300 characters.';

  @override
  String get verificationUnavailable =>
      'Could not verify the code right now. Try again shortly.';

  @override
  String get sessionExpired => 'Your session has ended. Please sign in again.';

  @override
  String get frozenGateTitle => 'Your account is temporarily frozen';

  @override
  String get frozenGateBody =>
      'You froze your own account. Your data, ratings and history are saved as they are — tap “Bring my account back” to use Mahwar again.';

  @override
  String get frozenGateReactivate => 'Bring my account back';

  @override
  String get frozenGateReactivateFailed =>
      'Could not reactivate the account. Try again.';

  @override
  String get frozenGateSuccess => 'Welcome back to Mahwar';

  @override
  String get frozenGateSignOut => 'Sign out';

  @override
  String get providerSetupTitle => 'Complete provider details';

  @override
  String get providerSetupSubtitle =>
      'Your account is now a service provider. Your basic details are saved — finish your workshop and service details to start receiving requests.';

  @override
  String get providerSetupBasicDataTitle => 'Your basic details';

  @override
  String get providerSetupFullNameLabel => 'Full name';

  @override
  String get providerSetupPhoneLabel => 'Phone number';

  @override
  String get providerSetupNationalIdLocked =>
      'Saved on your account — change it from personal details';

  @override
  String get providerSetupNationalIdRequired =>
      'Required to complete the provider account';

  @override
  String get providerSetupTermsNote =>
      'Terms acceptance was recorded when the account was created.';

  @override
  String get providerSetupStart => 'Start operating';

  @override
  String get providerSetupSuccess =>
      'Provider details completed. Your account is ready — turn on “Available” to receive requests.';

  @override
  String get incomingOrderScreenTitle => 'Mahwar | New request';

  @override
  String get incomingOrderHeading => 'A nearby request just arrived';

  @override
  String get incomingOrderKeepRingingHint =>
      'The alarm keeps ringing until you open the request details.';

  @override
  String get incomingOrderServiceLabel => 'Service';

  @override
  String get incomingOrderCarLabel => 'Vehicle';

  @override
  String get incomingOrderAddressLabel => 'Location';

  @override
  String get incomingOrderNotesLabel => 'Fault description';

  @override
  String get incomingOrderOpenDetails => 'Request details';

  @override
  String get incomingOrderCloseAlarm => 'Turn off alarm';

  @override
  String get incomingOrderAlarmClosedHint =>
      'Alarm is off. The request is still waiting — open its details when you are ready.';

  @override
  String get incomingOrderMapFallback =>
      'On the map — full details inside the request';

  @override
  String get alarmIntroTitle => 'Request alarm';

  @override
  String get alarmIntroBody =>
      'When a request arrives, an alarm opens on your screen with loud sound and vibration, and keeps ringing until you open the request details.\n\nIt is loud on purpose: the request may be a customer stranded on the road, and the first to respond gets it.';

  @override
  String get alarmIntroEnable => 'Enable the alarm';

  @override
  String get alarmIntroLater => 'Later';

  @override
  String get rpcErrorOfferNotFound =>
      'This offer no longer exists — refresh and try again.';

  @override
  String get rpcErrorNotOfferDriver => 'This offer is not assigned to you.';

  @override
  String get rpcErrorOfferNotOpen =>
      'The offer is closed — the request may have moved to another unit.';

  @override
  String get rpcErrorOfferExpired =>
      'The offer window ended — it will move to another unit automatically.';

  @override
  String get rpcErrorOrderNotPriced =>
      'The organization has not priced this request yet — ask the manager to set a price first.';

  @override
  String get rpcErrorUnitNotAssigned =>
      'The request is not assigned to a unit yet — wait for the assignment.';

  @override
  String get rpcErrorUnitNotAvailable =>
      'The unit is not available right now (offline or paused).';

  @override
  String get rpcErrorUnitServiceMismatch =>
      'This unit is not specialized in the requested service.';

  @override
  String get rpcErrorPriceFixedByOrg =>
      'The price is set by the organization — just accept or decline the offer.';

  @override
  String get rpcErrorOfferRequired =>
      'The organization dispatches via offers — wait for an assignment first.';

  @override
  String get rpcErrorOfferAlreadyOpen =>
      'There is already an open offer for this request.';

  @override
  String get rpcErrorInvalidSource => 'Invalid offer source.';

  @override
  String get notificationTitleOrderOffer => 'A new request awaits your reply';

  @override
  String notificationBodyOrderOfferWithService(String service) {
    return '$service request — you have two minutes to accept or decline.';
  }

  @override
  String get notificationBodyOrderOffer =>
      'You have a new request — two minutes to accept or decline.';

  @override
  String get notificationTitleOfferRejected => 'A driver declined the request';

  @override
  String get notificationBodyOfferRejected =>
      'A driver declined the offer — reassign it to another unit or decline it.';

  @override
  String notificationBodyOfferRejectedWithDriver(String driver) {
    return '$driver declined the offer — reassign it to another unit or decline it.';
  }

  @override
  String get notificationTitleOfferExpired => 'The offer window expired';

  @override
  String get notificationBodyOfferExpired =>
      'No reply within the offer window — reassign it to another unit.';

  @override
  String notificationBodyOfferExpiredWithUnit(String unit) {
    return '$unit did not reply in time — reassign it to another unit.';
  }

  @override
  String get notificationTitleOfferExhausted => 'No unit took the request';

  @override
  String notificationBodyOfferExhaustedWithService(String service) {
    return 'No available unit for the $service request — review your units or assign it manually.';
  }

  @override
  String get notificationBodyOfferExhausted =>
      'No available unit for the request — review your units or assign it manually.';

  @override
  String get driverOffersTitle => 'Incoming requests';

  @override
  String get driverOfferTitleFallback => 'Service request';

  @override
  String get driverOfferBadgeAuto => 'Auto dispatch';

  @override
  String get driverOfferBadgeManual => 'Assigned by the organization';

  @override
  String get driverOfferWindowLabel => 'Reply window';

  @override
  String get driverOfferAccept => 'Accept';

  @override
  String get driverOfferReject => 'Decline';

  @override
  String get driverOfferAcceptAtOrgPrice => 'Accept at the set price';

  @override
  String driverOfferOrgPriceLine(String price, String currency, int eta) {
    return 'Organization price: $price $currency · ETA $eta min';
  }

  @override
  String get driverOfferDriverModeHint =>
      'You set the price and ETA — fill them in and send.';

  @override
  String get driverOfferPriceLabel => 'Your price (EGP)';

  @override
  String get driverOfferEtaLabel => 'ETA (minutes)';

  @override
  String get driverOfferPriceInvalid =>
      'Enter a valid price greater than zero.';

  @override
  String get driverOfferEtaInvalid => 'Enter a valid ETA (1–180 minutes).';

  @override
  String get driverOfferSubmit => 'Accept and send price';

  @override
  String get driverOfferRejectReasonTitle => 'Reason for declining (optional)';

  @override
  String get driverOfferRejectReasonHint =>
      'e.g. too far, or the vehicle is not ready';

  @override
  String get driverOfferRejectConfirm => 'Confirm decline';

  @override
  String get driverOfferAcceptedToast =>
      'Request accepted — waiting for the customer\'s confirmation.';

  @override
  String get driverOfferRejectedToast => 'Request declined.';

  @override
  String get driverOrdersTitle => 'Your requests';

  @override
  String get driverOrdersActive => 'Active now';

  @override
  String get driverOrdersRecent => 'Recent requests';

  @override
  String get driverOrdersEmpty =>
      'No requests yet — the first one will appear here.';

  @override
  String get orgManualBannerTitle => 'Manual dispatch is on';

  @override
  String get orgManualBannerBody =>
      'Stay near the app and assign requests to units yourself — new requests land here.';

  @override
  String get orgAssignAction => 'Assign to a unit';

  @override
  String get orgReassignAction => 'Reassign to another unit';

  @override
  String get orgAssignSheetTitle => 'Assign the request to a unit';

  @override
  String get orgAssignSheetSubtitle =>
      'Units available for this service — the offer reaches the driver for two minutes.';

  @override
  String get orgAssignNoUnits =>
      'No unit is available right now — check your units in “My workshop”.';

  @override
  String get orgAssignDriverFallback => 'Driver';

  @override
  String get orgAssignBusyLabel => 'Busy';

  @override
  String get orgAssignOfflineLabel => 'Offline';

  @override
  String get orgAssignNoDriverLabel => 'No driver';

  @override
  String get orgAssignSpecMismatchLabel => 'Different specialization';

  @override
  String get orgAssignConfirm => 'Assign and send the offer';

  @override
  String get orgAssignPriceRequiredHint =>
      'Set the price and ETA first — the offer reaches the driver at that price.';

  @override
  String get orgAssignPriceLabel => 'Price (EGP)';

  @override
  String get orgAssignEtaLabel => 'ETA (minutes)';

  @override
  String get orgAssignNotesLabel => 'Notes for the driver (optional)';

  @override
  String get orgAssignSentToast =>
      'Offer sent to the driver — they have two minutes to reply.';

  @override
  String get orgOfferRejectedNotice =>
      'The driver declined the offer — assign another unit.';

  @override
  String get orgOfferExpiredNotice =>
      'The driver did not reply in time — try another unit.';

  @override
  String get orgOfferExhaustedNotice =>
      'No unit accepted the offer — assign manually.';

  @override
  String get orgManualAssignFallbackLabel => 'Assign manually';

  @override
  String get orgAssignShowAll => 'Show unsuitable units too';

  @override
  String get orgUnitAnalyticsOpen => 'Unit performance';

  @override
  String orgUnitAnalyticsTitle(String label) {
    return '$label performance';
  }

  @override
  String get orgUnitAnalyticsPrevMonth => 'Previous month';

  @override
  String get orgUnitAnalyticsNextMonth => 'Next month';

  @override
  String get orgUnitAnalyticsLoadError =>
      'Couldn\'t load this unit\'s stats. Try again.';

  @override
  String get orgUnitAnalyticsEmpty =>
      'No activity for this unit in this month.';

  @override
  String get orgUnitAnalyticsOffers => 'Offers received';

  @override
  String get orgUnitAnalyticsAuto => 'Auto';

  @override
  String get orgUnitAnalyticsManual => 'Manual';

  @override
  String get orgUnitAnalyticsAccepted => 'Accepted';

  @override
  String get orgUnitAnalyticsRejected => 'Rejected';

  @override
  String get orgUnitAnalyticsExpired => 'Expired unanswered';

  @override
  String get orgUnitAnalyticsAcceptance => 'Acceptance rate';

  @override
  String get orgUnitAnalyticsCompleted => 'Completed orders';

  @override
  String get orgUnitAnalyticsRevenue => 'Revenue';

  @override
  String get orgUnitAnalyticsCancelled => 'Cancelled orders';

  @override
  String get rpcErrorInvalidMonth => 'That month is invalid — try again.';
}
