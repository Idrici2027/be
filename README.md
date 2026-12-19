# BE App

تطبيق Android فارغ وخفيف مبني بـ Flutter، مستخلص من نهج مشروع `Monici` لكن بدون ملفات أو وظائف غير لازمة. الشاشة الحالية داكنة ولا تحتوي إلا على علامة BE صغيرة، وهي جاهزة لإضافة الوظائف لاحقًا.

## التوافق

التطبيق عمودي وخفيف ومناسب للأجهزة القديمة نسبيًا مثل Samsung J7 Prime. لا يستخدم قاعدة بيانات أو تسجيل دخول أو صلاحيات حساسة. إعداد Android يستخدم بنية Flutter القياسية، ويمكن تثبيت APK الناتج على الهاتف إذا كان إصدار Android مدعومًا من نسخة Flutter المستخدمة.

## التشغيل على الهاتف

بعد دفع أي تغيير إلى فرع `main`، يشغّل GitHub Actions الملف `.github/workflows/build-apk.yml`. عند نجاحه ستجد ملف `BE-App-APK` في قسم **Actions → workflow run → Artifacts**. نزّل APK إلى الهاتف، فعّل السماح بالتثبيت من هذا المصدر، ثم افتح الملف وثبّت التطبيق.

يمكن تشغيل Workflow يدويًا من **Actions → Build BE App Android APK → Run workflow**.

## الفحوص والبناء

في جهاز يحتوي Flutter:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

بيئة Manus الحالية لا تحتوي Flutter محليًا؛ لذلك يعتمد التحقق وبناء APK على GitHub Actions.

## بنية المشروع

```text
android/                    # مشروع Android وGradle الضروريان
lib/main.dart               # التطبيق والشاشة الرئيسية المدمجان
 test/widget_test.dart       # اختبار الشاشة الفارغة
.github/workflows/           # بناء APK تلقائيًا على main
pubspec.yaml                # اعتماد Flutter واحد فقط
```

كل التغييرات محفوظة في الفرع `main`، ولا توجد حاجة إلى خادم أو حزم JavaScript لهذا التطبيق الفارغ.
