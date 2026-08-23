<div dir="rtl">

# Structural Discovery Record

هذا الملف يوثق أول فحص بنيوي للملف المصدر `crm_sales_flat.csv` بدون افتراض Business Context مسبق.

## File Format Checks

| Check | Result | Evidence |
|---|---|---|
| `Encoding` | Valid UTF-8 without BOM | تم التحقق بسكريبت قراءة strict |
| `Delimiter` | Comma `,` | Header line uses comma-separated fields |
| `Header` | Present | أول سطر يحتوي أسماء الأعمدة |
| `Physical Lines` | `8801` | سطر Header + صفوف بيانات |
| `Parsed Data Rows` | `8800` | Parsed as CSV rows |
| `Expected Columns` | `18` | من قراءة أسماء الأعمدة |

## Column Names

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

## Notes

- في هذه المرحلة لم نقرر أنواع البيانات النهائية `Data Types`.
- لم نطبق Cleaning Rules بعد.
- لم نثبت معنى كل عمود Business-wise؛ فقط سجلنا بنية الملف كما هي.
- أي قرارات لاحقة مثل `Primary Key`, `Dimensions`, `Facts`, `Null Handling`, أو `Date Parsing` يجب أن تعتمد على Profiling موثق.

</div>
