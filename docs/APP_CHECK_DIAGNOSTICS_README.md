# دليل نظام تشخيص أعطال Firebase App Check — رونقك (Rwnaqk)

هذا الدليل يوثّق آلية عمل نظام تشخيص **Firebase App Check** عبر **Flutter** و**Firebase (Crashlytics + Cloud Functions + Firestore)** و**لوحة تحكم Laravel**، ويشرح معنى كل مرحلة وكود خطأ وكيفية التعامل معه.

---

## 1. كيف يعمل النظام؟

1. **عند حدوث فشل في App Check داخل تطبيق Flutter (Android / iOS):**
   - يُولَّد معرف تشخيص موحد غير شخصي بصيغة `AC-XXXXXXXX` (مثل `AC-K24TVCJS`).
   - يُحفظ الاستثناء الأصلي و`StackTrace` ومرحلة الفشل وكود الخطأ وتُنقّح النصوص من أي Tokens أو بيانات شخصية.
   - **Crashlytics:** يُسجَّل الخطأ كـ `Non-Fatal` (في وضعي `Profile` و`Release`)، وتُرفع التقارير تلقائياً عند إعادة تشغيل التطبيق.
   - **Firestore عبر Cloud Function (فوري):**
     - إذا كان العميل مسجلاً: يطلب تذكرة تشخيص قصيرة العمر (`diag:write`، صالحة ≤ 10 دقائق) من Laravel (`POST /api/v1/diagnostics/app-check-ticket`).
     - إذا كان العميل ضيفاً أو قبل تسجيل الدخول: يطلب تذكرة مقيدة (`diag:write:guest`، صالحة دقيقتين) من (`POST /api/v1/diagnostics/app-check-guest-ticket`).
     - يرفع التطبيق التقرير بالتذكرة فقط إلى Cloud Function (`reportAppCheckDiagnostic`) لتحفظه في Firestore (`app_check_diagnostics`).
   - **دون اتصال (Offline Queue):** إذا انقطع الإنترنت، يُحفظ التقرير محلياً (بحد أقصى 20 تقريراً / 30 KB / 7 أيام) ويُرفع تلقائياً عند عودة الاتصال.
2. **لوحة تحكم Laravel (`سجل App Check`):**
   - تقرأ التقارير من Firestore عبر حساب الخدمة (`FIREBASE_CREDENTIALS`) مع كاش لمدة **5 دقائق**، وتعرض الإحصائيات والتوزيعات وتفاصيل كل تقرير.

---

## 2. مراحل حدوث الخطأ (`error_stage`)

| المرحلة | المعنى |
|---|---|
| `FIREBASE_INITIALIZATION` | فشل تهيئة `Firebase.initializeApp` عند إقلاع التطبيق. |
| `APP_CHECK_INITIALIZATION` | فشل تفعيل مزود App Check (`Play Integrity` / `DeviceCheck` / `DebugProvider`). |
| `TOKEN_ACQUISITION` | فشل جلب توكن App Check من Google/Apple لأول مرة (قبل إرسال طلب API). |
| `TOKEN_REFRESH` | فشل تجديد توكن App Check عبر `forceRefresh: true` بعد انتهاء صلاحيته أو رفضه. |
| `API_REQUEST` | فشل غير متوقع أثناء حقن ترويسة `X-Firebase-AppCheck` في طلب Dio. |
| `API_403_RESPONSE` | وصل الطلب إلى خادم Laravel، لكن الخادم رفض التوكن بـ `403 APP_CHECK_INVALID_TOKEN` حتى بعد إعادة المحاولة. |
| `REPORT_SUBMISSION` | فشل متعلق بعملية إرسال تقرير التشخيص نفسه. |

---

## 3. أكواد الأخطاء ومعانيها وحلولها (`error_code`)

| الكود | المعنى والسبب | كيفية الحل |
|---|---|---|
| `AC_TOKEN_ATTESTATION_FAILED` | رفضت خوادم Firebase إثبات سلامة التطبيق (`App attestation failed` / Play Integrity / DeviceCheck). | **في Debug:** أضف Debug Token الظاهر في Logcat إلى `Firebase Console → App Check → Manage debug tokens`.<br>**في Release:** تحقق من إضافة بصمة `SHA-256` (التوقيع المحلي + Play App Signing) في Firebase Console، وربط Play Integrity، والاختبار على جهاز حقيقي معتمد وليس محاكياً. |
| `AC_TOKEN_RATE_LIMITED` | تجاوز الجهاز عدد محاولات طلب التوكن (`too-many-attempts`). | يطبق التطبيق تهدئة تلقائية لمدة 30 ثانية؛ انتظر قليلاً وتجنب تكرار الضغط السريع على إعادة المحاولة. |
| `AC_TOKEN_EMPTY` / `AC_TOKEN_UNAVAILABLE` | عاد توكن فارغ أو تعذر توفير التوكن محلياً بسبب عدم تهيئة المزود أو انتهاء التهدئة. | راجع تهيئة App Check واتصال الجهاز بخدمات Google Play. |
| `AC_NETWORK_ERROR` | انقطاع الإنترنت أو انتهاء المهلة أثناء طلب التوكن. | لا يُعد اختراقاً؛ يُصنف كخطأ شبكة ويعمل عند عودة الاتصال. |
| `AC_INIT_FAILED` | تعذر تفعيل `FirebaseAppCheck.instance.activate(...)` عند التشغيل. | تحقق من إعدادات `google-services.json` / `GoogleService-Info.plist` و`firebase_options.dart`. |
| `APP_CHECK_INVALID_TOKEN` | خادم Laravel رفض التوكن (`403`) لأحد الأسباب: توكن مفقود، توقيع غير صحيح، انتهاء `exp`، عدم تطابق `iss` أو `aud`، أو `App ID` غير مدرج في `FIREBASE_ALLOWED_APP_IDS`. | تحقق من توقيت جهاز العميل، ومطابقة `FIREBASE_PROJECT_ID` و`FIREBASE_PROJECT_NUMBER` و`FIREBASE_ALLOWED_APP_IDS` في Laravel `.env`، وتابع سجل `laravel.log` باستخدام `X-Diagnostic-Id`. |
| `APP_CHECK_UNAVAILABLE` | خادم Laravel رد بـ `503` لتعذر جلب مفاتيح Google JWKS مؤقتاً. | تحقق من اتصال السيرفر بالإنترنت ووصوله إلى `https://firebaseappcheck.googleapis.com/v1/jwks`. |

