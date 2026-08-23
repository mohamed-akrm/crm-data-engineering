<div dir="rtl">

# CRM Data Engineering V2 - Full Project Handoff

هذا الملف معمول كـ`Project Context` كامل يمكن نسخه أو رفعه إلى Gemini أو أي مساعد آخر. الهدف أنه يشرح المشروع كأنه `video tutorial script`: ماذا فعلنا، لماذا فعلناه، ما الذي تعلمناه، أين نقف الآن، وما الخطوة القادمة.

> مهم: هذا التوثيق لا يحتوي Secrets أو Passwords. لا تكتب `SQL Passwords`, `Connection Strings`, أو `Subscription IDs` كاملة داخل Git.

## 1. فكرة المشروع

نحن نعيد بناء مشروع `CRM Data Engineering` قديم، لكن هذه المرة بطريقة أقرب لأسلوب العمل الحقيقي داخل شركة.

بدل ما نبدأ من Architecture جاهزة أو نستخدم معرفة قديمة عن الـDataset، اتفقنا نمشي كأن شخصا أعطانا ملف CSV واحد فقط وقال: "شوف شغلك". لذلك المنهج الحالي هو:

```text
Unknown Source File
    -> File Intake
    -> Structural Discovery
    -> Data Profiling
    -> Business Inference
    -> Data Quality Review
    -> Architecture Decisions
    -> Implementation
```

المشروع القديم كان فيه فكرة `OLTP` و`OLAP` وAzure Pipeline، لكننا الآن نعيد بناء الفهم بالترتيب الصحيح.

## 2. طريقة التفكير

القاعدة الأساسية:

```text
Evidence before Assumption.
```

يعني لا نقول "هذا العمود Primary Key" إلا لما نثبت ذلك بعدد rows وعدد distinct values. ولا نقول "هذا Dimension" أو "هذا Fact" إلا بعد فهم علاقة الأعمدة والـBusiness Process.

كذلك لا نرفع البيانات الخام إلى Git؛ البيانات تعتبر Operational Data أو قد تكون Sensitive Data. الذي نرفعه هو الكود، التوثيق، SQL scripts، وملفات تتبع العمل.

## 3. مكان المشروع

كان المشروع في Windows هنا:

```text
D:\Azure\CRM_project
```

ثم قررنا أن العمل النشط يكون داخل WSL لأن بيئة Python وConda جاهزة هناك:

```text
/home/akram/projects/crm-project
```

نسخة Windows أصبحت `backup/local source`. النسخة النشطة الآن هي WSL.

## 4. حالة Git الحالية

لم يتم رفع المشروع إلى GitHub بعد.

الـremote الحالي اسمه `origin` لكنه لا يشير إلى GitHub. هو يشير إلى نسخة Windows المحلية:

```text
origin  /mnt/d/Azure/CRM_project
```

الفرع الحالي:

```text
feature/de-001-data-discovery
```

آخر commits الموجودة:

```text
edf999b docs: record source file structure
fb0f44b docs: record source file intake
6a7af1d chore: initialize CRM project and preserve existing checkpoint
```

المطلوب لاحقا عند إنشاء GitHub repo:

```bash
cd ~/projects/crm-project

git remote rename origin windows-backup
git remote add origin https://github.com/<github-username>/<repo-name>.git

git switch -c main windows-backup/main
git push -u origin main

git switch feature/de-001-data-discovery
git push -u origin feature/de-001-data-discovery
```

يفضل إنشاء GitHub repository فاضي بدون `README`, `.gitignore`, أو `LICENSE` حتى لا يحدث conflict في أول push.

## 5. بنية المشروع الحالية

الملفات المهمة:

```text
README.md
.gitignore
docs/
  PROJECT_STATUS.md
  GIT_WORKFLOW.md
  data-discovery/
    file-intake.md
    schema-profile.md
  decisions/
    README.md
  handoff/
    gemini-project-context.md
  reference/
    day-01.md
    crm-data-engineering-v2-full-guide-ar.md
  work-items/
    DE-001-file-intake-and-discovery.md
  worklogs/
    day-01-template.md
sql/
  01_create_source_schema.sql
  02_create_flat_staging.sql
data/
  incoming/
  raw/
  source/
  output/
```

ملفات البيانات داخل `data/incoming`, `data/raw`, `data/source`, و`data/output` مستبعدة من Git عن طريق `.gitignore`، مع السماح بملفات `.gitkeep` فقط.

## 6. البيانات المستلمة

الملف الأساسي:

```text
data/incoming/crm_sales_flat.csv
```

معلومات `File Intake`:

