<div dir="rtl">

# CRM Data Engineering V2 — التوثيق الكامل وخطة الإكمال

**آخر تحديث:** 20 أغسطس 2026  
**الحالة الحالية:** اكتمل `Bootstrap Ingestion` من `ADLS Landing` إلى `Azure SQL Staging`، وتم التحقق من تحميل 8,800 فرصة بيع بدون فقد أو تكرار.  
**الهدف النهائي:** بناء `End-to-End Batch Data Pipeline` يبدأ من مصدر `CRM OLTP`، يمر عبر `Bronze / Silver / Gold`، وينتهي بـ`Serverless SQL Analytics` وواجهة `Power BI` اختيارية.

---

## 1. ملخص تنفيذي

المشروع يحول بيانات مبيعات `CRM` إلى منصة تحليلات متكاملة على `Azure`.

القصة الأساسية للمشروع هي:

```text
Flat CRM CSV
    ↓
Azure SQL Staging
    ↓
Normalized OLTP Model
    ↓
Azure Data Factory
    ↓
ADLS Gen2 / Bronze / Parquet
    ↓
Azure Synapse + PySpark
    ↓
Silver / Cleaned and Conformed Data
    ↓
Gold / Star Schema
    ↓
Built-in Serverless SQL
    ↓
Power BI (Optional)
```

الجزء المنفذ حتى الآن هو:

```text
crm_sales_flat.csv
    ↓ Upload
ADLS Gen2 / crm / landing
    ↓ ADF Copy Activity
Azure SQL / stg.crm_sales_flat
    ↓ Validation
8,800 rows loaded successfully
```

الخطوة التالية مباشرة هي تحويل `stg.crm_sales_flat` إلى نموذج `OLTP` منظم، ثم استخراج جداول `OLTP` إلى `Bronze`.

---

## 2. لماذا أعدنا بناء المشروع؟

النسخة القديمة كانت قوية من ناحية الفكرة؛ لأنها جمعت بين:

- `Normalization`
- `Azure Data Factory`
- `Azure Data Lake`
- `Parquet`
- `Azure Synapse`
- `PySpark`
- `Medallion Architecture`
- `Dimensional Modeling`
- `Power BI`
- `Machine Learning` و`MLflow`

لكن تحليل النسخة القديمة كشف مشاكل في التنفيذ:

1. نتيجة `Silver Cleaning` لم تكن تُحفظ بصورة صحيحة بسبب التعامل الخاطئ مع `Immutable Spark DataFrames` داخل `for loop`.
2. بعض علاقات `FactSales` كانت مبنية على مساواة مفاتيح لا تمثل نفس الـBusiness Entity.
3. تم توليد بعض `Foreign Keys` والأسعار والتواريخ عشوائيًا.
4. `DimTime` كانت تحتوي على عدد محدود من التواريخ العشوائية بدل `Continuous Calendar`.
5. تواريخ `SCD` كانت عشوائية، ولذلك لم تكن تمثل `Historical Tracking` حقيقيًا.
6. نموذج `Machine Learning` كان معرضًا لـ`Target Leakage` بسبب استخدام `close_value` عند التنبؤ بـ`Won / Lost`.
7. هدف الـ`README` لم يكن متطابقًا مع هدف نموذج الـ`ML` الفعلي.
8. المستودع لم يكن `Reproducible` بالكامل؛ فقد كانت تنقصه ملفات المصدر وبعض تعريفات `DDL` و`ADF` وإعدادات التشغيل.

هدف `V2` ليس نسخ المشروع القديم، بل الاحتفاظ بالـArchitecture الجيدة وإصلاح الـData Lineage والـGrain والـKeys والـCleaning والـTesting.

---

## 3. Business Understanding

### 3.1 مشكلة العمل

الشركة الافتراضية تبيع أجهزة `Computer Hardware` لشركات أخرى. نظام `CRM` يسجل فرص البيع، وتحتاج الإدارة إلى الإجابة عن أسئلة مثل:

- ما `Total Revenue` الناتج من الصفقات الرابحة؟
- ما `Win Rate`؟
- من أفضل `Sales Agents` و`Managers`؟
- ما أفضل `Products` و`Regional Offices`؟
- كيف يتغير الأداء حسب الشهر أو الربع السنوي؟
- ما متوسط قيمة الصفقة الرابحة `Average Deal Size`؟
- ما متوسط مدة إغلاق الصفقة `Sales Cycle Duration`؟

### 3.2 أهم Business Entities

| المصطلح | معناه داخل المشروع |
|---|---|
| `Account` | الشركة العميلة الحالية أو المحتملة |
| `Sales Agent` | مندوب المبيعات المسؤول عن الفرصة |
| `Manager` | مدير مجموعة من مندوبي المبيعات |
| `Regional Office` | المنطقة التنظيمية لفريق المبيعات |
| `Product` | المنتج المعروض للبيع |
| `Opportunity` | محاولة بيع منتج إلى `Account` بواسطة `Sales Agent` |
| `Deal Stage` | حالة الفرصة: `Prospecting`, `Engaging`, `Won`, `Lost` |
| `Engage Date` | تاريخ بدء التفاعل الفعلي مع العميل |
| `Close Date` | تاريخ حسم الفرصة |
| `Close Value` | الإيراد الفعلي للفرصة الرابحة |

### 3.3 أهم قاعدة في المشروع: Fact Grain

> **Grain of FactSales = One row per Sales Opportunity.**

كل صف في `FactSales` يجب أن يعود إلى `opportunity_id` واحد حقيقي. لا يجوز توليد منتج أو حساب أو مندوب أو تاريخ عشوائي داخل الـFact.

---

## 4. مصدر البيانات وData Profiling

مصدر البيانات هو `Maven Analytics — CRM Sales Opportunities`.

الملفات المرجعية الأصلية محفوظة محليًا بدون تعديل داخل `data/raw`:

| الملف | عدد الصفوف | المفتاح المنطقي |
|---|---:|---|
| `accounts.csv` | 85 | `account` |
| `products.csv` | 7 | `product` |
| `sales_teams.csv` | 35 | `sales_agent` |
| `sales_pipeline.csv` | 8,800 | `opportunity_id` |
| `data_dictionary.csv` | Reference | لا يوجد |

### 4.1 توزيع Deal Stages

| `Deal Stage` | عدد الفرص |
|---|---:|
| `Prospecting` | 500 |
| `Engaging` | 1,589 |
| `Won` | 4,238 |
| `Lost` | 2,473 |
| **الإجمالي** | **8,800** |

مؤشرات المصدر:

