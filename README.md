# عيادة الأنف والأذن والحنجرة — ENT Clinic (Android)

تطبيق أندرويد (Flutter) لإدارة عيادة الأنف والأذن والحنجرة: نظرة عامة،
مواعيد، مرضى، استشارات، خدمات وأسعار، مدفوعات، مخزون، تقارير، ومرفقات —
مع نسخ احتياطي بصيغة JSON متوافقة مع لوحة تحكم الويب.

- الحزمة: `com.ent.clinic` — الإصدار `1.0.0+1`
- اللغة: العربية أولاً (RTL)، خط Tajawal مضمّن (بدون Google Fonts وقت التشغيل)
- قاعدة البيانات: Cloud Firestore (مع استمرارية دون اتصال) + Firebase Auth + Storage
- الألوان: أبيض / أزرق `#1E88E5` / أخضر `#43A047`

## الحالة الحالية — مكتمل (W1–W7)

جميع الأقسام التسعة شاشات حقيقية عاملة، بلا عناصر نائبة (stub):

| القسم | الميزات |
|---|---|
| نظرة عامة | إحصاءات اليوم (مواعيد، مرضى تمت معاينتهم، مداخيل، في الانتظار)، قائمة انتظار حية مع زمن الانتظار بالدقائق، مواعيد اليوم، رسم بياني لمداخيل آخر 7 أيام، إجراءات سريعة، رابط تذكير مواعيد الغد |
| المواعيد | عرض يومي، إضافة/تعديل/حذف، تدفق الحالات (محجوز ← حضر ← عند الطبيب ← مكتمل، إلغاء/لم يحضر)، ختم وقت الوصول `arrivedAt` عند تأكيد الحضور |
| المرضى | ملفات المرضى، بحث، إضافة/تعديل، حذف متتابع مع تحذير بعدّ السجلات المرتبطة، شاشة ملف المريض (استشارات، مواعيد، مرفقات) |
| الاستشارات | إضافة/تعديل/حذف، ربط بموعد (يُكمل الموعد عند الحفظ)، ورقة وصفة قابلة للطباعة/الحفظ كملف PDF |
| الخدمات | قائمة أسعار، خدمات شائعة افتراضية قابلة للتعديل (بالدينار الجزائري) |
| المدفوعات | إضافة/تعديل/حذف، فلاتر (اليوم/الأسبوع/الشهر/مخصص)، إيصال PDF، تصدير CSV |
| المخزون | أصناف، تنبيهات نقص المخزون وانتهاء الصلاحية |
| التقارير | تقرير شهري (مداخيل، مرضى جدد، أكثر التشخيصات، أيام الذروة) مع تصدير، تذكير مواعيد الغد مع زر واتساب، نسخ احتياطي/استعادة JSON |
| الإعدادات | بيانات العيادة، تغيير بيانات المسؤول (اسم المستخدم + كلمة المرور)، إعداد بوت تلغرام، إعداد Firebase، نسخ احتياطي/استعادة |
| المرفقات | رفع صور/ملفات (≤ 10 م.ب) إلى Firebase Storage تحت `attachments/<patientId>/<filename>` مع شريط تقدّم، ربط اختياري باستشارة، فتح/حذف (يحذف الملف والسجل) — من ملف المريض ومن تفاصيل الاستشارة |

## تسجيل الدخول

ثلاث طرق، تنتهي كلها إلى جلسة محلية 30 يوماً:

1. **مسؤول محلي** — اسم مستخدم + كلمة مرور (تُخزن كتجزئة SHA-256 في التخزين
   الآمن). اسم المستخدم هو مصدر الحقيقة الوحيد: تغييره من الإعدادات يغيّر
   اسم دخول المسؤول نفسه فوراً، والاسم القديم يتوقف عن العمل.
2. **Firebase** — بريد إلكتروني + كلمة مرور (حسابات تُنشأ من Firebase Console،
   لا يوجد تسجيل ذاتي في التطبيق).
