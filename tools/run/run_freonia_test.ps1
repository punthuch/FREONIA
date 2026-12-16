# FREONIA: one-click update and run (Windows PowerShell).
# What it does, in order:
#   1. Backs up any unsaved changes with "git stash" (nothing is deleted; "git stash list" shows the backups).
#   2. Fetches GitHub and switches to the branch with the new character.
#   3. Pulls the latest commits (fast-forward only, never overwrites your work).
#   4. Finds Godot, imports the art, and opens the test room (walk, attack, change clothes).
# Safe to run again any time. It never runs "reset --hard" or "clean".
param(
    [string]$Repo = "C:\game\khanom-tom",
    [string]$Branch = "claude/C-20-feet-sandals",
    [string]$Scene = "res://scenes/sandbox/test_room.tscn",
    [string]$Godot = ""
)
$ErrorActionPreference = "Continue"
function Step($t) { Write-Host ""; Write-Host "== $t" -ForegroundColor Cyan }
function Fail($t) { Write-Host ""; Write-Host "STOP: $t" -ForegroundColor Red; Read-Host "Press Enter to close"; exit 1 }

if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Fail "git is not installed (https://git-scm.com/download/win)." }
if (-not (Test-Path (Join-Path $Repo ".git"))) { Fail "No git project at $Repo. Run with -Repo <your folder>." }
Set-Location $Repo

Step "1/4 Back up unsaved changes"
$dirty = git status --porcelain
if ($dirty) {
    $stamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
    git stash push -u -m "auto-backup $stamp before $Branch"
    if ($LASTEXITCODE -ne 0) { Fail "git stash failed; nothing was changed." }
    Write-Host "Saved as stash 'auto-backup $stamp'. Get it back with: git stash pop"
} else { Write-Host "Nothing to back up." }

Step "2/4 Fetch and switch to $Branch"
git fetch origin $Branch
if ($LASTEXITCODE -ne 0) { Fail "git fetch failed (internet or GitHub sign-in)." }
git show-ref --verify --quiet "refs/heads/$Branch"
if ($LASTEXITCODE -eq 0) { git checkout $Branch } else { git checkout -b $Branch --track "origin/$Branch" }
if ($LASTEXITCODE -ne 0) { Fail "Could not switch to $Branch." }

Step "3/4 Pull the latest commits"
git pull --ff-only origin $Branch
if ($LASTEXITCODE -ne 0) { Fail "Your local $Branch has its own commits; send Claude a screenshot of this window." }
Write-Host ("Now at: " + (git log --oneline -1))

Step "4/4 Find Godot and open the test room"
if (-not $Godot) {
    $cands = @()
    foreach ($n in @("godot", "godot4", "Godot_v4*_win64_console", "Godot_v4*_win64")) {
        $c = Get-Command $n -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) { $cands += $c.Source }
    }
    $roots = @("$HOME\Downloads", "$HOME\Desktop", "$HOME\Documents", "C:\game", "C:\Godot", "C:\Program Files", "C:\Program Files (x86)", "$env:LOCALAPPDATA", "$HOME\scoop\apps") | Where-Object { Test-Path $_ }
    foreach ($r in $roots) {
        $cands += Get-ChildItem -Path $r -Recurse -Depth 3 -Filter "Godot*.exe" -ErrorAction SilentlyContinue |
            Sort-Object { $_.Name -like "*console*" } -Descending | ForEach-Object { $_.FullName }
    }
    $Godot = $cands | Where-Object { $_ -match "4\.|godot" } | Select-Object -First 1
}
if (-not $Godot -or -not (Test-Path $Godot)) { Fail "Godot was not found. Run again with: -Godot `"C:\path\to\Godot_v4.x_win64.exe`"" }
Write-Host "Godot: $Godot"
Write-Host "Importing art (first run can take a minute)..."
& $Godot --headless --path $Repo --import | Out-Null
Write-Host "Opening the test room. Keys: WASD walk, Q E R F attack, I clothes, V wai khru, Esc menu."
Start-Process -FilePath $Godot -ArgumentList @("--path", "`"$Repo`"", $Scene)