- `Won Revenue = 10,005,534`
- `Average Won Deal = 2,360.91`
- فترة `engage_date`: من 2016-10-20 إلى 2017-12-27.
- فترة `close_date`: من 2017-03-01 إلى 2017-12-31.

### 4.2 Data Quality Baseline

نتائج الفحص الأولي:

- لا توجد `Duplicate Primary Keys` في الملفات الأربعة.
- كل `Sales Agent` مستخدم في `sales_pipeline` موجود في `sales_teams`.
- كل `Account` غير فارغ مستخدم في `sales_pipeline` موجود في `accounts`.
- لا توجد قيمة `close_value` سالبة.
- لا يوجد `close_date` أقدم من `engage_date`.
- كل صف `Won` له قيمة إغلاق موجبة.
- الفرص المفتوحة لا تحتوي على `close_date` أو `close_value`.

### 4.3 Semantic NULLs

ليست كل قيمة `NULL` خطأ. معنى القيمة يعتمد على `Deal Stage`:

| الحقل | عدد القيم الفارغة | التفسير |
|---|---:|---|
| `account` | 1,425 | فرص مفتوحة لم ترتبط بحساب بعد: 337 `Prospecting` و1,088 `Engaging` |
| `engage_date` | 500 | جميعها `Prospecting` ولم تبدأ مرحلة التفاعل |
| `close_date` | 2,089 | جميعها `Prospecting` أو `Engaging` ولم تغلق |
| `close_value` | 2,089 | الفرص المفتوحة لا تملك قيمة إغلاق |
| `subsidiary_of` | 70 من 85 Account | أغلب الشركات ليست Subsidiaries |

القاعدة: لا نستبدل كل `NULL` بصفر أو نص افتراضي؛ بل نطبق `Business Rule` مناسبًا لكل حقل ومرحلة.

### 4.4 مشاكل الجودة المعروفة

#### Product Name Mismatch

```text
Product Master:  GTX Pro
Sales Pipeline:  GTXPro
```

المشكلة موجودة في 1,480 فرصة، وتمنع الربط المباشر مع `Product Master`.

قاعدة الإصلاح المخطط لها في `Silver`:

```text
GTXPro -> GTX Pro
```

#### Sector Typo

يوجد اسم قطاع:

```text
technolgy
```

وسيتم توحيده في `Silver` إلى:

```text
technology
```

لن نغير الملفات الخام؛ سنوثق التصحيح ونطبقه في طبقة التحويل.

---

## 5. إنشاء Flat Source يعيد قصة المشروع الأصلية

المشروع القديم بدأ تقريبًا من ملف واحد `Denormalized`. لذلك أنشأنا:

```text
data/source/crm_sales_flat.csv
```

تم تكوينه ببدء الـJoin من `sales_pipeline` ثم إضافة بيانات:

- `sales_teams`
- `products`
- `accounts`

استخدمنا `Left Join` للمحافظة على كل فرص البيع، حتى لو فشل ربط بعض الأبعاد.

نتيجة الملف:

- 8,800 صف.
- 18 عمودًا.
- لا يوجد `Duplicate opportunity_id`.
- 1,480 صفًا له `series / sales_price` فارغان بسبب `GTXPro`.
- 1,425 صفًا له بيانات `Account` فارغة بسبب `Semantic NULL` في المصدر.
- حجم الملف الحالي يقارب 1.2 MB.

### 5.1 أعمدة Flat Source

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

### 5.2 لماذا لم نصلح البيانات أثناء إنشاء الملف؟

لأننا نريد الاحتفاظ بـ`Data Lineage` واضح:

```text
Source issue
    ↓ preserved
Landing / Staging / Bronze
    ↓ documented transformation
Silver correction
```

لو أصلحنا القيم قبل تسجيلها في الطبقات الخام فلن نتمكن من إثبات الفرق بين `Source Data` و`Cleaned Data`.

---

## 6. Architecture

### 6.1 Bootstrap Flow المنفذ

هذا مسار تأسيسي لتكوين الـOLTP من الملف الواحد، وليس اتجاه الـProduction Pipeline النهائي:

```mermaid
flowchart LR
    A["Flat CRM CSV"] --> B["ADLS Landing"]
    B --> C["ADF Copy Activity"]
    C --> D["Azure SQL Staging"]
    D --> E["Normalized OLTP — Next Step"]
```

### 6.2 Target End-to-End Flow

بعد بناء الـOLTP، يصبح اتجاه البيانات الأساسي:

```mermaid
flowchart LR
    A["Azure SQL OLTP"] --> B["ADF Metadata-driven Ingestion"]
    B --> C["ADLS Bronze / Parquet"]
    C --> D["Synapse PySpark Cleaning"]
    D --> E["ADLS Silver / Parquet"]
    E --> F["PySpark Dimensional Modeling"]
    F --> G["ADLS Gold / Star Schema"]
    G --> H["Built-in Serverless SQL"]
    H --> I["Power BI — Optional"]
```

### 6.3 وظيفة كل Layer

| Layer | الوظيفة | هل يتم تعديل Business Data؟ |
|---|---|---|
| `Landing` | استقبال الملف كما تم رفعه | لا |
| `Staging` | تحميل مؤقت مع `Schema Enforcement` أولي | لا يوجد Business Cleaning |
| `OLTP` | تمثيل النظام التشغيلي في نموذج `3NF` | تنظيم العلاقات فقط |
| `Bronze` | Snapshot خام من جداول الـOLTP بصيغة `Parquet` | لا |
| `Silver` | `Cleaning`, `Standardization`, `Validation`, `Conformance` | نعم وبقواعد موثقة |
| `Gold` | `Star Schema` ومقاييس جاهزة للتحليل | نعم، تحويل تحليلي |
| `Serving` | الاستعلام عبر `Serverless SQL` أو `Power BI` | لا، استهلاك فقط |

---

## 7. OLTP مقابل OLAP

| المقارنة | `OLTP` | `OLAP / Gold` |
|---|---|---|
| الهدف | تشغيل وتسجيل العمليات | التحليل وإعداد التقارير |
| التصميم | `Normalized / 3NF` | `Denormalized / Star Schema` |
| نمط الاستعلام | Inserts وUpdates وقراءة صفوف محددة | Aggregations وJoins تحليلية |
| التكرار | نقلل `Redundancy` | نقبل بعض `Redundancy` لتبسيط التحليل |
| المفاتيح | `Primary Keys` و`Foreign Keys` تشغيلية | `Surrogate Keys` داخل Dimensions وFacts |
| مثال | `crm.accounts`, `crm.products` | `DimAccount`, `DimProduct`, `FactSales` |

