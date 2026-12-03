import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/provider_setup/provider_setup_rpc.dart';

/// يقفل عقد `complete_provider_setup` بين العميل والقاعدة الحية:
/// المفاتيح الخمسة عشر تطابق أسماء الوسائط حرفيًا، والقيم تمر كما هي.
void main() {
  test('مفاتيح معاملات إكمال بيانات المزوّد مطابقة لتوقيع الدالة', () {
    final params = buildCompleteProviderSetupParams(
      orgType: 'individual',
      workshopName: 'ورشة المحور',
      address: 'شارع الجيش - طنطا',
      latitude: 30.7885,
      longitude: 31.0017,
      supportScope: 'both',
      workMode: 'own_vehicle',
      specializations: const ['towing', 'battery'],
    );

    expect(params.keys.toSet(), {
      'p_org_type',
      'p_workshop_name',
      'p_address',
      'p_lat',
      'p_lng',
      'p_support_scope',
      'p_work_mode',
      'p_specializations',
      'p_vehicle_make',
      'p_vehicle_model',
      'p_vehicle_year',
      'p_vehicle_plate',
      'p_vehicle_color',
      'p_commercial_reg_no',
      'p_national_id',
    });
    expect(params.length, 15);

    expect(params['p_org_type'], 'individual');
    expect(params['p_lat'], 30.7885);
    expect(params['p_lng'], 31.0017);
    expect(params['p_specializations'], ['towing', 'battery']);
    expect(params['p_vehicle_make'], isNull);
    expect(params['p_national_id'], isNull);
  });

  test('كل قيم السيارة والسجل والرقم القومي تمر عبر الخريطة دون تغيير', () {
    final params = buildCompleteProviderSetupParams(
      orgType: 'company',
      workshopName: 'مؤسسة المحور',
      address: 'المنصورة',
      latitude: 31.0409,
      longitude: 31.3785,
      supportScope: 'on_site',
      workMode: null,
      specializations: const ['towing'],
      vehicleMake: 'تويوتا',
      vehicleModel: 'هايلكس',
      vehicleYear: 2022,
      vehiclePlate: 'أ ب ج 1234',
      vehicleColor: 'أبيض',
      commercialRegNo: '12345',
      nationalId: '30101011234567',
    );

    expect(params['p_org_type'], 'company');
    expect(params['p_work_mode'], isNull);
    expect(params['p_vehicle_make'], 'تويوتا');
    expect(params['p_vehicle_model'], 'هايلكس');
    expect(params['p_vehicle_year'], 2022);
    expect(params['p_vehicle_plate'], 'أ ب ج 1234');
    expect(params['p_vehicle_color'], 'أبيض');
    expect(params['p_commercial_reg_no'], '12345');
    expect(params['p_national_id'], '30101011234567');
  });
}