3. **تلغرام** — تدفق رابط عميق برمز لمرة واحدة: يفتح التطبيق محادثة البوت،
   والضغط على Start يسجّل الدخول تلقائياً. يتطلب بوتاً يُنشأ عبر
   `@BotFather` ويُدخل اسمه ورمزه في الإعدادات (الرمز لا يظهر أبداً في الكود).

## حالة Firebase — موصول

تطبيق أندرويد مسجّل في Firebase Console (المشروع **ENT Clinic**،
`ent-clinic-e2068`، المنطقة `nam5`، الخطة المجانية Spark):

- تطبيق أندرويد `ent-clinic-android`، الحزمة `com.ent.clinic`، المعرّف
  `1:452598699878:android:01a8675debb098cea55aa7`
- تطبيق ويب `clinic-dashboard` مسجّل أيضاً في المشروع نفسه
- Firestore (وضع الإنتاج) + مصادقة البريد الإلكتروني/كلمة المرور مفعّلة

التهيئة تتم بخيارات صريحة في الكود
(`lib/core/firebase/firebase_options.dart` + `firebase_bootstrap.dart`) —
**لا يوجد ملف `google-services.json`** (تعذّر التقاط تنزيله) **ولا إضافة
Gradle `com.google.gms.google-services`**، وهذا مقصود: لا تصنع
`google-services.json` بقيم مُخمّنة. عند وصول الملف الحقيقي يمكن إضافته
اختيارياً، لكنه غير مطلوب للبناء أو التشغيل.

## البناء

على هذه الآلة الافتراضية (مع وكيل الإخراج والشهادات الخاصة بها):

```bash
~/sdks/build-ent-clinic.sh --debug    # APK تجريبي (debug-signed)
~/sdks/build-ent-clinic.sh --release  # APK إصدار (موقّع بمفتاح debug حالياً)
```

الناتج: `build/app/outputs/flutter-apk/app-release.apk` (أو `app-debug.apk`).

على أي جهاز آخر (GitHub Actions مثلاً) يكفي `flutter build apk --release`
بدون أي من إعدادات `~/sdks/` — تلك خاصة بهذه الآلة فقط.

### التوقيع بمفتاح إصدار

`android/app/build.gradle.kts` يوقّع بمفتاح إصدار عندما يوجد ملف
`android/key.properties` (مُتجاهل في git)، وإلا يعود إلى مفتاح debug.
في CI يكتب الـ workflow الملف من الأسرار
(`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`)؛ محلياً أنشئ المفتاح
بـ `keytool` وضع `key.properties` بنفسك — لا تلتزم المفتاح أبداً.

## GitHub Actions

`.github/workflows/build-apk.yml` — عند كل push على `main`/`master` وعند
وسوم `v*` (وعند pull requests):

1. Checkout، ثم Java 17، ثم Flutter stable
2. `flutter pub get`
3. `flutter analyze --no-fatal-infos` — معلومات `material.dart` في Flutter
   3.50 لا تُفشل البناء (المشروع يبقى على material.dart عمداً)؛ الأخطاء
   والتحذيرات الحقيقية تُفشله
4. `flutter test`
5. بناء APK الإصدار (بمفتاح الإصدار إن وُجدت الأسرار، وإلا بمفتاح debug)
6. رفع القطعة الأثرية `ENT-Clinic-APK` (احتفاظ 30 يوماً)
7. على وسوم `v*` فقط: إنشاء GitHub Release مرفقاً به الـ APK

الأسرار لا تُستخدم أبداً في شروط `if:` (GitHub يرفضها) — تُقرأ عبر `env:`
وتُفحص داخل سكربت `run`.

## الاختبارات

```bash
flutter test        # 142 اختباراً: نماذج، أدوات مساعدة، مستودعات (وهمية)،
                    # تقارير/نسخ احتياطي، منطق النظرة العامة، المرفقات،
                    # اتساق اسم مستخدم المسؤول، وربط شاشة النظرة العامة
flutter analyze     # يجب أن يكون 0 أخطاء و0 تحذيرات (معلومات فقط مقبولة)
```