لا يوجد تناقض بين فصل `Sector` عن `Account` في `OLTP` ثم إعادة `Sector Name` داخل `DimAccount` في `Gold`. لكل نموذج هدف مختلف.

---

## 8. أهم Design Decisions وطريقة التفكير

| القرار | السبب |
|---|---|
| البدء بملف `Flat CSV` واحد | لإعادة قصة المشروع الأصلية وتطبيق `Normalization` فعليًا بدل البدء من جداول منظمة مسبقًا |
| الاحتفاظ بالملفات الأصلية داخل `data/raw` | لضمان `Reproducibility` والرجوع إلى `Reference / Master Data` عند الحاجة |
| استخدام `stg.crm_sales_flat` قبل `crm.*` | فصل `Raw Ingestion` عن `Relational Modeling` وتسهيل إعادة التحميل والتحقق |
| عدم تنفيذ Cleaning في `Landing / Bronze` | المحافظة على `Raw Fidelity` و`Data Lineage` |
| تنفيذ Cleaning في `Silver` | تجميع كل قواعد الجودة والتحويل في طبقة واحدة قابلة للاختبار |
| استخدام `Left Join` عند بناء الملف المسطح | عدم فقد أي `Sales Opportunity` بسبب Dimension غير متطابقة أو Account مفقود |
| جعل `product_id` و`account_id` قابلين لـ`NULL` في OLTP Opportunities | حفظ المشكلة الأصلية بدل اختراع علاقة غير حقيقية |
| الاحتفاظ بـ`source_product_name` | دعم `Traceability` وإثبات أن `GTXPro` كانت القيمة القادمة من المصدر |
| استخدام `Parquet` في Bronze/Silver/Gold | `Columnar`, compressed, مناسب لـSpark وServerless Analytics |
| استخدام `Built-in Serverless SQL` | الدفع حسب البيانات المقروءة وعدم حجز `Dedicated SQL Pool` |
| عدم إنشاء `Dedicated SQL Pool` | غير ضروري لحجم بيانات صغير وسيضيف تكلفة ثابتة أو أعلى |
| استخدام `Managed Identity` مع ADLS | عدم تخزين Storage Keys وتقليل إدارة Credentials |
| استخدام `SQL Authentication` مؤقتًا مع Azure SQL | تسريع الـBootstrap؛ تحسينه لاحقًا إلى `Managed Identity / Key Vault` |
| استخدام `DELETE` قبل Bootstrap Copy | جعل التحميل `Idempotent` ومنع تكرار الصفوف عند إعادة التشغيل |
| عدم ربط `loaded_at_utc` في ADF Mapping | ترك `DEFAULT SYSUTCDATETIME()` داخل SQL يولد وقت التحميل الحقيقي |
| ترك أعمدة CSV كـ`String` | الـCSV لا يحمل Data Types؛ جدول SQL يطبق التحويل و`Schema Enforcement` |
| تثبيت Fact Grain قبل بناء Gold | منع أخطاء النسخة القديمة في الـJoins والمفاتيح العشوائية |
| بناء `Continuous DimDate` | تصحيح مشكلة التواريخ العشوائية وتمكين التحليل الزمني الصحيح |
| إنشاء Budget وتنبيهات قبل Compute | تطبيق `FinOps` وتقليل احتمالات التكلفة غير المتوقعة |

---

## 9. Azure Resources الحالية

| Resource | الاسم / الإعداد | المنطقة | الحالة |
|---|---|---|---|
| `Subscription` | Azure Free Account / Free Trial Credit | — | Active |
| `Budget` | 20 USD شهريًا مع Alerts | Subscription Scope | Configured |
| `Resource Group` | `rg-crm-de-v2` | West Europe | Created |
| `ADLS Gen2` | `stcrmdev98` | West Europe | Created |
| `Container / File System` | `crm` | West Europe | Created |
| `Data Factory` | موجود داخل `rg-crm-de-v2`؛ اسم الـResource لم يظهر في سجل التنفيذ المحلي ويجب تسجيله عند عمل Export نهائي | حسب الإنشاء | Created |
| `Synapse Workspace` | `syn-crm-de-v2-98` | Australia East | Succeeded |
| `Built-in SQL Endpoint` | `syn-crm-de-v2-98-ondemand.sql.azuresynapse.net` | Australia East | Available |
| `Azure SQL Logical Server` | `sql-crm-de-v2-98` | حسب الإنشاء | Created |
| `Azure SQL Database` | `sqldb-crm-source` | حسب الإنشاء | Free Offer Active |

### 9.1 ADLS Folder Structure

```text
crm/
├── landing/
│   └── crm_sales_flat.csv
├── bronze/
├── silver/
└── gold/
```

### 9.2 ملاحظة Region مهمة

تم إنشاء `Synapse Workspace` في `Australia East` لأن اشتراك `Free Trial` رفض إنشاء الـSQL Server الداخلي المطلوب للـWorkspace في بعض المناطق، ومنها `West Europe`.

لكن `Storage Account` موجود في `West Europe`. لذلك تشغيل `Synapse` على ملفات `ADLS` قد ينتج عنه `Cross-region Data Transfer` وLatency إضافية. حجم البيانات الحالي صغير جدًا، ولذلك الأثر المالي محدود، لكن يجب توثيق القرار وعدم استخدامه كنمط Production مثالي.

في `Production` يفضل وضع `Synapse` و`ADLS` في نفس الـRegion.

---

## 10. SQL Schemas التي تم إنشاؤها

تم تشغيل:

```text
sql/01_create_source_schema.sql
sql/02_create_flat_staging.sql
```

### 10.1 Staging Tables

```text
stg.accounts
stg.products
stg.sales_pipeline
stg.sales_teams
stg.crm_sales_flat
```

### 10.2 Normalized OLTP Tables

```text
crm.sectors
crm.accounts
crm.product_series
crm.products
crm.regional_offices
crm.managers
crm.sales_agents
crm.deal_stages
crm.sales_opportunities
```

إجمالي الجداول المنشأة حاليًا:

```text
5 Staging Tables + 9 OLTP Tables = 14 Tables
```

### 10.3 Dependency Order في OLTP

```mermaid
flowchart TD
    S["crm.sectors"] --> A["crm.accounts"]
    A --> A
    PS["crm.product_series"] --> P["crm.products"]
    RO["crm.regional_offices"] --> M["crm.managers"]
    M --> SA["crm.sales_agents"]
    SA --> O["crm.sales_opportunities"]
    P --> O
    A --> O
    DS["crm.deal_stages"] --> O
```

