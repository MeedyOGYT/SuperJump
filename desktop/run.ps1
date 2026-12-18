param(
  [ValidateSet('run', 'build')]
  [string]$Mode = 'run'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$desktopDir = $PSScriptRoot
$rootDir = Split-Path -Parent $desktopDir
$logFile = Join-Path $rootDir 'superjump-log.txt'
$gameHtml = Join-Path $rootDir 'index.html'
$desktopHtml = Join-Path $desktopDir 'index.html'
$builtExe = Join-Path $desktopDir 'dist\SuperJump.exe'
$electronExe = Join-Path $desktopDir 'node_modules\electron\dist\electron.exe'
$portableNodeRoot = Join-Path $desktopDir '.node'

function Write-Log([string]$msg) {
  $line = "[$(Get-Date -Format 'HH:mm:ss')] $msg"
  Write-Host $msg
  try { Add-Content -Path $logFile -Value $line -Encoding UTF8 } catch {}
}

function Find-NodeAndNpm {
  $nodeCmd = Get-Command 'node.exe' -ErrorAction SilentlyContinue
  $npmCmd = Get-Command 'npm.cmd' -ErrorAction SilentlyContinue
  if ($nodeCmd -and $npmCmd) {
    return @{ Node = $nodeCmd.Source; Npm = $npmCmd.Source; Dir = (Split-Path -Parent $nodeCmd.Source) }
  }
  if (Test-Path $portableNodeRoot) {
    $dirs = Get-ChildItem -Path $portableNodeRoot -Directory -Filter 'node-v*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending
    foreach ($d in $dirs) {
      $n = Join-Path $d.FullName 'node.exe'
      $m = Join-Path $d.FullName 'npm.cmd'
      if ((Test-Path $n) -and (Test-Path $m)) {
        return @{ Node = $n; Npm = $m; Dir = $d.FullName }
      }
    }
  }
  return $null
}

function Install-PortableNode {
  Write-Log 'Node.js fehlt - lade portable Version (ohne Adminrechte)...'
  if (-not (Test-Path $portableNodeRoot)) {
    New-Item -ItemType Directory -Path $portableNodeRoot -Force | Out-Null
  }
  $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
  $index = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json' -TimeoutSec 30
  $lts = $index | Where-Object { $_.lts -ne $false -and $_.lts -ne $null } | Select-Object -First 1
  if (-not $lts -or -not $lts.version) {
    throw 'Konnte keine aktuelle Node.js LTS-Version ermitteln.'
  }
  $ver = $lts.version
  $zipUrl = "https://nodejs.org/dist/$ver/node-$ver-win-$arch.zip"
  $zipPath = Join-Path $portableNodeRoot 'node-portable.zip'
  Write-Log "Lade Node.js $ver ($arch)..."
  Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing -TimeoutSec 180
  Write-Log 'Entpacke Node.js...'
  Expand-Archive -Path $zipPath -DestinationPath $portableNodeRoot -Force
  Remove-Item -Path $zipPath -Force -ErrorAction SilentlyContinue
  $found = Find-NodeAndNpm
  if (-not $found) {
    throw 'Portable Node.js konnte nicht eingerichtet werden.'
  }
  return $found
}

try {
  if (Test-Path $logFile) { Remove-Item $logFile -Force -ErrorAction SilentlyContinue }

  if (-not (Test-Path $gameHtml)) {
    throw 'index.html wurde nicht gefunden! Bitte die ZIP-Datei erst komplett entpacken (Rechtsklick -> Alle extrahieren).'
  }

  Copy-Item -Path $gameHtml -Destination $desktopHtml -Force

  if ($Mode -eq 'run' -and (Test-Path $builtExe)) {
    Start-Process -FilePath $builtExe | Out-Null
    exit 0
  }

  if ($Mode -eq 'run' -and (Test-Path $electronExe)) {
    Start-Process -FilePath $electronExe -ArgumentList ('"' + $desktopDir + '"') -WorkingDirectory $desktopDir | Out-Null
    exit 0
  }

  Write-Log '=================================================='
  if ($Mode -eq 'build') {
    Write-Log '  SuperJump als eigenes Programm (.exe) bauen'
  } else {
    Write-Log '  SuperJump Desktop-Programm wird eingerichtet...'
  }
  Write-Log '  (ohne Chrome, Firefox oder Edge - wie Discord)'
  Write-Log '=================================================='
  Write-Log ''

  $nodeInfo = Find-NodeAndNpm
  if (-not $nodeInfo) {
    $nodeInfo = Install-PortableNode
  }

  $env:PATH = $nodeInfo.Dir + ';' + $env:PATH
  Write-Log "Nutze Node.js: $($nodeInfo.Node)"

  Push-Location $desktopDir
  try {
    if ($Mode -eq 'build' -or -not (Test-Path $electronExe)) {
      Write-Log 'Installiere Desktop-Engine (Electron, nur beim ersten Mal)...'
      & $nodeInfo.Npm install --no-audit --no-fund
      if ($LASTEXITCODE -ne 0) {
        throw "npm install fehlgeschlagen (Code $LASTEXITCODE)."
      }
    }

    if ($Mode -eq 'build') {
      Write-Log 'Erstelle eigenstaendige SuperJump.exe...'
      $env:CSC_IDENTITY_AUTO_DISCOVERY = 'false'
      & $nodeInfo.Npm run build:win
      if ($LASTEXITCODE -ne 0) {
        throw "Build fehlgeschlagen (Code $LASTEXITCODE)."
      }
      Write-Log ''
      Write-Log 'FERTIG! Datei erstellt:'
      Write-Log "  $builtExe"
      Write-Log ''
      Write-Log 'Du kannst SuperJump.exe jetzt per Doppelklick starten,'
      Write-Log 'an die Taskleiste anheften und direkt an Freunde schicken!'
      if (Test-Path $builtExe) {
        Start-Process 'explorer.exe' -ArgumentList ('/select,"' + $builtExe + '"') | Out-Null
      }
      Read-Host 'Druecke Enter zum Schliessen'
      exit 0
    }
  } finally {
    Pop-Location
  }

  if (-not (Test-Path $electronExe)) {
    throw 'electron.exe wurde nach der Installation nicht gefunden.'
  }

  Write-Log 'Starte SuperJump...'
  Start-Process -FilePath $electronExe -ArgumentList ('"' + $desktopDir + '"') -WorkingDirectory $desktopDir | Out-Null
  exit 0
}
catch {
  Write-Host ''
  Write-Log "FEHLER: $($_.Exception.Message)"
  Write-Host ''
  Write-Host "Details wurden gespeichert in: $logFile"
  Write-Host ''
  try { Read-Host 'Druecke Enter zum Schliessen' } catch {}
  exit 1
}
