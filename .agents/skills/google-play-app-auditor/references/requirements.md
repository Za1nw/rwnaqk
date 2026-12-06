# Google Play application-code audit checklist

This checklist concerns the **app and its code**, not developer-account administration or store-listing preparation. Follow the exact order. Assess one item at a time.

For policy-sensitive checks, confirm the current official requirement and applicability before judging the source code. Google policies and Android release requirements change; do not treat this static checklist as the source of truth.

## 01. Android application identity and build configuration
- `applicationId` / package name consistency across Gradle, Firebase configuration and app metadata.
- `minSdk`, `targetSdk`, `compileSdk` and required current target API.
- `versionCode` / `versionName` strategy and monotonic versioning.
- Gradle, Android Gradle Plugin, Kotlin, JDK, NDK and Flutter compatibility.
- Debug/release build-type separation and manifest placeholders.

## 02. Compatibility with current Android behavior
- Current target-SDK behavior changes that affect this app.
- **Foreground Services (فحص صريح ومستقل ضمن هذا المتطلب):**
  - اكتشاف جميع خدمات Android التي تستخدم `startForeground()` أو تُعرّف كخدمات Foreground، بما فيها الخدمات القادمة من المكتبات عبر الـ merged manifest.
  - التحقق من أن كل Foreground Service يحدد `android:foregroundServiceType` المناسب في `AndroidManifest.xml` عندما تتطلب نسخة Android المستهدفة ذلك؛ وبالأخص التطبيقات المستهدفة Android 14 (API 34) فأعلى.
  - التحقق من أن النوع المحدد يطابق الوظيفة الفعلية للخدمة، وعدم اختيار نوع لمجرد تجاوز فحص البناء أو Play Console.
  - التحقق من `FOREGROUND_SERVICE` والأذونات المتخصصة المطلوبة لكل نوع مستخدم، ومن شروط منحها وطلبها وقت التشغيل عند انطباق ذلك.
  - فحص شروط بدء الخدمة، وقيود التشغيل في الخلفية، والإشعار المستمر، وحدود المدة/الإيقاف والسلوك المطلوب حسب نوع الخدمة وإصدار Android.
  - التحقق من أن استخدام Foreground Service ضروري فعلًا، وأنه لا توجد خدمة أو صلاحية غير مستخدمة.
  - إذا لم يستخدم التطبيق Foreground Services، سجّل النتيجة `N/A` مع الدليل بدل اعتبارها مشكلة.
  - وثّق أنواع الخدمات المكتشفة والأدلة التي يحتاجها المطور لإكمال أي تصريح ذي صلة في Play Console؛ لا تنفّذ أو تفحص إعدادات Play Console ضمن نطاق هذه المهارة.
- Broadcast receiver/exported component declarations.
- PendingIntent mutability and explicitness where applicable.
- Edge-to-edge, navigation, orientation and platform behavior changes where applicable.
- 64-bit and supported ABI configuration.

## 03. Android permissions and manifest declarations
- Review app manifests and merged manifest, including transitive SDK permissions.
- Justify every declared permission against an actual feature.
- Remove unused or overly broad permissions only after confirming no feature depends on them.
- Runtime permission request timing, denial, permanent denial and revocation behavior.
- Notification, camera, photo/video, media, location, Bluetooth and other permissions only when used.
- Special/restricted permissions and required declarations where applicable.

## 04. Privacy, data handling and secure storage
- Identify personal/sensitive data collected, transmitted, stored and logged.
- Secure local storage for auth tokens and sensitive values.
- TLS/HTTPS and certificate/configuration handling.
- No secrets embedded in the client or committed to source control.
- Redaction of logs, analytics, crash reports and diagnostics.
- Data minimization, retention and deletion behavior.
- Verify actual SDK behavior; do not infer from package names alone.

## 05. Account deletion and associated data
- Determine whether users can create accounts.
- If applicable, inspect in-app account deletion initiation and discoverability.
- Inspect backend deletion workflow and associated data handling.
- Distinguish deletion from deactivation, suspension or anonymization.
- Check reauthentication, confirmation, pending deletion and cancellation rules where relevant.
- Verify deletion request path does not leave data contrary to applicable policy.
- External deletion-request web destination is outside source-only verification unless its implementation is in scope; record this limitation.

## 06. Third-party SDKs and dependencies
- Inventory direct and transitive Flutter/Dart and Android dependencies.
- Identify SDKs that collect/share data or add permissions.
- Check supported versions, maintenance status, known compatibility issues and policy declarations.
- Review Firebase products, analytics, crash reporting, messaging, maps, payment and advertising SDKs if present.
- Do not upgrade/remove dependencies without explicit approval.
- Compare SDK data behavior with the app's actual data disclosures only when the relevant disclosures are supplied/in scope.