العلاقة الذاتية في `crm.accounts` تمثل `parent_account_id` للشركات التابعة.

### 10.4 Flat Staging Data Types

جدول `stg.crm_sales_flat` يحتوي على 19 عمودًا:

| العمود | SQL Data Type |
|---|---|
| `opportunity_id` | `nvarchar(20)` |
| `sales_agent` | `nvarchar(100)` |
| `manager` | `nvarchar(100)` |
| `regional_office` | `nvarchar(50)` |
| `product` | `nvarchar(100)` |
| `series` | `nvarchar(50) NULL` |
| `sales_price` | `decimal(18,2) NULL` |
| `account` | `nvarchar(100) NULL` |
| `sector` | `nvarchar(50) NULL` |
| `year_established` | `smallint NULL` |
| `revenue` | `decimal(18,2) NULL` |
| `employees` | `int NULL` |
| `office_location` | `nvarchar(100) NULL` |
| `subsidiary_of` | `nvarchar(100) NULL` |
| `deal_stage` | `nvarchar(30)` |
| `engage_date` | `date NULL` |
| `close_date` | `date NULL` |
| `close_value` | `decimal(18,2) NULL` |
| `loaded_at_utc` | `datetime2(0)` مع `DEFAULT SYSUTCDATETIME()` |

الجداول تستخدم `Primary Keys`, `Foreign Keys`, `Unique Constraints`, `Check Constraints` وData Types مناسبة لتطبيق `Referential Integrity` و`Domain Validation`.

---

## 11. خطوات التنفيذ التي تمت على Azure

### الخطوة 1 — Cost Protection

- تم إنشاء `Monthly Budget = 20 USD`.
- تم إعداد Alerts لمتابعة الاستهلاك.
- تم تجنب `Dedicated SQL Pool`.
- تم اختيار `Azure SQL Free Offer`.
- تم ضبط سلوك الوصول للحد المجاني على `Auto-pause until next month`.

مهم: الـBudget يرسل Alerts لكنه لا يوقف Resources تلقائيًا.

### الخطوة 2 — Resource Group

تم إنشاء:

```text
rg-crm-de-v2
```

ليكون Scope واحدًا لكل موارد المشروع، ويسهل متابعة التكلفة والحذف النهائي.

### الخطوة 3 — ADLS Gen2

تم إنشاء:

```text
Storage Account: stcrmdev98
File System: crm
Folders: landing, bronze, silver, gold
```

تم تفعيل `Hierarchical Namespace` لاستخدامه كـ`ADLS Gen2`.

### الخطوة 4 — Synapse Workspace

تمت محاولة إنشاء `Synapse Workspace` في مناطق متعددة. ظهر الخطأ:

```text
SqlServerRegionDoesNotAllowProvisioning
```

ثم ظهر `Workspace request validation failed` كرسالة عامة. السبب الحقيقي كان رفض إنشاء `Azure SQL Server` الداخلي في المنطقة لهذا الاشتراك.

الحل:

- اختيار `Australia East`.
- إنشاء `syn-crm-de-v2-98` بنجاح.
- ربطه بـ`stcrmdev98 / crm`.
- استخدام `Built-in Serverless SQL` بدل إنشاء `Dedicated SQL Pool`.

### الخطوة 5 — Azure SQL Database

تم إنشاء `Azure SQL Database` باستخدام `Free Offer`، ثم تشغيل ملفات الـDDL لإنشاء `stg` و`crm`.

تم استخدام `SQL Authentication` في الـBootstrap بدون حفظ كلمة المرور داخل المستودع أو التوثيق.

### الخطوة 6 — رفع Flat Source

تم رفع:

```text
crm_sales_flat.csv
```

إلى:

```text
abfss://crm@stcrmdev98.dfs.core.windows.net/landing/crm_sales_flat.csv
```

### الخطوة 7 — ADF Linked Services

تم إنشاء:

```text
LS_ADLS_CRM
LS_AZSQL_CRM_SOURCE
```

إعداد `LS_ADLS_CRM`:

- `Authentication = System Assigned Managed Identity`.
- منح `Data Factory Managed Identity` دور `Storage Blob Data Contributor` على `stcrmdev98`.
- نجاح `Test Connection`.

إعداد `LS_AZSQL_CRM_SOURCE`:

- الاتصال بـ`sql-crm-de-v2-98 / sqldb-crm-source`.
- استخدام `AutoResolveIntegrationRuntime`.
- استخدام `SQL Authentication` مؤقتًا.
- نجاح `Test Connection` بعد ضبط شبكة Azure SQL.

### الخطوة 8 — ADF Datasets

تم إنشاء Source Dataset:

```text
DS_ADLS_CRM_FLAT_CSV
```

بإعدادات:

```text
Connector: Azure Data Lake Storage Gen2
Format: DelimitedText
File system: crm
Directory: landing
File: crm_sales_flat.csv
First row as header: True
```

وتم إنشاء Sink Dataset:

```text
DS_AZSQL_STG_CRM_FLAT
```

ويشير إلى:

```text
[stg].[crm_sales_flat]
```

### الخطوة 9 — Bootstrap Pipeline

تم إنشاء ونشر:

```text
Pipeline: PL_BOOTSTRAP_FLAT_TO_SQL
Activity: CP_Landing_CrmFlat_To_Staging
```

الإعداد:

```text
Source: DS_ADLS_CRM_FLAT_CSV
Sink:   DS_AZSQL_STG_CRM_FLAT
Write behavior: Insert
```

تم استخدام `Pre-copy Script`:

```sql
DELETE FROM stg.crm_sales_flat;
```

الغرض هو جعل العملية `Idempotent`: تشغيلها أكثر من مرة يعيد نفس النتيجة بدل تكرار البيانات.

### الخطوة 10 — Schema Mapping

- تم استيراد Schema من Source وSink.
- تم ربط 18 عمودًا بالاسم.
- Source CSV ظهر كـ`String`، وهذا طبيعي للملفات النصية.
- تم ترك `Allow data type conversion` مفعّلًا لتحويل الأرقام والتواريخ إلى SQL Types.
- تم حذف صف `loaded_at_utc` بالكامل من الـMapping حتى يستخدم SQL Default.

### الخطوة 11 — Validation وDebug

تم تنفيذ:

```text
Validate -> Passed
Debug    -> Succeeded
Publish  -> Completed successfully
```

نتيجة الـCopy:

```text
Rows read:   8,800
Rows copied: 8,800
Failed rows: 0
```

### الخطوة 12 — SQL Verification

