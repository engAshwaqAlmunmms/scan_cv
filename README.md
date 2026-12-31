<div align="center">

<img src="ScanCV/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="120" alt="Scan CV icon">

# Scan CV

**ارفع سيرتك مرة واحدة، واستخدم بياناتك في كل تقديم.**

Add your CV once. Use your data in every job application.

</div>

<p align="center">
<img src="docs/screenshots/ar-home.png" width="24%" alt="الصفحة الرئيسية">
<img src="docs/screenshots/ar-review.png" width="24%" alt="مراجعة البيانات">
<img src="docs/screenshots/ar-job-forms.png" width="24%" alt="نماذج التقديم">
<img src="docs/screenshots/en-review.png" width="24%" alt="Review in English, dark mode">
</p>

<div dir="rtl">

## عن التطبيق

يقرأ Scan CV سيرتك الذاتية ويحوّلها إلى ملف مهني واحد تعدّله وتحفظه، ثم تستخدمه في نماذج التقديم أو تصدّره بالصيغة التي تحتاجها. الملف المهني هو الأساس، وPDF مجرد طريقة لمشاركته.

## المميزات

- **رفع السيرة:** ملفات PDF وDOCX وDOC، أو مسح سيرة ورقية بالكاميرا. يدعم السحب والإفلات والملفات متعددة الصفحات.
- **التحليل:** يستخرج البيانات الشخصية والخبرات والتعليم والمهارات والشهادات والمشاريع، بالعربية والإنجليزية.
- **المراجعة:** السيرة الأصلية بجانب بياناتها، مع درجة الثقة لكل حقل وتمييز ما يحتاج مراجعة.
- **الملف المهني:** لا تُستبدل بياناتك المحفوظة إلا بموافقتك، وكل حفظ يُبقي نسخة سابقة ترجع لها.
- **نماذج التقديم:** حقول Workday وGreenhouse وLever وiCIMS وTaleo، قابلة للتعديل والنسخ.
- **التصدير:** ملف PDF بنص حقيقي وروابط تعمل، وJSON وCSV، والمشاركة عبر أي تطبيق على جهازك.

## الخصوصية

كل شيء يتم على جهازك. لا يوجد خادم ولا حساب، ولا يستخدم التطبيق الإنترنت.

</div>

## How the analysis works

1. **Reading.** PDFKit reads text PDFs. Vision reads scans. DOCX and DOC files are read by small readers inside the app, built on Compression and XMLParser.
2. **Structure.** A built-in analyzer finds sections, dates, jobs and contacts. It works on every supported device, in Arabic and English.
3. **Understanding.** On iOS 26 or later, with Apple Intelligence available for the CV's language, Apple's on-device model checks and improves the result. The app says which analyzer it used.
4. **Checking.** Model output that can't be found in the CV is dropped. Suggested text is always labeled and never treated as a fact.

## Technology

SwiftUI, SwiftData, PDFKit, Vision, VisionKit, NaturalLanguage, Foundation Models, TextKit and QuickLook. No third-party packages.

| Folder | What it does |
| --- | --- |
| `Model` | The master profile, field descriptions and merging |
| `Documents` | Reading PDF, DOCX, DOC and scans |
| `Analysis` | Both analyzers and the check against the original text |
| `Review`, `Profile` | Reviewing, editing and change history |
| `ATS` | Job form fields and mapping |
| `Export` | PDF, JSON, CSV and sharing |

## Run it

Open `ScanCV.xcodeproj` in Xcode 26 or later, choose your team under Signing & Capabilities, and run. The app supports iOS 17 and later.

## Known limits

- Job forms start from each system's common fields. Employers change their forms, so check them against the one in front of you.
- Unusual layouts can be read in the wrong order. Low-confidence fields are marked for review.
- Apple Intelligence needs a supported device. Its language support depends on the device and iOS version.
- The browser extension is planned but not built. See [the plan](docs/BROWSER_EXTENSION.md).

The CVs in the tests and screenshots describe fictional people.
