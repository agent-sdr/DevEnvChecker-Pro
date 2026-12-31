# Contributing to DevEnvChecker Pro

Thank you for your interest in contributing! You can help by reporting bugs, suggesting new developer tools, or improving the PowerShell / Web UI.

## Adding a New Tool to `config/tools.json`

All 200+ tools are defined declaratively inside `config/tools.json`. To add a new tool:

1. Fork the repository and create a new branch (`git checkout -b feat/add-my-tool`).
2. Add a new entry under the `"tools"` array in `config/tools.json` following the existing schema:
   ```json
   {
     "id": "my_tool_id",
     "name": "My Tool Name",
     "category": "Core Tools",
     "category_fa": "گیت، ترمینال و ابزارهای پایه",
     "check_type": "command",
     "command": "mytool",
     "args": "--version",
     "install_method": "winget",
     "install_target": "Publisher.MyTool",
     "approx_size_mb": 25,
     "description": "Short description of the tool",
     "requires": []
   }
   ```
3. Validate that `config/tools.json` is valid UTF-8 JSON.
4. Test launching `Run_PowerShell_Studio.bat` and `Run_GUI_Dashboard.bat` on Windows.
5. Open a Pull Request describing your addition.

## Encoding Guidelines

- Keep all `.ps1` files saved as **UTF-8 with BOM** and **CRLF** line endings for full compatibility with Windows PowerShell 5.1.
- Keep `.bat` files with **CRLF** line endings.
