# OYE SIRI · publicar en GitHub y compilar la IPA sin firmar
# Requisito: `gh auth refresh -h github.com -s repo,workflow` (una vez).
# Uso: powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\publicar-y-compilar.ps1

param(
    [string]$Repo = "hypersex882/oyesiri-app",
    [string]$Destino = "C:\Users\andres\Proyectos\ios\Proyect de 0",
    [int]$TimeoutMin = 30
)

$ErrorActionPreference = "Stop"
$src = Split-Path -Parent $PSScriptRoot
Set-Location $src
Write-Host "== OYE SIRI · publicar y compilar ==" -ForegroundColor Cyan
Write-Host "Origen:  $src"
Write-Host "Repo:    $Repo"
Write-Host "Destino: $Destino"

# 1) Comprobar gh y scopes
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    Write-Error "No se encontró 'gh' (GitHub CLI). Instálalo o usa la vía manual."
}
try {
    $scopes = (& gh api -i /user 2>&1 | Out-String)
} catch {
    Write-Error "No se pudo consultar la sesión de gh. Ejecuta: gh auth login"
}
if ($scopes -notmatch "X-Oauth-Scopes:\s*[^\r\n]*\brepo\b") {
    Write-Host ""
    Write-Host "FALTA AUTORIZACIÓN. Ejecuta una vez:" -ForegroundColor Yellow
    Write-Host "  gh auth refresh -h github.com -s repo,workflow" -ForegroundColor Yellow
    Write-Host "o haz doble clic en AUTORIZAR-GITHUB.cmd (en Proyect de 0)." -ForegroundColor Yellow
    exit 2
}
if (-not (& git --version 2>$null)) { Write-Error "No se encontró git." }

# 2) Git local y commit
if (-not (Test-Path ".git")) {
    Write-Host "== git init =="
    & git init -b main | Out-Null
}
& git add -A
$pending = (& git status --porcelain | Out-String).Trim()
if ($pending) {
    & git -c user.name="OYE SIRI Build" -c user.email="build@oyesiri.local" commit -m "OYE SIRI P0: interfaz + CI $(Get-Date -Format 'yyyy-MM-dd HH:mm')" | Out-Null
    Write-Host "Commit creado."
} else {
    Write-Host "Sin cambios pendientes."
}

# 3) Crear repo si no existe y subir
$exists = $false
try {
    & gh repo view $Repo --json name 2>$null | Out-Null
    $exists = ($LASTEXITCODE -eq 0)
} catch { $exists = $false }

if (-not $exists) {
    Write-Host "== Creando repo privado $Repo y subiendo =="
    & gh repo create $Repo --private --source . --remote origin --push
    if ($LASTEXITCODE -ne 0) { Write-Error "No se pudo crear el repo (¿permisos?)." }
} else {
    Write-Host "== Repo existente: push =="
    $remotes = (& git remote) -split "\r?\n"
    if ($remotes -notcontains "origin") {
        & git remote add origin "https://github.com/$Repo.git"
    }
    & git push -u origin main
    if ($LASTEXITCODE -ne 0) { Write-Error "No se pudo hacer push." }
}

# 4) Esperar el workflow
Write-Host "== Esperando al workflow (máx. $TimeoutMin min) =="
$runId = $null
$deadline = (Get-Date).AddMinutes($TimeoutMin)
Start-Sleep -Seconds 8
while ((Get-Date) -lt $deadline) {
    $runs = & gh run list -R $Repo --limit 5 --json databaseId,status,conclusion,workflowName,createdAt 2>$null | ConvertFrom-Json
    $run = $runs | Where-Object { $_.workflowName -eq "Build unsigned IPA" } | Select-Object -First 1
    if ($run) {
        $runId = $run.databaseId
        if ($run.status -eq "completed") { break }
        Write-Host "  estado: $($run.status)"
    } else {
        Write-Host "  aún sin ejecución..."
    }
    Start-Sleep -Seconds 20
}

if (-not $runId) { Write-Error "No se encontró la ejecución del workflow." }

$final = & gh run view $runId -R $Repo --json status,conclusion,url | ConvertFrom-Json
Write-Host "Resultado: $($final.status) / $($final.conclusion)"
Write-Host "URL: $($final.url)"

if ($final.conclusion -ne "success") {
    $logDir = Join-Path $Destino "_build-error.log"
    Write-Host "== Build fallido: guardando log en $logDir ==" -ForegroundColor Red
    New-Item -ItemType Directory -Force -Path $Destino | Out-Null
    & gh run view $runId -R $Repo --log-failed 2>&1 | Out-File -FilePath $logDir -Encoding utf8
    Write-Host "Pásame ese archivo y lo corrijo." -ForegroundColor Yellow
    exit 1
}

# 5) Descargar artefacto y copiar IPA
New-Item -ItemType Directory -Force -Path $Destino | Out-Null
$tmp = Join-Path $Destino "_ipa_descarga"
if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
& gh run download $runId -R $Repo -n oyesiri-unsigned-ipa -D $tmp
$ipa = Get-ChildItem -Path $tmp -Filter *.ipa -Recurse | Select-Object -First 1
if (-not $ipa) { Write-Error "El artefacto no contiene .ipa." }
Copy-Item -Force $ipa.FullName (Join-Path $Destino $ipa.Name)
$hash = (Get-FileHash (Join-Path $Destino $ipa.Name) -Algorithm SHA256).Hash
Write-Host ""
Write-Host "== IPA lista ==" -ForegroundColor Green
Write-Host "  $(Join-Path $Destino $ipa.Name)"
Write-Host "  SHA-256: $hash"
Write-Host "  Fírmala con ESign/GBox (ver docs/FIRMA-ESIGN-GBOX.md)."
