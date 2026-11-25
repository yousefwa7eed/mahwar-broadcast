import 'package:flutter/widgets.dart';

/// كل حقول شاشة تسجيل المزوّد في كائن واحد يُمرَّر لأقسام الفورم
/// ويُحرَّر مرة واحدة عند الخروج.
class ProviderSignupControllers {
  final name = TextEditingController();
  final phone = TextEditingController();
  final nationalId = TextEditingController();
  final workshop = TextEditingController();
  final commercialReg = TextEditingController();
  final address = TextEditingController();
  final vehicleSpecs = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();

  void dispose() {
    name.dispose();
    phone.dispose();
    nationalId.dispose();
    workshop.dispose();
    commercialReg.dispose();
    address.dispose();
    vehicleSpecs.dispose();
    password.dispose();
    confirmPassword.dispose();
  }
}
