#Requires -Version 7
<#
.SYNOPSIS
  Windows 版安裝程式：把 dotfiles 連結或複製到 Windows 的對應位置（Linux 請用 install.sh）

.DESCRIPTION
  不帶參數執行時進入互動模式：勾選 package，再逐一決定和 repo 不同的檔案怎麼處理。

  package      內容                                              方式
  claude       ~/.claude（和 Linux 共用同一份 settings.json）          symlink
  opencode     ~/.config/opencode                                symlink
  pi           ~/.pi/agent                                       symlink
  herdr        $XDG_CONFIG_HOME\herdr 或 %APPDATA%\herdr 的 config.toml（和 Linux 共用）  symlink
  agents       ~/.agents/skills.list、scripts/*.ps1（.sh 與 bash 腳本不會連結）  symlink
               之後把 ~/.agents/scripts 加進使用者 PATH，並執行 sync-skills.ps1
  vimrc        ~/.ideavimrc、~/keymap.vim                         symlink
  nvim         %LOCALAPPDATA%\nvim（整個目錄）                     junction
  documents    Documents\config.xlaunch、PowerShell\dotfiles.ps1   symlink
               Documents\PowerShell\Microsoft.PowerShell_profile.ps1  copy once
               （不存在時從範本複製；已存在但沒載入 dotfiles.ps1 時，備份後在開頭加上載入區塊）
  obsidian     OneDrive 的 remotely-save\Obsidian Vault\.obsidian.vimrc  copy
  im-select    ~/im-select.exe、C:\Windows\im-select.exe（需要系統管理員）  copy
  defender     Microsoft Defender 排除清單（fzf 複選：nvim、obsidian、logseq）  需要系統管理員

  目標已存在、而且不是指向 repo 的檔案，預設先搬到 ~/.dotfiles-backup/<時間>/ 再連結（repo 版本優先）。

  defender 不是檔案：選了之後再用 fzf 複選要加進 Defender 排除清單的設定（需要系統管理員，會跳出 UAC）。
  Defender 每次開檔都會掃描，nvim 啟動要讀數百個小檔，沒排除時啟動約慢 10 倍。nvim 排除的是
  %LOCALAPPDATA%\nvim（含 junction 指向的 repo 目錄）、%LOCALAPPDATA%\nvim-data 兩個路徑，
  以及名為 nvim.exe 的處理程序（只寫檔名，任何位置的 nvim.exe 都算，含 bob 的轉發程式與各版本；
  它開的所有檔案都不掃，包括專案檔；它叫起來的 git、rg、LSP 仍會掃）。
  排除會降低防護，所以 -All 和不帶 package 的非互動模式都不包含 defender，要明確指定。

  需要 PowerShell 7（pwsh）。建立 symlink 需要「開發人員模式」或系統管理員權限：
  兩者都沒有時（或要複製 im-select.exe 到 C:\Windows 時），會詢問是否以系統管理員身分在新視窗
  繼續（跳出 UAC）。提權後仍是同一個帳號；目標路徑會在提權前決定好再傳過去。

.EXAMPLE
  .\install.ps1                      # 互動模式
  .\install.ps1 -WhatIf              # 只顯示會做什麼
  .\install.ps1 -Status              # 列出每個檔案的狀態
  .\install.ps1 -Interactive         # 強制互動模式（自動判斷失準時）
  .\install.ps1 -All                 # 不詢問，全部 package，以 repo 為準
  .\install.ps1 claude nvim          # 不詢問，只處理指定 package
  .\install.ps1 -Adopt pi            # 以這台的版本為準，收進 repo（之後用 git diff 檢查）
  .\install.ps1 defender            # 不詢問，把所有可排除的設定加進 Defender 排除清單
#>
[CmdletBinding(SupportsShouldProcess)]
param(
  [Parameter(Position = 0, ValueFromRemainingArguments)]
  [string[]]$Packages = @(),
  [switch]$All,
  [switch]$Adopt,
  [switch]$Status,
  # 強制互動模式（自動判斷失準時用，例如從 WSL 呼叫 pwsh.exe）
  [switch]$Interactive,
  # 內部用：提權後的視窗只做 Defender 排除，格式 "nvim"（以逗號分隔）
  [string]$DefenderPlan = '',
  # 測試用：改變目標位置
  [string]$HomeDir = $HOME,
  [string]$LocalAppData = $env:LOCALAPPDATA,
  [string]$Documents = [Environment]::GetFolderPath('MyDocuments'),
  [string]$AppData = $env:APPDATA,
  [string]$OneDriveRoot = '',
  # 不要在既有的 PowerShell profile 加上載入 dotfiles.ps1 的區塊
  [switch]$SkipProfile,
  # 內部用：自動提權後的視窗用來接續執行，格式 "claude=repo,pi=adopt"
  [string]$Plan = '',
  [switch]$Elevated
)

$ErrorActionPreference = 'Stop'
# 輸出用 UTF-8，否則中文和 ✔ 會被轉成主控台的字碼頁（Big5）而變成亂碼或問號
[Console]::OutputEncoding = [Text.UTF8Encoding]::new()
$Repo = $PSScriptRoot
$Win = Join-Path $Repo 'windows'
$Backup = Join-Path $HomeDir ".dotfiles-backup\$(Get-Date -Format 'yyyyMMdd-HHmmss')"
$Cmdlet = $PSCmdlet

$AllPackages = 'claude', 'opencode', 'pi', 'agents', 'herdr', 'vimrc', 'nvim', 'documents', 'obsidian', 'im-select', 'defender'
# defender 會降低防護，-All 和不帶 package 的非互動模式不包含它
$DefaultPackages = @($AllPackages | Where-Object { $_ -ne 'defender' })
$Desc = @{
  'claude'    = 'Claude Code 設定、agents、commands'
  'opencode'  = 'opencode 設定、tui、quota'
  'pi'        = 'pi 設定、sidebar、擴充設定、agents'
  'herdr'     = 'herdr config.toml（$XDG_CONFIG_HOME\herdr，沒設時 %APPDATA%\herdr）'
  'agents'    = 'skills 清單、sync-skills.ps1（並加進 PATH）'
  'vimrc'     = '.ideavimrc、keymap.vim（JetBrains、VS Code）'
  'nvim'      = 'Windows 版 nvim（%LOCALAPPDATA%\nvim）'
  'documents' = 'config.xlaunch、PowerShell 共用設定 dotfiles.ps1、profile（載入 dotfiles.ps1）'
  'obsidian'  = '.obsidian.vimrc（複製到 OneDrive 的 Obsidian Vault）'
  'im-select' = 'im-select.exe（複製到家目錄與 C:\Windows）'
  'defender'  = 'Microsoft Defender 排除清單（選要排除的設定，需要 UAC）'
}

# symlink 不能指向 \\wsl.localhost：WSL 沒開時 Windows 程式就讀不到
if ($Repo -like '\\*') {
  throw "請在 Windows 的 clone 執行（例如 $HOME\.dotfiles），不要透過 $Repo"
}

# ---------------------------------------------------------------- 項目清單
# 每個項目：Package、Source、Target、Kind（link / junction / copy / template）
function New-Entry($pkg, $src, $dst, $kind) {
  [pscustomobject]@{ Package = $pkg; Source = $src; Target = $dst; Kind = $kind }
}

# 檔案開頭是 bash / sh 的 shebang，或副檔名是 .sh，Windows 上不連結
function Test-PosixScript($path) {
  if ($path -like '*.sh') { return $true }
  $first = Get-Content -LiteralPath $path -TotalCount 1 -ErrorAction SilentlyContinue
  return [bool]($first -match '^#!.*\b(bash|sh)\b')
}

# 共用 package：檔案在 repo\<pkg>\ 底下，相對路徑等於在家目錄的位置
# windows\overrides\<pkg>\ 有同路徑的檔案時改用 Windows 版
function Get-SharedEntries($pkg) {
  $root = Join-Path $Repo $pkg
  Get-ChildItem -LiteralPath $root -Recurse -File -Force | ForEach-Object {
    $rel = [IO.Path]::GetRelativePath($root, $_.FullName)
    if (Test-PosixScript $_.FullName) { return }
    $override = Join-Path $Win "overrides\$pkg\$rel"
    $src = if (Test-Path -LiteralPath $override) { $override } else { $_.FullName }
    New-Entry $pkg $src (Join-Path $HomeDir $rel) 'link'
  }
}

function Find-ObsidianVault {
  $roots = @($OneDriveRoot, $env:OneDriveConsumer, $env:OneDrive, (Join-Path $HomeDir 'OneDrive')) |
    Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) } | Select-Object -Unique
  foreach ($root in $roots) {
    foreach ($apps in '應用程式', 'Apps', 'Applications') {
      $vault = Join-Path $root "$apps\remotely-save\Obsidian Vault"
      if (Test-Path -LiteralPath $vault -PathType Container) { return $vault }
    }
  }
  return $null
}

function Test-Admin {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-Entries($pkg) {
  switch ($pkg) {
    { $_ -in 'claude', 'opencode', 'pi', 'agents' } { Get-SharedEntries $pkg }
    'herdr' {
      # herdr 在 Windows 讀 %APPDATA%\herdr（有設 XDG_CONFIG_HOME 時改讀 $XDG_CONFIG_HOME\herdr），
      # 和 Linux 的 ~/.config/herdr 不同，所以不走共用 package 的「相對路徑等於家目錄位置」規則
      $dir = if ($env:XDG_CONFIG_HOME) { Join-Path $env:XDG_CONFIG_HOME 'herdr' } else { Join-Path $AppData 'herdr' }
      New-Entry $pkg (Join-Path $Repo 'herdr\.config\herdr\config.toml') (Join-Path $dir 'config.toml') 'link'
    }
    'vimrc' {
      Get-ChildItem -LiteralPath (Join-Path $Win 'home') -File -Force | ForEach-Object {
        New-Entry $pkg $_.FullName (Join-Path $HomeDir $_.Name) 'link'
      }
    }
    'nvim' { New-Entry $pkg (Join-Path $Win 'localappdata\nvim') (Join-Path $LocalAppData 'nvim') 'junction' }
    'documents' {
      New-Entry $pkg (Join-Path $Win 'documents\config.xlaunch') (Join-Path $Documents 'config.xlaunch') 'link'
      # PowerShell profile 會被 conda init、Chocolatey 等安裝程式修改，所以和 Linux 的 rc 檔一樣：
      # 共用設定 dotfiles.ps1 用 symlink，本機 profile 只從範本複製一次，內容只是載入 dotfiles.ps1
      # profile.ps1 只有 conda init 產生的區塊（路徑寫死），交給 `conda init powershell` 產生，不自動複製
      New-Entry $pkg (Join-Path $Win 'documents\PowerShell\dotfiles.ps1') (Join-Path $Documents 'PowerShell\dotfiles.ps1') 'link'
      $ps = 'Microsoft.PowerShell_profile.ps1'
      New-Entry $pkg (Join-Path $Win "documents\PowerShell\$ps") (Join-Path $Documents "PowerShell\$ps") 'template'
    }
    'obsidian' {
      $vault = Find-ObsidianVault
      if ($vault) {
        New-Entry $pkg (Join-Path $Win 'obsidian\.obsidian.vimrc') (Join-Path $vault '.obsidian.vimrc') 'copy'
      } else {
        Write-Warning "找不到 OneDrive\(應用程式|Apps|Applications)\remotely-save\Obsidian Vault，略過 obsidian"
      }
    }
    'im-select' {
      $exe = Join-Path $Win 'im-select.exe'
      New-Entry $pkg $exe (Join-Path $HomeDir 'im-select.exe') 'copy'
      New-Entry $pkg $exe 'C:\Windows\im-select.exe' 'copy'
    }
  }
}

# ---------------------------------------------------------------- 狀態
function Get-LinkTarget($path) {
  $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
  if (-not $item -or -not $item.LinkType) { return $null }
  $t = $item.LinkTarget
  if (-not [IO.Path]::IsPathRooted($t)) { $t = Join-Path (Split-Path $path) $t }
  return [IO.Path]::GetFullPath($t)
}

# 內容相同就算相同，忽略 CRLF / LF 的差異（舊腳本從 Windows clone 複製出去的檔案是 CRLF）
function Test-SameFile($a, $b) {
  if ((Get-FileHash -LiteralPath $a).Hash -eq (Get-FileHash -LiteralPath $b).Hash) { return $true }
  if ((Get-Item -LiteralPath $a).Length -gt 5MB -or $a -like '*.exe') { return $false }
  $ta = [IO.File]::ReadAllText($a) -replace "`r`n", "`n"
  $tb = [IO.File]::ReadAllText($b) -replace "`r`n", "`n"
  return $ta -ceq $tb
}

# 兩個目錄的檔案清單相同、每個檔案內容也相同（忽略 CRLF）
function Test-SameDir($a, $b) {
  if (-not (Test-Path -LiteralPath $a -PathType Container)) { return $false }
  $fa = @(Get-ChildItem -LiteralPath $a -Recurse -File -Force | ForEach-Object { [IO.Path]::GetRelativePath($a, $_.FullName) } | Sort-Object)
  $fb = @(Get-ChildItem -LiteralPath $b -Recurse -File -Force | ForEach-Object { [IO.Path]::GetRelativePath($b, $_.FullName) } | Sort-Object)
  if (($fa -join "`n") -ne ($fb -join "`n")) { return $false }
  foreach ($rel in $fa) {
    if (-not (Test-SameFile (Join-Path $a $rel) (Join-Path $b $rel))) { return $false }
  }
  return $true
}

# ---------------------------------------------------------------- PowerShell profile
# 讀出 profile 的文字與編碼；不是有效的 UTF-8 / UTF-16 時丟出例外，避免改壞內容
function Read-Profile($path) {
  $reader = [IO.StreamReader]::new($path, [Text.UTF8Encoding]::new($false, $true), $true)
  try { return @{ Text = $reader.ReadToEnd(); Encoding = $reader.CurrentEncoding } } finally { $reader.Dispose() }
}

function Get-ProfileAst($text) {
  $tokens = $errors = $null
  return [Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$errors)
}

# profile 是否會載入 dotfiles.ps1：看語法樹裡的 dot-source（. 路徑 或 . $變數），註解掉的不算
function Test-ProfileLoader($path) {
  $ast = Get-ProfileAst ([IO.File]::ReadAllText($path))
  $vars = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] }, $true) |
    Where-Object { $_.Right.Extent.Text -like '*dotfiles.ps1*' } | ForEach-Object { $_.Left.Extent.Text })
  $dots = $ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq 'Dot' }, $true)
  return [bool]($dots | Where-Object {
      $_.Extent.Text -like '*dotfiles.ps1*' -or $_.CommandElements[0].Extent.Text -in $vars
    })
}

# 在既有 profile 開頭加上載入區塊，其他內容不動；放開頭是為了讓本機設定能蓋過共用設定
function Add-ProfileLoader($path) {
  try { $file = Read-Profile $path } catch {
    Write-Warning "$path 不是 UTF-8，沒有修改。請自行加上：. (Join-Path `$PSScriptRoot 'dotfiles.ps1')"
    return
  }
  $text = $file.Text
  $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
  $block = @(
    '#region dotfiles（由 install.ps1 加入）'
    '$dotfilesProfile = Join-Path $PSScriptRoot ''dotfiles.ps1'''
    'if (Test-Path -LiteralPath $dotfilesProfile) { . $dotfilesProfile }'
    '#endregion'
  ) -join $nl

  # using 與 param() 必須在其他陳述式之前，有的話加在它們後面
  $ast = Get-ProfileAst $text
  $at = 0
  foreach ($head in @($ast.UsingStatements) + @($ast.ParamBlock)) {
    if ($head -and $head.Extent.EndOffset -gt $at) { $at = $head.Extent.EndOffset }
  }
  $before = $text.Substring(0, $at)
  $after = $text.Substring($at)
  $new = if ($at) { "$before$nl$nl$block$nl$after" } else { "$block$nl$nl$after" }

  $backupPath = Get-BackupPath $path
  Invoke-Step "加上載入 dotfiles.ps1 的區塊：$path（原檔備份到 $backupPath）" {
    New-Item -ItemType Directory -Force -Path (Split-Path $backupPath) | Out-Null
    Copy-Item -LiteralPath $path -Destination $backupPath -Force
    [IO.File]::WriteAllText($path, $new, $file.Encoding)
  }
  if ($text -match 'oh-my-posh|PSFzf|PSReadLineOption') {
    Write-Warning "$path 原本就有 oh-my-posh、PSFzf 或 PSReadLine 設定，可能和 dotfiles.ps1 重複，請自行檢查並刪掉重複的部分"
  }
}

# linked 已連到 repo；new 不存在；same 實體檔但內容和 repo 一樣；differ 不同；local 範本已存在（不覆蓋）；unloaded profile 已存在但沒載入 dotfiles.ps1
function Get-State($e) {
  $exists = Test-Path -LiteralPath $e.Target
  $isLink = [bool](Get-Item -LiteralPath $e.Target -Force -ErrorAction SilentlyContinue).LinkType
  switch ($e.Kind) {
    { $_ -in 'link', 'junction' } {
      if ($isLink -and (Get-LinkTarget $e.Target) -eq [IO.Path]::GetFullPath($e.Source)) { return 'linked' }
      if (-not $exists -and -not $isLink) { return 'new' }
      if ($e.Kind -eq 'link' -and -not $isLink -and (Test-SameFile $e.Target $e.Source)) { return 'same' }
      if ($e.Kind -eq 'junction' -and -not $isLink -and (Test-SameDir $e.Target $e.Source)) { return 'same' }
      return 'differ'
    }
    'copy' {
      if (-not $exists) { return 'new' }
      if (Test-SameFile $e.Target $e.Source) { return 'same' }
      return 'differ'
    }
    'template' {
      if (-not $exists) { return 'new' }
      if (Test-ProfileLoader $e.Target) { return 'local' } else { return 'unloaded' }
    }
  }
}

$Mark = @{ linked = '✔ 已連結'; new = '＋ 新增  '; same = '＝ 相同  '; differ = '≠ 不同  '; local = '・ 保留  '; unloaded = '！ 未載入' }

function Show-Status($pkg) {
  Write-Host "== ${pkg}：$($Desc[$pkg])"
  if ($pkg -eq 'defender') {
    foreach ($t in $DefenderNames | ForEach-Object { Get-DefenderTarget $_ }) {
      Write-Host "  $($t.Name)：$($t.Desc)"
      $t.Paths | ForEach-Object { Write-Host "    路徑      $_" }
      $t.Processes | ForEach-Object { Write-Host "    處理程序  $_" }
    }
    Write-Host '  （是否已排除要系統管理員才查得到；重複加入會自動略過）'
    return
  }
  foreach ($e in Get-Entries $pkg) {
    $state = Get-State $e
    $note = switch ($e.Kind) {
      'junction' { '（junction）' } 'copy' { '（複製）' } 'template' { $(if ($state -eq 'unloaded') { '（沒有載入 dotfiles.ps1，安裝時會加上）' } else { '（範本，已存在就不動）' }) } default { '' }
    }
    Write-Host "  $($Mark[$state]) $($e.Target)$note"
  }
}

function Get-Summary($pkg) {
  if ($pkg -eq 'defender') { return '{0,-10} {1}' -f $pkg, $Desc[$pkg] }
  $c = @{ linked = 0; new = 0; same = 0; differ = 0; local = 0; unloaded = 0 }
  foreach ($e in Get-Entries $pkg) { $c[(Get-State $e)]++ }
  $note = if ($c.unloaded) { '！profile 未載入 dotfiles.ps1  ' } else { '' }
  '{0,-10} 已連結 {1,-3} 新增 {2,-3} 相同 {3,-3} 不同 {4,-3} {5}{6}' -f $pkg, $c.linked, $c.new, $c.same, $c.differ, $note, $Desc[$pkg]
}

# ---------------------------------------------------------------- 動作
function Invoke-Step($what, [scriptblock]$action) {
  # -WhatIf 時 ShouldProcess 會自己印出 "What if: ..."，並回傳 false
  if ($Cmdlet.ShouldProcess($what)) { & $action }
}

function Get-BackupPath($target) {
  $full = [IO.Path]::GetFullPath($target)
  $homeFull = [IO.Path]::GetFullPath($HomeDir).TrimEnd('\')
  $rel = if ($full.StartsWith("$homeFull\", 'OrdinalIgnoreCase')) { $full.Substring($homeFull.Length + 1) } else { $full -replace ':', '' }
  return Join-Path $Backup $rel
}

function Backup-Target($target) {
  $dst = Get-BackupPath $target
  Invoke-Step "備份 $target → $dst" {
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    Move-Item -LiteralPath $target -Destination $dst -Force
  }
}

function New-Link($e) {
  Invoke-Step "連結 $($e.Target) → $($e.Source)" {
    New-Item -ItemType Directory -Force -Path (Split-Path $e.Target) | Out-Null
    $type = if ($e.Kind -eq 'junction') { 'Junction' } else { 'SymbolicLink' }
    New-Item -ItemType $type -Path $e.Target -Target $e.Source | Out-Null
  }
}

function Install-Entry($e, $mode) {
  $state = Get-State $e
  if ($state -in 'linked', 'local') { return }
  if ($state -eq 'unloaded') {
    if ($SkipProfile) { Write-Warning "$($e.Target) 沒有載入 dotfiles.ps1，共用設定不會生效" }
    else { Add-ProfileLoader $e.Target }
    return
  }
  if ($e.Kind -eq 'copy' -and $state -eq 'same') { return }
  if ($e.Target -like 'C:\Windows\*' -and -not (Test-Admin)) {
    Write-Warning "略過 $($e.Target)：需要以系統管理員身分執行"
    return
  }

  switch ($e.Kind) {
    'template' {
      Invoke-Step "從範本建立 $($e.Target)" {
        New-Item -ItemType Directory -Force -Path (Split-Path $e.Target) | Out-Null
        Copy-Item -LiteralPath $e.Source -Destination $e.Target
      }
    }
    'copy' {
      if ($mode -eq 'adopt' -and $state -eq 'differ') {
        Invoke-Step "收進 repo：$($e.Target) → $($e.Source)" { Copy-Item -LiteralPath $e.Target -Destination $e.Source -Force }
      } else {
        if ($state -eq 'differ') { Backup-Target $e.Target }
        Invoke-Step "複製 $($e.Source) → $($e.Target)" {
          New-Item -ItemType Directory -Force -Path (Split-Path $e.Target) | Out-Null
          Copy-Item -LiteralPath $e.Source -Destination $e.Target -Force
        }
      }
    }
    default {
      # link / junction
      if ($state -ne 'new') {
        if ($mode -eq 'adopt' -and $e.Kind -eq 'link' -and -not (Get-Item -LiteralPath $e.Target -Force).LinkType) {
          Invoke-Step "收進 repo：$($e.Target) → $($e.Source)" {
            Copy-Item -LiteralPath $e.Target -Destination $e.Source -Force
            Remove-Item -LiteralPath $e.Target -Force
          }
        } else {
          if ($mode -eq 'adopt') { Write-Warning "$($e.Target) 不支援以這台為準，改為以 repo 為準（舊的先備份）" }
          Backup-Target $e.Target
        }
      }
      New-Link $e
    }
  }
}

# 建立 symlink 需要開發人員模式或系統管理員（junction 不需要）
function Test-CanSymlink {
  $probe = Join-Path ([IO.Path]::GetTempPath()) "dotfiles-symlink-probe-$PID"
  try {
    # -WhatIf:$false：這是能力測試，-WhatIf 時也要真的試，否則永遠回傳「可以」
    New-Item -ItemType SymbolicLink -Path $probe -Target $PSCommandPath -ErrorAction Stop -WhatIf:$false | Out-Null
    return $true
  } catch {
    return $false
  } finally {
    Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue -WhatIf:$false
  }
}

# 以系統管理員身分在新視窗重新執行，並等它結束
# 目標路徑在提權前就決定好再傳過去：若 UAC 用的是另一個系統管理員帳號，$HOME 會變成那個帳號的
function Invoke-Elevated($work, $mode) {
  $plan = ($work | ForEach-Object { "$_=$($mode[$_])" }) -join ','
  $oneDrive = @($OneDriveRoot, $env:OneDriveConsumer, $env:OneDrive) | Where-Object { $_ } | Select-Object -First 1
  $argList = @(
    '-NoProfile', '-File', $PSCommandPath, '-Elevated', '-Plan', $plan,
    '-HomeDir', $HomeDir, '-LocalAppData', $LocalAppData, '-Documents', $Documents, '-AppData', $AppData
  )
  if ($SkipProfile) { $argList += '-SkipProfile' }
  if ($oneDrive) { $argList += '-OneDriveRoot', $oneDrive }
  $quoted = ($argList | ForEach-Object { if ($_ -match '^-\w+$') { $_ } else { '"' + $_ + '"' } }) -join ' '
  $pwsh = (Get-Process -Id $PID).Path
  if ($env:DOTFILES_ELEVATE_DRYRUN) { Write-Host "（DRYRUN）$pwsh $quoted"; return }
  Start-Process -FilePath $pwsh -ArgumentList $quoted -Verb RunAs -Wait -WorkingDirectory $Repo
}

# agents 裝好之後：把 ~/.agents/scripts 加進使用者 PATH，再跑 sync-skills.ps1
# 一律在原本的視窗執行（不在系統管理員視窗），npx 裝出來的 skill 才會是這個帳號的
function Invoke-AgentsExtras($interactive) {
  $scripts = Join-Path $HomeDir '.agents\scripts'
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  if (($userPath -split ';') -notcontains $scripts) {
    if ($Cmdlet.ShouldProcess("使用者 PATH 加入 $scripts")) {
      [Environment]::SetEnvironmentVariable('Path', (($userPath.TrimEnd(';'), $scripts) -join ';'), 'User')
      Write-Host "已把 $scripts 加進使用者 PATH（新開的終端機才會生效）"
    }
  }
  $env:Path = "$scripts;$env:Path"
  Write-Host '== skills'
  $sync = Join-Path $Repo 'agents\.agents\scripts\sync-skills.ps1'
  # 明確傳 -Interactive：不讓 sync-skills 自己判斷終端機狀態（從 install.ps1 呼叫時可能誤判而直接全部安裝）
  if ($interactive) { & $sync -Interactive -HomeDir $HomeDir -WhatIf:$WhatIfPreference }
  else { & $sync -Install -HomeDir $HomeDir -WhatIf:$WhatIfPreference }
}

# ---------------------------------------------------------------- Defender
# Defender 即時掃描每開一個檔就檢查一次，nvim 啟動要讀數百個小檔（套件、runtime），沒排除時約慢 10 倍
# 可排除的設定；新增時在這裡和 Get-DefenderTarget 各加一項
$DefenderNames = @('nvim', 'obsidian', 'logseq')

function Get-DefenderTarget($name) {
  switch ($name) {
    'nvim' {
      $paths = @(
        (Join-Path $LocalAppData 'nvim'),
        # %LOCALAPPDATA%\nvim 是指向 repo 的 junction；不確定 Defender 比對哪一個路徑，兩個都排除
        (Join-Path $Win 'localappdata\nvim'),
        (Join-Path $LocalAppData 'nvim-data')
      ) | ForEach-Object { [IO.Path]::GetFullPath($_) } | Select-Object -Unique
      [pscustomobject]@{
        Name = 'nvim'; Desc = '設定、套件、nvim.exe 與 nvim-qt.exe（它們開的檔案都不掃，包括專案檔；git、rg、LSP 仍會掃）'
        # 只寫檔名：涵蓋任何位置的 nvim.exe。bob 的 nvim-bin\nvim.exe 是轉發程式，真正的 nvim 在
        # bob\<版本>\bin\nvim.exe，路徑隨版本改變；兩者檔名相同，只寫檔名才都排除得到。
        # nvim-qt.exe 是 Neovim Qt 的 GUI 外殼（它啟動的 nvim.exe 已由上面涵蓋）
        Paths = @($paths); Processes = @('nvim.exe', 'nvim-qt.exe')
      }
    }
    # Electron 應用程式：程式碼打包成少數大檔，啟動受影響小；主要加快開啟 vault／graph 時的索引（每個筆記與附件都會讀）。
    # 只排除處理程序（子處理程序檔名相同，一併涵蓋），不排除 vault 路徑：排除路徑會讓所有程式（例如瀏覽器下載）
    # 寫進 vault 的檔案都不掃。代價：附件（PDF、HTML）與社群外掛的 JS 在這些程式讀取時不掃
    'obsidian' {
      [pscustomobject]@{
        Name = 'obsidian'; Desc = 'Obsidian.exe（加快大型 vault 的索引；它開的附件、外掛都不掃）'
        Paths = @(); Processes = @('Obsidian.exe')
      }
    }
    'logseq' {
      [pscustomobject]@{
        Name = 'logseq'; Desc = 'Logseq.exe（加快大型 graph 的索引；它開的附件、外掛都不掃）'
        Paths = @(); Processes = @('Logseq.exe')
      }
    }
    default { throw "沒有可排除的設定：$name（可用：$($DefenderNames -join ', ')）" }
  }
}

# fzf 複選要排除的設定（和 sync-skills 一樣）；沒有 fzf 時用編號選
function Select-DefenderTargets {
  $targets = @($DefenderNames | ForEach-Object { Get-DefenderTarget $_ })
  if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $picked = $targets | ForEach-Object { '{0,-8} {1}' -f $_.Name, $_.Desc } |
      fzf --multi --reverse --height=40% --prompt='defender> ' `
        --header="要加進 Microsoft Defender 排除清單的設定（排除的檔案不會被掃描）`nTab 勾選（可複選）、Ctrl-A 全選、Enter 確認、Esc 取消" `
        --bind=ctrl-a:select-all
    return @($picked | ForEach-Object { ($_ -split '\s+')[0] } | Where-Object { $_ -in $DefenderNames })
  }
  for ($i = 0; $i -lt $targets.Count; $i++) { Write-Host (' {0}) {1,-8} {2}' -f ($i + 1), $targets[$i].Name, $targets[$i].Desc) }
  $in = Read-Host '輸入要排除的編號（可多個，以空白分隔），Enter 取消'
  return @($in -split '\s+' | Where-Object { $_ -match '^\d+$' -and [int]$_ -ge 1 -and [int]$_ -le $targets.Count } |
    ForEach-Object { $targets[[int]$_ - 1].Name } | Select-Object -Unique)
}

# 必須在系統管理員視窗執行：一般使用者讀不到排除清單，也不能新增
function Add-DefenderExclusion($names) {
  if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) {
    Write-Warning '找不到 Add-MpPreference（這台沒有 Microsoft Defender 模組），略過'
    return
  }
  # Defender 被第三方防毒接手停用時會失敗
  try { $pref = Get-MpPreference -ErrorAction Stop }
  catch { Write-Warning "讀不到 Defender 設定（$($_.Exception.Message)），略過"; return }
  foreach ($t in $names | ForEach-Object { Get-DefenderTarget $_ }) {
    foreach ($p in $t.Paths) {
      if ($pref.ExclusionPath -contains $p) { Write-Host "  ✔ 已排除路徑 $p"; continue }
      Invoke-Step "Defender 排除路徑 $p" { Add-MpPreference -ExclusionPath $p }
    }
    foreach ($proc in $t.Processes) {
      if ($pref.ExclusionProcess -contains $proc) { Write-Host "  ✔ 已排除處理程序 $proc"; continue }
      Invoke-Step "Defender 排除處理程序 $proc" { Add-MpPreference -ExclusionProcess $proc }
    }
  }
}

# 不是系統管理員時，在新視窗提權只做這件事
function Invoke-Defender($names) {
  Write-Host "== defender：$($names -join ', ')"
  foreach ($t in $names | ForEach-Object { Get-DefenderTarget $_ }) {
    $t.Paths | ForEach-Object { Write-Host "  路徑      $_" }
    $t.Processes | ForEach-Object { Write-Host "  處理程序  $_" }
  }
  if (Test-Admin) { Add-DefenderExclusion $names; return }
  if ($WhatIfPreference) { Write-Host '  （WhatIf：需要系統管理員，實際執行時會跳出 UAC）'; return }
  $argList = @('-NoProfile', '-File', $PSCommandPath, '-DefenderPlan', ($names -join ','), '-Elevated', '-LocalAppData', $LocalAppData)
  $quoted = ($argList | ForEach-Object { if ($_ -match '^-\w+$') { $_ } else { '"' + $_ + '"' } }) -join ' '
  $pwsh = (Get-Process -Id $PID).Path
  if ($env:DOTFILES_ELEVATE_DRYRUN) { Write-Host "（DRYRUN）$pwsh $quoted"; return }
  Start-Process -FilePath $pwsh -ArgumentList $quoted -Verb RunAs -Wait -WorkingDirectory $Repo
}

# ---------------------------------------------------------------- 互動
function Select-Packages {
  # 有 fzf：複選，右側預覽每個檔案的狀態（和 install.sh 一樣）
  if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $pwsh = (Get-Process -Id $PID).Path
    $preview = "`"$pwsh`" -NoProfile -File `"$PSCommandPath`" -Status {1} " +
      "-HomeDir `"$HomeDir`" -LocalAppData `"$LocalAppData`" -Documents `"$Documents`""
    if ($OneDriveRoot) { $preview += " -OneDriveRoot `"$OneDriveRoot`"" }
    $picked = $AllPackages | ForEach-Object { Get-Summary $_ } |
      fzf --multi --reverse --height=80% --prompt='package> ' `
        --header="Tab 勾選（可複選）、Ctrl-A 全選、Enter 確認、Esc 取消`n右側是每個檔案的狀態：✔ 已連結  ＋ 新增  ＝ 相同  ≠ 不同  ・ 保留  ！ 未載入" `
        --bind=ctrl-a:select-all --preview=$preview --preview-window=right,55%,wrap
    return @($picked | ForEach-Object { ($_ -split '\s+')[0] } | Where-Object { $_ -in $AllPackages })
  }

  # 沒有 fzf：編號切換選單
  $selected = @{}
  while ($true) {
    Write-Host ''
    for ($i = 0; $i -lt $AllPackages.Count; $i++) {
      $p = $AllPackages[$i]
      $box = if ($selected[$p]) { '[x]' } else { '[ ]' }
      Write-Host (" $box {0}) {1}" -f ($i + 1), (Get-Summary $p))
    }
    $in = Read-Host '輸入編號切換勾選（可多個，以空白分隔），a 全選，s 看狀態，Enter 確認'
    if (-not $in) { break }
    switch -Regex ($in.Trim()) {
      '^a$' { $AllPackages | ForEach-Object { $selected[$_] = $true } }
      '^s$' { $AllPackages | ForEach-Object { Show-Status $_ } }
      default {
        foreach ($n in $in -split '\s+') {
          if ($n -match '^\d+$' -and [int]$n -ge 1 -and [int]$n -le $AllPackages.Count) {
            $p = $AllPackages[[int]$n - 1]; $selected[$p] = -not $selected[$p]
          }
        }
      }
    }
  }
  return $AllPackages | Where-Object { $selected[$_] }
}

function Select-Mode($pkg) {
  $differ = @(Get-Entries $pkg | Where-Object { (Get-State $_) -eq 'differ' })
  if ($differ.Count -eq 0) { return 'repo' }
  while ($true) {
    Write-Host ''
    Write-Host "$pkg 有 $($differ.Count) 個項目和 repo 不同："
    $differ | ForEach-Object { Write-Host "  ≠ $($_.Target)" }
    $ans = Read-Host '  [r] 以 repo 為準（這台的舊檔備份）  [a] 以這台為準（收進 repo）  [d] 看 diff  [s] 跳過'
    switch ($ans.Trim().ToLower()) {
      'r' { return 'repo' }
      'a' { return 'adopt' }
      's' { return 'skip' }
      # Out-Host：函式裡沒接住的輸出會變成回傳值，diff 會混進回傳的模式裡
      'd' { $differ | ForEach-Object { git -c core.autocrlf=false --no-pager diff --no-index -- $_.Target $_.Source 2>&1 | Out-Host } }
    }
  }
}

# ---------------------------------------------------------------- main
if ($Status) {
  $list = if ($Packages) { $Packages } else { $AllPackages }
  $list | ForEach-Object { Show-Status $_ }
  return
}

if ($DefenderPlan) {
  # 提權後接續執行：只做 Defender 排除
  $names = @($DefenderPlan -split ',' | Where-Object { $_ })
  $names | ForEach-Object { if ($_ -notin $DefenderNames) { throw "無法解析 -DefenderPlan：$_" } }
  Add-DefenderExclusion $names
  if ($Elevated) { Read-Host '按 Enter 關閉這個系統管理員視窗' | Out-Null }
  return
}

$interactive = -not $Plan -and ($Interactive -or (-not ($Packages -or $All -or $Adopt) -and [Environment]::UserInteractive -and -not [Console]::IsInputRedirected))
$mode = @{}
if ($Plan) {
  # 提權後接續執行：沿用原本視窗選好的 package 與模式
  $Packages = @()
  foreach ($item in $Plan -split ',') {
    $p, $m = $item -split '=', 2
    if ($p -notin $AllPackages -or $m -notin 'repo', 'adopt', 'skip') { throw "無法解析 -Plan：$item" }
    $Packages += $p; $mode[$p] = $m
  }
} elseif ($interactive) {
  $Packages = @(Select-Packages)
  if (-not $Packages) { Write-Host '沒有選擇任何 package'; return }
  foreach ($p in $Packages) {
    if ($p -eq 'defender') {
      $defenderNames = @(Select-DefenderTargets)
      $mode[$p] = if ($defenderNames) { 'repo' } else { 'skip' }
    } else {
      $mode[$p] = Select-Mode $p
      $unloaded = @(Get-Entries $p | Where-Object { (Get-State $_) -eq 'unloaded' })
      if ($unloaded -and $mode[$p] -ne 'skip' -and -not $SkipProfile) {
        Write-Host ''
        Write-Host "$($unloaded[0].Target) 沒有載入 dotfiles.ps1，共用設定不會生效"
        $ans = Read-Host '  要在開頭加上載入區塊嗎？其他內容不動，原檔會備份 (Y/n)'
        if ($ans -and $ans.Trim().ToLower() -ne 'y') { $SkipProfile = $true }
      }
    }
  }
  Write-Host ''
  Write-Host '即將執行：'
  foreach ($p in $Packages) {
    $text = @{ repo = '以 repo 為準'; adopt = '以這台為準（收進 repo，之後 git diff 檢查）'; skip = '跳過' }[$mode[$p]]
    if ($p -eq 'defender' -and $mode[$p] -ne 'skip') { $text = "加進 Defender 排除清單：$($defenderNames -join ', ')（需要 UAC）" }
    Write-Host "  ${p}：$text"
  }
  if ($WhatIfPreference) { Write-Host '  （WhatIf：只顯示，不會變更）' }
  $ok = Read-Host '確認執行？(Y/n)'
  if ($ok -and $ok.Trim().ToLower() -ne 'y') { Write-Host '已取消'; return }
} else {
  if (-not $Packages) { $Packages = $DefaultPackages }
  foreach ($p in $Packages) {
    if ($p -notin $AllPackages) { throw "沒有 package：$p（可用：$($AllPackages -join ', ')）" }
    $mode[$p] = if ($Adopt) { 'adopt' } else { 'repo' }
  }
  # 非互動指定 defender：排除所有可排除的設定
  if ('defender' -in $Packages) { $defenderNames = $DefenderNames }
}

# defender 不是檔案，不走下面的連結流程，最後另外處理
$doDefender = 'defender' -in $Packages -and $mode['defender'] -ne 'skip' -and -not $Plan
$Packages = @($Packages | Where-Object { $_ -ne 'defender' })

$work = @($Packages | Where-Object { $mode[$_] -ne 'skip' })
$entries = @($work | ForEach-Object { Get-Entries $_ })
$needSymlink = @($entries | Where-Object { $_.Kind -eq 'link' -and (Get-State $_) -ne 'linked' }).Count -gt 0
$needWindowsDir = @($entries | Where-Object { $_.Target -like 'C:\Windows\*' -and (Get-State $_) -notin 'same', 'linked' }).Count -gt 0
$symlinkBlocked = $needSymlink -and -not (Test-CanSymlink)
$adminMissing = $needWindowsDir -and -not (Test-Admin)

if (($symlinkBlocked -or $adminMissing) -and -not $WhatIfPreference -and -not $Elevated) {
  $why = @()
  if ($symlinkBlocked) { $why += '建立 symlink（沒有開發人員模式）' }
  if ($adminMissing) { $why += '複製 im-select.exe 到 C:\Windows' }
  Write-Host ''
  Write-Host "需要系統管理員權限：$($why -join '、')"
  Write-Host '（或開啟「設定 → 系統 → 開發人員專用 → 開發人員模式」，之後建立 symlink 就不必提權）'
  $ans = if ([Environment]::UserInteractive) { Read-Host '要以系統管理員身分在新視窗繼續嗎？會跳出 UAC 視窗 (Y/n)' } else { 'n' }
  if (-not $ans -or $ans.Trim().ToLower() -eq 'y') {
    Invoke-Elevated $work $mode
    Write-Host '系統管理員視窗已結束，目前狀態：'
    foreach ($p in $work) { Write-Host "  $(Get-Summary $p)" }
    if ('agents' -in $work) { Invoke-AgentsExtras $interactive }
    if ($doDefender) { Invoke-Defender $defenderNames }
    return
  }
  if ($symlinkBlocked) { throw '沒有建立 symlink 的權限，已停止（沒有做任何改動）' }
  # 只缺 C:\Windows：繼續執行，那一項會被略過
}

$adopted = $false
foreach ($p in $work) {
  Write-Host "== $p（$(if ($mode[$p] -eq 'adopt') { '以這台為準' } else { '以 repo 為準' })）"
  foreach ($e in Get-Entries $p) { Install-Entry $e $mode[$p] }
  if ($mode[$p] -eq 'adopt') { $adopted = $true }
}

if (Test-Path -LiteralPath $Backup) { Write-Host "原有檔案已備份到 $Backup" }
if ($adopted) { Write-Host "有 package 以這台為準，請到 $Repo 用 git diff 檢查：每台都要的就 commit，不要的用 git checkout -- <檔案> 還原" }
# settings.json 和 Linux 共用，裡面有 rtk hook：沒裝 rtk 時 Bash 仍會執行，只是每次都顯示 hook 錯誤
if ('claude' -in $work -and -not (Get-Command rtk -ErrorAction SilentlyContinue)) {
  Write-Warning '這台沒有 rtk：Claude 每次執行 Bash 都會顯示 rtk hook 的錯誤（指令仍會執行）。請安裝 rtk。'
}
if ('agents' -in $work -and -not $Elevated) { Invoke-AgentsExtras $interactive }
if ($doDefender) { Invoke-Defender $defenderNames }
Write-Host '完成'
if ($Elevated) { Read-Host '按 Enter 關閉這個系統管理員視窗' | Out-Null }
