<div dir="rtl">

# Git Workflow

## Local وRemote

```text
D:\Azure\CRM_project
        = Local Git Repository / Working Tree

GitHub Repository
        = Remote Repository named origin
```

لا نستخدم نسختين محليتين منفصلتين؛ نفس المجلد المحلي يحتوي على ملفات العمل و`.git`، ثم يتم `push` إلى GitHub.

## Branch Strategy

```text
main
  └── feature/de-001-data-discovery
  └── feature/de-002-oltp-model
  └── feature/de-003-bronze-ingestion
  └── feature/de-004-silver-quality
  └── feature/de-005-gold-serving
```

كل `Work Item` له Branch منفصلة. لا نعمل مباشرة على `main` بعد Initial Commit.

## Daily Team-like Cycle

```text
1. Read the Work Item
2. Pull latest main
3. Create feature branch
4. Make one logical change
5. Review git diff
6. Run validation
7. Commit with a clear message
8. Push branch
9. Open Pull Request
10. Self-review / peer-review
11. Merge after Acceptance Criteria pass
12. Update Work Log and Project Status
```

## Commit Convention

نستخدم صيغة قريبة من `Conventional Commits`:

```text
chore: initialize project structure
docs: record source file intake
feat: add reusable csv profiling script
test: add data quality assertions
fix: handle empty dates during profiling
refactor: parameterize bronze datasets
```

الـCommit الجيد:

- يمثل تغييرًا منطقيًا واحدًا.
- يمكن مراجعته وفهمه وحده.
- لا يحتوي على Passwords أوTokens أوConnection Strings.
- لا يخلط Formatting مع Feature مختلفة.
- ينجح في Validation قبل الحفظ.

## قبل كل Commit

```powershell
git status
git diff
git diff --staged
```

ثم:

```powershell
git add <specific-files>
git commit -m "type: clear description"
```

نفضل `git add <file>` على `git add .` أثناء التعلم، حتى نعرف بالضبط ما يدخل كل Commit.

## Pull Request Checklist

- [ ] Work Item مرتبطة بالـPR.
- [ ] التغيير له هدف واحد واضح.
- [ ] لا توجد Secrets أوSource Data حساسة.
- [ ] Validation Results مسجلة.
- [ ] Documentation محدثة.
- [ ] `Acceptance Criteria` كلها ناجحة.
- [ ] `git diff` تمت مراجعته.

## ممنوعات

- لا نعمل Commit لملف `.env` أوPassword أوAzure Key.
- لا نرفع Raw Operational Data تلقائيًا.
- لا نكتب على `main` مباشرة بعد Initial Setup.
- لا نستخدم `git reset --hard` أوForce Push بدون مراجعة.
- لا نضع عشر خطوات مختلفة في Commit واحدة.

</div>