## 07. Release signing and Android App Bundle readiness
- Release signing configuration and separation from debug signing.
- No private signing keys or passwords committed or embedded.
- AAB configuration, ABI splits and build variants.
- R8/ProGuard rules and required keep rules for reflection/serialization/native SDKs.
- Verify release build configuration and artifact only with approval because build steps may write files.
- Play App Signing enrollment itself is a Play Console check, not source-code proof.

## 08. 16 KB memory page-size compatibility
- Identify native `.so` libraries from app and dependencies.
- Verify ELF alignment and packaging alignment using current official Android guidance/tooling.
- Check NDK/native build configuration and vendor SDK compatibility.
- Distinguish app-owned native libraries from third-party prebuilt libraries.
- Record device/API applicability and official deadline.
- Do not claim compliance based only on Flutter/Dart source or a successful build.

## 09. Stability, crashes and ANRs
- Startup and lifecycle failure paths.
- Main-thread blocking and expensive synchronous work.
- Unhandled exceptions and unsafe async/context usage.
- Network timeouts, retries, cancellation and duplicate mutation risks.
- Memory/resource leaks, image loading and disposal.
- Crash/ANR evidence from tests or runtime traces where available.
- Static analysis alone is insufficient.

## 10. Firebase Cloud Messaging
- Firebase app/config identity for each platform/build variant.
- FCM token acquisition, registration, refresh and backend association.
- Android 13+ notification permission request and denial behavior.
- Foreground, background and terminated-state handling.
- Notification channel configuration and user-visible behavior.
- Deep-link/navigation handling on notification tap.
- No sensitive payload data exposed on lock screen or logs.

## 11. Firebase App Check
- Correct production provider and app registration.
- Debug provider/debug tokens excluded from production release.
- Token injection only where intended and safe.
- Expiry, refresh, retry and invalid-token behavior.
- Backend enforcement and error classification, where backend is available.
- Do not weaken enforcement or switch to a permissive mode to make tests pass.
- Test production-like behavior without exposing tokens or secrets.

## 12. Authentication and session management
- Registration, login, logout, password recovery and session expiry.
- Secure token persistence and refresh.
- Unauthorized/forbidden handling and session invalidation.
- Guest access boundaries, if guest mode exists.
- No mock users, hardcoded credentials or bypasses in production.
- Backend authorization checks where needed.
- Verify account lifecycle and privacy interactions.

## 13. Core application functionality
- Main user journeys actually implemented in the app.
- Loading, empty, error, offline and retry states.
- Product/catalog/search/filter/cart/order/address/delivery/payment behavior where present.
- Correct server-authoritative prices, discounts, stock and order state where applicable.
- Prevent duplicate submissions and unsafe retry behavior.
- No dead buttons, placeholder screens, fake data or unfinished production flows.
- Test only the current feature slice; do not redesign product behavior.

## 14. WebView, deep links and external navigation
- WebView use and JavaScript interfaces, if any.
- Safe URL validation and external intent handling.
- Exported activities, intent filters and deep-link verification.
- Authentication/session exposure across navigation boundaries.
- File chooser, downloads and mixed-content behavior if supported.

## 15. Device, screen and form-factor compatibility
- Supported screen sizes, density, orientation and resizing.
- Runtime behavior on small/large phones and tablets where applicable.
- Insets, cutouts, keyboard/IME, system bars and edge-to-edge.
- Configuration changes and process recreation.
- Hardware feature declarations and unnecessary device exclusions.
- Test evidence from representative devices/emulators.

## 16. Accessibility
- Semantic labels and screen-reader descriptions.
- Touch target sizes and focus/navigation order.
- Text scaling and layout overflow.
- Color contrast and non-color-only status communication.
- Accessible forms, errors, dialogs and loading states.
- Check current Android accessibility expectations and distinguish policy mandates from quality recommendations.

## 17. Performance and resource usage
- Cold/warm startup and frame performance.
- Memory use, image caching and large collections.
- Battery/network usage and background work.
- App size and asset/dependency bloat.
- Efficient pagination and API usage.
- Profile release-like builds where possible; record device and measurement method.

## 18. Technical test coverage and release validation
- Unit, widget and integration tests for critical flows.
- Test release configuration separately from debug.
- Installation, upgrade and migration behavior.
- Runtime smoke tests on representative Android versions/devices.
- Regression tests for every approved repair.
- Verify final diff, generated artifact metadata and logs.
- Clearly mark checks that require Play Console, physical devices, production credentials or external review as blocked/out of scope rather than pretending they passed.

## Future or announced requirements
Do not add future requirements as current failures. Track them separately with:
- official source and announcement date;
- effective date/deadline;
- affected app/API/device scope;
- action required and when to reassess.

## Explicit exclusions
Do not audit developer account verification, account type, agreements, tester requirements, closed testing, production-access questionnaires, store listing assets/text, ratings, countries, developer contact details, or Play Console publishing workflow unless the user explicitly changes scope.
