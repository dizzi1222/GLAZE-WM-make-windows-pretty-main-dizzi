# scrcpy-redmi - lanza scrcpy sobre el movil por depuracion inalambrica.
#
# Android 11+ abre la "Depuracion inalambrica" en un puerto ALEATORIO que cambia
# cada vez que el telefono se reinicia o se alterna el interruptor. Por eso el
# acceso directo no puede fijar 10.0.0.6:5555: ese puerto solo existe tras
# "adb tcpip 5555" por USB y no sobrevive al reinicio.
#
# Orden de resolucion del serial (igual que scrcpy-android en Linux):
#   1. Serial cacheado en %LOCALAPPDATA%\scrcpy-redmi\serial
#   2. Dispositivo del movil ya conectado (IP o nombre mDNS de adb)
#   3. Servicio mDNS de adb (descubre el puerto aleatorio real)
#   4. 10.0.0.6:5555 (moviles antiguos o adb tcpip)
#   5. Escaneo del rango 30000-49999 (ultimo recurso)
#
# Los ajustes de scrcpy van aqui dentro, no en el acceso directo: algunos
# lanzadores recortan la linea de comandos a ~260 caracteres y, al cortarla,
# scrcpy recibe opciones a medias y termina sin abrir ventana.
#
# Uso:  scrcpy-redmi.ps1 [teclado|vertical] [opciones extra de scrcpy...]
#       scrcpy-redmi.ps1 --version
#       $env:PHONE_IP = '10.0.0.7'; scrcpy-redmi.ps1

param(
  [Parameter(Position = 0)]
  [string] $Modo = 'teclado',

  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]] $Extra = @()
)

$ErrorActionPreference = 'Continue'

$runtime   = Join-Path $env:LOCALAPPDATA 'SCRCPY Studio\runtime'
$adb       = Join-Path $runtime 'adb.exe'
$scrcpy    = Join-Path $runtime 'scrcpy-real.exe'
$phoneIp   = if ($env:PHONE_IP) { $env:PHONE_IP } else { '10.0.0.6' }
$cacheDir  = Join-Path $env:LOCALAPPDATA 'scrcpy-redmi'
$cacheFile = Join-Path $cacheDir 'serial'
$logFile   = Join-Path $cacheDir 'launcher.log'
$sessionLog = Join-Path $cacheDir 'ultima-sesion.log'

$presets = @{
  'teclado' = @(
    '--keyboard=uhid', '--mouse=uhid', '--max-size=1920', '--fullscreen',
    '--render-fit=stretched', '--shortcut-mod=lalt,rctrl', '--audio-buffer=200',
    '--video-bit-rate=3M', '--max-fps=60'
  )
  'vertical' = @(
    '--keyboard=uhid', '--mouse=uhid', '--max-size=1920', '--fullscreen',
    '--render-fit=letterbox', '--background-color=000', '--shortcut-mod=lalt,rctrl',
    '--audio-buffer=200', '--video-bit-rate=3M', '--max-fps=60'
  )
}

if ($presets.ContainsKey($Modo)) {
  $scrcpyArgs = @($presets[$Modo]) + $Extra
} else {
  # Llamada antigua sin modo: todo lo recibido son opciones de scrcpy.
  $scrcpyArgs = @($Modo) + $Extra
}

New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null

function Write-Log([string] $Message) {
  try {
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message" | Add-Content -Path $logFile -Encoding UTF8
  } catch { }
}

function Show-Alert([string] $Text) {
  try {
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show(
      $Text, 'scrcpy Redmi',
      [System.Windows.Forms.MessageBoxButtons]::OK,
      [System.Windows.Forms.MessageBoxIcon]::Warning)
  } catch { }
}

function Test-DeviceReady([string] $Serial) {
  if ([string]::IsNullOrWhiteSpace($Serial)) { return $false }
  $state = & $adb -s $Serial get-state 2>$null
  return ($LASTEXITCODE -eq 0 -and "$state".Trim() -eq 'device')
}

function Get-ConnectedSerials {
  & $adb devices 2>$null | Select-Object -Skip 1 | ForEach-Object {
    if ($_ -match '^(\S+)\s+device\b') { $Matches[1] }
  }
}

function Test-PhoneSerial([string] $Serial) {
  if ([string]::IsNullOrWhiteSpace($Serial)) { return $false }
  if ($Serial -like "$phoneIp*") { return $true }
  if ($Serial -match '^adb-.*_adb-tls-connect\._tcp$') { return $true }
  if ($Serial -match '^(emulator-|127\.0\.0\.1:|localhost:)') { return $false }
  return $true
}

# Descubre el puerto aleatorio de la depuracion inalambrica via mDNS.
function Get-MdnsService {
  $services = & $adb mdns services 2>$null
  foreach ($line in $services) {
    if ($line -match '^(\S+)\s+_adb-tls-connect\._tcp\s+(\S+):(\d+)\s*$') {
      $name = $Matches[1]
      $hostIp = $Matches[2]
      $port = $Matches[3]
      if ($hostIp -eq $phoneIp) {
        return [pscustomobject]@{
          Serial  = "$name._adb-tls-connect._tcp"
          Address = "$hostIp`:$port"
        }
      }
    }
  }
  return $null
}

