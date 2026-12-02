# جولة الإطلاق — سجل التدقيق الموحّد

آخر تحديث: 2026-12-02 — الجولة شغّالة، البنود تُضاف تدريجياً.

## قاعدة الإغلاق (لا تُمس)

البند يتقفل فقط بـ3 أدلة متطبعين:
1. الإصلاح نفسه (ملف + سطر).
2. مخرجات `flutter analyze` و`flutter test` خام.
3. دليل حي: استعلام من القاعدة الحية أو خطوات جهاز موثقة.

بدون الثلاثة، الحالة تبقى **مفتوح** حتى لو الرأي العام إنه اتصلح.

## المصادر

- كود العميل: `lib/`
- قاعدة البيانات الحية: ref `trgesfzojaoirutkkfcs` (استعلامات قراءة فقط + إعداد واحد معلن).
- ملفات الميجريشن: `supabase/migrations/` (قد تسبق أو تختلف عن الحي — الاعتماد على الحي أولاً).

---

## بنود مؤكدة

### SW-01 — إنذار سعة كاذب يستهلك SMS (الاتصالات) — «تحذير 50%» — ✅ **مقفول (حي)**
- **الدليل الحي (2026-12-02):**
  - تحذيران مسجلان على `db_connections` / النطاق yellow: 06:00 (30/60 = 50%) و09:55 (32/60 = 53.3%).
  - الحالة اللحظية: 29/60 = 48.3% — يتأرجح حول حد الـ50% بدون أي حمل عملاء.
  - حجم القاعدة 129MB من 500MB = 24.6%، التخزين 0.03%، الجهد ≈ 0.
