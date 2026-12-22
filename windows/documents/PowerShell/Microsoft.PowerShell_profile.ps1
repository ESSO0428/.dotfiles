# 本機 profile：install.ps1 只在這個檔不存在時從範本複製，之後不再覆蓋。
# 共用設定在旁邊的 dotfiles.ps1（symlink 到 ~/.dotfiles）。
# 只屬於這台電腦的設定，以及安裝程式（Chocolatey、conda init 等）加進來的內容，都放這裡。

$dotfilesProfile = Join-Path $PSScriptRoot 'dotfiles.ps1'
if (Test-Path -LiteralPath $dotfilesProfile) { . $dotfilesProfile }
