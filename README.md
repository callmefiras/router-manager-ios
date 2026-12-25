# مدير الراوتر — تطبيق iOS أصلي (SwiftUI)

تطبيق شخصي لإدارة راوترات **Huawei** (HiLink) من الآيفون، بواجهة عربية داكنة بأربعة تبويبات:
الرئيسية، الخدمات، الشروحات، الإعدادات.

## وش يسوي فعلياً
- اتصال حقيقي بواجهة الراوتر المحلية: `SesTokInfo` ثم **SCRAM** الحديث (H155/H158)، ورجوع تلقائي للطرق القديمة `password_type=4`.
- قراءة إشارة/خلايا/ترددات باستطلاع كل 3 ثوانٍ: RSRP/RSRQ/SINR/RSSI لـ4G و5G، PCI، EARFCN/NR-ARFCN، خلايا مجاورة وثانوية، حركة البيانات.
- **تغيير IP فعلياً** (تبديل APN الافتراضي والرجوع، أو إطفاء/تشغيل البيانات) مع تحقق من IP الجديد.
- **تغيير DNS فعلياً** عبر إعدادات DHCP مع قوالب جاهزة، وإدارة ملفات **APN**.
- قفل ترددات 4G/5G، قفل خلية، أوضاع شبكة، تنشيط دمج.
- أجهزة مرتبطة، رسائل SMS (قراءة/إرسال/حذف)، إعادة تشغيل.
- تحسين ذكي: تجربة تركيبات نطاقات وقياس بنق فعلي وإبقاء الأفضل مع تراجع تلقائي.
- قياس سرعة وبنق حقيقي من الجوال، سجل قراءات أماكن، شروحات قابلة للبحث.
- كلمات المرور في **Keychain** فقط. **بدون تغيير IMEI** عمداً.

## المتطلبات
- Mac مع Xcode 15 أو أحدث (البناء والتوقيع لا يصيران إلا على Mac).
- آيفون iOS 16+، والجوال على **واي فاي الراوتر نفسه** وقت الاستخدام.
- أول اتصال بيطلب iOS إذن **الشبكة المحلية** — اسمح له (الإذن معرّف في `Info.plist` مع استثناء ATS المحلي `NSAllowsLocalNetworking`).

## الفتح والتوقيع في Xcode
1. افتح `RouterManager.xcodeproj`.
2. اختر هدف `RouterManager` ثم تبويب **Signing & Capabilities**.
3. فعّل **Automatically manage signing** واختر فريقك (Apple ID / شهادة التوقيع عندك).
4. إذا تعارض المعرف، غيّر **Bundle Identifier** من `com.firas.routermanager` لأي معرف تملكه.
5. وصّل الآيفون واختره وجهة تشغيل ثم **Run** للتجربة المباشرة.

## البناء إلى IPA
الطريقة الرسمية عبر Xcode:
1. اختر وجهة **Any iOS Device (arm64)**.
2. من القائمة: **Product → Archive**.
3. بعد الأرشفة: **Distribute App** ثم اختر نوع التوزيع المناسب لتوقيعك (Ad Hoc / Development / Enterprise) وصدّر الـIPA.

بديل سطر الأوامر على الـMac:
```bash
xcodebuild -project RouterManager.xcodeproj -scheme RouterManager \
  -destination 'generic/platform=iOS' -archivePath build/RouterManager.xcarchive archive
xcodebuild -exportArchive -archivePath build/RouterManager.xcarchive \
  -exportPath build/ipa -exportOptionsPlist ExportOptions.plist
```
(تحتاج ملف `ExportOptions.plist` يطابق طريقة توقيعك وفريقك.)

## حدود صريحة
- لم يُختبر على جهاز فعلي بعد؛ اختلاف طرازات/برمجيات Huawei كبير، وقد تحتاج بعض الطرازات ضبط مسارات أو صيغ دخول.
- جلسة مدير واحدة غالباً: أغلق صفحة الراوتر بالمتصفح إذا فشل الدخول.
- محاولات دخول خاطئة متكررة قد تقفل الحساب مؤقتاً — التطبيق يحدّ المحاولات.
- لا يعمل من بيانات الجوال ولا عن بُعد؛ الشبكة المحلية فقط.
- أيقونة التطبيق مكانها محجوز في `Assets.xcassets` وتحتاج صوراً فعلية قبل النشر.

## تحديث 1.1 — الشكل النهائي وإصلاح appIdName
- رئيسية/خلايا مجاورة/خدمات/إعدادات بخمس طرق عرض وإخفاء شفاف للخانات، أجهزة محفوظة، وضع انتينا.
- كل الميزات مفتوحة بدون اشتراك. تنفيذ فعلي عبر HiLink على واي فاي المودم.
- إصلاح خطأ `No value was provided for the parameter 'appIdName'`: Info.plist مكتمل
  (CFBundleExecutable/Identifier/DisplayName لاتيني)، ملف Entitlements، أيقونة،
  وGitHub Actions يوقّع Ad-hoc مع Entitlements ملموسة ويتحقق بـ codesign قبل ضغط IPA.
- البناء: ارفع المشروع إلى repo `callmefiras/router-manager-ios` ثم Actions →
  Build unsigned IPA → نزّل Artifact `RouterManager-unsigned-ipa` ووقّعه بشهادتك.
