<div dir="rtl">

# اليوم الأول — فهم المشروع والبيانات وتجهيز أزور

## ١. مشكلة العمل

شركة افتراضية تبيع أجهزة حاسب لشركات أخرى. نظام إدارة العملاء يسجل فرص البيع، لكن الإدارة تحتاج إلى منصة بيانات موحدة تجيب عن أسئلة مثل:

- ما إجمالي الإيراد والصفقات الرابحة؟
- ما معدل الفوز بالصفقات؟
- من أفضل مندوبي ومديري المبيعات؟
- ما المنتجات والمناطق الأعلى أداءً؟
- كيف يتغير الأداء من ربع سنة لآخر؟

## ٢. أهم مصطلحات العمل

| المصطلح | معناه في المشروع |
|---|---|
| الحساب | الشركة العميلة المحتملة أو الحالية |
| مندوب المبيعات | الشخص المسؤول عن فرصة البيع |
| المدير | المسؤول عن مجموعة من مندوبي المبيعات |
| المكتب الإقليمي | المنطقة التنظيمية لفريق المبيعات |
| المنتج | الجهاز أو الحل المعروض للبيع |
| فرصة البيع | محاولة بيع منتج إلى حساب بواسطة مندوب |
| مرحلة الصفقة | الحالة الحالية: استكشاف، تفاعل، فوز، خسارة |
| تاريخ التفاعل | تاريخ انتقال الفرصة إلى مرحلة التفاعل |
| تاريخ الإغلاق | تاريخ حسم الفرصة بالفوز أو الخسارة |
| قيمة الإغلاق | الإيراد الفعلي للفرصة الرابحة |

القاعدة الأهم:

> مستوى تفصيل جدول المبيعات هو صف واحد لكل فرصة بيع.

## ٣. الملفات ونطاق البيانات

| الملف | الصفوف | الأعمدة | المفتاح المنطقي | التكرارات الكاملة |
|---|---:|---:|---|---:|
| accounts.csv | 85 | 7 | account | 0 |
| products.csv | 7 | 3 | product | 0 |
| sales_teams.csv | 35 | 3 | sales_agent | 0 |
| sales_pipeline.csv | 8,800 | 8 | opportunity_id | 0 |

الفترة الزمنية:

- تاريخ التفاعل: من 2016-10-20 إلى 2017-12-27.
- تاريخ الإغلاق: من 2017-03-01 إلى 2017-12-31.

## ٤. مراحل فرص البيع

| المرحلة | عدد الفرص |
|---|---:|
| Prospecting | 500 |
| Engaging | 1,589 |
| Won | 4,238 |
| Lost | 2,473 |
| الإجمالي | 8,800 |

إجمالي إيراد الفرص الرابحة في البيانات الخام هو 10,005,534، ومتوسط الصفقة الرابحة 2,360.91.

## ٥. القيم الناقصة

| الحقل | القيم الناقصة | التفسير |
|---|---:|---|
| account | 1,425 | 337 في Prospecting و1,088 في Engaging؛ ليست كل فرصة مفتوحة مرتبطة بحساب بعد |
| engage_date | 500 | جميع فرص Prospecting لم تصل إلى مرحلة التفاعل |
| close_date | 2,089 | جميع فرص Prospecting وEngaging لم تُغلق |
| close_value | 2,089 | الفرص المفتوحة لا تملك قيمة إغلاق |
| subsidiary_of | 70 من 85 | معظم الحسابات ليست شركات تابعة |

هذه القيم ليست أخطاء تلقائيًا؛ معناها يعتمد على مرحلة الصفقة.

## ٦. فحوص الجودة والعلاقات

نتائج الفحص:

- لا توجد مفاتيح مكررة في الجداول الأربعة.
- كل مندوب مستخدم في فرص البيع موجود في جدول فرق المبيعات.
- كل حساب غير فارغ مستخدم في فرص البيع موجود في جدول الحسابات.
- لا توجد تواريخ إغلاق أقدم من تاريخ التفاعل.
- لا توجد قيم إغلاق سالبة.
- كل صف Won له قيمة إغلاق موجبة.
- الفرص المفتوحة لا تحتوي على تاريخ أو قيمة إغلاق.

المشكلة المكتشفة:

```text
products.product      = GTX Pro
sales_pipeline.product = GTXPro
```

القيمة غير المتطابقة موجودة في 1,480 فرصة بيع، ولذلك تفشل علاقتها بجدول المنتجات. لن نغير البيانات الخام؛ سنطبق قاعدة موثقة في طبقة Silver:

```text
GTXPro -> GTX Pro
```

## ٧. نموذج العلاقات المنطقي