تم تشغيل:

```sql
SELECT
    COUNT(*) AS row_count,
    COUNT(DISTINCT opportunity_id) AS distinct_opportunities,
    SUM(CASE WHEN product = N'GTXPro' THEN 1 ELSE 0 END) AS gtxpro_rows,
    SUM(CASE WHEN account IS NULL THEN 1 ELSE 0 END) AS missing_account_rows,
    SUM(CASE WHEN loaded_at_utc IS NULL THEN 1 ELSE 0 END) AS missing_load_timestamp
FROM stg.crm_sales_flat;
```

النتيجة الفعلية:

| `row_count` | `distinct_opportunities` | `gtxpro_rows` | `missing_account_rows` | `missing_load_timestamp` |
|---:|---:|---:|---:|---:|
| 8,800 | 8,800 | 1,480 | 1,425 | 0 |

النتيجة تثبت:

- `Completeness`: كل الصفوف تم تحميلها.
- `Uniqueness`: لا يوجد تكرار في `opportunity_id`.
- `Raw Fidelity`: مشكلة `GTXPro` والقيم الفارغة لم تُخفَ.
- `Auditability`: كل صف له `loaded_at_utc`.

---

## 12. المشاكل التي واجهتنا وكيف حللناها

| المشكلة | العرض | السبب | الحل | Concept المستفاد |
|---|---|---|---|---|
| رفض Synapse في Region | `SqlServerRegionDoesNotAllowProvisioning` | قيد على إنشاء SQL Server الداخلي للاشتراك في المنطقة | اختيار `Australia East` | `Regional Availability`, `Subscription Quotas` |
| رسالة Synapse عامة | `Workspace request validation failed` | الرسالة العليا أخفت الخطأ الداخلي | فتح Error Details وتتبع `Error Code` الأصلي | `Root Cause Analysis` |
| وصول ADF إلى ADLS | فشل Test Connection قبل الصلاحية | Managed Identity بلا Role مناسب | منح `Storage Blob Data Contributor` | `RBAC`, `Least Privilege`, `Managed Identity` |
| وصول ADF إلى Azure SQL | الاتصال نجح فقط عند تخفيف Firewall | إعدادات Network لم تكن تسمح بمسار الـIntegration Runtime | إعادة `Selected networks` مع `Allow Azure services = Yes` | `Network Security` |
| خطر فتح SQL للإنترنت | استخدام `All networks` مؤقتًا أثناء التشخيص | محاولة عزل سبب الاتصال | إرجاع `Selected networks` وعدم ترك السيرفر مفتوحًا | `Secure by Default` |
| Query Editor محجوب | Client IP غير مسموح | Firewall يفرق بين Azure Service وجهاز المستخدم | إضافة IP الجهاز كـStart/End IP متساويين | `Server-level Firewall Rule` |
| فشل إدخال Firewall Rule | `IP address must be a valid IPv4 address` | تم إدخال Rule Name بدون Start/End IP صحيح | استخدام IP بصيغة IPv4 بدون `/32` | `Input Validation` |
| كل CSV Types = String | Source Mapping ظهر كله `String` | CSV لا يخزن Schema Types | ترك Source String وتحويله في SQL Sink | `Schema-on-read`, `Schema Enforcement` |
| `Mapping source is empty` | Pipeline Validation فشل | صف `loaded_at_utc` بقي في Mapping وSource الخاص به فارغ | حذف صف الـMapping بالكامل | `Explicit Mapping`, `Database Defaults` |
| `GTXPro` لا يرتبط بـProduct | 1,480 Join Misses | اختلاف كتابة Business Key | حفظ القيمة ثم Mapping موثق في Silver | `Master Data`, `Conformed Values` |
| Account NULL في 1,425 صف | قد يبدو كخطأ جودة | الفرص المفتوحة قد لا ترتبط بحساب بعد | قبولها كـSemantic NULL ثم استخدام Unknown Member في Gold | `Business-aware Data Quality` |
| القلق من التكلفة | موارد متعددة على Azure | بعض الخدمات Pay-per-use | Budget، Free SQL، عدم إنشاء Dedicated Pool، Auto-pause | `FinOps`, `Cost Governance` |

---

## 13. Concepts التي طُبقت حتى الآن

| Concept | أين طُبق؟ | الحالة |
|---|---|---|
| `Business Understanding` | تعريف Accounts, Products, Opportunities, Deal Stages | مكتمل |
| `Fact Grain` | تثبيت صف واحد لكل Opportunity | مكتمل كتصميم |
| `Data Profiling` | Rows, Nulls, Duplicates, Date Ranges, Relationships | مكتمل |
| `Data Quality Baseline` | GTXPro، Semantic NULLs، Date/Value Checks | مكتمل |
| `Staging Layer` | `stg.crm_sales_flat` | مكتمل |
| `Schema Enforcement` | SQL Data Types وConstraints | مطبق |
| `Primary / Foreign / Unique / Check Constraints` | `crm.*` DDL | مطبق في التصميم؛ Data Load متبقٍ |
| `Idempotency` | `DELETE` قبل Bootstrap Copy | مطبق |
| `Audit Column` | `loaded_at_utc` | مطبق |
| `Linked Service` | ADLS وAzure SQL Connections | مطبق |
| `Dataset Abstraction` | Source File وSink Table | مطبق |
| `Copy Activity` | Landing إلى Staging | مطبق |
| `Pipeline` | `PL_BOOTSTRAP_FLAT_TO_SQL` | مطبق ومنشور |
| `Integration Runtime` | `AutoResolveIntegrationRuntime` | مطبق |
| `Managed Identity` | ADF إلى ADLS | مطبق |
| `RBAC` | `Storage Blob Data Contributor` | مطبق |
| `Firewall Rules` | Azure Services وClient IP | مطبق |
| `Medallion Architecture` | Landing/Bronze/Silver/Gold folders | الهيكل موجود؛ المعالجة متبقية |
| `Serverless Compute` | Azure SQL Free Serverless وSynapse Built-in | متاح ومضبوط للتكلفة |
| `FinOps` | Budget، Auto-pause، تجنب Dedicated Pool | مطبق |

---

## 14. أين وصلنا الآن بالضبط؟

### مكتمل

