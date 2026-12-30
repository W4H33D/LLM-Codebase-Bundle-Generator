# LLM Codebase Bundle Generator

Create a single, readable text snapshot of a project's folder structure and source files, then share it with an LLM such as ChatGPT, Gemini, or Claude. The bundle gives the model useful codebase context up front, so you can spend less time explaining what files exist and more time getting help.

Use the snapshot as context for:

- Vibe coding and feature development
- Debugging and code review
- Learning a codebase or exploring unfamiliar code
- Programming exercises and guided explanations
- Planning changes with an LLM

The bundle is a snapshot, not a live connection: generate it again after your code changes to share an updated view.

## Requirements

- Windows PowerShell 5.1 or PowerShell 7+
- Permission to read the project files and write the output file

No modules or package installation are needed.

## Usage

Open PowerShell in this repository and run the script against the project you want to share:

```powershell
.\bundle_project.ps1 -FolderPath "C:\path\to\your\project"
```

By default, the script creates a timestamped file in the current directory, for example `llm_codebase_bundle_20261230_122756.txt`. It prints the output path, number of bundled files, and a SHA-256 fingerprint when finished.

To choose a different output filename:

```powershell
.\bundle_project.ps1 `
  -FolderPath "C:\path\to\your\project" `
  -OutputFile "my-project-context.txt"
```

If PowerShell blocks the script because it is not signed, you can allow it for the current PowerShell process only:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\bundle_project.ps1 -FolderPath "C:\path\to\your\project"
```

Alternatively, run it without changing the execution policy:

```powershell
powershell -ExecutionPolicy Bypass -File .\bundle_project.ps1 -FolderPath "C:\path\to\your\project"
```

## What goes into the bundle

The output contains a directory listing followed by each included file's contents, with clear start/end markers and relative paths. The script skips common generated or dependency directories (such as `.git`, `node_modules`, `bin`, and `dist`), common binary file types, environment files, and private-key/certificate files. The generated output file itself is not included when it is inside the target project.

These are sensible defaults, not a complete security scanner. Check the bundle before uploading it: source code, configuration, logs, or other text files can still contain credentials, personal information, or proprietary material. Remove anything you do not want to share, and only upload code you are authorized to share.

## Tips for better LLM context

1. Generate a fresh bundle after meaningful code changes.
2. Upload the `.txt` file to your LLM conversation or project files.
3. Tell the LLM what you want to do and ask it to use the bundle as the current codebase context.
4. For a very large project, point the script at the relevant subdirectory to keep the context focused.

The output is plain text and may become too large for an LLM's upload or context limits. If that happens, bundle a smaller directory or exclude additional files before sharing.

## License

No license is currently specified. Unless a license is added, standard copyright protections apply.
