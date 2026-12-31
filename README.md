<div align="center">

# DevEnvChecker Pro

**All-in-One Windows Developer Environment Auditor, Package Installer & Web Dashboard**

*Scan, verify, install, update, and export 200+ developer tools, languages, frameworks, libraries, and VS Code extensions — zero external dependencies required.*

[![Version](https://img.shields.io/badge/version-4.0.0-blue.svg)](https://github.com/gem98sdr-spec/DevEnvChecker-Pro/releases)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-0078D6.svg?logo=windows)](https://github.com/gem98sdr-spec/DevEnvChecker-Pro)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-5391FE.svg?logo=powershell)](https://github.com/gem98sdr-spec/DevEnvChecker-Pro)
[![Tools](https://img.shields.io/badge/tools-200%2B-10B981.svg)](#supported-categories-200-tools)
[![License: MIT](https://img.shields.io/badge/license-MIT-yellow.svg)](LICENSE)

[**English**](README.md) · [**فارسی (Persian)**](README.fa.md)

</div>

---

## Overview

**DevEnvChecker Pro** is a lightweight, portable PowerShell & Web GUI suite for Windows developers. Whether you are setting up a fresh workstation, onboarding to a new codebase, or auditing installed SDKs and packages, it inspects **200 tools across 12 categories** and lets you install, upgrade, or remove them safely via **Winget**, **pip**, **npm**, **Composer**, and **VS Code CLI**.

It runs out of the box on stock Windows 10/11 (**PowerShell 5.1 & PowerShell 7+**) with no runtime installation required.

---

## Screenshots

> Add your screenshots inside `docs/screenshots/` and uncomment the lines below after pushing to GitHub.

| PowerShell TUI Studio | Interactive Web Dashboard |
| :---: | :---: |
| ![PowerShell Studio](docs/screenshots/tui-studio.png) | ![Web Dashboard](docs/screenshots/web-dashboard.png) |

---

## Key Features

* **Three Execution Modes:**
  * **PowerShell Studio (`Run_PowerShell_Studio.bat`):** Modern box-drawing ANSI terminal UI (TUI) with pagination, category progress bars, cart/queue, and instant search.
  * **Interactive Web Dashboard (`Run_GUI_Dashboard.bat`):** Pure `.NET TcpListener` local server (`127.0.0.1`, no Admin required) serving a responsive Persian/RTL web UI.
  * **Instant HTML Report (`Run_Quick_HTML_Report.bat`):** Scans your machine and generates a self-contained `DevCheck_Report.html` snapshot.
* **Mandatory Pre-Install Confirmation:** Nothing installs silently without approval. Before every install, upgrade, or uninstall, DevEnvChecker resolves missing prerequisites automatically, queries live package sizes from **PyPI / npm / Winget**, checks free space on `C:`, and prompts for confirmation.
* **Real-Time Live Progress Card:** Displays live percentage, graphical progress bar, downloaded size (`MB / MB`), transfer speed (`MB/s`), elapsed time, and ETA.
* **12 Curated Stack Presets:** One-click stacks for Modern Frontend, Full-Stack JS/TS, Python Web & Bots, AI/LLM & Computer Vision, PHP/Laravel, DevOps/Cloud, Mobile, Systems (Rust/Go/C++), and more.
* **Smart Project Folder Scanner:** Point it at any project folder (`package.json`, `requirements.txt`, `composer.json`, `Dockerfile`, etc.) to detect required tools and missing dependencies.
* **System Doctor & Portable Exporter:** Audits RAM, disk space, connectivity, Winget, Git, and `PATH`, and exports a standalone `My_DevSetup_Portable.ps1` script to replicate your setup on another machine.

---

## Quick Start

### Option 1: Download Release (Recommended)
1. Download the latest `.zip` archive from the [Releases](https://github.com/gem98sdr-spec/DevEnvChecker-Pro/releases) page.
2. **Extract the entire archive** to a normal folder (do **not** run `.bat` files directly from inside the zip preview).
3. Double-click your preferred launcher:

| Launcher | Mode | Best For |
| :--- | :--- | :--- |
| `Run_PowerShell_Studio.bat` | Interactive TUI Studio | Fast keyboard-driven scanning, cart installs & system tools |
| `Run_GUI_Dashboard.bat` | Local Web GUI Dashboard | Visual browsing, stack presets & project folder scanning |
| `Run_Quick_HTML_Report.bat` | Standalone HTML Report | Generating a shareable audit report in seconds |

### Option 2: Clone via Git
```bash
git clone https://github.com/gem98sdr-spec/DevEnvChecker-Pro.git
cd DevEnvChecker-Pro
.\Run_PowerShell_Studio.bat
```

> **Tip:** For system-wide installers (such as Docker Desktop, MySQL, PostgreSQL, or Visual Studio), right-click the `.bat` file and choose **Run as administrator**.

---

## PowerShell Studio Shortcuts

| Key / Command | Action |
| :--- | :--- |
| `1` or `1,5,22` | Inspect and install selected item(s) immediately (with confirmation & live size) |
| `+1,5,22` | Add item(s) to the installation cart/queue |
| `U <id>` / `X <id>` | Upgrade or uninstall a tool (with confirmation) |
| `N` / `B` | Next / Previous page |
| `G` | Browse by category (12 categories with completion bars) |
| `/` | Instant search across all 200 tools |
| `V` | Toggle filter (All / Missing only / Installed only) |
| `K` | Manage & install cart queue in one batch |
| `P` | Open 12 ready-to-use developer stack presets |
| `C` | Install all missing items in the current category |
| `S` | Smart Project Folder Scanner |
| `D` | System Doctor (RAM, Disk, Network, Winget, Git, PATH) |
| `W` | Check & upgrade outdated Windows packages via Winget |
| `T` | Quick Tools (Git setup, `.venv` creator, cache cleanup, HTML/script export, logs) |
| `R` / `Q` | Rescan environment / Quit |

---

## Supported Categories (200 Tools)

| # | Category | Count | Highlights |
| :-: | :--- | :-: | :--- |
| 1 | **Languages** | 16 | Python, Node.js, Bun, Deno, PHP, .NET 8/9, Java 21, Go, Rust, GCC, LLVM, Ruby, Dart, Zig, Lua |
| 2 | **IDEs & Editors** | 11 | VS Code, Cursor AI, Windsurf AI, Visual Studio, PyCharm, IntelliJ IDEA, Android Studio, Neovim, Zed |
| 3 | **Core Tools** | 15 | Git, Git LFS, GitHub CLI, LazyGit, Windows Terminal, PowerShell 7, WSL, CMake, FFmpeg, jq, ripgrep |
| 4 | **Databases** | 11 | MySQL, MariaDB, PostgreSQL, SQLite, MongoDB, XAMPP, Laragon, DBeaver, HeidiSQL, pgAdmin 4 |
| 5 | **DevOps & API** | 14 | Docker, kubectl, Helm, Terraform, AWS CLI, Postman, Bruno, Insomnia, Ngrok, Cloudflared |
| 6 | **Package Managers** | 9 | pip, uv, Poetry, Pipenv, Miniconda, npm, pnpm, Yarn, Composer |
| 7 | **JS & Web Frameworks** | 24 | TypeScript, Vite, Tailwind, Next.js, Nuxt, Vue, Angular, Astro, NestJS, Prisma, Biome, Vitest |
| 8 | **Python Web & Bots** | 22 | Django, DRF, Flask, FastAPI, Pydantic, HTTPX, SQLAlchemy, Celery, Aiogram, Telethon, discord.py |
| 9 | **Python AI & Data** | 26 | NumPy, Pandas, Polars, PyTorch, TensorFlow, Transformers, LangChain, OpenAI, Google GenAI, OpenCV, YOLO |
| 10 | **Python GUI & Auto** | 26 | CustomTkinter, PyQt6, Flet, Scrapy, Selenium, Playwright, Rich, Typer, PyInstaller, Pytest, Ruff |
| 11 | **Other Frameworks** | 8 | Laravel, PHPUnit, PHPStan, Flutter, Gradle, Maven, Godot Engine, Ollama App |
| 12 | **VS Code Extensions** | 18 | Python, Pylance, Ruff, ESLint, Prettier, Tailwind, GitLens, Docker, PHP Intelephense, Error Lens |

---

## Project Structure

```text
DevEnvChecker-Pro/
├── config/
│   └── tools.json                 # Declarative catalog of 200 tools & 12 stack presets
├── src/
│   ├── Core.ps1                   # Detection engine, live metadata, dependency resolver & exporters
│   ├── CLI.ps1                    # Interactive ANSI PowerShell TUI Studio
│   ├── Server.ps1                 # Localhost-only (.NET TcpListener) HTTP server for Web GUI
│   └── QuickReport.ps1            # One-click standalone HTML report generator
├── web/
│   └── index.html                 # Responsive interactive Web Dashboard UI
├── logs/                          # Daily session logs (ignored by Git)
├── Run_PowerShell_Studio.bat      # Launcher for PowerShell TUI Studio
├── Run_GUI_Dashboard.bat          # Launcher for Web GUI Dashboard
├── Run_Quick_HTML_Report.bat      # Launcher for standalone HTML report
├── README.md                      # English documentation
├── README.fa.md                   # Persian documentation
├── CHANGELOG.md                   # Release history
├── CONTRIBUTING.md                # Guide to adding tools & presets
└── LICENSE                        # MIT License
```

---

## Requirements & Security

* **OS:** Windows 10 or Windows 11
* **Shell:** Windows PowerShell 5.1 (built-in) or PowerShell 7+
* **Optional:** [Winget (App Installer)](https://aka.ms/getwinget) for Windows system package installations
* **Security:**
  * The web dashboard binds strictly to `127.0.0.1` (loopback only) on an ephemeral local port (`18765–18799`).
  * `Host` and `Origin` headers are validated on every request to prevent cross-site CSRF and DNS-rebinding attacks.
  * Only whitelisted tool IDs defined in `config/tools.json` can be executed, and every operation requires explicit user confirmation.

---

## Contributing

Contributions are welcome! Adding a new developer tool or stack preset only requires editing `config/tools.json`. See [CONTRIBUTING.md](CONTRIBUTING.md) for the exact schema and guidelines.

---

## License

Distributed under the **MIT License**. See [LICENSE](LICENSE) for more information.