- [x] تحليل النسخة القديمة وتحديد أخطائها.
- [x] استرجاع Dataset الأصلية.
- [x] `Data Profiling` و`Business Understanding`.
- [x] تثبيت `Fact Grain`.
- [x] إنشاء ملف `crm_sales_flat.csv`.
- [x] إنشاء Azure Resources الأساسية.
- [x] إنشاء ADLS Folder Structure.
- [x] إنشاء Synapse Workspace وBuilt-in SQL Endpoint.
- [x] إنشاء Azure SQL Free Database.
- [x] إنشاء 5 Staging Tables و9 OLTP Tables.
- [x] رفع Flat CSV إلى Landing.
- [x] إنشاء ADF Linked Services وDatasets.
- [x] إنشاء Bootstrap Copy Pipeline.
- [x] تحميل 8,800 صفًا إلى `stg.crm_sales_flat`.
- [x] التحقق من Row Counts وData Quality Baseline.
- [x] نشر ADF Objects.
- [x] ضبط Firewall بصورة آمنة نسبيًا للمشروع التدريبي.

### غير مكتمل بعد

- [ ] تحميل بيانات `crm.*`؛ الجداول موجودة لكن لم يتم ملؤها بعد.
- [ ] معالجة الاعتماد على `Product Master` عند تحميل `GTX Pro`.
- [ ] إنشاء ADF Pipeline من OLTP إلى Bronze.
- [ ] كتابة Bronze بصيغة Parquet.
- [ ] إنشاء Spark Pool بإعداد تكلفة آمن.
- [ ] تنفيذ Silver Cleaning وData Quality Report.
- [ ] إنشاء Quarantine للصفوف غير الصالحة.
- [ ] إنشاء Gold Star Schema.
- [ ] إنشاء Continuous DimDate.
- [ ] إنشاء Serverless SQL Views.
- [ ] بناء End-to-End Orchestration.
- [ ] تشغيل Final Reconciliation Tests.
- [ ] إنشاء Power BI Dashboard اختياري.
- [ ] `ML / MLflow` مؤجل كـBonus وليس جزءًا من Definition of Done الأساسي.

الوضع الحالي للبيانات:

```text
landing/crm_sales_flat.csv          -> موجود
stg.crm_sales_flat                  -> 8,800 rows
crm.*                               -> Structures created; load pending
bronze/*                            -> Empty
silver/*                            -> Empty
gold/*                              -> Empty
Synapse Spark Pool                  -> Not created
Serverless Gold Views               -> Not created
```

---

## 15. خطة الإكمال في يومين

## اليوم المتبقي الأول — OLTP + Bronze Ingestion

**المدة المتوقعة:** 6 إلى 8 ساعات.  
**الهدف النهائي لليوم:** الوصول إلى `Azure SQL OLTP -> ADF -> ADLS Bronze Parquet`.

### المرحلة 1 — Load Normalized OLTP

سننشئ:

```text
sql/03_load_oltp_from_flat.sql
sql/04_validate_oltp.sql
```

ترتيب التحميل:

```text
1. crm.sectors
2. crm.accounts
3. crm.product_series
4. crm.products
5. crm.regional_offices
6. crm.managers
7. crm.sales_agents
8. crm.deal_stages
9. crm.sales_opportunities
```

قواعد التنفيذ:

- استخدام `Transaction` و`XACT_ABORT`.
- تنفيذ التحميل بصورة `Idempotent`.
- تحميل Parent Accounts بعد إنشاء كل Accounts.
- استخدام `Business Keys` في الـJoins، ثم تخزين `Surrogate Identity Keys`.
- الاحتفاظ بـ`source_product_name` في Opportunities.
- استخدام `products.csv` كـ`Product Master Reference` لإضافة `GTX Pro` بصفاته الصحيحة، مع عدم تعديل قيمة `GTXPro` الأصلية في Opportunity قبل Silver.
- ترك `account_id = NULL` للفرص المفتوحة التي لا تملك Account.
- ترك `product_id = NULL` للمشكلة غير المتطابقة قبل تطبيق Silver Mapping.

Expected OLTP Counts:

| Table | Expected Rows |
|---|---:|
| `crm.sectors` | 10 |
| `crm.accounts` | 85 |
| `crm.product_series` | 3 |
| `crm.products` | 7 |
| `crm.regional_offices` | 3 |
| `crm.managers` | 6 |
| `crm.sales_agents` | 35 |
| `crm.deal_stages` | 4 |
| `crm.sales_opportunities` | 8,800 |

### المرحلة 2 — OLTP Validation

الفحوص المطلوبة:

- `Row Count Reconciliation` بين Staging وOpportunities.
- `Primary Key Uniqueness`.
- `Foreign Key Coverage`.
- عدد Opportunities التي لها `product_id IS NULL` يجب أن يفسر مشكلة `GTXPro`.
- عدد Opportunities التي لها `account_id IS NULL = 1,425`.
- `Won Revenue = 10,005,534`.
- عدم وجود Close Date قبل Engage Date.
- عدم وجود قيم سالبة.

### المرحلة 3 — Metadata-driven ADF Pipeline

سننشئ Pipeline أساسية باسم مقترح:

```text
PL_OLTP_TO_BRONZE
```

وسنطبق:

```text
Lookup / Metadata List
    ↓
ForEach Table
    ↓
Parameterized Source Dataset
    ↓
Copy Activity
    ↓
Parameterized Parquet Sink
```

الجداول المستخرجة:

```text
sectors
accounts
product_series
products
regional_offices
managers
sales_agents
deal_stages
sales_opportunities
```

مسار Bronze المقترح:

```text
bronze/<table_name>/load_date=YYYY-MM-DD/run_id=<pipeline_run_id>/
```

الهدف من `load_date` و`run_id`:

- `Traceability`
- `Replayability`
- عدم خلط Snapshots المختلفة.
- دعم `Incremental Loading` لاحقًا.

### المرحلة 4 — Bronze Validation

- التحقق من وجود 9 Folders.
- التأكد أن Format هو `Parquet`.
- مقارنة Row Counts مع Azure SQL.
- فتح Parquet Preview من Synapse.
- تسجيل `pipeline_run_id`, وقت التشغيل، Rows Read وRows Written.

### Concepts اليوم الأول

```text
1NF / 2NF / 3NF
OLTP Modeling
Business Key vs Surrogate Key
Referential Integrity
Self-referencing Foreign Key
Transaction
Idempotent Load
Metadata-driven Pipeline
Parameterized Dataset
Lookup + ForEach
Dynamic Content
Full Snapshot
Parquet
Partitioned Paths
Row-count Reconciliation
Data Lineage
```

### Definition of Done لليوم الأول

- [ ] كل `crm.*` محملة بالقيم المتوقعة.
- [ ] جميع OLTP Validation Queries ناجحة.
- [ ] `PL_OLTP_TO_BRONZE` منشورة وناجحة.
- [ ] 9 Bronze Datasets موجودة بصيغة Parquet.
- [ ] Row Counts بين OLTP وBronze متطابقة.

