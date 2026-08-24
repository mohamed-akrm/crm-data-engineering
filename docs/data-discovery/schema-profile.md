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

# Schema & Data Profile

## 1. File Overview
- **Rows:** 8800
- **Columns:** 18
- **Exact Duplicates:** 0

## 2. Column Profiling

| Column Name | Missing Values | Unique Values | Notes / Inference |
| :--- | :--- | :--- | :--- |
| `opportunity_id` | 0 | 8800 | Perfect Candidate Key (Primary Key for the flat file). |
| `sales_agent` | 0 | 30 | High likelihood of belonging to a Sales Team dimension. |
| `manager` | 0 | 6 | Sales Team hierarchy. |
| `regional_office` | 0 | 3 | Sales Team hierarchy. |
| `product` | 0 | 7 | Product dimension. |
| `series` | 1480 | 3 | Missing exactly 1480. Correlates with GTXPro anomaly. |
| `sales_price` | 1480 | 6 | Matches `series` missing values exactly. |
| `account` | 1425 | 85 | Missing exactly 1425. B2C sales or missing account info. |
| `sector` | 1425 | 10 | Matches `account` missing values exactly. |
| `year_established` | 1425 | 35 | Matches `account` missing values exactly. |
| `revenue` | 1425 | 85 | Matches `account` missing values exactly. |
| `employees` | 1425 | 85 | Matches `account` missing values exactly. |
| `office_location` | 1425 | 15 | Matches `account` missing values exactly. |
| `subsidiary_of` | 7508 | 7 | Most accounts are independent entities. |
| `deal_stage` | 0 | 4 | Fact attribute / Status. |
| `engage_date` | 500 | 421 | Fact attribute. |
| `close_date` | 2089 | 306 | Likely open/pending deals. |
| `close_value` | 2089 | 2051 | Matches `close_date`. Deal hasn't closed yet. |

## 3. Business Inferences & Groupings
Based on the data profiling, we can logically deduce the following normalized entities:
1. **Sales Pipeline (Fact):** `opportunity_id`, `deal_stage`, `engage_date`, `close_date`, `close_value`.
2. **Sales Team (Dimension):** `sales_agent`, `manager`, `regional_office`.
3. **Product (Dimension):** `product`, `series`, `sales_price`.
4. **Account (Dimension):** `account`, `sector`, `year_established`, `revenue`, `employees`, `office_location`, `subsidiary_of`.