# Escaneo de puertos en paralelo, por bloques (ultimo recurso).
function Find-OpenPort([string] $Ip, [int] $From = 30000, [int] $To = 49999) {
  $chunk = 1000
  for ($start = $From; $start -le $To; $start += $chunk) {
    $end = [Math]::Min($start + $chunk - 1, $To)
    $sockets = New-Object System.Collections.Generic.List[System.Net.Sockets.Socket]
    $tasks   = New-Object System.Collections.Generic.List[System.Threading.Tasks.Task]
    $ports   = New-Object System.Collections.Generic.List[int]

    for ($p = $start; $p -le $end; $p++) {
      $s = New-Object System.Net.Sockets.Socket(
        [System.Net.Sockets.AddressFamily]::InterNetwork,
        [System.Net.Sockets.SocketType]::Stream,
        [System.Net.Sockets.ProtocolType]::Tcp)
      $s.Blocking = $false
      $sockets.Add($s)
      $ports.Add($p)
      $tasks.Add($s.ConnectAsync($Ip, $p))
    }

    [void][System.Threading.Tasks.Task]::WaitAll($tasks.ToArray(), 450)

    $found = $null
    for ($i = 0; $i -lt $tasks.Count; $i++) {
      if ($tasks[$i].Status -eq [System.Threading.Tasks.TaskStatus]::RanToCompletion -and
          $sockets[$i].Connected) {
        $found = $ports[$i]
        break
      }
    }

    foreach ($s in $sockets) { $s.Dispose() }
    if ($found) { return $found }
  }
  return $null
}

function Resolve-Serial {
  # 1. Cache: solo vale si adb lo sigue viendo conectado.
  if (Test-Path $cacheFile) {
    $cached = (Get-Content $cacheFile -Raw -ErrorAction SilentlyContinue)
    if ($cached) { $cached = $cached.Trim() }
    if (Test-DeviceReady $cached) { return $cached }
  }

  # 2. Ya conectado (evita coger un emulador tipo MuMu).
  $connected = @(Get-ConnectedSerials)
  $phone = $connected | Where-Object { Test-PhoneSerial $_ } | Select-Object -First 1
  if ($phone) { return $phone }

  # 3. mDNS: adb suele autoconectar en 1-2 s; se le da margen.
  for ($i = 0; $i -lt 6; $i++) {
    $service = Get-MdnsService
    if ($service) {
      if (Test-DeviceReady $service.Serial) { return $service.Serial }
      & $adb connect $service.Address 2>$null | Out-Null
      Start-Sleep -Milliseconds 400
      $now = @(Get-ConnectedSerials)
      $hit = $now | Where-Object { $_ -eq $service.Serial -or $_ -eq $service.Address } |
        Select-Object -First 1
      if ($hit) { return $hit }
    }
    Start-Sleep -Milliseconds 500
  }

  # 4. Puerto clasico de "adb tcpip 5555".
  & $adb connect "$phoneIp`:5555" 2>$null | Out-Null
  if (Test-DeviceReady "$phoneIp`:5555") { return "$phoneIp`:5555" }

  # 5. Escaneo del rango de depuracion inalambrica.
  Write-Log "escaneando puertos de $phoneIp"
  $port = Find-OpenPort $phoneIp
  if ($port) {
    & $adb connect "$phoneIp`:$port" 2>$null | Out-Null
    if (Test-DeviceReady "$phoneIp`:$port") { return "$phoneIp`:$port" }
  }

  return $null
}

$serial = Resolve-Serial

if (-not $serial) {
  Write-Log "no se encontro el movil en $phoneIp"
  Show-Alert "No encuentro el Redmi en $phoneIp.`n`nActiva 'Depuracion inalambrica' en el telefono (misma wifi) y vuelve a intentarlo."
  exit 1
}

Set-Content -Path $cacheFile -Value $serial -Encoding ASCII
Write-Log "modo=$Modo serial=$serial args=$($scrcpyArgs -join ' ')"

& $scrcpy -s $serial @scrcpyArgs *> $sessionLog
$codigo = $LASTEXITCODE

if ($codigo -ne 0) {
  $detalle = ''
  try { $detalle = (Get-Content $sessionLog -Raw -Encoding UTF8 -ErrorAction SilentlyContinue) } catch { }
  if ($detalle) { $detalle = $detalle.Trim() }
  if (-not $detalle) { $detalle = "scrcpy termino con codigo $codigo." }
  if ($detalle.Length -gt 1200) { $detalle = $detalle.Substring(0, 1200) + '...' }
  Write-Log "error $codigo : $detalle"
  Show-Alert "scrcpy no pudo arrancar (codigo $codigo).`n`n$detalle"
}

exit $codigo