---

## اليوم المتبقي الثاني — Silver + Gold + Serving + Orchestration

**المدة المتوقعة:** 8 إلى 10 ساعات.  
**الهدف النهائي لليوم:** تشغيل Pipeline كاملة والوصول إلى Gold Star Schema قابلة للاستعلام.

### المرحلة 1 — Spark Pool آمن للتكلفة

- إنشاء أصغر `Apache Spark Pool` مناسب داخل `syn-crm-de-v2-98`.
- تفعيل `Auto-pause = 5 minutes` أو أقل قيمة مسموحة.
- عدم ترك Notebook Session تعمل بعد الانتهاء.
- مراقبة التكلفة بسبب اختلاف Region بين Synapse وStorage.

### المرحلة 2 — Bronze to Silver Notebook

Notebook مقترحة:

```text
notebooks/01_bronze_to_silver.ipynb
```

التحويلات:

1. قراءة أحدث Bronze Snapshot.
2. تثبيت `Explicit Schema`.
3. توحيد `Column Names` إلى `snake_case`.
4. تطبيق `trim` على Strings.
5. تحويل Empty Strings إلى `NULL` عند الحاجة.
6. إزالة Duplicates وفق `Business Keys`.
7. تصحيح `GTXPro -> GTX Pro`.
8. تصحيح `technolgy -> technology`.
9. التحقق من Data Types وDate Ranges.
10. تطبيق Semantic NULL Rules حسب `deal_stage`.
11. التحقق من Referential Integrity.
12. فصل السجلات غير الصالحة في `Quarantine` بدل إسقاطها بصمت.
13. كتابة `Data Quality Report` يحتوي على Counts قبل وبعد وكل Rule.
14. كتابة Silver Parquet.

مسارات مقترحة:

```text
silver/accounts/
silver/products/
silver/sales_agents/
silver/sales_opportunities/
silver/data_quality/
silver/quarantine/
```

### المرحلة 3 — Silver to Gold Notebook

Notebook مقترحة:

```text
notebooks/02_silver_to_gold.ipynb
```

Star Schema المستهدفة:

```mermaid
erDiagram
    DIM_ACCOUNT ||--o{ FACT_SALES : account_key
    DIM_PRODUCT ||--o{ FACT_SALES : product_key
    DIM_SALES_AGENT ||--o{ FACT_SALES : sales_agent_key
    DIM_DEAL_STAGE ||--o{ FACT_SALES : deal_stage_key
    DIM_DATE ||--o{ FACT_SALES : engage_date_key
    DIM_DATE ||--o{ FACT_SALES : close_date_key
```

Gold Tables:

```text
DimAccount
DimProduct
DimSalesAgent
DimDealStage
DimDate
FactSales
```

قواعد Gold:

- `FactSales Grain = One Opportunity`.
- لا توجد Random Keys أو Random Dates أو Random Prices.
- `Surrogate Keys` تكون Stable وDeterministic.
- `DateKey` بصيغة `yyyyMMdd`.
- إنشاء `Unknown Member = -1` للحالات المشروعة مثل Account غير معروف بعد.
- `DimDate` تكون Continuous من 2016-01-01 إلى 2017-12-31، وليس عينة عشوائية.
- استخدام `Type 1 Current Snapshot` في النسخة الأساسية؛ `SCD Type 2` Extension اختيارية بعد إنهاء المشروع.

Measures وDerived Columns مقترحة في Fact:

```text
opportunity_count = 1
close_value
is_won
is_lost
sales_cycle_days
engage_date_key
close_date_key
```

### المرحلة 4 — Gold Validation

الفحوص الإلزامية:

- `FactSales Row Count = 8,800`.
- `Distinct opportunity_id = 8,800`.
- `Won Count = 4,238`.
- `Lost Count = 2,473`.
- `Won Revenue = 10,005,534`.
- لا يوجد Orphan Key في Fact.
- Missing Account Opportunities تستخدم `Unknown Member` ولا تُحذف.
- `DimDate` متصلة بدون فجوات.

### المرحلة 5 — Serverless SQL Serving

سننشئ SQL Scripts مقترحة:

```text
sql/05_create_gold_views.sql
sql/06_validate_gold.sql
```

وسيتم إنشاء Views فوق Gold Parquet باستخدام `OPENROWSET`، ثم اختبار Business Queries مثل:

```text
Revenue by Month
Revenue by Product
Revenue by Regional Office
Win Rate by Sales Agent
Average Deal Size
Average Sales Cycle
```

### المرحلة 6 — End-to-End Orchestration

Pipeline نهائية مقترحة:

```text
PL_CRM_END_TO_END
```

```text
Load / Validate OLTP
    ↓ Success
OLTP to Bronze
    ↓ Success
Bronze to Silver Notebook
    ↓ Success
Silver to Gold Notebook
    ↓ Success
Gold Validation
```

سنطبق:

- `Success Dependencies`.
- `Failure Path` واضح.
- `Fail Fast` عند فشل Data Quality Critical Rule.
- `Run ID` و`Audit Log`.
- عدم تشغيل Gold إذا فشلت Silver.
- Manual Trigger أولًا، ثم Schedule اختياري بعد ثبات النتائج.

### المرحلة 7 — Power BI اختياري

صفحة واحدة كافية للمشروع:

```text
Cards:
  Total Revenue
  Won Deals
  Win Rate
  Average Deal Size

Charts:
  Revenue by Month
  Revenue by Product
  Performance by Sales Agent
  Win Rate by Regional Office
```

عدم تنفيذ Power BI لا يمنع اكتمال Core Data Engineering Pipeline، لكنه يحسن العرض في Portfolio.

### Concepts اليوم الثاني

```text
Spark DataFrame
Immutability
Lazy Evaluation
Explicit Schema
Data Cleaning
Data Standardization
Semantic NULL Handling
Data Quality Rules
Quarantine Pattern
Medallion Architecture
Dimensional Modeling
Star Schema
Fact Grain
Dimension
Surrogate Key
Unknown Member
Conformed Dimension
Continuous Date Dimension
Serverless SQL
External Views
Pipeline Dependency
Failure Handling
Auditability
End-to-End Orchestration
```

### Definition of Done لليوم الثاني