| Field | Value |
|---|---|
| `File Name` | `crm_sales_flat.csv` |
| `Extension` | `.csv` |
| `Size` | `1,199,406 bytes` |
| `Approximate Size` | `1.14 MiB` |
| `Local Intake Time` | `2026-08-20 14:31:42` |
| `File Last Modified` | `2026-08-19 23:53:07` |
| `Source URL` | Unknown |
| `Business Owner` | Unknown |
| `Data Classification` | Unknown |

تم حساب `SHA-256` لضمان أن الملف لم يتغير أثناء النقل:

```text
88374FCFE735DFB65C05A40D50DA643125A6DA557978F654959BC2673BE2727D
```

بعد نسخه إلى WSL، تم التأكد أن نفس hash ظهر مرة أخرى:

```text
88374fcfe735dfb65c05a40d50da643125a6da557978f654959bc2673be2727d
```

اختلاف الحروف capital/small في hash لا يغير القيمة.

## 7. لماذا بدأنا بـPowerShell ثم انتقلنا إلى Python

استخدمنا PowerShell في البداية لأنه مناسب لـ`File Intake`:

- التأكد من وجود الملف.
- معرفة الحجم والتواريخ.
- حساب `SHA-256`.
- قراءة أول bytes لمعرفة وجود `BOM`.
- عد السطور بسرعة بدون بناء كود كامل.

ثم انتقلنا إلى Python/pandas لأن المرحلة القادمة هي `Data Profiling`، وهذا يحتاج كود قابل للتكرار، وليس أوامر يدوية فقط.

الفرق:

| Tool | Use Case |
|---|---|
| `PowerShell` | فحص سريع على مستوى الملف ونظام التشغيل |
| `Python` | Profiling قابل للتكرار |
| `pandas` | قراءة CSV وتحليل columns/nulls/unique values |
| `SQL` | Modeling, validation, joins, constraints |
| `ADF` | Orchestration and data movement |
| `Synapse Serverless` | Query Parquet/lake data بدون dedicated compute |

## 8. Structural Discovery الذي تم

تم التأكد أن الملف:

```text
Encoding: Valid UTF-8 without BOM
Delimiter: Comma
Header: Present
Physical Lines: 8801
Parsed Data Rows: 8800
Columns: 18
```

الأعمدة الموجودة:

```text
opportunity_id
sales_agent
manager
regional_office
product
series
sales_price
account
sector
year_established
revenue
employees
office_location
subsidiary_of
deal_stage
engage_date
close_date
close_value
```

حتى الآن لم نثبت business meaning النهائي لكل عمود. فقط سجلنا بنية الملف.

## 9. بيئة Python داخل WSL

داخل WSL:

```text
User: akram
Home: /home/akram
Conda: 26.1.1
Python system: python3 3.12.3
```

تم استخدام Conda environment:

```text
crm-de
```

والتحقق منها:

```text
Python 3.12.13
pandas 3.0.5
```

الخطوة القادمة هي إنشاء script:

```text
scripts/profile_source_file.py
```

وظيفته:

- قراءة `data/incoming/crm_sales_flat.csv`.
- طباعة `shape`.
- طباعة أسماء الأعمدة.
- حساب `missing values`.
- حساب `unique values`.
- اكتشاف duplicates.
- توليد output مؤقت داخل `data/output/`.

## 10. Azure Checkpoint الموجود

قبل تغيير طريقة العمل إلى discovery-first، تم تنفيذ جزء من Azure setup. لن نحذفه، لكن سنعامله كـExisting Checkpoint ونراجعه لاحقا.

الموارد الموجودة:

| Resource | Name / State |
|---|---|
| `Resource Group` | `rg-crm-de-v2` |
| `Storage Account` | `stcrmdev98` |
| `ADLS Gen2 Filesystem` | `crm` |
| `Synapse Workspace` | `syn-crm-de-v2-98` |
| `Azure SQL Server` | `sql-crm-de-v2-98` |
| `Azure SQL Database` | `sqldb-crm-source` |
| `Azure Data Factory` | موجود، الاسم يحتاج تسجيل مؤكد |

داخل ADLS تم تجهيز folders:

```text
landing/
bronze/
silver/
gold/
```

تم تحميل الملف إلى `landing`.

## 11. Azure SQL وADF Checkpoint

تم إنشاء schema/tables في Azure SQL:

```text
stg.accounts
stg.products
stg.sales_pipeline
stg.sales_teams
stg.crm_sales_flat

crm.accounts
crm.deal_stages
crm.managers
crm.product_series
crm.products
crm.regional_offices
crm.sales_agents
crm.sales_opportunities
crm.sectors
```

تم تشغيل ADF pipeline:

```text
PL_BOOTSTRAP_FLAT_TO_SQL
```

والـCopy Activity:

```text
CP_Landing_CrmFlat_To_Staging
```

النتيجة في SQL:

