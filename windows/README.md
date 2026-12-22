---
title: Win-Dotfiles
author: Andy6
date: Saturday, March, 02, 2024
---

# Windows dotfiles

Formerly the [`.win-dotfiles`](https://github.com/ESSO0428/.win-dotfiles) repo, merged into
`.dotfiles` with its history. Install with `install.ps1` at the repo root (see the root README);
the old `LoadMyVimKeyMapForAllEditorOnly.ps1`, `LoadUserDocument.ps1` and
`CopyImSelectToSystemPath.ps1` copy scripts were replaced by it.

```text
windows/
├── home/                 → ~               .ideavimrc (JetBrains), keymap.vim (VS Code)
├── localappdata/nvim/    → %LOCALAPPDATA%\nvim   Windows-only Neovim / Neovim Qt config
├── documents/            → Documents       config.xlaunch, PowerShell dotfiles.ps1 + profile (template)
├── obsidian/             → Obsidian Vault  .obsidian.vimrc (copied, the vault syncs via OneDrive)
├── overrides/<package>/  replaces a shared file on Windows only (currently unused)
├── im-select.exe         → ~ and C:\Windows (copied)
└── Nvim-QT-Right-Click.reg   import by hand
```

## VimKeyMap for other editors

- **Visual Studio Code**: `keymap.vim` in `C:\Users\Andy6`
- **JetBrains IDE**: `.ideavimrc` in `C:\Users\Andy6`
- **Obsidian**: `.obsidian.vimrc` in the vault. The vault lives in
  `OneDrive\應用程式\remotely-save\Obsidian Vault` (`Apps` / `Applications` on English Windows),
  so `install.ps1` copies it there instead of linking.

## Neovim

`localappdata/nvim/` is a separate, lighter config than the Linux one in `~/.config/nvim`:
Windows is slower, so it keeps fewer plugins. `install.ps1` links the whole directory with a
junction (no admin needed).

### Install Neovim with bob

Neovim comes from [bob](https://github.com/MordechaiHadad/bob), at the same version as Linux
(0.12.3). The config needs Neovim 0.11+; several plugins (gitsigns, mason-lspconfig v2, telescope
master, nvim-treesitter main) no longer support 0.10.

1. **C++ build tools** (MSVC `link.exe`; Rust crates and tree-sitter parsers compile with it).
   VS Code is not enough. First check whether MSVC is already there (prints the install path if
   so; no output means it is missing):

   ```powershell
   $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
   & $vswhere -products * -requires Microsoft.VisualStudio.Workload.VCTools -property installationPath
   ```

   - **No Build Tools at all** (`vswhere.exe` missing): install them with the C++ workload.

     ```powershell
     winget install --id Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
     ```

   - **Build Tools installed but no C++** (the check prints nothing): winget then tries an upgrade
     and fails with `安裝程式失敗，結束代碼為: 1` / exit code 1. Add the workload to the existing
     install with the Visual Studio Installer instead. It must run elevated from the start:
     `--passive` never shows UAC, so in a normal window it stops with `Exit Code: 5007` ("Commands
     with --quiet or --passive should be run elevated from the beginning"), even for an admin
     account. This works from any window (accept the UAC prompt):

     ```powershell
     $vs = & $vswhere -products * -property installationPath | Select-Object -First 1
     Start-Process -Verb RunAs -Wait -FilePath "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\setup.exe" `
       -ArgumentList "modify --installPath `"$vs`" --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended --passive --norestart"
     ```

     Or open *Visual Studio Installer* → Build Tools 2022 → *Modify* → *Desktop development with
     C++*. Wait for the progress window to close (several minutes), then run the check again.
     If it still prints nothing, read the newest `%TEMP%\dd_setup_*.log` for `Exit Code` and `Error`.

2. **Rust**, through rustup. bob 4.3 needs rustc 1.87 or newer
   (`error: cannot install package bob-nvim ... requires rustc 1.87` means it is too old):

   ```powershell
   rustup --version                 # missing? winget install --id Rustlang.Rustup
   rustup update stable
   rustup default stable            # if the active toolchain is pinned to an old version
   rustc --version
   ```

   A fixed-version `winget` package such as `Rustlang.Rust.MSVC` does not upgrade across
   versions: uninstall it and install `Rustlang.Rustup` instead.

3. **NASM**, needed by `aws-lc-sys` when building bob. Without admin rights the installer puts it
   in `%LOCALAPPDATA%\bin\NASM`, which is not on `PATH`:

   ```powershell
   winget install --id NASM.NASM
   $nasm = "$env:LOCALAPPDATA\bin\NASM"   # or C:\Program Files\NASM if installed as admin
   $env:Path = "$nasm;$env:Path"
   [Environment]::SetEnvironmentVariable('Path', "$nasm;" + [Environment]::GetEnvironmentVariable('Path', 'User'), 'User')
   nasm -v
   ```

   To skip steps 1–3 for bob itself, download `bob-windows-x86_64.zip` from the bob releases and
   put `bob.exe` on `PATH` (the build tools are still needed for tree-sitter parsers).

4. **bob and Neovim**:

   ```powershell
   cargo install bob-nvim
   bob use 0.12.3
   # add the nvim-bin directory bob prints (default below) to the user PATH
   $bin = "$env:LOCALAPPDATA\bob\nvim-bin"
   [Environment]::SetEnvironmentVariable('Path', "$bin;" + [Environment]::GetEnvironmentVariable('Path', 'User'), 'User')
   ```

   The system `PATH` comes before the user `PATH`, so a Neovim installed by winget/MSI in
   `C:\Program Files\Neovim` still wins. Remove it (there may be several versions):

   ```powershell
   winget list --name Neovim
   winget uninstall --id Neovim.Neovim --all-versions
   ```

   In a new terminal, `Get-Command nvim -All` should list only `...\bob\nvim-bin\nvim.exe`. To go
   back to an older Neovim, run `bob use <version>`.

5. Open Neovim and run `:Lazy restore` so plugins match `lazy-lock.json`. Do not run `:Lazy update`
   on an older Neovim: current plugin versions may require a newer one.

### Tree-sitter parsers

The config uses the nvim-treesitter `main` branch, which compiles parsers locally with the
**tree-sitter CLI** and a C compiler (the build tools above):

```powershell
cargo install --locked tree-sitter-cli   # prefer Cargo over the global npm package, as on Linux
tree-sitter --version
```

Without the CLI, Neovim warns once ("nvim-treesitter (main) skipped parser install") and files
open without tree-sitter highlighting.

On the first start after an update the parsers in `ensure_installed` are built. **Open only one
Neovim (including Neovim Qt windows) until that finishes**: two instances building the same parser
leave a stale lock (`Lock file ... appears stale`) or fail to rename the download
(`Could not rename temp: EPERM`).

If highlighting is missing or queries fail (`Invalid node type`, `Invalid field name`), or
`:checkhealth nvim-treesitter` shows `.` in the H column, rebuild everything. Close every Neovim,
then:

```powershell
$site = "$env:LOCALAPPDATA\nvim-data\site"
Remove-Item -Recurse -Force "$site\parser", "$site\queries", "$site\parser-info" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force "$env:LOCALAPPDATA\Temp\nvim\tree-sitter-*" -ErrorAction SilentlyContinue
Remove-Item -Force "$env:LOCALAPPDATA\tree-sitter\lock\*" -ErrorAction SilentlyContinue
```

Open one Neovim and let it rebuild. Parsers left by the old `master` branch in
`nvim-data\lazy\nvim-treesitter\parser` shadow the new ones; delete that directory too if
`:lua print(vim.inspect(vim.api.nvim_get_runtime_file("parser/lua.*", true)))` lists it.

### VisiData (large-file viewer)

The large-file viewer (`sR`, or `v` when opening a big file) offers VisiData first for tables.
Install it with the packages its loaders need (npz/npy, xlsx/xls, parquet); add `--reinstall` if
it is already installed:

```powershell
uv tool install visidata --python 3.12 --with numpy --with openpyxl --with xlrd --with pyarrow
```

### Microsoft Defender

Real-time scanning checks every file on open, and Neovim reads hundreds of small files at startup
(plugins, runtime), so without exclusions it starts about 10x slower (2.5 s vs 0.24 s measured).
The `defender` entry (last in the interactive package list; pick what to exclude with fzf:
`nvim`, `obsidian`, `logseq`) or `.\install.ps1 defender` (all of them) excludes, in an elevated
window:

- paths: `%LOCALAPPDATA%\nvim`, the repo directory its junction points to, `%LOCALAPPDATA%\nvim-data`
- processes: `nvim.exe` and `nvim-qt.exe`, by file name only. `nvim.exe` covers bob's
  `nvim-bin\nvim.exe` proxy and the real `bob\<version>\bin\nvim.exe` of every version (any
  process named `nvim.exe` matches); `nvim-qt.exe` is the Neovim Qt GUI shell. Files they open are
  not scanned, project files included; tools they start (git, rg, language servers) are separate
  processes and still are.

`obsidian` and `logseq` add only the process (`Obsidian.exe`, `Logseq.exe`, by name, which also
covers their Electron child processes), not the vault: excluding the vault path would skip every
program writing into it. Their own startup is barely affected (bundled code); the gain is indexing
a large vault or graph, which reads every note and attachment. Files they open (attachments,
community plugin JS) are then not scanned, so add them only if indexing is noticeably slow.

Exclusions lower protection. For project folders prefer a Windows 11 Dev Drive (Defender
performance mode) over excluding them.

### Neovim Qt

Right-click menu: import `Nvim-QT-Right-Click.reg` (double-click it, needs admin). It points to
`C:\Program Files\neovim-qt 0.2.18\bin\nvim-qt.exe`; update the path after upgrading Neovim Qt.

Neovim Qt finds `nvim` on `PATH`, so it uses bob's version. It does not handle the `restart` UI
event, so do not use `:restart` / `ZR` in it: Neovim stops, and the new server keeps running with
no UI attached (check with `Get-CimInstance Win32_Process -Filter "Name='nvim.exe'"`). Use
`:restart` in a terminal Neovim instead.

Desktop shortcut:

```powershell
# NOTE: This script creates a Neovim Qt shortcut on the desktop.
#       If the shortcut already exists, it will be deleted and recreated (overwrite behavior).
$desktop = [Environment]::GetFolderPath("Desktop")
$shortcutPath = Join-Path $desktop "nvim-qt.exe.lnk"

if (Test-Path $shortcutPath) {
    Remove-Item $shortcutPath -Force
}

$WshShell = New-Object -ComObject WScript.Shell
$Shortcut = $WshShell.CreateShortcut($shortcutPath)
$Shortcut.TargetPath = "C:\Program Files\neovim-qt 0.2.18\bin\nvim-qt.exe"
$Shortcut.WorkingDirectory = "$env:USERPROFILE"
$Shortcut.IconLocation = "C:\Program Files\neovim-qt 0.2.18\bin\nvim-qt.exe"
$Shortcut.Description = "Launch Neovim Qt in Home Folder"
$Shortcut.Save()
```

## PowerShell profile

The shared settings live in `documents/PowerShell/dotfiles.ps1`, which `install.ps1` links to
`Documents\PowerShell\dotfiles.ps1`. It skips oh-my-posh and PSFzf when they are not installed.

`documents/PowerShell/Microsoft.PowerShell_profile.ps1` is a template that only dot-sources
`dotfiles.ps1`. What `install.ps1 documents` does with the live profile, which is never linked
because installers (conda, Chocolatey) append to it:

- No profile yet: copies the template.
- Profile that already loads `dotfiles.ps1`: left alone.
- Profile that does not: backs it up to `~\.dotfiles-backup\` and adds a `#region dotfiles` block
  at the top (after any `using` / `param`), so the machine's own settings still win. The interactive
  mode asks first; `-SkipProfile` turns this off.

Keep machine-specific settings in the live profile. If an older profile sets up oh-my-posh, PSFzf
or PSReadLine itself, the installer warns: remove the duplicates by hand. For conda, run `conda init powershell`
instead of copying `documents/PowerShell/profile.ps1` (its path to `anaconda3` is machine specific).

## im-select

`im-select.exe` switches input methods on Windows. It also serves VS Code, Obsidian and Neovim /
LunarVim (remote or WSL; remote needs a reverse ssh tunnel, see `reverse-ssh-tunnel-manager` in
the root README).

- Installed to `C:\Windows` and `C:\Users\Andy6` (`C:\Windows` needs an administrator shell).
- Latest version: [download](https://github.com/daipeihust/im-select/raw/master/win/out/x86/im-select.exe)