- **السبب الجذري (تأكد بالقياس):** `collect_capacity_snapshot()` كان يعدّ **كل** صفوف `pg_stat_activity` — بما فيها العمليات الخلفية غير المحسوبة أصلاً ضد `max_connections`: `walwriter`، `checkpointer`، `archiver`، `background writer`، `autovacuum launcher`، `logical replication launcher`، `pg_cron launcher`، و`pg_net worker`. إجمالي 1077 لقطة سابقة: متوسط 15.1 اتصالاً وأقصى 33 — ~8–10 منها عمليات خلفية دائمة.
- **الإصلاح الجذري المنفَّذ:** [20261202113126_capacity_count_client_connections_only.sql](file:///D:/projects/mahwar/supabase/migrations/20261202113126_capacity_count_client_connections_only.sql) — `db_connections` يُعدّ الآن `backend_type = 'client backend'` فقط (PostgREST/storage/realtime/الأدوات = ما يُحسب فعلاً ضد السقف). مطبّق حياً كـ`20261202113126`.
- **دليل ما بعد الإصلاح (استعلام حي):** لقطة جديدة = 5 و7 و12 اتصالاً بدل 11–33؛ `capacity_layers_now()`: `db_connections` = 12/60 = **20%** (green)، أعلى طبقة الآن هي `db_size_bytes` 24.67% — أي لا إنذار.
- **ما زال مؤجلاً:** مواصفة إنذار لكل طبقة على حدة + مراجعة معنى `realtime_connections` (يقيس subscriptions) — تحسينات لا أعطال. و`runtime_config.capacity_alert.min_band = 'red'` يبقى كحواجز احتياطية.

### SW-02 — قسم السائق يوعد بطلبات لا وجود لها — ✅ **منفَّذ بالخيار الأصغر (نص فقط)، ينتظر جولة الجهاز**
- **الدليل:** لا توجد أي شاشة أوردرات للسائق في `lib/features/orders|request_tracking|provider_home|org_dashboard`. دوال السائق في الحي 3 فقط: `get_my_driver_home`, `driver_unit_heartbeat`, `remove_unit_driver`.
- **الوعد النصي:** [driver_org_card.dart:154](file:///D:/projects/mahwar/lib/features/driver_home/widgets/driver_org_card.dart#L154) — «الطلبات تظهر لكل سواق المؤسسة» بلا شاشة وراءها.
- **القرار (ق-1):** الخيار الأصغر — قسم السائق يبقى «عضوية + حالة استعداد» فقط، وبناء دورة طلبات كاملة للسائق مشروع منفصل مؤجل. صحّحنا النص: الشارتان تصفان **إعداد التوزيع المعلن من المؤسسة** بأسلوب محايد بدل وعد بصرية طلبات: «توزيع الطلبات: يدوي من المؤسسة» / «توزيع الطلبات: عام لكل سواقين المؤسسة» (ar/en ARB + النصوص الاحتياطية).

### SW-03 — رسالة خطأ كاذبة عند تكرار الرقم القومي في «تعديل البيانات» — ✅ **منفَّذ، ينتظر جولة الجهاز**
- **الدليل:** [personal_info_form.dart:147](file:///D:/projects/mahwar/lib/features/profile/widgets/personal_info_form.dart#L147) يحوّل أي `23505` إلى «رقم الهاتف مسجل بالفعل»، بينما الحفظ يكتب `full_name` و`national_id` فقط ولا يمسّ الهاتف. الحي فيه `profiles_national_id_key UNIQUE (national_id)` — فالتكرار الحقيقي الممكن هو الرقم القومي.
- **التأثير:** المستخدم يظن أن هاتفه مسجل لدى غيره فيستسلم؛ السبب الفعلي رقم قومي مكرر.
- **الإصلاح:** [personal_info_form.dart:150](file:///D:/projects/mahwar/lib/features/profile/widgets/personal_info_form.dart#L150) — التمييز: فحص `e.code == '23505'` + `detail/constraint` على `national_id` يعرض «الرقم القومي مسجّل بالفعل»، وأي خطأ آخر يعرض «تعذر حفظ البيانات، حاول مرة أخرى» بدل رسالة الهاتف المضللة.

### SW-04 — المزود/السائق يستطيع محو رقمه القومي بعد التسجيل — ✅ **منفَّذ (عميل + قاعدة)، ينتظر جولة الجهاز**
- **الدليل:** الرقم القومي إجباري عند تسجيل المزود/السائق ([provider_personal_section.dart:109](file:///D:/projects/mahwar/lib/features/auth/widgets/provider_signup/provider_personal_section.dart#L109))، لكن نفس فورم البروفايل المشترك يكتب `NULL` إذا فُرّغ ([personal_info_form.dart:108](file:///D:/projects/mahwar/lib/features/profile/widgets/personal_info_form.dart#L108)) ونصبه يقول «اختياري» لكل الأدوار. الحي: سياسة `Users can update own profile` + صلاحية UPDATE على `national_id` + لا trigger حارس على العمود (الحراسة الموجودة على `role` و`phone_number` فقط).
- **النتيجة:** كسر الثابت الذي فرضه التسجيل على مستوى KYC/توثيق المزود.
- **الإصلاح المزدوج:**
  - عميل: [personal_info_form.dart:212](file:///D:/projects/mahwar/lib/features/profile/widgets/personal_info_form.dart#L212) — الرقم **إجباري** لمزود/سائق (label بلا «اختياري»، validator يرفض الفراغ، helper يشرح السبب)، ويبقى اختيارياً للمالك/الزائر.
  - خادم (حارس حقيقي لا يمكن تجاوزه): `guard_provider_national_id` في [20261202112329_lock_profiles_trust_columns_and_national_id.sql](file:///D:/projects/mahwar/supabase/migrations/20261202112329_lock_profiles_trust_columns_and_national_id.sql) — BEFORE UPDATE OF national_id يرفع `NATIONAL_ID_REQUIRED` لو حاول مزود/سائق تفريغه، مع استثناء `service_role` و`mahwar.allow_national_id_clear` (لمسار إداري موثق فقط).

### SW-05 — أعمدة ثقة يكتبها المستخدم لنفسه (تصعيد ذاتي) — ✅ **مقفول (حي)**
- **الدليل الحي:** `has_column_privilege('authenticated', …, 'UPDATE')` = true لـ**كل** أعمدة `profiles`، وسياسة التحديث الذاتي قائمة. الـtriggers الموجودة تحمي `role` (immutable) و`phone_number` (OTP) فقط. غير المحمي:
  - `phone_verified_at` — تعتمد عليها `public_provider_map` (ظهور المزود على موقع mahwar.app العام).
  - `frozen_at` / `frozen_reason_*` — تعتمد عليها `orders_frozen_guard`, `is_provider_eligible_for_order`, `get_map_providers`, `create_join_request`, `reactivate_account`.
  - `provider_setup_required`، `session_revoked_at`، `phone_verified_at`.
- **الاستغلال:** أي مستخدم مسجّل يقدر `PATCH /rest/v1/profiles?id=eq.<uid>` ويضع `phone_verified_at=now()` أو `frozen_at=null` وينكسر التحقق/التجميد بدون OTP.
- **الإصلاح المنفَّذ (حقيقي على الحي):** [20261202112329_lock_profiles_trust_columns_and_national_id.sql](file:///D:/projects/mahwar/supabase/migrations/20261202112329_lock_profiles_trust_columns_and_national_id.sql) — سحب UPDATE الجدول من `anon` و`authenticated` ومنح **أعمدة فقط**: `full_name, national_id, avatar_id, language`.
- **دليل ما بعد الإصلاح (استعلام حي `has_column_privilege`):** authenticated = true لأعمدة الحفظ الأربعة فقط؛ false لـ`phone_verified_at`, `frozen_at`, `frozen_reason_code`, `frozen_reason_text`, `session_revoked_at`, `provider_setup_required`؛ anon = false للجميع. تم التأكد أن **كل** كتابات العميل/اللوحة/Edge للتحديث الجزئي تستخدم الأعمدة الأربعة حصراً (grep `from('profiles')`) — صفر كسر متوقع.

### SW-06 — أكواد أخطاء تصل للعميل بلا رسالة عربية (تظهر «حدث خطأ») — ✅ **منفَّذ، ينتظر جولة الجهاز**
فحص آلي: 193 كوداً في الحي، كلها متطابقة مع معالجات العميل **عدا** ما يولّده ما ينادِيه التطبيق فعلاً:
- `NO_PROVIDER` — `request_sos`, `owner_confirm_order_completion` (يجب: «لا يوجد مزود متاح الآن…»).
- `INVALID_REPORT_CATEGORY`, `INVALID_REPORT_REASON`, `REPORT_BODY_TOO_LONG`, `NO_COUNTERPARTY` — تقارير/شكاوى/إتمام ثنائي.
- `GPP_TOO_MANY_IDS` (`get_public_profiles`), `INVALID_ACCURACY` (heartbeats/تحديث موقع), `INVALID_BODY` (تذكرة دعم), `INVALID_NATIONAL_ID` (`is_national_id_available`), `ORDER_NOT_ACTIVE`, `ORDER_NOT_FOUND_OR_NOT_OWNER`, `PROVIDER_NOT_FOUND`, `USER_NOT_FOUND`.
- **الإصلاح:** [rpc_error_translator.dart:145-158](file:///D:/projects/mahwar/lib/core/errors/rpc_error_translator.dart#L145) — الأكواد الـ13 أُضيفت إلى `_knownCodes` + حالات `switch` (سطور 491–528) + 12 مفتاح `rpcError*` في ARB (ar/en)؛ `INVALID_NATIONAL_ID` → `nationalIdInvalid`، `NATIONAL_ID_REQUIRED` → `signupMissingNationalId`. `flutter gen-l10n` شُغّل والمولَّد محدَّث.

### SW-07 — QR السائق قد يُرمّز معرّف المؤسسة — ✅ **منفَّذ، ينتظر جولة الجهاز**
- **الدليل:** [driver_home_screen.dart:339](file:///D:/projects/mahwar/lib/features/driver_home/driver_home_screen.dart#L339): `driverId = _driverId ?? data.org!.id` — لو غاب معرّف المستخدم لأي سبب، هوية QR تصبح هوية المؤسسة.
- **الفحص:** الحمولة `MAHWAR-DRIVER:<id>` نصية فقط ([driver_identity_qr.dart:12](file:///D:/projects/mahwar/lib/features/driver_home/widgets/driver_identity_qr.dart#L12)) — لا رابط عميق ولا مسار يُفتح، فالسقوط ليس ثغرة أمنية لكنه **تسمية هوية خاطئة**.
- **الإصلاح:** أُلغي السقوط نهائياً؛ `driverId` صار `String?` والمعرّف يأتي من `auth.currentUser!.id` فقط، وبطاقة QR تظهر فقط عند وجوده ([driver_org_card.dart:230](file:///D:/projects/mahwar/lib/features/driver_home/widgets/driver_org_card.dart#L230)، [driver_home_screen.dart:339](file:///D:/projects/mahwar/lib/features/driver_home/driver_home_screen.dart#L339)).

---

## بنود من الجولة الحقيقية (المستخدم الفعلي — 2026-12-02)

رحلة كاملة منفَّذة على جهاز أندرويد بحساب مالك حقيقي ضد مزود حقيقي:
`تسجيل دخول + OTP حقيقي ← طلب إطارات ← اختيار مزوّد ← عرض سعر 900 ← موافقة مكتوبة ← تأكيد ← إتمام ثنائي ← تقييم 5 نجوم`.

### SW-08 — السعر يظهر «900 EGP» في واجهة عربية (بينما السجل يعرض «900 ج.م») — ✅ **منفَّذ، ينتظر جولة الجهاز**
- **الدليل:** [provider_offer_card.dart:218](file:///D:/projects/mahwar/lib/features/request_tracking/widgets/provider_offer_card.dart#L218) يطبع `'${price.toStringAsFixed(0)} $currency'` بـ`currency` الخام القادم من القاعدة («EGP»)، ولا يمرّر على `l10n.egp`. المقارنة: [provider_order_details_screen.dart:334](file:///D:/projects/mahwar/lib/features/orders/provider_order_details_screen.dart#L334) يعمل التعيين الصحيح. نفس البطاقة تظهر في التتبع وبطاقة السعر المتفق عليه، بينما سجل الطلبات يعرض «ج.م» — تناقض داخلي في نفس التطبيق.
- **الإصلاح:** [provider_offer_card.dart:67](file:///D:/projects/mahwar/lib/features/request_tracking/widgets/provider_offer_card.dart#L67) — `currencyLabel = currency == 'EGP' ? (l10n?.egp ?? 'ج.م') : currency` ثم السعر بسطر 222.

### SW-09 — زر الحفظ في «الملف الشخصي» مكتوب عليه «تم الحفظ بنجاح» قبل أي حفظ — ✅ **منفَّذ، ينتظر جولة الجهاز**
- **الدليل:** [personal_info_form.dart:320](file:///D:/projects/mahwar/lib/features/profile/widgets/personal_info_form.dart#L320) يستخدم مفتاح `savedSuccessfully` كـ**نص الزر** (مفتاح رسالة النجاح)، والنتيجة: الزر يقول «تم الحفظ بنجاح» / «Saved successfully» من أول فتح — يوهم المستخدم أن الحفظ حدث.
- **الإصلاح:** [personal_info_form.dart:340](file:///D:/projects/mahwar/lib/features/profile/widgets/personal_info_form.dart#L340) — الزر يعرض `saveChanges` («حفظ التعديلات»)، و`savedSuccessfully` بقي للتوست بعد نجاح فعلي.

### SW-10 — «الخطوة 1 من 2» فوق صفحة فيها 3 أقسام مرقّمة — ✅ **منفَّذ، ينتظر جولة الجهاز**
- **الدليل:** [service_request_screen.dart:1011](file:///D:/projects/mahwar/lib/features/service_request/service_request_screen.dart#L1011) نص ثابت `createOrderStepLabel` = «الخطوة 1 من 2»، بينما الصفحة نفسها فيها شارات مرقّمة 1 (الموقع) و2 (السيارة) و3 (وصف العطل — إجباري). المستخدم يظن أن هناك خطوة ناقصة أو أن الوصف خارج الحسبة.
- **الإصلاح:** رأس الصفحة صار `createOrderPageLabel` («طلب جديد» / «New request») بدل عدّاد خطوات مضلل؛ مفتاح جديد في ar/en + gen-l10n.

### SW-11 — دقّتان للوصول على نفس الشاشة (120 مقابل 240) + علامة `~` تنقلب في RTL — ✅ **منفَّذ، ينتظر جولة الجهاز**
- **الدليل:** شاشة التتبع تعرض «120 دقيقة» (ETA المزوّد من العرض `eta_minutes`)، وبطاقة المسافة الحيّة في الرئيسية والتتبع تعرض «~240 دقيقة» محسوبة من المسافة: [provider_live_eta_card.dart:243-248](file:///D:/projects/mahwar/lib/features/request_tracking/widgets/provider_live_eta_card.dart#L243) (`(distance/speed/60).ceil().clamp(0, 240)`)، والنص `'~$minutes …'` في [provider_live_eta_card.dart:553](file:///D:/projects/mahwar/lib/features/request_tracking/widgets/provider_live_eta_card.dart#L553) — الـ`~` محايد في سياق RTL فيظهر ملتصقاً/منقلباً كأنه «240-».
- **الأثر:** رقمان متضاربان لنفس الطلب، وسقف 240 يخفي المسافات الحقيقية الطويلة. (في الاختبار على محاكي خارج مصر ظهر 11955 كم — بيئة الاختبار، لكن السقف والازدواج حقيقيان.)
- **الإصلاح:** حُذف حساب ETA من السرعة اللحظية نهائياً (أرقام السرعة كانت مضطربة وتناقض وعد المزوّد). البطاقة تعرض **وعد المزوّد فقط** من `order.etaMinutes` عبر معامل جديد [provider_live_eta_card.dart:46](file:///D:/projects/mahwar/lib/features/request_tracking/widgets/provider_live_eta_card.dart#L46) مع `_etaLabel` بسطر 521 (بلا `~`، شرطة «—» عند الغياب)، والصف المختصر يظهر فقط عند وجود قيمة (سطر 276). المُمَرِّران محدّثان في شاشة التتبع وبطاقة الطلب النشط بالرئيسية.

### SW-12 — نافذة «Alarms & reminders» (إنجليزية، نظامية) تقطع لحظة تأكيد الطلب — ✅ **منفَّذ، ينتظر جولة الجهاز**
- **الدليل:** لحظة «قبول السعر → نعم، أقبل العرض» فتح التطبيق صفحة صلاحية المنبهات الدقيقة في الإعدادات الإنجليزية بالكامل (Mahwar 1.0.4). لا شرح عربي قبلها، ولا تعود تلقائياً للطلب — التطبيق بقي خلف الإعدادات وهدف المستخدم (متابعة الطلب) انقطع.
- **الإصلاح:**  
  - `_scheduleMode()` لم يعد يفتح الإعدادات تلقائياً وسط العملية؛ يستخدم `inexactAllowWhileIdle` عند غياب الصلاحية ([order_alarm_service.dart:525](file:///D:/projects/mahwar/lib/core/services/order_alarm_service.dart#L525)).  
  - كشف/طلب صريحان `canScheduleExactAlarms()` / `requestExactAlarmsPermission()` ([order_alarm_service.dart:544](file:///D:/projects/mahwar/lib/core/services/order_alarm_service.dart#L544)).  
  - حوار عربي هادئ «خلي التنبيه يوصلك في ميعاده» قبل فتح الإعدادات، يظهر **مرة واحدة** وبعد نهاية جولة الرئيسية فقط، لا وسط تأكيد طلب: [exact_alarm_permission_prompt.dart](file:///D:/projects/mahwar/lib/core/widgets/exact_alarm_permission_prompt.dart) + نداء من [owner_home_screen.dart:185](file:///D:/projects/mahwar/lib/features/owner_home/owner_home_screen.dart#L185) و[:257](file:///D:/projects/mahwar/lib/features/owner_home/owner_home_screen.dart#L257) و**كذلك الرئيسية الخاصة بالمزوّد** (منبه الطلب الجديد): [provider_home_screen.dart](file:///D:/projects/mahwar/lib/features/provider_home/provider_home_screen.dart#L646).

### SW-13 — «الخطوة 2 من 2» بقي فوق شاشة اختيار المزود بعد تحويل الأولى إلى «طلب جديد» — ✅ **منفَّذ**
- **الدليل:** [nearby_providers_screen.dart:441](file:///D:/projects/mahwar/lib/features/provider_selection/nearby_providers_screen.dart#L441) ما زال يعرض `chooseProviderStepLabel` («الخطوة 2 من 2») بعد أن صارت شاشة الطلب تعرض «طلب جديد» — خطوة 2 بلا خطوة 1.
- **الإصلاح:** مفتاح جديد `chooseProviderPageLabel` («اختيار المزود» / «Choose a provider») + gen-l10n؛ الرأس صار عنواناً وصفياً بدل عدّاد.

### SW-14 — «الاسم رباعي» ناقصة الصفة — ✅ **منفَّذ**
- **الدليل:** `fullName` و`signupFullNameLabel` و`*FullNameRequired` و`driverSignupNameLabel` تقول «الاسم رباعي (إجباري)» — الصواب «الاسم الرباعي».
- **الإصلاح:** صُححت القيم الخمس في `app_ar.arb` + النصوص الاحتياطية في [owner_signup_form_widget.dart:142](file:///D:/projects/mahwar/lib/features/auth/widgets/owner_signup_form_widget.dart#L142) و[provider_personal_section.dart:43](file:///D:/projects/mahwar/lib/features/auth/widgets/provider_signup/provider_personal_section.dart#L43) ثم gen-l10n.

### SW-15 — (فحص، لا عطل) تدفق OTP — سليم
- إعادة الإرسال بعدّاد موجودة، الرمز الخاطئ يمر بـ`mapOtpError` ويُفرّغ الحقل، حارس «نفس الرقم» محلي قبل أي RPC، رسائل إرسال الاستعادة/الدخول محايدة (مكافحة تعداد)، والحقول مفروضة LTR — لا تغيير مطلوب.

### SW-16 — نصوص SOS ما زالت حصرية للونش بعد توسّعها لكل خدمات الطوارئ — ✅ **منفَّذ (العميل) — Edge ينتظر إعادة نشر**
- **الدليل:** بعد توسيع نداء النجدة لكل الخدمات (20261130114500)، بقيت نصوص تقول «مزوّد ونش»: `sosTrackingSearchingTitle` («جارٍ البحث عن مزوّد ونش»)، `sosTrackingSentTitle`، `sosTrackingProviderLabel`، `sosProviderFallbackName` («مزوّد الونش»)، فقرة الموافقة [sos_screen.dart:609](file:///D:/projects/mahwar/lib/features/sos/sos_screen.dart#L609)، ورسالة `sos_failed` في Edge («جرّب أرقام الأوناش المقترحة»). طالب بطارية/ميكانيكي يرى كلام ونش.
- **الإصلاح:** تعميم للمزوّد/النجدة: «مزوّد نجدة»، «مزوّد النجدة»، «الأرقام المقترحة» في ar/en ARB + النصوص الاحتياطية الثلاثة ملفات (`sos_tracking_panel`, `sos_fallback_list`, `sos_provider_card`) + [notification_text.ts:394](file:///D:/projects/mahwar/supabase/functions/send-push-notification/notification_text.ts#L394). **إعادة نشر `send-push-notification` مطلوبة لتفعيل تعديل Edge** (كانت معلّقة أصلاً).

### ملاحظات جولة (بحاجة قرار/فحص لاحق، ليست مؤكدة كأعطال)
- **متاح الآن + آخر ظهور منذ ساعة:** «متاح الآن» تأتي من الجدول/الإتاحة المعلنة (`flip_provider_availability_at_boundaries`) بينما «آخر ظهور» من `updated_at` — مقصودة تقنياً لكنها مربكة في شاشة الاختيار. (تعديل عرض بصري — بيد المالك)
- **عنوان عشوائي:** كارت المزوّد يعرض Plus Code «VG4G+QQ3, Barqin» وعنوان الرئيسية يقتطع نصاً لاتينياً بـ«…» في أوله (bidi). يحتاج مراجعة عرض العنوان. (بصري — بيد المالك)
- **الأرقام مختلطة:** «٢ ديسمبر» بالعربية الهندية بينما «11:24 ص» بأرقام غربية في نفس السطر. (ق-6 — قرار: أرقام غربية في كل الواجهة؛ التنفيذ مؤجل لدفعة العرض البصرية التي يملكها المالك)

---

## أدلة المخرجات الخام (جولة الإصلاح — 2026-12-02)

```
$ flutter analyze
No issues found! (ran in 92.1s)
(بعد إصلاحات SW-07 وSW-13/14) No issues found! (ran in 128.6s)
(بعد SOS النجدة العامة + تنبيه المنبه الدقيق في رئيسية المزوّد) No issues found! (ran in 9.8s)
(بعد SW-02 شرائح التوزيع) No issues found! (ran in 13.1s)
(بعد إعادة تصميم منبّه الطلب) No issues found! (ran in 9.4s)

$ flutter test
02:34 +876: All tests passed!
(إعادة تشغيل شاملة بعد SOS + المنبه الدقيق) 01:15 +876: All tests passed!
(بعد SW-02) 01:24 +876: All tests passed!
(بعد إعادة تصميم منبّه الطلب، +6 اختبارات: إقرار الخلفية وتطابق معرّفات المنبّه) 00:58 +884: All tests passed!

$ cd admin-dashboard && npm run build
✓ built in 3.20s

$ node tools/check_migrations.mjs
live 189 · local 206 · accepted drift 18
OK no new drift
```

- تحقق حي SW-05: `has_column_privilege('authenticated','public.profiles',<col>,'UPDATE')` = true فقط لـ`full_name, national_id, avatar_id, language`؛ false لـ`phone_verified_at, frozen_at, frozen_reason_code, frozen_reason_text, session_revoked_at, provider_setup_required`؛ anon = false للجميع؛ **service_role = table UPDATE true** (الـEdge لم يتأثر).
- تحقق حي SW-01: `capacity_snapshots` بعد الإصلاح db_connections = 5/7/12 من 60؛ `capacity_layers_now()` أعلى طبقة `db_size_bytes` 24.67٪ و`db_connections` 20٪ (green).
- ميجريشنات مطبقة حياً هذا اليوم: `20261202112329` (SW-05 + SW-04 خادم)، `20261202113126` (SW-01).

## فحوصات ناجحة (سلبية — لا مشكلة فيها)

| الفحص | النتيجة |
|---|---|
| كل دوال RPC التي يناديها العميل (83) موجودة في الحي | 0 ناقصة |
| كل المعاملات الإجبارية في الدوال تُرسل فعلاً من الكود | 0 ناقص |
| تغيير `role` من العميل | محمي بـtrigger `guard_role_immutable` |
| تغيير `phone_number` من العميل | محمي بـ`guard_profile_phone_requires_verified` (OTP) |
| تحقق الرقم القومي (عميل + خادم) | متطابقان ومنفذان (`is_valid_egyptian_national_id` + constraints) |
| المتطلبات: القاعدة، قيد النطاق الجغرافي | مطبقة سابقاً (20261201153052) |
| توازي مفاتيح الترجمة ar/en | 1781/1781 — لا فرق |
| مفاتيح `l10n?.xxx` المستخدمة في الكود وموجودة في ARB | سليم (localeName getter مولّد وليس مفتاح ARB) |
| فروع الإشعارات: edge TS ↔ عميل ↔ ARB | 41/41 فرع متطابق، 0 مفتاح ناقص |
| الإلغاء (3 مسارات) | `owner_cancel_order` / `owner_cancel_confirmed_order` / `sos_cancel` — المعامل `p_order_id` مطابق في الحي والعميل؛ أكواد الرفع (ORDER_NOT_PENDING, ORDER_NOT_CONFIRMED, PROVIDER_NOT_STALLED, NOT_SOS_ORDER, REQUEST_NOT_FOUND, NOT_AUTHENTICATED) كلها في المُترجم |
| تدفقات المؤسسة/السائق | `create_join_request(p_org_code)` / `cancel_join_request(p_request_id)` / `remove_unit_driver(p_unit_id)` — معاملات مطابقة؛ 10 أكواد (NOT_DRIVER, ACCOUNT_FROZEN, INVALID_ORG_CODE, ORG_NOT_ACCEPTING, ALREADY_IN_ORG, REQUEST_PENDING, UNIT_NOT_FOUND, CANNOT_REMOVE_OWNER, UNIT_BUSY, PHONE_NOT_VERIFIED) مغطاة |
| رابط QR العام للمزوّد | [provider_deep_link.dart](file:///D:/projects/mahwar/lib/features/provider_profile/provider_deep_link.dart) يتحقق من UUID ويرفض المعرّف الغائب/غير الصالح، عرض فقط بلا أي كتابة |
| لوحة الإدارة ↔ الحي | كل دوال `admin_*` التي تناديها اللوحة (56 دالة) موجودة في الحي — 0 ناقصة؛ `is_admin()` ما زال يحمل شرط `aal2`؛ `npm run build` نظيف |
| حسم الدور على العميل | [auth_service.dart:277](file:///D:/projects/mahwar/lib/core/auth/auth_service.dart#L277) يقرأ `profiles.role` فقط وبلا رجوع لـ`user_metadata`؛ [role_gate.dart:31](file:///D:/projects/mahwar/lib/core/auth/role_gate.dart#L31) `tryParse` تُرجع null لأي قيمة غير معروفة (0 افتراض `car_owner`) |

## قيد التنفيذ (الدفعات القادمة)

1. ✅ جولة خط المالك الذهبي — جرت فعلياً 2026-12-02 على جهاز: طلب إطارات ← عرض 900 ← إقرار مكتوب ← تأكيد ← إتمام ثنائي ← تقييم 5★ (SW-08…SW-12 خرجت منها).
2. ✅ حزمة الإصلاحات: SW-05 (حي، مقفول)، SW-01 (حي، مقفول)، SW-03/SW-04/SW-06/SW-08/SW-09/SW-10/SW-11/SW-12 (كود + analyze/test نظيف — تنتظر خطوة جهاز موثقة لإغلاق الأدلة الثلاثة).
3. جولة خط المزود (المالك ينفّذها بنفسه من جهازه) — تم الجزء الأول حياً: استقبال + تسعير + إتمام.
4. تدفق دخول/OTP — تم جزئياً: OTP حقيقي وصل (sms_send_logs#127 «sent») والدخول نجح عبر شاشة OTP.
5. تدفقات المؤسسة والسائق (انضمام/سحب/مغادرة/وحدة موقوفة) — ✅ فحص كود+حي نظيف (انظر جدول الفحوصات الناجحة)؛ خطوة جهاز اختيارية.
6. لوحة الإدارة — ✅ فحص كود+حي: 56/56 دالة `admin_*` موجودة، `is_admin()` بـ`aal2`، بناء نظيف. جولة جهاز/متصفح اختيارية.
7. جولة ثانية: SOS ✅ (SW-16 عميل)، إلغاء ✅ (3 مسارات موثقة)، OTP ✅ (SW-15)، الدعم/التذاكر ✅ (كانت سليمة)، QR الملف العام ✅ (رابط محكم)؛ تبقى خطوة جهاز.
8. جولة جهاز للإغلاق: «900 ج.م» في بطاقة العرض، زر «حفظ التعديلات»، رأس «طلب جديد»، «اختيار المزود»، ETA واحدة بلا `~`، حوار المنبهات العربي مرة واحدة (مالك+مزود)، «الاسم الرباعي»، شرائح «توزيع الطلبات» الجديدة، نصوص «مزوّد نجدة».
9. **إجراء وحيد عند المالك:** إعادة نشر Edge `send-push-notification` (كود النسخة 51 مطابق للمخزن عدا سطر sos_failed الجديد — جاهز للـdeploy) لتفعيل نص النجدة الجديد في الدفع.
10. **إعادة نشر Edge بعد تعديل المنبّه (data-only):** `send-push-notification` المعدّل يرسل `new_order`/`sos_request` كحمولة بيانات خالصة لتُبنى محلياً بنافذة كاملة الشاشة — **التطبيق والحافة يشحنان معاً** (نشر الحافة وحدها يُبقي الطلب صامتاً في الإصدارات القديمة). بانتظار GO.
11. **GO خادمي (SW-17):** تنفيذ SQL تحصين `register_device_token` + تنظيف التوكنات المشتركة (ملحق SW-17) من SQL Editor، ثم تسجيله كميجريشن باسم النسخة الحقيقية + صف في `migrations_live.json`. بانتظار GO ووصول Supabase (MCP حالياً Unauthorized).

## قرارات مطلوبة من المالك

- **ق-1:** ✅ حُسم — SW-02: الخيار الأصغر (نص فقط)؛ قسم السائق عضوية + استعداد، ولا وعد بصرية طلبات. دورة طلبات السائق مشروع منفصل مؤجل.
- **ق-2:** ✅ حُسم بالتفويض العام — SW-05 مطبّق حياً (20261202112329).
- **ق-3:** ✅ حُسم بالتفويض العام — قياس الاتصالات صار client backend فقط (20261202113126)؛ عتبات لكل طبقة مؤجلة كتحسين.
- **ق-4:** ✅ حُسم بالتفويض العام — SW-08/09/10/11 منفّذة، analyze/test نظيفان.
- **ق-5:** ✅ حُسم — SW-07 أُصلح: لا سقوط إلى معرّف المؤسسة في QR الهوية.
- **ق-6 (جديد):** أرقام مختلطة في نفس السطر — التواريخ تُنسَّق عبر `MaterialLocalizations` (أرقام هندية: «٢ ديسمبر») بينما الأوقات في الكود بأرقام غربية («11:24 ص»). **توصية:** اعتماد الأرقام الغربية في كل الواجهة عدا اللوحات (الأسعار/الهواتف/العدّادات كلها غربية بالفعل) — يحتاج اعتمادك قبل التنفيذ لأنه يمسّ نصوص نظامية/تواريخ كثيرة.

## جولة عكس الأدوار الحية — 2026-12-02

**البروتوكول:** الوكيل = المزود «الوكيل» (01050373197) على الإيميليتور؛ المالك = العميل (01554775966) من جهازه.

**الخط الزمني (UTC، موثق بالقاعدة الحية):**

| الوقت | الحدث | الدليل |
|---|---|---|
| 14:32:40 | طلب إطارات `dceded3c` | orders.status |
| 14:38:01 | إلغاء تلقائي بعد مهلة 5 دقائق | status=cancelled, auto_cancel=true |
| 14:44:08 | طلب إطارات جديد `edf53e59` | new_order notification للمزود |
| 14:45:04 | عرض المزود 900 ج.م / 20 دقيقة | provider_set_price → priced |
| 14:48:51–54 | إقرار العميل المكتوب + قبوله | owner_offer_consent_at + confirmed |
| 14:56:30 | طلب المزود تأكيد الإغلاق | completion_requested_at |
| 14:57:18 | العميل أكّد الإغلاق → مكتمل | status=completed + order_completed notification |

**ما مرّ بنجاح على الجهاز:** كارت الطلب الجديد (طلب جديد / منذ 1 دقيقة / 900 ج.م بعد التسعير)؛ شاشة عرض السعر بكل حقولها وتنبيه انقطاع الموقع؛ شريط المراحل؛ كشف رقم العميل **فقط بعد التأكيد** (Stage B سليم: 01554775966 + زر اتصال ظهرا في كارت المزوّد بعد قبول العرض)؛ «آخر الأحداث» بلا حدث «مشاهدة» للمزود؛ تحديث لحظي (اختفاء الكارت بعد الإكتمال)؛ إشعارات «تم تأكيد الطلب» و«تم إتمام الطلب» وصلت للمزود (DB + شاشة)؛ الملف الشخصي «الاسم الرباعي» + «حفظ التعديلات» ظاهران صح (يعزّز إغلاق SW-03/09 بخطوة جهاز)؛ ملف المزود كامل (ورقتي/ساعات العمل/QR/تغيير كلمة المرور).

**المشكلات المرصودة:**

| # | الشدة | الوصف | الدليل |
|---|---|---|---|
| R-1 | عالية — نصف مُصلح (عميل) | **الإلغاء لا يصل للمزود**: لطلب `dceded3c` لم يُنشأ أي إشعار إلغاء (new_order فقط)، وشاشة عرض السعر ظلت مفتوحة وقابلة للإدخال بعد الإلغاء. ✅ الشاشة الآن تخرج تلقائياً عبر Realtime عند مغادرة الطلب حالة pending (وتحرس حالة التحميل المتأخر) — `provider_offer_price_screen.dart`. ⏳ إشعار الخادم للمزوّد عند الإلغاء التلقائي (`expire_overdue_orders` ينبّه المالك فقط) يحتاج تطبيق SQL — بانتظار موافقة | notifications للمزود + لقطات 47–55 |
| R-2 | متوسطة | شاشة «تتبع الطلب» الموحّدة تعرض **للمزود** نص العميل «المزوّد في طريقه إليك الآن» وأزرار «قبول السعر/رفض» معطّلة | [screenshot 62] |
| R-3 | متوسطة — ✅ أُصلحت | أيقونة **$** بجانب «ج.م» في خانة السعر (تعارض عملة) → `Icons.payments_rounded` | [44/45/46] + `provider_offer_price_screen.dart:799` |
| R-4 | متوسطة | تكرار عنوان الموقع: «برقين، مركز السنبلوين» مرتين + Plus Code + رمز بريدي في سطر واحد | [43/44/60] |
| R-5 | منخفضة — ✅ أُصلحت | «الاسناد» بدون همزة في شريط المراحل → «الإسناد» | [56/57] + `app_ar.arb:700`، `order_progress_stepper.dart:141`، `provider_home_widgets_test.dart:22` |
| R-6 | متوسطة — ✅ أُصلحت | سجل الطلبات: شرائح الحالة مقصوصة بنقط + «ملغي» + «من المذود» → عرض الشريحة 150px + «ملغى» + «المزود» | [58] + `order_history_card.dart:114`، `app_ar.arb:172/174`، `order.dart:193` |
| R-7 | معروفة (ق-6) | خلط أرقام: «٢ ديسمبر» شرقية ↔ «4:44 م»/«5.0»/«1 تقييم» غربية | [58/62/72] |
| R-8 | ❌ ليست عيباً | بانر الإغلاق: «لو مارّش بعد ساعة» — تقريب 2× أثبت أن النص «ما ردّش» سليم | [66] + `zoom_banner.png` |
| R-9 | ❌ ليست عيباً | «مهلة رد المزوّد — سيتلغى الطلب…» — تقريب 2× أثبت أن النص «سيُلغى» سليم | [43] + `zoom_timer2.png` |
| R-10 | منخفضة | «≈ 0 م» عند نفس الموقع / «≈ 10 م» في الاختيار — وحدة «م» ملتبسة (متر/دقيقة) | [12/43/62] |
| R-11 | بيئة | أول فتح من بطاقة «مقدم الخدمة» أظهر شاشة دخول بشارة «مالك السيارة» ثم ظهرت الصح بعد إعادة المحاولة — إعادة إنتاج قبل تصنيفه عيباً | [21/26] |
| R-12 | بيئة | ترويسة هوم المزوّد تعرض عنوان GPS بالإنجليزية (إيميليتور)؛ راجع لغة reverse geocoding | [56] |
| R-13 | منخفضة | إشعار: عنوان «طلب جديد» + نص «لديك طلب جديد: …» (تكرار «جديد») | [55/72] |
| R-14 | منخفضة — ✅ أُصلحت | إملاء ARB: «أقرب المذودين المتاحين» و«قيد الإرسال للمذود» → «المزوّدين/للمزوّد» | `app_ar.arb:167/169` |
| R-15 | متوسطة — ✅ أُصلحت | زر «تمّت بشكل مرضي» (إغلاق الطلب) كان مقصوراً على شاشة تتبع الطلب — لا يظهر على بطاقة الرئيسية. أُضيفت أزرار «تمّت بشكل مرضي / عندي مشكلة» على بطاقة الطلب النشط في الرئيسية | `active_order_widget.dart`، `owner_home_screen.dart` |
| R-16 | متوسطة — ✅ أُصلحت | الإغلاق نهائي على الخادم بلا أي تأكيد — نقرة عرضية على الزر تُقفل الطلب. أُضيف حوار تأكيد قبل الـRPC في الرئيسية وشاشة التتبع | `owner_home_screen.dart`، `request_tracking_screen.dart`، ARB `completionConfirmTitle/Body/Label` |

**دليل إصلاحات الجولة:** `flutter analyze` → «No issues found! (ran in 63.6s)»؛ `flutter test` → «+878: All tests passed!»؛ `flutter gen-l10n` أُعيد توليده وأُرفق مع التغيير.

**ملاحظة غير محسومة:** صوت/نافذة المنبه عند وصول الطلب لم يُتحقق منه عبر الإيميليتور (بيئة ADB) — يحتاج جهازاً حقيقياً.

## R-17 — إعادة تصميم منبّه الطلب الجديد (نافذة كاملة الشاشة + صوت حقيقي) — 🟡 **كود جاهز، ينتظر جهازاً + GO نشر الحافة**

**المطلب (المالك):** عند وصول طلب يُفتح على شاشة المزوّد منبّه كامل الشاشة بصوت حقيقي في أي وقت ومهما كانت حالة الهاتف — مثل منبّه حقيقي، لا إشعار صامت ولا صوت فقط عند فتح التطبيق. النافذة بنمط «مكالمة واردة» بزر واحد «تفاصيل الطلب»، والصوت يستمر حتى يُفتح ذلك الزر. مع شرح مسبق للمزوّد بأهمية المنبّه (مصلحته: أول من يرد يأخذ الطلب) بلا أسلوب توسل. تغطية من أندرويد 7 لأحدث إصدار، وتدهور رشيق: أي عطل صغير لا يوقف الاستلام.

**البنية:**
- `send-push-notification` صار يرسل `new_order`/`sos_request` **data-only** ([index.ts](file:///D:/projects/mahwar/supabase/functions/send-push-notification/index.ts)) — رسالة notification الخام يُعرضها النظام وحده ولا تقبل full-screen intent. الإشعارات العادية لم تتغير.
- معالج الخلفية يبني الإشعار بنفسه: [push_background_handler.dart](file:///D:/projects/mahwar/lib/core/services/push_background_handler.dart) — قناة v3 بصوت `mahwar_alarm` واهتزاز، `fullScreenIntent: true`، فئة alarm، ووسم `incoming:`/`sos:`. مسجّل في [main.dart](file:///D:/projects/mahwar/lib/main.dart) عبر `onBackgroundMessage`.
- شاشة الواردة: [request_incoming_screen.dart](file:///D:/projects/mahwar/lib/features/request_incoming/request_incoming_screen.dart) على المسار `/request/incoming` ([app_router.dart](file:///D:/projects/mahwar/lib/core/router/app_router.dart)) — زر وحيد «تفاصيل الطلب» → `pushReplacement` لشاشة العرض. أي إغلاق للطلب من الخادم (إلغاء/العميل) يُخرجها تلقائياً عبر Realtime لرئيسية المزوّد مع رسالة.
- الواجهة: [order_alarm_service.dart](file:///D:/projects/mahwar/lib/core/services/order_alarm_service.dart) — إشعار v3 بنافذة FSI، `ensureIncomingRinging`, `openIncomingWindow`, `handleInitialLaunch` (فتح بارد من الإشعار) مع إعادة محاولة التوجيه حتى يُحلّ الـsplash، وطلب صلاحية `USE_FULL_SCREEN_INTENT` (أندرويد 14+)؛ والقناة مكررة في [MahwarApplication.kt](file:///D:/projects/mahwar/android/app/src/main/kotlin/app/mahwar/MahwarApplication.kt) و[AndroidManifest.xml](file:///D:/projects/mahwar/android/app/src/main/AndroidManifest.xml).
- جسر الإقرار بين الـisolates: [order_alarm_ack.dart](file:///D:/projects/mahwar/lib/core/services/order_alarm_ack.dart) — «التفاصيل مفتوحة» بوقت يتجدد كل ٤٥ث (صلاحية ٩٠ث)، فلا يرنّ فوق فورم التسعير، ولو أُغلق التطبيق عاد مع أول دفع تالٍ (الطلب ما زال منتظراً). وحارس حساب: الجهاز يرنّ فقط لتوكن آخر مستخدم سجّل عليه.
- explain-first: [incoming_alarm_intro.dart](file:///D:/projects/mahwar/lib/core/widgets/incoming_alarm_intro.dart) مرة واحدة لكل تثبيت بعد جولة المزوّد — تشرح الأهمية بلغة مصرية غير متوسلة وتطلب صلاحية المنبّه.

**التدهور الرشيق:** رُفض FSI → إشعار عالي الأهمية بصوت واهتزاز يحل مكان النافذة؛ التفاصيل مفتوحة → لا إعادة رنين؛ الطلب لم يعد pending → خروج بالرسالة؛ فشل المعالج → يُبتلع، والخادم يعيد الدفع كل دقيقة.

**التغطية:** أندرويد 7–12: FSI مسموح تلقائياً (إشعار head-up). 13+: صلاحية `POST_NOTIFICATIONS` (مطلوبة أصلاً). 14+: `USE_FULL_SCREEN_INTENT` تُطلب من شرح المنبّه، وإن رُفضت يبقى الصوت والاهتزاز. iOS: لا يوجد FSI نظامي ولا استحقاق critical alerts — أفضل جهد عبر alert+sound مع `interruptionLevel: timeSensitive` (قيد موثّق، ليس عيباً).

**الأدلة (٢ من ٣):**
1. التغيير: الملفات أعلاه.
2. `flutter analyze` → «No issues found! (ran in 9.4s)»؛ `flutter test` → «00:58 +884: All tests passed!» (منها [order_alarm_ack_test.dart](file:///D:/projects/mahwar/test/order_alarm_ack_test.dart) واختبار تطابق معرّفات الواجهة/الخلفية في [order_alarm_notification_id_test.dart](file:///D:/projects/mahwar/test/order_alarm_notification_id_test.dart)).
3. ⏳ جهاز حقيقي: وصول طلب والتطبيق مقفول/الشاشة مقفولة → نافذة كاملة الشاشة + صوت، ثم «تفاصيل الطلب» يوقف الصوت فعلياً. + GO نشر الحافة مع شحنة التطبيق.

## SW-17 — «المعاملة انتهت» بعد إعادة اختيار نفس المزوّد + منبّه حساب آخر على الهاتف — 🟡 **كود جاهز، ينتظر جهازاً**

**البلاغ (المالك، 2026-12-02):** أرسل طلباً من حساب العميل ثم ألغاه قبل ردّ المزوّد، فظهر اقتراح «اختر مزوّداً آخر»؛ رجع واختار نفس المزوّد، فظهرت له شاشة «انتهى الطلب — لغيت الطلب» مع أن الطلب الجديد وصل المزوّد فعلًا (وإشعار `new_order` ظهر حتى على هاتف المالك نفسه رغم أن جلسته مالك).

**السبب الجذري ١ — إعادة استخدام شاشة الطلب القديم:** مفتاح صفحة GoRouter الافتراضي هو **نمط المسار** لا الـURI (`ValueKey('/request/track')`، [match.dart في go_router 18](file:///C:/Users/user/AppData/Local/Pub/Cache/hosted/pub.dev/go_router-18.0.1/lib/src/match.dart#L231)). فـ`go('/request/track?orderId=B')` بعد وجود `?orderId=A` في المكدّس يعيد استخدام نفس `State`؛ والشاشة تحمّل في `initState` فقط — لا `didUpdateWidget` — فبقيت تعرض الطلب A الملغى بينما الخادم أنشأ B وأشعر المزوّد ([create_order_for_provider](file:///D:/projects/mahwar/supabase/migrations/20261120235704_create_order_unit_busy_and_dispatch.sql#L132) يُدرج طلباً جديداً دائمًا).
**الإصلاح:** [routePageKey](file:///D:/projects/mahwar/lib/core/router/app_router.dart#L386) يحمل الـURI كاملًا (مع الاستعلام)، يستخدمه [smoothPage](file:///D:/projects/mahwar/lib/core/router/app_router.dart#L396) والمسارات المرتبطة بطلب عبر `pageBuilder` + `MaterialPage` (`/request/incoming`, `/request/quote`, `/request/map`, `/sos/incoming`, `/orders/provider/detail`, `/provider/qr`) — لكل طلب شاشة بحالة جديدة، وبلا أي تغيير بصري.

**السبب الجذري ٢ — حمولة منبّه بلا حارس حساب:** توكن FCM قديم لحساب المزوّد ظلّ على هاتف المالك (صف `device_tokens` قديم بمعرّف جهاز سابق؛ حذف «جهاز واحد لحساب واحد» يتم بمعرّف الجهاز الحالي فقط عند الدخول). الإشعار القديم (بنية v2 على هاتف المالك) يفتح شاشات مزوّد بلا تحقق من الحساب. **الإصلاح:** الحمولة تحمل الآن معرّف المستقبِل (`incoming:<id>|<uid>` / `sos:<id>|<uid>`) من [push_background_handler.dart](file:///D:/projects/mahwar/lib/core/services/push_background_handler.dart#L111) و[alarmPayload](file:///D:/projects/mahwar/lib/core/services/order_alarm_service.dart#L72)، واللمس/الإطلاق البارد يمرّان على [_alarmForCurrentUser](file:///D:/projects/mahwar/lib/core/services/order_alarm_service.dart#L98) قبل أي رنين أو فتح (إشعارات قديمة بلا uid تُفحص من `orders.provider_id`؛ أي شك = لا فتح). ما تبقّى عمل خادمي: تنظيف صفوف `device_tokens` الميتة/تنظيف صفوف نفس التوكن عند `register_device_token` — يحتاج GO وميجريشن.

**الأدلة (٢ من ٣):**
1. التغيير: الملفات أعلاه + [router_page_key_test.dart](file:///D:/projects/mahwar/test/router_page_key_test.dart) (تغيير orderId يبني حالة جديدة؛ نفس orderId لا يكرر) + ثلاث حالات فكّ حمولة في [order_alarm_notification_id_test.dart](file:///D:/projects/mahwar/test/order_alarm_notification_id_test.dart).
2. `flutter analyze` → «No issues found! (ran in 210.5s)»؛ `flutter test` → «01:49 +889: All tests passed!».
3. ⏳ جهاز: تثبيت البناء الجديد ثم إعادة السيناريو (إرسال → إلغاء → «اختر مزوّداً آخر» → نفس المزوّد) والتأكد أن شاشة التتبع تعرض الطلب الجديد `pending` لا الملغى، وأن لمس منبّه لا يفتح شاشات مزوّد على حساب مالك.

**الجزء الخادمي (SQL جاهز — ينتظر GO، ولا يُنفَّذ من الوكيل):** الحلقة التي أبقت توكن المزوّد على هاتف المالك أن `register_device_token` يحذف بمعرّف الجهاز الحالي فقط ([السطر 189](file:///D:/projects/mahwar/supabase/migrations/20261125040107_device_login_location_and_session_revocation.sql#L189))؛ أي صف قديم بنفس التوكن ومعرّف جهاز مختلف ينجو. الإصلاح سطر واحد داخل الدالة + تنظيف لمرة واحدة. الحساب الحي سقف ٥ أجهزة/حساب والسلوك الباقي كما هو:

```sql
-- (أ) الحصار الدائم: أي توكن يخصّ هذه التثبيت لآخر حساب سجّل عليه وحده.
create or replace function public.register_device_token(
  p_token text,
  p_device_id text,
  p_platform text default 'android',
  p_lat double precision default null,
  p_lng double precision default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $fn$
declare
  v_uid       uuid := auth.uid();
  v_token     text := nullif(btrim(coalesce(p_token, '')), '');
  v_device    text := nullif(btrim(coalesce(p_device_id, '')), '');
  v_platform  text := lower(btrim(coalesce(p_platform, 'android')));
  v_lat       double precision;
  v_lng       double precision;
  v_is_new    boolean;
  v_has_other boolean;
begin
  if v_uid is null then raise exception 'register_device_token: no session'; end if;
  if v_token is null or length(v_token) < 20 or length(v_token) > 4096 then
    raise exception 'register_device_token: token length out of range';
  end if;
  if v_device is null or length(v_device) < 8 or length(v_device) > 128 then
    raise exception 'register_device_token: device_id length out of range';
  end if;
  if v_platform not in ('android', 'ios', 'web') then v_platform := 'android'; end if;

  if p_lat is not null and p_lng is not null
     and p_lat between -90 and 90 and p_lng between -180 and 180 then
    v_lat := round(p_lat::numeric, 5)::double precision;
    v_lng := round(p_lng::numeric, 5)::double precision;
  end if;

  select not exists (select 1 from public.device_tokens where user_id = v_uid and device_id = v_device),
         exists (select 1 from public.device_tokens where user_id = v_uid and device_id <> v_device)
    into v_is_new, v_has_other;

  insert into public.device_tokens (user_id, device_id, token, platform, last_seen_at)
  values (v_uid, v_device, v_token, v_platform, now())
  on conflict (user_id, device_id) do update
    set token = excluded.token, platform = excluded.platform, last_seen_at = now();

  delete from public.device_tokens where device_id = v_device and user_id <> v_uid;
  -- الجديد: التوكن نفسه قد يبقى مسجّلًا لحساب سابق بمعرّف جهاز قديم (تثبيت
  -- أُعيد/بيانات مُسحت تغيّر device_id والتوكن لم يتغيّر) — وكان هذا سبب
  -- وصول منبّه المزوّد إلى هاتف بدّل إلى حساب المالك.
  delete from public.device_tokens where token = v_token and user_id <> v_uid;
  delete from public.device_tokens where user_id = v_uid and token = v_token and device_id <> v_device;

  with keep as (
    select device_id from public.device_tokens where user_id = v_uid
    order by last_seen_at desc, device_id limit 5
  )
  delete from public.device_tokens dt where dt.user_id = v_uid and dt.device_id not in (select device_id from keep);

  if v_is_new and v_has_other then
    if not exists (
      select 1 from public.notifications
       where user_id = v_uid and type = 'new_device_login'
         and created_at > now() - interval '1 hour'
    ) then
      insert into public.notifications (user_id, type, metadata)
      values (
        v_uid,
        'new_device_login',
        jsonb_build_object('platform', v_platform, 'device_id', v_device)
          || case
               when v_lat is not null and v_lng is not null
               then jsonb_build_object('lat', v_lat, 'lng', v_lng)
               else '{}'::jsonb
             end
      );
    end if;
  end if;
end;
$fn$;

-- (ب) تنظيف لمرة واحدة: لكل توكن ابقِ صفّ الحساب الأحدث فقط (الصفوف الأقدم
-- باقية من قبل الحصار). نفس صفوف «إعادة التثبيت» لنفس الحساب تُدمج بذلك أيضًا.
with ranked as (
  select ctid,
         row_number() over (
           partition by token order by last_seen_at desc, user_id
         ) as rn
  from public.device_tokens
  where token in (
    select token from public.device_tokens
    group by token having count(distinct user_id) > 1
  )
)
delete from public.device_tokens d
using ranked r
where d.ctid = r.ctid and r.rn > 1;
```

**التحقق بعد التنفيذ (متوقع: صفر صفوف):**
```sql
select token, count(distinct user_id) as accounts
from public.device_tokens
group by token
having count(distinct user_id) > 1;
```
