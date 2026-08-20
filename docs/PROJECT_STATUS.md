<div dir="rtl">

# Project Status

**طريقة العمل الحالية:** `Discovery-first` مع الحفاظ على Azure Checkpoint الموجود.

## السيناريو

وصل إلى الفريق ملف بيانات واحد بدون `Business Context` أو`Data Contract` مكتمل. المطلوب أن نبدأ من `File Intake`، نكتشف محتواه، نوثق افتراضاتنا وأسئلتنا، ثم نصمم الحل بناءً على Evidence بدل القفز إلى Architecture جاهزة.

## القاعدة الأساسية

لا ننفذ خطوة Cloud جديدة قبل وجود:

1. `Work Item` واضح.
2. `Branch` مخصصة.
3. تحليل أو قرار موثق.
4. `Acceptance Criteria` قابلة للتحقق.
5. Commit صغير يشرح التغيير.

## Existing Azure Checkpoint

تم تنفيذ Bootstrap سابقًا، ولن نحذفه أو نعيده بلا سبب:

- Azure Resources الأساسية موجودة.
- ملف المصدر موجود في ADLS Landing.
- ADF Bootstrap Pipeline منشورة.
- Azure SQL Staging تحتوي على البيانات المحملة.
- SQL DDL الحالية محفوظة في المستودع.

سنتعامل مع هذا كـ`Existing Environment`، ونعيد بناء التحليل والتوثيق بالترتيب الصحيح قبل استكمال OLTP/Bronze/Silver/Gold.

## Current Work Item

```text
DE-001 — File Intake and Initial Data Discovery
```

## Current Gate

```text
No additional Azure implementation
until DE-001 discovery review is complete.
```

</div>
