# 共用的 PowerShell 設定，由 install.ps1 symlink 到 Documents\PowerShell\dotfiles.ps1，
# 再由本機的 Microsoft.PowerShell_profile.ps1 載入。安裝程式（Chocolatey、conda init 等）
# 加的內容會寫進本機 profile，不會動到這裡。
#
# 選用的工具沒裝就略過，不會報錯：
#   oh-my-posh  winget install JanDeDobbeleer.OhMyPosh
#   fzf         winget install junegunn.fzf
#   PSFzf       Install-Module PSFzf -Scope CurrentUser

$env:DISPLAY = "localhost:0.0"
$env:EDITOR = "nvim"
$env:VISUAL = "nvim"
$env:FZF_DEFAULT_OPTS = "--height 40% --layout=reverse"

function Test-DotfilesCommand($name) {
    [bool](Get-Command $name -CommandType Application -ErrorAction Ignore)
}

# 互動式 shell 才載入提示字元與按鍵設定；輸入輸出被重新導向時（例如被其他程式呼叫）會出錯或拖慢
if (-not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
    if (Test-DotfilesCommand oh-my-posh) {
        $theme = Join-Path "$env:POSH_THEMES_PATH" 'blue-owl.omp.json'
        if (Test-Path -LiteralPath $theme) {
            oh-my-posh init pwsh --config $theme | Invoke-Expression
        } else {
            oh-my-posh init pwsh | Invoke-Expression
        }
    }

    Set-PSReadLineOption -PredictionSource History
    Set-PSReadLineOption -PredictionViewStyle ListView

    # 用 Import-Module 判斷而非 Get-Module -ListAvailable，後者每次都要掃描所有模組路徑
    if ((Test-DotfilesCommand fzf) -and (Import-Module PSFzf -PassThru -ErrorAction Ignore)) {
        Set-PSReadLineKeyHandler -Key Tab -ScriptBlock { Invoke-FzfTabCompletion }
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
    }
}

# ssh / scp / sftp 補全 ~/.ssh/config 裡的 Host
Register-ArgumentCompleter -CommandName ssh, scp, sftp -Native -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)

    $sshConfigPath = "$HOME\.ssh\config"
    if (Test-Path $sshConfigPath) {
        Get-Content $sshConfigPath |
            Where-Object { $_ -match '^\s*Host\s+' } |
            ForEach-Object { $_ -replace '^\s*Host\s+', '' -split '\s+' } |
            Where-Object { $_ -notmatch '[*?]' -and $_ -like "$wordToComplete*" } |
            Sort-Object
    }
}