## النسخ الاحتياطي

صيغة JSON مشتركة مع لوحة الويب، مفاتيح المستوى الأعلى:
`patients`, `services`, `appointments`, `visits`, `payments`,
`inventory`, `attachments`, `settings`.
معرّف المريض الصحيح في النسخة هو رقم الملف `fileNumber`
(معرّف `id` الصحيح في نسخة الويب يُحوَّل إلى `fileNumber` عند الاستيراد،
ويُولَّد معرّف مستند Firestore جديد).

## البنية

```
lib/
  main.dart                    # نقطة الدخول + تهيئة Firebase
  app.dart                     # MaterialApp عربي RTL + بوابة الدخول + التنقل (9 أقسام)
  core/
    backup/backup_service.dart # نسخ احتياطي/استعادة JSON
    firebase/                  # firebase_options.dart (خيارات صريحة، معرّف أندرويد موثّق)، firebase_bootstrap.dart
    pdf/                       # prescription_pdf.dart, receipt_pdf.dart (Amiri)
    theme/app_theme.dart       # Material 3: أبيض/أزرق/أخضر + Tajawal
    widgets/                   # clinic_logo.dart (CustomPainter)
    services/session_service.dart   # جلسة المسؤول (SHA-256 + 30 يوماً)
    utils/                     # date_utils.dart, format_utils.dart, error_ui.dart
    errors/firebase_unavailable_exception.dart
  models/                      # Patient, Appointment (مع arrivedAt), Visit, Payment,
                               # Service, InventoryItem, Attachment, ClinicSettings, Backup
  repositories/                # واجهات + تنفيذ Firestore (patients, appointments,
                               # visits, payments, services, inventory, attachments,
                               # settings في settings/clinic)
  features/
    auth/                      # دخول مسؤول + Firebase + تلغرام (رابط عميق)
    overview/                  # نظرة عامة + overview_logic.dart (تجميعات خالصة)
    appointments/              # شاشة المواعيد + ورقة الإجراءات + المنطق
    patients/                  # قائمة + نموذج + تفاصيل (مع المرفقات)
    visits/                    # قائمة + نموذج + تفاصيل (مع المرفقات) + ورقة الوصفة
    attachments/               # attachments_section.dart + attachments_logic.dart
    services/ payments/ inventory/ reports/ settings/
assets/fonts/                  # Tajawal (واجهة) + Amiri (العربية في PDF)
scripts/generate_launcher_icons.py   # توليد أيقونات التشغيل (PIL)
test/                          # 142 اختباراً (منها w7_integration_test.dart)
.github/workflows/build-apk.yml   # تحليل + اختبار + بناء APK + إصدار على وسوم v*
```

## القيود الصادقة

- ملف APK موقّع بمفتاح debug (لا يوجد مفتاح إصدار بعد — انظر «التوقيع بمفتاح إصدار» أعلاه).
- لم يُختبر على جهاز حقيقي.
- مكالمات Firebase Auth وStorage وFirestore الحية لم تُتحقق على جهاز —
  فقط اختبارات تعيين الأخطاء واختبارات وهمية (mocked)؛ تحقّق من تسجيل
  الدخول والرفع على جهاز حقيقي قبل الاعتماد عليها.
- تسجيل الدخول عبر تلغرام لم تُختبر رحلته كاملة (يتطلب بوتاً حقيقياً
  والضغط على Start في تلغرام).
- ملفات PDF للوصفة والإيصال تُحقَّق منها كبايتات `%PDF` صالحة فقط،
  وليس بصرياً.
- أسعار الخدمات الشائعة قيم افتراضية قابلة للتعديل بالدينار الجزائري.
- النسخ الاحتياطي يستعيد البيانات الوصفية فقط؛ ملفات المرفقات تبقى في
  Firebase Storage ولا تُنسخ/تُستعاد مع النسخة.
- رمز بوت تلغرام لا يظهر أبداً في الكود؛ يُدخله المستخدم في الإعدادات فقط.
