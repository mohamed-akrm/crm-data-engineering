<div dir="rtl">

# CRM Data Engineering Project

مشروع تدريبي يُنفذ بأسلوب قريب من عمل فريق `Data Engineering` حقيقي: نبدأ من ملف مجهول، نسجل Facts وAssumptions، ونبني الحل تدريجيًا عبر `Work Items`, `Branches`, `Commits` و`Pull Requests`.

## Active Workflow

```text
Unknown Source File
    ↓
File Intake
    ↓
Structural Discovery
    ↓
Data Profiling
    ↓
Business Inference
    ↓
Data Quality Review
    ↓
Architecture Decisions
    ↓
Implementation
```

لا نبدأ من Architecture أوCleaning Rules جاهزة. كل قرار يجب أن يعتمد على Evidence موثقة.

## Current Work Item

- [DE-001 — File Intake and Initial Data Discovery](docs/work-items/DE-001-file-intake-and-discovery.md)

## Project Tracking

- [Project Status](docs/PROJECT_STATUS.md)
- [Git Workflow](docs/GIT_WORKFLOW.md)
- [Day 01 Work Log Template](docs/worklogs/day-01-template.md)
- [Architecture Decision Records](docs/decisions/README.md)
- [Data Discovery Workspace](docs/data-discovery/README.md)

## Local Data

الملف المطلوب اكتشافه موجود محليًا داخل:

```text
data/incoming/
```

مجلد `data/incoming` مستبعد من Git افتراضيًا. في بيئة العمل الحقيقية لا نرفع Operational Data أوSensitive Data إلى Repository بدون سياسة واضحة.

## Existing Checkpoint

هناك Azure Environment وBootstrap SQL/ADF تم تنفيذهما قبل تغيير أسلوب العمل. لم يتم حذفهما، لكن لن نبني فوقهما خطوة جديدة قبل إكمال Discovery Review.

ملفات التحليل السابق محفوظة داخل:

```text
docs/reference/
```

هذه الملفات تحتوي على إجابات مسبقة؛ لا تُستخدم أثناء `DE-001`، وإنما تُفتح بعده كـPeer Review.

ملفات `sql/` الحالية تمثل Existing Implementation Checkpoint وسنراجعها لاحقًا مقابل نتائج Discovery بدل افتراض أنها صحيحة تلقائيًا.

## Repository Rule

```text
D:\Azure\CRM_project = Local Git Repository
GitHub Repository     = Remote origin
```

لا نحتاج نسخة محلية ثانية للـGit.

</div>
