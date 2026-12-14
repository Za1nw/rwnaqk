# إكمال إعداد iOS قبل النشر

تم إعداد أذونات الصور والكاميرا بالعربية والإنجليزية، وPush Notifications، وأوضاع الخلفية، وربط ملف الخصوصية بموارد Runner.

## 1. التوقيع وAPNs على Mac

1. افتح `ios/Runner.xcworkspace` في Xcode، ثم Runner > Signing & Capabilities، واختر فريق Apple Developer الحقيقي.
2. تأكد من تفعيل Push Notifications لمعرف التطبيق `com.rwnaqk.app` في Apple Developer، وتجديد ملفات Provisioning عند الحاجة.
3. المشروع يستخدم `Runner/Runner.entitlements` في Debug وProfile وRelease. قيمة `APS_ENVIRONMENT` هي `development` في Debug و`production` في Profile وRelease، لتوقيع نسخ التوزيع. إذا شغلت Profile محلياً بملف Development، اضبط قيمة البناء لتطابق ملف التوقيع. تحقق من قيمة entitlement داخل التطبيق الموقّع عند التصدير.
4. في Firebase > Project settings > Cloud Messaging > iOS app configuration، تحقق من وجود مفتاح APNs صالح للتطبيق. إن لم يوجد، ارفع ملف `.p8` مباشرة في Firebase مع Key ID وTeam ID. لا تضف المفتاح أو كلمات المرور إلى المستودع.
5. احتفظ بـ Firebase App Delegate swizzling مفعّلاً؛ المشروع لا يعطله.
6. اختبر على iPhone: قبول ورفض الإذن، وصول الإشعار في المقدمة والخلفية، وفتح الشاشة الصحيحة بالنقر عليه. اختبر أيضاً نسخة TestFlight؛ صلاحية شهادة التطوير لا تثبت صلاحية إشعارات الإنتاج. تحقق من توفر APNs token ثم FCM token دون طباعتهما في التقارير.

لم يتم الدخول إلى Apple Developer أو Firebase أثناء التعديل؛ هذه الخطوات تحتاج صلاحيات الحساب، ولا يمكن تأكيدها من ملفات المشروع.

## 2. التحقق من الصور

- افتح تعديل الملف الشخصي، واختبر الكاميرا ومكتبة الصور، ثم رفض الإذن وإعادة منحه من إعدادات النظام.
- اختبر إرفاق صورة إيصال الدفع من المكتبة.
- تحقق من نص طلب الإذن عند تشغيل الجهاز بالعربية والإنجليزية.
- لا يُطلب إذن ميكروفون لأن التدفقات التي راجعناها تستخدم الصور الثابتة.

## 3. ملف الخصوصية وأرشيف النشر

`Runner/PrivacyInfo.xcprivacy` مسجل في Copy Bundle Resources ويغطي استخدام التطبيق المثبت في الكود:

| الفئة | السبب | الاستخدام |
| --- | --- | --- |
| UserDefaults | `CA92.1` | تفضيلات التطبيق وحالته المحلية عبر SharedPreferences |
| FileTimestamp | `C617.1` | قراءة تواريخ ملفات حاوية التطبيق لإدارة انتهاء صلاحية الكاش في AppImageStorageService |

هذا ملف أسباب الوصول إلى APIs، وليس تصريحاً بأن التطبيق لا يجمع بيانات أو لا يتتبع المستخدمين. لم نضف مصفوفة جمع بيانات فارغة أو تصريح عدم تتبع غير متحقق منه. ملفات SDK الخاصة بالخصوصية تبقى مسؤولية تلك SDKs ولا يستبدلها ملف التطبيق.

قبل الرفع، أنشئ Archive في Xcode ثم Generate Privacy Report من Organizer. تحقق من وجود ملف التطبيق وملفات SDKs داخل الأرشيف، وأن كل API يتطلب سبباً مغطى بالسبب الصحيح. عالج أي تحذير من Validate App أو App Store Connect بناءً على الأرشيف الفعلي.

طابق App Privacy في App Store Connect والسياسة المنشورة مع البيانات الفعلية: بيانات الحساب والاتصال، عنوان التوصيل وإحداثياته، الصور والإيصالات، الطلبات والتقييمات، ومعرفات الإشعارات وأحداث Firebase Analytics. راجع كذلك إعدادات Analytics والإعلانات وربط الحسابات في Firebase؛ لا يمكن استنتاجها بالكامل من مستودع Flutter.

فحص الأرشيف والتوقيع وتقرير الخصوصية وتجربة iPhone لم تنفذ على Windows؛ تظل خطوات تحقق قبل النشر.

## المراجع

- [Firebase: إعداد FCM في Flutter](https://firebase.google.com/docs/cloud-messaging/flutter/get-started)
- [Apple: أسباب استخدام APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
- [Apple: فئات APIs والأسباب المعتمدة](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)
