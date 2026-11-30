<#
  clean-workspace.ps1 -- 工作区垃圾清理脚本

  默认「体检模式」：只扫描并列出可清理项与体积，不删除任何文件。
  加 -Apply 才真正删除（再加 -Force 跳过二次确认）。

  安全底线：
    * .git 目录永不触碰
    * 任何被 git 跟踪的文件永不删除（即使它长得像垃圾）
    * 不跟随 junction / 符号链接
    * 删除前先打印清单与总量

  用法示例：
    pwsh .\clean-workspace.ps1                       # 体检
    pwsh .\clean-workspace.ps1 -Apply                # 清理（会二次确认）
    pwsh .\clean-workspace.ps1 -Apply -Force         # 无确认清理
    pwsh .\clean-workspace.ps1 -Apply -SkipEditor    # 保留编辑器配置/缓存
    pwsh .\clean-workspace.ps1 -Apply -IncludeOracleExe
#>

[CmdletBinding()]
param(
    # 仓库根目录，默认脚本所在目录
    [string] $Repo = $PSScriptRoot,

    # 真正执行删除（否则仅体检）
    [switch] $Apply,

    # 删除时不交互确认
    [switch] $Force,

    # 排除以下类别
    [switch] $SkipBuild,        # 整个构建输出目录（.build / .debug-build / dist-newstyle ...）
    [switch] $SkipIntermediates, # 零散的编译中间产物（*.hi *.o *.obj ...）
    [switch] $SkipEditor,       # 编辑器/IDE/OS 垃圾（.vs / .vscode 之外的 IDE 缓存、Thumbs.db ...）
    [switch] $SkipLogs,         # 日志与临时文件（*.log *.tmp *.bak ...）

    # 额外清理 test/oracle 下的已编译 oracle 可执行文件
    [switch] $IncludeOracleExe
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Repo -PathType Container)) {
    throw "仓库目录不存在: $Repo"
}
$Repo = (Get-Item -LiteralPath $Repo -Force).FullName   # 统一为长路径，避免 8.3 短名导致相对路径算错
[System.IO.Directory]::SetCurrentDirectory($Repo)

# ---------------------------------------------------------------- 基础工具

function Get-RelPath([string] $Full) {
    if ($Full.Length -gt $Repo.Length + 1) { $Full.Substring($Repo.Length + 1) } else { $Full }
}

# 收集 git 跟踪的文件（相对路径，正斜杠统一），失败则返回空集合
function Get-TrackedSet {
    $set = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    try {
        Push-Location -LiteralPath $Repo
        $out = & git ls-files 2>$null
        Pop-Location
        if ($LASTEXITCODE -ne 0) { $script:GitTracked = $set; return }
        foreach ($line in $out) {
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            [void]$set.Add(($line -replace '\\', '/'))
        }
    } catch {
        try { Pop-Location } catch { }
    }
    $script:GitTracked = $set
}

# 该路径（或其父目录）是否被 git 跟踪
function Test-Tracked([string] $RelPath, [string] $RelDir) {
    if ($null -eq $script:GitTracked) { return $false }
    $dir = if ($RelDir) { $RelDir } else { Split-Path -Parent $RelPath }
    if ($dir -and $script:GitTracked.Contains(($dir -replace '\\', '/'))) { return $true }
    return $script:GitTracked.Contains(($RelPath -replace '\\', '/'))
}

# 目录总大小（不跟随 junction / 链接，跳过 .git）
function Get-DirSize([string] $Path) {
    $sum = 0
    try {
        $items = Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue
        foreach ($i in $items) {
            if ($i.FullName -like '*\.git\*') { continue }
            $sum += $i.Length
        }
    } catch { }
    return $sum
}

function Format-Size([double] $Bytes) {
    if ($Bytes -ge 1GB) { '{0:N2} GB' -f ($Bytes / 1GB) }
    elseif ($Bytes -ge 1MB) { '{0:N1} MB' -f ($Bytes / 1MB) }
    elseif ($Bytes -ge 1KB) { '{0:N0} KB' -f ($Bytes / 1KB) }
    else { '{0:N0} B' -f $Bytes }
}

# ---------------------------------------------------------------- 规则定义