- [ ] Spark Pool مضبوط بـAuto-pause.
- [ ] Silver مكتوبة ومختبرة.
- [ ] Data Quality Report وQuarantine موجودان.
- [ ] Gold Dimensions وFactSales مكتملة.
- [ ] Gold Reconciliation ناجح.
- [ ] Serverless SQL Views تعمل.
- [ ] `PL_CRM_END_TO_END` تعمل من البداية للنهاية.
- [ ] لا يوجد Spark Session أو Paid Compute متروك دون حاجة.
- [ ] README والتوثيق النهائي محدثان.

---

## 16. Definition of Done للمشروع كاملًا

يعتبر المشروع مكتملًا عندما نستطيع إثبات السلسلة التالية:

```text
One Source Opportunity
    ↓ traceable
One OLTP Opportunity
    ↓ traceable
One Bronze Record
    ↓ cleaned and validated
One Silver Opportunity
    ↓ dimensional mapping
One FactSales Row
```

بالإضافة إلى:

1. كل Row Counts الأساسية متطابقة.
2. كل Business Rules موثقة ومختبرة.
3. لا توجد Random Keys أو Random Business Values.
4. Raw Data لم يتم تعديلها.
5. Invalid Data لا تُحذف بصمت؛ تذهب إلى Quarantine أو تسبب Failure موثقًا.
6. Pipeline قابلة لإعادة التشغيل بدون Duplicates.
7. Credentials غير موجودة في Code أو Documentation.
8. تكلفة الموارد مضبوطة ويمكن إيقافها أو حذفها بأمان.
9. شخص آخر يستطيع فهم التشغيل من المستودع بدون الرجوع إلى Screenshots فقط.

---

## 17. Cost وSecurity Checklist

### الوضع الحالي

- `Azure SQL Free Offer`: مجاني داخل 100,000 `vCore seconds` و32 GB شهريًا.
- `ADF`: لا توجد تكلفة ثابتة على وجود Definitions، لكن Runs وPreview وCopy لها تكلفة استخدام صغيرة.
- `ADLS`: تكلفة Storage وTransactions، وحجم البيانات الحالي صغير جدًا.
- `Synapse Built-in SQL`: لا توجد تكلفة أثناء عدم الاستخدام؛ التكلفة حسب Data Processed عند تشغيل Queries.
- لا يوجد `Dedicated SQL Pool`.
- لا يوجد `Spark Pool` حتى الآن.
- الاشتراك Free Account لا يخصم من البطاقة ما لم يتم الانتقال إلى `Pay-as-you-go`، لكن الخدمات القابلة للفوترة تستهلك من Credit.

### قبل تشغيل Spark

- [ ] اختيار أصغر Pool مناسب.
- [ ] تفعيل Auto-pause.
- [ ] إغلاق Notebook Sessions بعد العمل.
- [ ] عدم تكرار Full Scans بلا حاجة.
- [ ] متابعة Cost Analysis، مع العلم أن البيانات قد تتأخر.

### Security

- [x] ADLS عبر Managed Identity.
- [x] Storage RBAC محدد.
- [x] Azure SQL على Selected Networks.
- [x] Client IP Rule محددة بدل All Networks.
- [x] لا توجد Passwords داخل المستودع.
- [ ] تحويل SQL Linked Service إلى Managed Identity أو Key Vault كتحسين لاحق.
- [ ] استخدام Private Endpoint في نسخة Production؛ غير مطلوب للنسخة التدريبية الحالية.

---

## 18. كيف تشرح المشروع في Interview؟

نسخة مختصرة:

> بنيت `End-to-End CRM Data Engineering Pipeline` على Azure. بدأت من `Denormalized Flat CRM File` وحملته إلى `Azure SQL Staging` باستخدام `Azure Data Factory`. بعد ذلك حولت البيانات إلى `Normalized OLTP Model` مع Primary Keys وForeign Keys وConstraints. استخرجت جداول OLTP إلى `ADLS Bronze` بصيغة Parquet باستخدام Metadata-driven Pipeline، ثم استخدمت `Synapse PySpark` لتنفيذ Cleaning وData Quality في Silver، وبنيت Gold Star Schema يكون فيها `FactSales Grain` صفًا واحدًا لكل Sales Opportunity. قدمت Gold من خلال `Built-in Serverless SQL` مع Cost Controls وValidation وData Lineage كاملة.

أهم نقطة تميز `V2`:

> لم أستخدم Random Keys أو Random Dates. كل Foreign Key داخل FactSales مشتق من Business Event الحقيقي، وكل مرحلة لها Row-count Reconciliation وData Quality Checks.

---

## 19. ملفات المستودع الحالية والمخططة

```text
crm-data-engineering-v2/
├── README.md
├── data/
│   ├── raw/
│   │   ├── accounts.csv
│   │   ├── products.csv
│   │   ├── sales_teams.csv
│   │   ├── sales_pipeline.csv
│   │   └── data_dictionary.csv
│   └── source/
│       └── crm_sales_flat.csv
├── docs/
│   ├── day-01.md
│   └── crm-data-engineering-v2-full-guide-ar.md
├── sql/
│   ├── 01_create_source_schema.sql
│   ├── 02_create_flat_staging.sql
│   ├── 03_load_oltp_from_flat.sql          # Planned
│   ├── 04_validate_oltp.sql                # Planned
│   ├── 05_create_gold_views.sql            # Planned
│   └── 06_validate_gold.sql                # Planned
└── notebooks/
    ├── 01_bronze_to_silver.ipynb           # Planned
    └── 02_silver_to_gold.ipynb             # Planned
```

---

## 20. References

- [Maven Analytics — CRM Sales Opportunities](https://mavenanalytics.io/data-playground/crm-sales-opportunities)
- [Azure Data Factory pipelines and activities](https://learn.microsoft.com/en-us/azure/data-factory/concepts-pipelines-activities)
- [Azure Data Lake Storage Gen2 connector](https://learn.microsoft.com/en-us/azure/data-factory/connector-azure-data-lake-storage)
- [Azure SQL Database connector](https://learn.microsoft.com/en-us/azure/data-factory/connector-azure-sql-database)
- [Azure SQL Database Free Offer](https://learn.microsoft.com/en-us/azure/azure-sql/database/free-offer-faq?view=azuresql)
- [Azure SQL Firewall Rules](https://learn.microsoft.com/en-us/azure/azure-sql/database/firewall-configure?view=azuresql)
- [Synapse Built-in Serverless SQL](https://learn.microsoft.com/en-us/azure/synapse-analytics/sql/on-demand-workspace-overview)
- [Serverless SQL Cost Management](https://learn.microsoft.com/en-us/azure/synapse-analytics/sql/data-processed)
- [Azure Cost Management Budgets](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets)

</div>
