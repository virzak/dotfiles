# PowerShell profile, shared via dotfiles. Every import and tool hookup is
# guarded so the same file works on Windows and in a Linux codespace where
# most of the modules are not installed.

# Import optional modules lazily, on the first Get-ChildItem (dir, gci, ls on Windows) or once
# the prompt has been idle for 3 s: the module scan plus Terminal-Icons cost ~0.75 s of a ~1.7 s
# start on a phone. A lookup hook rather than a Get-ChildItem wrapper keeps tab completion.
function Import-ProfileModules {
  if ($global:ProfileModulesLoaded) { return }
  $global:ProfileModulesLoaded = $true
  $ExecutionContext.InvokeCommand.PreCommandLookupAction = $null
  foreach ($m in 'Terminal-Icons', 'PSScriptAnalyzer', 'PSWindowsUpdate', 'Microsoft.Graph.Users') {
    if (Get-Module -ListAvailable -Name $m) { Import-Module $m -Global }
  }
}
$ExecutionContext.InvokeCommand.PreCommandLookupAction = {
  param($name)
  if ($name -in 'Get-ChildItem', 'gci', 'dir', 'ls') { Import-ProfileModules }
}
# PSReadLine raises OnIdle repeatedly while it waits for input.
$null = Register-EngineEvent PowerShell.OnIdle -MessageData ([datetime]::UtcNow.AddSeconds(3)) -Action {
  if ([datetime]::UtcNow -ge $Event.MessageData) {
    Import-ProfileModules
    Unregister-Event -SubscriptionId $EventSubscriber.SubscriptionId
  }
}
if ($env:ChocolateyInstall -and (Test-Path "$env:ChocolateyInstall\helpers\chocolateyProfile.psm1")) {
  Import-Module "$env:ChocolateyInstall\helpers\chocolateyProfile.psm1"
}

# VS Code spawns pwsh directly, so the PATH additions setup.sh puts in
# ~/.bashrc never run here. Add ~/.local/bin ourselves on Linux.
if (-not $IsWindows) {
  $localBin = Join-Path $HOME '.local/bin'
  if ((Test-Path $localBin) -and (($env:PATH -split ':') -notcontains $localBin)) {
    $env:PATH = "${localBin}:$env:PATH"
  }
}

Import-Module PSReadLine
# Prediction needs a real VT console; stay quiet when output is redirected
# (VS Code tasks, CI) so a profile load never prints errors.
try {
  Set-PSReadLineOption -PredictionSource History -ErrorAction Stop
  Set-PSReadLineOption -PredictionViewStyle ListView -ErrorAction Stop
} catch {}
Set-PSReadLineOption -EditMode Windows
Set-PSReadlineKeyHandler -Key Tab -Function MenuComplete

# https://docs.microsoft.com/en-us/dotnet/core/tools/enable-tab-autocomplete#powershell
if (Get-Command dotnet -ErrorAction SilentlyContinue) {
  Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
    param($commandName, $wordToComplete, $cursorPosition)
    dotnet complete --position $cursorPosition "$wordToComplete" | ForEach-Object {
      [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }
  }
}

if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
  # setup.sh links the theme at ~/; older machines keep it under ~/.config.
  $ompConfig = "$HOME/.vityusha-ohmyposhv3-v2.json", "$HOME/.config/vityusha-ohmyposhv3-v2.json" |
    Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($ompConfig) { oh-my-posh init pwsh --config $ompConfig | Invoke-Expression }
}

# Open the one solution file in the current directory with Visual Studio's
# launcher. A lone .slnx wins over .sln, so a repo mid-migration that still
# carries both opens the new format. Windows only: containers have no VS.
if ($IsWindows) {
function sln {
    $solutions = @(Get-ChildItem -File | Where-Object Extension -In '.slnx', '.sln')
    $slnx = @($solutions | Where-Object Extension -EQ '.slnx')
    $target = if ($solutions.Count -eq 1) { $solutions[0] }
              elseif ($slnx.Count -eq 1) { $slnx[0] }
    if ($target) { Invoke-Item $target.FullName; return }
    if ($solutions.Count -eq 0) { Write-Error "No .sln or .slnx file in $PWD" }
    else { Write-Error "More than one solution in ${PWD}: $($solutions.Name -join ', ')" }
}
}

# A pane Windows Terminal duplicated from an ssh session starts in
# ~/.ssh-hosts/<host> (see wt-ssh-pane.bash, sourced by the remote ~/.bashrc).
# Go back to that host, in the directory its last prompt was in.
if ($IsWindows -and $PWD.Path -like "$HOME\.ssh-hosts\*" -and -not $env:CLAUDECODE) {
  $sshHost = Split-Path $PWD.Path -Leaf
  Set-Location $HOME
  ssh -t $sshHost 'cd "$(cat ~/.cache/wt-last-dir 2>/dev/null)" 2>/dev/null; exec bash -l'
  Remove-Variable sshHost
}