# 1) 构建输出目录（整目录删除）
$BuildDirNames = @(
    '.build', '.debug-build', '.bench', '.hie',
    'dist-newstyle', '.stack-work',
    'build-cmake', 'out', 'Debug', 'Release', 'CMakeFiles', '.cmake'
)
# 通配前缀：.build-* 之类
$BuildDirPatterns = @('.build-*')

# 2) 编辑器 / IDE / OS 垃圾目录
$GarbageDirNames = @('__pycache__', '.pytest_cache', '.idea', '.vs')

# 3) 零散中间产物 & 日志（文件级通配）
$IntermediatePatterns = @(
    '*.hi', '*.o', '*.dyn_hi', '*.dyn_o', '*.p_hi', '*.hie', '*.hp', '*.prof', '*.eventlog',
    '*.obj', '*.pdb', '*.ilk', '*.exp', '*.lib', '*.dll', '*.dll.a',
    '*.suo', '*.user', '*.userosscache'
)
$LogPatterns = @(
    '*.log', '*.tmp', '*.bak', '*.orig', '*.rej', '*.swp', '*.swo', '*~',
    '*.pyc', '.DS_Store', 'Thumbs.db', 'Desktop.ini',
    '.tmp-out.txt', '.tmp-err.txt', 'commit-layers.bat', '.layers.json'
)

# 4) tick 一下：哪些目录整体跳过，不往里扫
$PruneDirNames = @('.git', 'node_modules', '.venv', 'venv')

# ---------------------------------------------------------------- 扫描

Get-TrackedSet
$Targets = [System.Collections.Generic.List[object]]::new()

# 构建目录
if (-not $SkipBuild) {
    $cands = @()
    foreach ($n in $BuildDirNames) {
        $p = Join-Path $Repo $n
        if (Test-Path -LiteralPath $p -PathType Container) { $cands += Get-Item -LiteralPath $p -Force }
    }
    foreach ($pat in $BuildDirPatterns) {
        $cands += Get-ChildItem -LiteralPath $Repo -Force -Directory -Filter $pat -ErrorAction SilentlyContinue
    }
    foreach ($c in ($cands | Sort-Object FullName -Unique)) {
        $rel = Get-RelPath $c.FullName
        if ($rel -like '*\.git*') { continue }
        if (Test-Tracked $rel '') {
            $Targets.Add([pscustomobject]@{ Kind = 'DIR'; Category = '构建输出'; Path = $rel; Full = $c.FullName; Size = (Get-DirSize $c.FullName); Skip = '受 git 跟踪' })
            continue
        }
        $Targets.Add([pscustomobject]@{ Kind = 'DIR'; Category = '构建输出'; Path = $rel; Full = $c.FullName; Size = (Get-DirSize $c.FullName); Skip = $null })
    }
}

# 垃圾目录 + 零散文件：一次遍历
$filePats = @()
if (-not $SkipIntermediates) { $filePats += $IntermediatePatterns }
if (-not $SkipLogs) { $filePats += $LogPatterns }

