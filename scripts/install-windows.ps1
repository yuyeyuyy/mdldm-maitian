# 麦田 · Windows 一键安装（自启测试分支）
#   powershell -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/yuyeyuyy/mdldm-maitian/refs/heads/feat/windows-autostart-installer/scripts/install-windows.ps1 | iex"
# 做的事（与 scripts/install.sh 逐步对应）：检查 git 和 Node（≥22.5，缺了用 winget 装）→
#   把麦田和麦田发布助手克隆到 %USERPROFILE%\maitian\ → 拷双击启动器 → 接上发布 skill → 运行安装向导
# 换目录：先设环境变量 MAITIAN_HOME，如 $env:MAITIAN_HOME = 'D:\maitian' 再运行
$ErrorActionPreference = 'Stop'
$Base = if ($env:MAITIAN_HOME) { $env:MAITIAN_HOME } else { Join-Path $HOME 'maitian' }
$Hub  = Join-Path $Base 'mdldm-maitian'
$Repo = 'https://github.com/yuyeyuyy/mdldm-maitian.git'
$Branch = 'feat/windows-autostart'

function Say($t) { Write-Host "`n== $t" -ForegroundColor Green }
function Ok($t)  { Write-Host "  OK $t" }
function Tip($t) { Write-Host "  · $t" -ForegroundColor Yellow }
function Refresh-Path { $env:Path = [System.Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [System.Environment]::GetEnvironmentVariable('Path','User') }

Say "麦田 · Windows 一键安装（装到 $Base）"
New-Item -ItemType Directory -Force -Path $Base | Out-Null

# ---------- 1. Git ----------
Say '检查 Git'
if (Get-Command git -ErrorAction SilentlyContinue) { Ok 'git 已装' }
elseif (Get-Command winget -ErrorAction SilentlyContinue) {
  Tip '用 winget 安装 Git…'
  winget install -e --id Git.Git --accept-source-agreements --accept-package-agreements
  Refresh-Path
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'Git 装完但当前窗口还认不到，关掉 PowerShell 重新打开再跑一次本脚本' }
  Ok 'git 已装'
} else { throw '需要 git：先去 https://git-scm.com/download/win 装 Git，或装好 winget 后重跑本脚本' }

# ---------- 2. Node.js >= 22.5 ----------
Say '检查 Node.js'
$nodeOk = $false
if (Get-Command node -ErrorAction SilentlyContinue) {
  $v = (node -v) -replace 'v',''
  $p = $v.Split('.') | ForEach-Object { [int]$_ }
  if ($p[0] -gt 22 -or ($p[0] -eq 22 -and $p[1] -ge 5)) { $nodeOk = $true; Ok "Node.js $v" }
  else { Tip "Node.js $v 太旧，需要 22.5 以上" }
}
if (-not $nodeOk) {
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw '没找到 winget，请先去 https://nodejs.org 下载 Node.js 22.5+ 再重跑本脚本' }
  Tip '用 winget 安装 Node.js LTS…'
  winget install -e --id OpenJS.NodeJS.LTS --accept-source-agreements --accept-package-agreements
  Refresh-Path
  if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node 装完但当前窗口还认不到，关掉 PowerShell 重新打开再跑一次本脚本' }
  Ok "Node.js $(node -v)"
}

# ---------- 3. 下载或更新测试分支 ----------
Say "下载麦田测试分支 $Branch"
if (Test-Path -LiteralPath (Join-Path $Hub '.git')) {
  $currentBranch = git -C $Hub branch --show-current
  if ($LASTEXITCODE -ne 0 -or $currentBranch -ne $Branch) {
    throw "$Hub 当前不是 $Branch 分支。请设置 MAITIAN_HOME 指向一个新的测试安装目录。"
  }
  Tip "更新 $Branch"
  git -C $Hub pull --ff-only -q $Repo $Branch
  if ($LASTEXITCODE -ne 0) { throw "更新 $Branch 失败，请检查 Git 输出后重试。" }
} else {
  if (Test-Path -LiteralPath $Hub) { throw "$Hub 已存在，请设置 MAITIAN_HOME 指向一个新的测试安装目录。" }
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    git clone --depth 1 --single-branch --branch $Branch $Repo $Hub
    if ($LASTEXITCODE -eq 0) { break }
    if ($attempt -eq 3 -or (Test-Path -LiteralPath $Hub)) {
      throw "下载 $Branch 失败，请检查 Git 输出后重试。"
    }
    Tip "下载失败，第 $attempt 次重试"
    Start-Sleep -Seconds 3
  }
}
Ok "mdldm-maitian ($Branch)"

# ---------- 4. 双击启动器 ----------
Say '拷贝双击启动器'
foreach ($b in @('1-demo.bat','2-login.bat','3-doctor.bat','4-start.bat')) {
  $src = Join-Path $Hub "scripts\windows\$b"
  if (Test-Path $src) { Copy-Item $src (Join-Path $Base $b) -Force; Ok $b }
}

# ---------- 5. 麦田发布助手（Chrome 插件） ----------
Say '麦田发布助手（Chrome 插件）'
Write-Host '  从 Chrome 应用商店装：安装向导最后会在麦田的专用 Chrome 里打开商店页，点「添加至 Chrome」即可，之后自动更新'

# ---------- 6. 发布 skill ----------
Say '发布 skill'
$SkillDir = Join-Path $HOME '.claude\skills'
$Link = Join-Path $SkillDir 'maitian-publish'
if (Test-Path $Link) { Write-Host '  ~/.claude/skills/maitian-publish 已经存在，没动它' }
elseif (Test-Path $SkillDir) {
  New-Item -ItemType Junction -Path $Link -Target (Join-Path $Hub 'skills\maitian-publish') | Out-Null
  Write-Host '  已链接到 ~/.claude/skills/maitian-publish（Claude Code 里说「整理发布」就会用上）'
} else { Write-Host "  没找到 ~/.claude/skills；用 Claude Code 的话，把 $Hub\skills\maitian-publish 放进 ~/.claude/skills" }

# ---------- 7. 安装向导 ----------
Say '安装向导'
Set-Location $Hub
node src/init.mjs