```text
row_count: 8800
distinct_opportunities: 8800
gtxpro_rows: 1480
missing_account_rows: 1425
missing_load_timestamp: 0
```

هذه النتائج تعتبر `observations` وليست cleaning decisions. لم نقرر بعد كيف نتعامل مع هذه الحالات.

## 12. مشاكل واجهتنا وحلها

### Synapse region issue

ظهر خطأ أثناء إنشاء Synapse/SQL في بعض المناطق:

```text
SqlServerRegionDoesNotAllowProvisioning
```

المعنى أن المنطقة لا تقبل إنشاء SQL server لهذا الاشتراك في ذلك الوقت. تم اختيار منطقة أخرى مناسبة للـFree Trial.

### Workspace validation failed

ظهر:

```text
Workspace request validation failed
```

تم التعامل معه بمراجعة إعدادات Synapse والـregion والـstorage والـterms.

### Serverless SQL cost

ظهر تقدير:

```text
Serverless SQL est. cost/TB: 5 USD
```

تم توضيح أن `Serverless SQL` يحاسب على كمية البيانات المقروءة، وليس لأنه SQL Pool شغال طوال الوقت. حجم المشروع صغير، لكن يجب دائما استخدام budget alerts.

### Firewall issue

ظهر خطأ:

```text
Client IP address is not allowed to access the server
```

تم حل المشكلة بإضافة client IP rule / تعديل firewall access.

### ADF mapping source empty

ظهر أثناء validation:

```text
Mapping source is empty
```

كان الـpreview يقرأ البيانات، لكن mapping validation لم يكن يرى الـsource بالشكل المتوقع. تم تعديل الإعدادات حتى نجح الـpipeline.

## 13. المفاهيم التي طبقناها حتى الآن

طبقنا أو بدأنا تطبيق:

- `Git Workflow`
- `Branch-based Development`
- `Small Commits`
- `Work Items`
- `File Intake`
- `Data Discovery`
- `Data Profiling`
- `Data Lineage`
- `Data Lake Zones`
- `Landing / Bronze / Silver / Gold`
- `Azure SQL Staging`
- `ADF Copy Pipeline`
- `Firewall and Network Access`
- `Serverless SQL`
- `Hash-based File Integrity`
- `UTF-8 Encoding Validation`
- `Documentation as Work`

## 14. ما الذي لم نفعله بعد

لم نكمل بعد:

- Python profiling script.
- Business inference من البيانات.
- Data quality rules.
- Cleaning plan.
- Normalized OLTP model review.
- Bronze/Silver/Gold implementation.
- Synapse Serverless external views.
- Star Schema final design.
- Power BI model.
- Final README portfolio version.
- GitHub remote upload.

## 15. الخطة القادمة

### Day A - Discovery and Profiling

الهدف: نثبت فهم الملف بدليل.

Tasks:

```text
1. Create scripts/profile_source_file.py
2. Run pandas profiling
3. Document missing values and unique values
4. Identify candidate keys
5. Infer possible entities
6. Write questions/assumptions
7. Commit the work
```

Expected commit examples:

```bash
git add scripts/profile_source_file.py docs/data-discovery/
git commit -m "feat: add reusable source profiling script"
git commit -m "docs: add initial data profiling findings"
```

### Day B - Modeling and Implementation Resume

الهدف: نربط الـDiscovery بالـArchitecture.

Tasks:

```text
1. Decide OLTP normalized entities
2. Decide OLAP star schema
3. Define cleaning rules
4. Review existing SQL scripts
5. Update or create SQL implementation
6. Continue Azure pipeline toward Bronze/Silver/Gold
7. Document each decision as ADR
```

Expected outputs:

```text
crm normalized tables
bronze parquet files
silver cleaned data
gold dimensions and facts
serverless SQL views
final documentation
```

## 16. كيف تكمل من هنا مع أي مساعد

ابدأ بهذه الجملة:

```text
I am rebuilding a CRM Data Engineering project using a discovery-first workflow.
Read docs/handoff/gemini-project-context.md first.
Do not reveal dataset business conclusions too early.
Guide me step by step like a real data engineering project.
I want to write documentation and commit changes as I go.
Current active repo path is /home/akram/projects/crm-project inside WSL.
```

ثم اطلب الخطوة التالية:

```text
Help me create a pandas profiling script for data/incoming/crm_sales_flat.csv,
explain each part, run it, document the findings, then commit the changes.
```

## 17. Current Standing

نحن الآن في منتصف `DE-001`.

تم:

```text
File Intake
Encoding check
Structural discovery
WSL migration
Conda/pandas setup
Initial Git workflow
Azure checkpoint preserved
```

التالي مباشرة:

```text
Create pandas profiling script
Run profiling
Document findings
Push repository to GitHub
```

</div>