Get-ChildItem -LiteralPath $Repo -Recurse -Force -ErrorAction SilentlyContinue |
    Where-Object {
        # 跳过受保护目录子树
        $inPrune = $false
        foreach ($pn in $PruneDirNames) {
            if ($_.FullName -match ("\\" + [regex]::Escape($pn) + "(\\|$)")) { $inPrune = $true; break }
        }
        -not $inPrune
    } |
    ForEach-Object {
        $item = $_
        $rel = Get-RelPath $item.FullName

        if ($item.PSIsContainer) {
            if ($SkipEditor) { return }
            if ($GarbageDirNames -contains $item.Name) {
                if (Test-Tracked $rel '') {
                    $Targets.Add([pscustomobject]@{ Kind = 'DIR'; Category = '编辑器/系统缓存'; Path = $rel; Full = $item.FullName; Size = (Get-DirSize $item.FullName); Skip = '受 git 跟踪' })
                } else {
                    $Targets.Add([pscustomobject]@{ Kind = 'DIR'; Category = '编辑器/系统缓存'; Path = $rel; Full = $item.FullName; Size = (Get-DirSize $item.FullName); Skip = $null })
                }
            }
            return
        }

        if ($item.Name -eq '.gitignore' -or $item.Name -eq '.gitattributes') { return }
        if ($null -ne $item.LinkType) { return }   # 不碰链接

        $matched = $null
        foreach ($p in $filePats) {
            if ($item.Name -like $p) { $matched = if ($p -in $LogPatterns) { '日志/临时' } else { '编译中间产物' }; break }
        }
        if (-not $matched) { return }
        if ($SkipLogs -and $matched -eq '日志/临时') { return }
        if ($SkipIntermediates -and $matched -eq '编译中间产物') { return }
        # 已属于某个被删目录的，不重复登记
        if ($Targets | Where-Object { $_.Kind -eq 'DIR' -and $item.FullName.StartsWith($_.Full + '\', 'OrdinalIgnoreCase') }) { return }

        $isTracked = Test-Tracked $rel
        $Targets.Add([pscustomobject]@{
            Kind = 'FILE'; Category = $matched; Path = $rel; Full = $item.FullName
            Size = $item.Length; Skip = if ($isTracked) { '受 git 跟踪' } else { $null }
        })
    }

# test/oracle 下已编译的 oracle
$oracleDir = Join-Path $Repo 'test\oracle'
if ($IncludeOracleExe -and (Test-Path -LiteralPath $oracleDir)) {
    Get-ChildItem -LiteralPath $oracleDir -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.exe', '.obj', '.pdb' } |
        ForEach-Object {
            $f = $_
            $rel = Get-RelPath $f.FullName
            $dup = $false
            foreach ($t in $Targets) {
                if ($t.Full -eq $f.FullName -or ($t.Kind -eq 'DIR' -and $f.FullName.StartsWith($t.Full + '\', 'OrdinalIgnoreCase'))) { $dup = $true; break }
            }
            if ($dup) { return }
            $Targets.Add([pscustomobject]@{
                Kind = 'FILE'; Category = '测试 oracle 产物'; Path = $rel; Full = $f.FullName
                Size = $f.Length; Skip = if (Test-Tracked $rel) { '受 git 跟踪' } else { $null }
            })
        }
}

# ---------------------------------------------------------------- 汇总

$live = $Targets | Where-Object { -not $_.Skip }
$dead = $Targets | Where-Object { $_.Skip }

if ($Targets.Count -eq 0) {
    Write-Host '工作区很干净，没有发现可清理项。' -ForegroundColor Green
    return
}

Write-Host ''
Write-Host "工作区: $Repo" -ForegroundColor Cyan
Write-Host ('清理候选（共 {0} 项，约 {1}）' -f $live.Count, (Format-Size ((($live | Measure-Object Size -Sum).Sum) + 0))) -ForegroundColor Cyan
Write-Host ''

$i = 0
foreach ($t in ($live | Sort-Object Category, Path)) {
    $i++
    Write-Host ('  {0,3}. [{1}] {2,9}  {3}' -f $i, $t.Category, (Format-Size $t.Size), $t.Path)
}

if ($dead.Count -gt 0) {
    Write-Host ''
    Write-Host '以下项看似垃圾但受 git 跟踪或受保护，已跳过：' -ForegroundColor DarkYellow
    foreach ($t in $dead) { Write-Host ('       {0,9}  {1}  ({2})' -f (Format-Size $t.Size), $t.Path, $t.Skip) -ForegroundColor DarkYellow }
}

Write-Host ''
if (-not $Apply) {
    Write-Host '体检模式：未删除任何文件。真正执行请加 -Apply。' -ForegroundColor Yellow
    return
}

if (-not $Force) {
    $ans = Read-Host ('确认删除以上 {0} 项？输入 yes 继续' -f $live.Count)
    if ($ans -ne 'yes') { Write-Host '已取消。' -ForegroundColor Yellow; return }
}

# ---------------------------------------------------------------- 删除

$freed = 0
$failed = 0
foreach ($t in $live) {
    try {
        if ($t.Kind -eq 'DIR') {
            [void](Remove-Item -LiteralPath $t.Full -Recurse -Force -ErrorAction Stop)
        } else {
            Remove-Item -LiteralPath $t.Full -Force -ErrorAction Stop
        }
        $freed += $t.Size
    } catch {
        $failed++
        Write-Host ('  删除失败: {0}  ->  {1}' -f $t.Path, $_.Exception.Message) -ForegroundColor Red
    }
}

Write-Host ''
Write-Host ('完成：释放 {0}，失败 {1} 项。' -f (Format-Size $freed), $failed) -ForegroundColor Green
