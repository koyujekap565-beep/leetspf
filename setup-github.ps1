param(
    [Parameter(Mandatory = $true)]
    [string]$Username,
    [string]$Repo = "leetspf",
    [string]$Branch = "main",
    [string]$Version = "1.0",
    [switch]$SkipGit
)

$ErrorActionPreference = 'Stop'

$dist = Split-Path -Parent $MyInvocation.MyCommand.Path
$keygen = Join-Path $dist '..\Keygen\keygen.exe'
$loaderDir = Join-Path $dist '..\Loader'
$updaterCs = Join-Path $loaderDir 'Updater.cs'
$loaderConfig = Join-Path $loaderDir 'loader-config.txt'
$buildLoader = Join-Path $loaderDir 'build-loader.ps1'
$mainExe = Join-Path $dist 'leetspf-main.exe'
$manifestFile = Join-Path $dist 'manifest.txt'

$base = "https://raw.githubusercontent.com/$Username/$Repo/$Branch"
$exeUrl = "$base/leetspf-main.exe"
$manifestUrl = "$base/manifest.txt"

if (-not (Test-Path -LiteralPath $mainExe)) {
    throw "Не найден $mainExe — положите основную программу в эту папку."
}

# 1. Манифест с правильным URL
Write-Host "Генерация манифеста..."
& $keygen manifest --file $mainExe --url $exeUrl `
    --version $Version --out $manifestFile
if ($LASTEXITCODE -ne 0) { throw "Манифест не создан." }

# 2. loader-config.txt рядом с загрузчиком
"manifestUrl=$manifestUrl" | Set-Content -LiteralPath $loaderConfig `
    -Encoding ASCII
Write-Host "Записан $loaderConfig"

# 3. Адрес манифеста зашивается в Updater.cs
$content = Get-Content -LiteralPath $updaterCs -Raw
$content = $content -replace `
    'https://example\.com/leetspf/manifest\.txt', $manifestUrl
Set-Content -LiteralPath $updaterCs -Value $content -Encoding UTF8
Write-Host "Обновлён $updaterCs"

# 4. Пересборка загрузчика
& $buildLoader
if ($LASTEXITCODE -ne 0) { throw "Сборка загрузчика не удалась." }

Write-Host ""
Write-Host "Готово:"
Write-Host "  Файл программы:  $mainExe"
Write-Host "  Манифест:        $manifestFile"
Write-Host "  Загрузчик:       $(Join-Path $loaderDir 'spf-loader.exe')"
Write-Host ""
Write-Host "Теперь создайте на github.com репозиторий $Repo (ПУБЛИЧНЫЙ)"
Write-Host "и загрузите в него файлы этой папки."

if (-not $SkipGit) {
    $git = Get-Command git.exe -ErrorAction SilentlyContinue
    if ($git) {
        Set-Location -LiteralPath $dist
        if (-not (Test-Path -LiteralPath '.git')) {
            git init | Out-Null
        }
        git add -A
        git commit -m "leetspf $Version" | Out-Null
        git branch -M $Branch
        git remote remove origin 2>$null
        git remote add origin "https://github.com/$Username/$Repo.git"
        Write-Host ""
        Write-Host "Отправляю на GitHub (понадобится вход)..."
        git push -u origin $Branch
    } else {
        Write-Host ""
        Write-Host "git не установлен — загрузите файлы вручную через сайт github.com:"
        Write-Host "  New repository -> $Repo (Public) -> upload files -> " +
            "перетащите $mainExe, $manifestFile и README.md"
    }
}
