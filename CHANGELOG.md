# Changelog

All notable changes to **DevEnvChecker Pro** will be documented in this file.

## [4.0.0] - 2026-12-30

### Added
- **Redesigned PowerShell TUI Studio (`src/CLI.ps1`):** Modern ANSI box-drawing interface with pagination, category completion bars, installation cart/queue (`+1,5,22`), instant search (`/`), and quick tools (`T`).
- **Mandatory Pre-Install Confirmation Workflow:** Automatically resolves missing dependencies, fetches live package sizes from PyPI / npm / Winget, displays free space on `C:`, and requires explicit `[Y/N]` confirmation.
- **Live Download Progress Card:** Real-time percentage bar, downloaded vs. total size (`MB/MB`), speed (`MB/s`), elapsed time, and ETA.
- **200 Tools Across 12 Categories & 12 Stack Presets:** Full catalog defined declaratively in `config/tools.json`.
- **Interactive Local Web Dashboard (`src/Server.ps1` & `web/index.html`):** Loopback-only `.NET TcpListener` server (no admin required) with project folder scanning, System Doctor, and one-click HTML/script export.
- **Security Hardening:** Strict `Host` and `Origin` header validation on the local HTTP server to prevent CSRF and DNS rebinding.
