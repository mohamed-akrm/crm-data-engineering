<div dir="rtl">

# DE-001 — File Intake and Initial Data Discovery

## Scenario

استلم الفريق ملفًا واحدًا داخل:

```text
data/incoming/
```

لا يوجد `Business Context` موثوق، ولا `Schema Documentation`، ولا قائمة معروفة بمشاكل الجودة. المطلوب اكتشاف الملف وتوثيق ما يمكن إثباته، مع فصل Facts عن Assumptions.

## Objective

إنشاء `Initial Data Discovery Report` قابل للمراجعة، بدون تصميم OLTP أوGold Schema قبل فهم البيانات.

## Tasks

### 1. File Intake

- تسجيل اسم الملف وحجمه وامتداده.
- إنشاء `SHA-256 Hash` لتثبيت نسخة المصدر.
- تسجيل تاريخ الاستلام وSource URL إذا كان معروفًا.
- عدم تعديل الملف الأصلي.

### 2. Structural Discovery

- اكتشاف Encoding وDelimiter وHeader.
- حساب Rows وColumns.
- تسجيل أسماء الأعمدة كما وصلت.
- استنتاج Initial Data Types بدون تغيير المصدر.
- تسجيل مشاكل Parsing إن وجدت.

### 3. Data Profiling

لكل Column:

- `Null Count` و`Null Percentage`.
- `Distinct Count`.
- `Min / Max` للأرقام والتواريخ.
- أكثر القيم تكرارًا.
- Leading/Trailing Whitespace.
- Duplicate Rows.
- Candidate Keys.
- Invalid Type Patterns.

### 4. Business Inference

- ما الـEntities المحتملة؟
- ما الـBusiness Event الذي يمثله كل صف؟
- ما الـCandidate Grain؟
- ما الحقول التي تبدو Dimensions؟
- ما الحقول التي تبدو Measures؟
- ما الأسئلة التي يجب توجيهها إلى Business Owner؟

### 5. Data Quality Issue Log

لكل مشكلة نسجل:

```text
Issue ID
Column(s)
Evidence
Affected Rows
Business Impact
Assumption
Proposed Rule
Status: Open / Confirmed / Rejected
```

لا نصحح أي قيمة في مرحلة Discovery.

## Deliverables

```text
docs/data-discovery/file-intake.md
docs/data-discovery/schema-profile.md
docs/data-discovery/business-assumptions.md
docs/data-discovery/data-quality-issues.md
scripts/profile_source_file.py أو Notebook مكافئة
```

## Acceptance Criteria

- [ ] Source File لم يتم تعديلها.
- [ ] تم تسجيل Hash وحجم الملف.
- [ ] Row/Column Counts قابلة لإعادة الإنتاج.
- [ ] كل Column لها Profile أساسي.
- [ ] Candidate Grain موثق كـAssumption، وليس Fact غير مثبتة.
- [ ] Business Questions منفصلة عن Technical Findings.
- [ ] Data Quality Issues لها Evidence وأعداد متأثرة.
- [ ] لا توجد Cleaning Rules مطبقة قبل Review.
- [ ] Commits صغيرة وواضحة.
- [ ] Pull Request تحتوي على Summary وValidation Results.

## Out of Scope

```text
Azure implementation changes
OLTP design
Bronze/Silver/Gold processing
Power BI
Machine Learning
```

</div>