```mermaid
erDiagram
    ACCOUNTS ||--o{ SALES_PIPELINE : "account"
    PRODUCTS ||--o{ SALES_PIPELINE : "product"
    SALES_TEAMS ||--o{ SALES_PIPELINE : "sales_agent"

    ACCOUNTS {
        string account PK
        string sector
        int year_established
        decimal revenue
        int employees
        string office_location
        string subsidiary_of
    }

    PRODUCTS {
        string product PK
        string series
        decimal sales_price
    }

    SALES_TEAMS {
        string sales_agent PK
        string manager
        string regional_office
    }

    SALES_PIPELINE {
        string opportunity_id PK
        string sales_agent FK
        string product FK
        string account FK
        string deal_stage
        date engage_date
        date close_date
        decimal close_value
    }
```

ملاحظة: علاقة account اختيارية في البيانات الحالية لأن 1,425 فرصة مفتوحة لا تحتوي على حساب.

## ٨. التصميم المستهدف

```text
Raw CSV
  -> Azure SQL (normalized operational source)
  -> ADF Copy Activity
  -> ADLS Gen2 / bronze / Parquet
  -> Synapse PySpark / silver / cleaned Parquet
  -> Gold star schema
       DimAccount
       DimProduct
       DimSalesAgent
       DimDate
       FactSales
```

قواعد النسخة الجديدة:

- لا نولد مفاتيح أجنبية عشوائية.
- تُبنى FactSales من sales_pipeline وبنفس مستوى التفصيل: فرصة بيع واحدة لكل صف.
- تُشتق مفاتيح الأبعاد عن طريق ربط واضح بمفاتيح العمل.
- يُنشأ DimDate كتقويم يومي متصل، وليس تواريخ عشوائية.
- تبقى طبقة Bronze كما وصلت، وتتم التنقية والتحقق في Silver.

## ٩. خطة موارد أزور

الأسماء المقترحة:

| المورد | الاسم المقترح |
|---|---|
| Resource Group | rg-crm-de-v2 |
| Storage Account | stcrmdev98 |
| Data Lake container | crm |
| Azure Data Factory | اسم فريد يبدأ بـ adf-crm-de-v2 |
| Synapse Workspace | syn-crm-de-v2-98 |
| Azure SQL logical server | اسم فريد يبدأ بـ sql-crm-de-v2 |
| Azure SQL database | sqldb-crm-source |

هيكل التخزين:

```text
crm/
  bronze/
  silver/
  gold/
```

حماية التكلفة قبل الإنشاء:

- إنشاء Budget شهري وتنبيهات عند 50% و80% و100%.
- الميزانية ترسل تنبيهًا ولا توقف الموارد تلقائيًا.
- عدم إنشاء Dedicated SQL Pool.
- عدم إنشاء Spark Pool قبل يوم التحويل، وعند إنشائه يُفعّل الإيقاف التلقائي.
- استخدام أقل إعداد مناسب لـ Azure SQL، ثم إيقاف أو حذف الموارد بعد انتهاء المشروع.

## ١٠. قائمة إنهاء اليوم الأول

- [x] فهم مشكلة العمل والمصطلحات.
- [x] تنزيل البيانات الخام وحفظها بدون تعديل.
- [x] فحص الصفوف والأعمدة والمفاتيح والقيم الناقصة.
- [x] تحديد العلاقات ومستوى تفصيل جدول المبيعات.
- [x] اكتشاف مشكلة GTXPro وتحديد قاعدة إصلاحها.
- [x] رسم النموذج المنطقي وتثبيت المعمارية المستهدفة.
- [x] تسجيل الدخول إلى Azure Portal.
- [x] إنشاء Budget وتنبيهاته.
- [x] اختيار West Europe للموارد الأساسية، واستخدام Australia East لمساحة Synapse بسبب قيد المناطق في اشتراك Free Trial.
- [x] إنشاء Resource Group باسم rg-crm-de-v2 في West Europe.
- [x] إنشاء ADLS Gen2 باسم stcrmdev98 وحاوية crm ومجلدات bronze وsilver وgold.
- [x] إنشاء Synapse Workspace باسم syn-crm-de-v2-98 في Australia East وربطه بـ stcrmdev98/crm؛ حالة النشر Succeeded.
- [x] إنشاء ADF وإنشاء Azure SQL باستخدام Free Offer وإعدادات منخفضة التكلفة.
- [x] إنشاء Flat Staging Table باسم stg.crm_sales_flat.
- [x] رفع crm_sales_flat.csv إلى ADLS Landing.
- [x] إنشاء ADF Linked Services وDatasets وBootstrap Copy Pipeline.
- [x] تحميل والتحقق من 8,800 صف بدون تكرار أو فقد.

للتوثيق الكامل وخطة الإكمال في يومين، راجع:

- [CRM Data Engineering V2 — Full Arabic Guide](crm-data-engineering-v2-full-guide-ar.md)

</div>