---

## 4. حقول التقرير في لوحة التحكم (`سجل App Check`)

- **`diagnostic_id`**: المعرف الموحد (`AC-XXXXXXXX`) للربط بين شاشة الخطأ عند العميل وCrashlytics وFirestore وسجلات Laravel.
- **`occurrence_count`**: عدد مرات تكرار نفس الخطأ (من نفس الطراز والإصدار والمرحلة) خلال نفس الساعة (بدلاً من إنشاء مستندات مكررة).
- **`account_type`**:
  - `customer`: مستخدم مسجل الدخول (مدة الاحتفاظ 30 يوماً).
  - `guest` / `anonymous`: ضيف أو فشل قبل تسجيل الدخول (مدة الاحتفاظ 7 أيام).
- **`report_source`**: `realtime` (أُرسل فوراً) أو `offline_queue` (أُرسل لاحقاً من الطابور المحلي).
- **`environment`**: بيئة بناء التطبيق (`debug` أو `profile` أو `release`).

---

## 5. أكواد استجابة مسار الإرسال (Cloud Function & Laravel)

| الكود | الحالة HTTP | المعنى |
|---|---|---|
| `MISSING_TICKET` / `INVALID_TICKET` | `401` | التذكرة مفقودة أو توقيعها غير مطابق (`DIAGNOSTIC_TICKET_SECRET` غير متطابق بين `.env` وSecret Manager). |
| `TICKET_EXPIRED` | `401` | انتهت صلاحية التذكرة (أكثر من 10 دقائق للمسجل أو دقيقتين للضيف). |
| `INVALID_SCOPE` | `403` | نطاق التذكرة ليس `diag:write` أو `diag:write:guest`. |
| `TICKET_ALREADY_USED` | `409` | محاولة إعادة استخدام نفس التذكرة (`Replay Protection` عبر `jti`). |
| `INVALID_SCHEMA` | `400` | حقول ناقصة أو غير معروفة أو بصيغة غير صحيحة. |
| `PAYLOAD_TOO_LARGE` | `413` | حجم التقرير تجاوز الحد الأقصى (`8 KB`). |
| `RATE_LIMIT_EXCEEDED` | `429` | تجاوز حد الإرسال خلال 15 دقيقة (15 للمسجل / 10 للضيف في الدالة، و15 في Laravel). |
| `DIAGNOSTIC_STORAGE_UNAVAILABLE` | `500` | تعذر الكتابة في Firestore (تحقق من صلاحية `roles/datastore.user` أو `firebase functions:log`). |

---

## 6. أوامر الصيانة والنشر والاختبار السريعة

- **نشر قواعد Firestore والدالة السحابية** (من `rwnaqk_frontend`):
  ```powershell
  firebase deploy --only firestore:rules,firestore:indexes,functions:reportAppCheckDiagnostic
  ```
- **اختبارات Flutter** (من `rwnaqk_frontend`):
  ```powershell
  flutter analyze lib/core/services/firebase test/app_check_diagnostics_test.dart
  flutter test test/app_check_diagnostics_test.dart test/firebase_app_check_interceptor_test.dart test/firebase_services_test.dart
  ```
- **اختبارات Cloud Functions** (من `rwnaqk_frontend/functions`):
  ```powershell
  npm test
  ```
- **اختبارات Laravel** (من `rwnaqk-backend`):
  ```powershell
  php artisan test tests/Feature/AdminAppCheckDiagnosticsTest.php tests/Feature/DiagnosticTicketTest.php tests/Feature/FirebaseAppCheckTest.php
  ```
- **مسح كاش لوحة التحكم وتحديث القائمة** (من `rwnaqk-backend`):
  ```powershell
  php artisan cache:clear
  php artisan db:seed --class="Modules\MenuBuilder\Database\Seeders\MenuBuilderDatabaseSeeder"
  ```
