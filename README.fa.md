<div dir="rtl">

<div align="center">

# DevEnvChecker Pro (نسخه ۴.۰)

**دستیار جامع بررسی، مدیریت و نصب پیش‌نیازهای برنامه‌نویسی در ویندوز**

*اسکن، بررسی، نصب، آپدیت و خروجی‌گیری از ۲۰۰ ابزار، زبان، فریمورک، کتابخانه و افزونه VS Code — بدون نیاز به نصب هیچ پیش‌نیاز اضافه*

[![Version](https://img.shields.io/badge/version-4.0.0-blue.svg)](https://github.com/gem98sdr-spec/DevEnvChecker-Pro/releases)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-0078D6.svg?logo=windows)](https://github.com/gem98sdr-spec/DevEnvChecker-Pro)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-5391FE.svg?logo=powershell)](https://github.com/gem98sdr-spec/DevEnvChecker-Pro)
[![Tools](https://img.shields.io/badge/tools-200%2B-10B981.svg)](#دسته‌بندی‌های-پشتیبانی‌شده-۲۰۰-ابزار)
[![License: MIT](https://img.shields.io/badge/license-MIT-yellow.svg)](LICENSE)

[**English**](README.md) · [**فارسی (Persian)**](README.fa.md)

</div>

---

## معرفی پروژه

**DevEnvChecker Pro** یک مجموعه ابزار پرتابل و سبک مبتنی بر PowerShell و رابط وب برای برنامه‌نویسان ویندوز است. این ابزار **۲۰۰ ابزار و کتابخانه در ۱۲ دسته‌بندی تخصصی** را روی سیستم شما اسکن می‌کند و امکان نصب، به‌روزرسانی و حذف ایمن آن‌ها را از طریق **Winget**، **pip**، **npm**، **Composer** و **VS Code CLI** فراهم می‌سازد.

کاملاً سازگار با ویندوز ۱۰ و ۱۱ (**PowerShell 5.1 و PowerShell 7+**) بدون نیاز به نصب هیچ پکیج جانبی.

---

## قابلیت‌های کلیدی نسخه ۴.۰

* **سه حالت اجرایی منعطف:**
  * **استودیوی حرفه‌ای PowerShell (`Run_PowerShell_Studio.bat`):** محیط ترمینال مدرن (TUI) با کادرهای گرافیکی، صفحه‌بندی، نوار پیشرفت دسته‌بندی‌ها و جستجوی آنی.
  * **داشبورد گرافیکی فارسی در مرورگر (`Run_GUI_Dashboard.bat`):** سرور محلی امن روی `127.0.0.1` بدون نیاز به دسترسی ادمین.
  * **گزارش فوری HTML (`Run_Quick_HTML_Report.bat`):** ساخت خودکار گزارش کامل و مستقل `DevCheck_Report.html`.
* **تایید اجباری قبل از هر عملیات:** هیچ بسته‌ای بدون تایید شما نصب، آپدیت یا حذف نمی‌شود. پیش از شروع، پیش‌نیازهای وابسته (مثلاً نصب خودکار Python پیش از OpenCV) تشخیص داده شده، حجم دقیق بسته‌ها به‌صورت آنلاین از **PyPI / npm / Winget** استعلام می‌شود و مجموع حجم دانلود در کنار فضای آزاد درایو C نمایش داده می‌شود.
* **نوار پیشرفت دانلود لحظه‌ای (Live Progress Card):** نمایش زنده درصد، نوار گرافیکی، حجم دانلودشده از حجم کل (`MB / MB`)، سرعت دانلود (`MB/s`)، زمان سپری‌شده و زمان باقی‌مانده (ETA).
* **صف نصب (سبد انتخاب):** ابزارهای مورد نظر را از دسته‌های مختلف با `+1,5,42` به سبد اضافه کرده و با یک تایید همه را یکجا نصب کنید.
* **۱۲ پکیج تخصصی آماده:** پکیج‌های آماده برای فرانت‌اند مدرن، فول‌استک JS/TS، وب و ربات پایتون، هوش مصنوعی و بینایی ماشین، PHP/لاراول، دواپس، موبایل و...
* **اسکنر هوشمند پوشه پروژه و پزشک سیستم:** بررسی خودکار فایل‌های پروژه برای شناسایی وابستگی‌های نصب‌نشده + بررسی RAM، دیسک، اینترنت، Winget، Git و `PATH` و تولید اسکریپت انتقال (`My_DevSetup_Portable.ps1`).

---

## نحوه نصب و اجرا

۱. آخرین نسخه را از بخش [Releases](https://github.com/gem98sdr-spec/DevEnvChecker-Pro/releases) دانلود کنید (یا ریپازیتوری را با `git clone` بگیرید).  
۲. فایل فشرده ZIP را به‌صورت کامل **Extract** کنید *(فایل‌ها را مستقیماً از داخل محیط زیپ اجرا نکنید!)*.  
۳. بسته به نیازتان روی یکی از فایل‌های زیر دابل‌کلیک کنید:

| فایل اجرایی | حالت اجرا | کاربرد |
| :--- | :--- | :--- |
| `Run_PowerShell_Studio.bat` | استودیوی ترمینال (TUI) | سریع‌ترین حالت با کلیدهای میانبر، سبد نصب و ابزارهای سیستمی |
| `Run_GUI_Dashboard.bat` | داشبورد گرافیکی در مرورگر | مدیریت بصری فارسی، انتخاب پکیج‌های آماده و اسکن پوشه پروژه |
| `Run_Quick_HTML_Report.bat` | گزارش فوری HTML | ساخت سریع گزارش آفلاین و قابل اشتراک‌گذاری از وضعیت سیستم |

> **نکته:** برای نصب ابزارهای سنگین سیستمی مانند Docker، MySQL، PostgreSQL یا Visual Studio بهتر است روی فایل `.bat` راست‌کلیک کرده و **Run as administrator** را انتخاب کنید.

---

## کلیدهای میانبر در PowerShell Studio

| کلید / دستور | عملکرد |
| :--- | :--- |
| `1` یا `1,5,22` | بررسی و نصب فوری (با پنجره تایید و نمایش حجم واقعی) |
| `+1,5,22` | افزودن ابزارها به صف نصب (سبد انتخاب) |
| `U <عدد>` / `X <عدد>` | آپدیت یا حذف ابزار انتخابی (با تایید) |
| `N` / `B` | رفتن به صفحه بعد / صفحه قبل |
| `G` | انتخاب دسته‌بندی (۱۲ دسته همراه با نوار پیشرفت هر دسته) |
| `/` | جستجوی سریع بین ۲۰۰ ابزار و کتابخانه |
| `V` | فیلتر نمایش (همه / فقط نصب‌نشده‌ها / فقط نصب‌شده‌ها) |
| `K` | مدیریت و نصب یکجای صف انتخاب (Cart) |
| `P` | مشاهده و نصب ۱۲ پکیج تخصصی آماده |
| `C` | نصب تمام موارد ناقصِ دسته‌بندی فعلی (با تایید) |
| `S` | اسکنر هوشمند پوشه پروژه |
| `D` | پزشک سیستم (RAM، دیسک، اینترنت، Winget، Git، PATH) |
| `W` | بررسی و آپدیت نرم‌افزارهای قدیمی ویندوز با Winget |
| `T` | ابزارهای سریع (تنظیم Git، ساخت `.venv`، پاک‌سازی کش، ساخت اسکریپت انتقال، گزارش HTML، پوشه لاگ‌ها) |
| `R` / `Q` | اسکن مجدد سیستم / خروج |

---

## دسته‌بندی‌های پشتیبانی‌شده (۲۰۰ ابزار)

| ردیف | دسته‌بندی | تعداد | نمونه ابزارها |
| :-: | :--- | :-: | :--- |
| ۱ | **زبان‌های برنامه‌نویسی** | ۱۶ | Python, Node.js, Bun, Deno, PHP, .NET 8/9, Java 21, Go, Rust, GCC, LLVM, Ruby, Dart, Zig, Lua |
| ۲ | **محیط‌های توسعه (IDE)** | ۱۱ | VS Code, Cursor AI, Windsurf AI, Visual Studio, PyCharm, IntelliJ IDEA, Android Studio, Neovim, Zed |
| ۳ | **گیت، ترمینال و ابزارهای پایه** | ۱۵ | Git, Git LFS, GitHub CLI, LazyGit, Windows Terminal, PowerShell 7, WSL, CMake, FFmpeg, 7-Zip, jq, ripgrep |
| ۴ | **دیتابیس و سرور محلی** | ۱۱ | MySQL, MariaDB, PostgreSQL, SQLite, MongoDB, XAMPP, Laragon, DBeaver, HeidiSQL, pgAdmin 4 |
| ۵ | **دواپس، کلود و تست API** | ۱۴ | Docker, kubectl, Helm, Terraform, AWS CLI, Postman, Bruno, Insomnia, Ngrok, Cloudflare Tunnel, WinSCP |
| ۶ | **مدیریت بسته‌ها** | ۹ | pip, uv, Poetry, Pipenv, Miniconda, npm, pnpm, Yarn, Composer |
| ۷ | **فریمورک‌ها و ابزارهای JS/وب** | ۲۴ | TypeScript, Vite, Tailwind, Next.js, Nuxt, Vue, Angular, Astro, NestJS, Express, Prisma, Biome, Vitest |
| ۸ | **پایتون: وب، API و ربات** | ۲۲ | Django, DRF, Flask, FastAPI, Pydantic, HTTPX, SQLAlchemy, Celery, Aiogram, Telethon, discord.py |
| ۹ | **پایتون: هوش مصنوعی، داده و بینایی ماشین** | ۲۶ | NumPy, Pandas, Polars, PyTorch, TensorFlow, Transformers, LangChain, OpenAI, Google GenAI, OpenCV, YOLO |
| ۱۰ | **پایتون: دسکتاپ، اسکرپینگ و اتوماسیون** | ۲۶ | CustomTkinter, PyQt6, PySide6, Flet, Scrapy, Selenium, Playwright, Rich, Typer, PyInstaller, Pytest, Ruff |
| ۱۱ | **فریمورک‌های PHP، موبایل و جاوا** | ۸ | Laravel, PHPUnit, PHPStan, Flutter, Gradle, Maven, Godot Engine, Ollama App |
| ۱۲ | **افزونه‌های VS Code** | ۱۸ | Python, Pylance, Ruff, Jupyter, ESLint, Prettier, Tailwind, GitLens, Docker, PHP Intelephense, Error Lens |

---

## امنیت و حریم خصوصی

* سرور داشبورد وب منحصراً روی آدرس محلی `127.0.0.1` اجرا می‌شود و از شبکه بیرونی در دسترس نیست.
* هدرهای `Host` و `Origin` در تمامی درخواست‌ها بررسی می‌شوند تا جلوی حملات CSRF و DNS Rebinding گرفته شود.
* هیچ داده‌ای به سرور خارجی ارسال نمی‌شود؛ تنها برای استعلام حجم و نصب بسته‌ها به مخازن رسمی (Winget / PyPI / npm) متصل می‌گردد.

---

## مشارکت و لایسنس

برای افزودن ابزار یا پکیج جدید به `config/tools.json` راهنمای [CONTRIBUTING.md](CONTRIBUTING.md) را ببینید.  
این پروژه تحت لایسنس **MIT** منتشر شده است ([LICENSE](LICENSE)).

</div>
