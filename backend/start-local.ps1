param(
  [string]$MySqlBin = (Join-Path $env:ProgramFiles 'MySQL\MySQL Server 8.0\bin'),
  [switch]$WithApps
)

$ErrorActionPreference = 'Stop'
$clinicEnv = Join-Path $PSScriptRoot '.env'
$clinicData = Join-Path $PSScriptRoot 'data\mysql'
$clinicApi = Join-Path $PSScriptRoot 'server.mjs'

if (-not (Test-Path -LiteralPath $clinicEnv -PathType Leaf)) {
  throw 'Cần tạo backend/.env với MYSQL_URL trước khi chạy backend.'
}

function Test-ClinicMySqlPort {
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $client.Connect('127.0.0.1', 3307)
    return $true
  } catch [System.Net.Sockets.SocketException] {
    return $false
  } finally {
    $client.Dispose()
  }
}

if ((Test-Path -LiteralPath $clinicData -PathType Container) -and -not (Test-ClinicMySqlPort)) {
  $mysql = Join-Path $MySqlBin 'mysqld.exe'
  $clinicLog = Join-Path $clinicData 'server.log'
  if (-not (Test-Path -LiteralPath $mysql -PathType Leaf)) {
    throw "Không tìm thấy $mysql. Dùng -MySqlBin để chỉ định thư mục bin của MySQL."
  }
  $arguments = @(
    '--no-defaults'
    '--port=3307'
    '--bind-address=127.0.0.1'
    '--mysqlx=OFF'
    '--skip-log-bin'
    ('--datadir="' + $clinicData + '"')
    ('--log-error="' + $clinicLog + '"')
  )
  $mysqlProcess = Start-Process -FilePath $mysql -ArgumentList $arguments -WindowStyle Hidden -PassThru
  $mysqlDeadline = (Get-Date).AddSeconds(30)
  while (-not (Test-ClinicMySqlPort)) {
    if ($mysqlProcess.HasExited) {
      throw "MySQL đã dừng trước khi mở cổng 3307 (mã thoát $($mysqlProcess.ExitCode)). Xem nhật ký tại $clinicLog."
    }
    if ((Get-Date) -ge $mysqlDeadline) {
      throw "MySQL chưa mở cổng 3307 sau 30 giây. Xem nhật ký tại $clinicLog."
    }
    Start-Sleep -Milliseconds 500
  }
}

if (-not $WithApps) {
  & node "--env-file=$clinicEnv" $clinicApi
  exit $LASTEXITCODE
}

$flutter = (Get-Command flutter.bat -CommandType Application | Select-Object -First 1).Source
$node = (Get-Command node.exe -CommandType Application | Select-Object -First 1).Source
$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (-not $sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$adb = Join-Path $sdk 'platform-tools\adb.exe'
if (-not (Test-Path -LiteralPath $adb -PathType Leaf)) {
  throw 'Android platform-tools not found. Set ANDROID_HOME to your Android SDK directory.'
}

function Get-RunningClinicEmulator {
  $devices = & $adb devices
  if ($LASTEXITCODE -ne 0) { throw 'Could not list Android devices with adb.' }
  foreach ($device in $devices) {
    if ($device -match '^(emulator-[0-9]+)\s+device\s*$') {
      return $Matches[1]
    }
  }
}

function Test-ClinicApi {
  try {
    $health = Invoke-RestMethod "$apiUrl/health" -TimeoutSec 2
    return ($health.status -eq 'ok')
  } catch {
    return $false
  }
}

$port = & $node "--env-file=$clinicEnv" -p "Number(process.env.CLINIC_PORT ?? 8080)"
if ($LASTEXITCODE -ne 0 -or $port -notmatch '^\d+$' -or [int]$port -lt 1 -or [int]$port -gt 65535) {
  throw 'Set CLINIC_PORT to a fixed port from 1 to 65535 for -WithApps.'
}
$apiUrl = "http://127.0.0.1:$port"
$apiProcess = $null
$projectDir = Split-Path -Parent $PSScriptRoot

Push-Location -LiteralPath $projectDir
try {
  if (-not (Test-ClinicApi)) {
    $serverArgs = @(
      ('--env-file="' + $clinicEnv + '"')
      ('"' + $clinicApi + '"')
    )
    $apiProcess = Start-Process -FilePath $node -ArgumentList $serverArgs -NoNewWindow -PassThru
    $apiDeadline = (Get-Date).AddSeconds(30)
    while (-not (Test-ClinicApi)) {
      if ($apiProcess.HasExited) { throw 'The Clinic API stopped. Check the server output above.' }
      if ((Get-Date) -ge $apiDeadline) { throw 'The Clinic API did not become ready. Check the server output above.' }
      Start-Sleep -Milliseconds 500
    }
  }

  $adminUrl = "$apiUrl/staff/"
  $doctorUrl = "http://localhost:$port/staff/"
  Invoke-WebRequest -Uri $adminUrl -UseBasicParsing -TimeoutSec 5 | Out-Null
  Invoke-WebRequest -Uri $doctorUrl -UseBasicParsing -TimeoutSec 5 | Out-Null
  Write-Host "Admin   $adminUrl"
  Write-Host "Doctor  $doctorUrl"
  Start-Process $adminUrl
  Start-Process $doctorUrl

  $deviceId = Get-RunningClinicEmulator
  if (-not $deviceId) {
    $emulator = Join-Path $sdk 'emulator\emulator.exe'
    if (-not (Test-Path -LiteralPath $emulator -PathType Leaf)) {
      throw 'Install Android Emulator in Android Studio SDK Manager.'
    }
    $avd = & $emulator -list-avds | Select-Object -First 1
    if (-not $avd) { throw 'Create an Android virtual device in Android Studio Device Manager.' }
    Write-Host "Starting Android Emulator $avd"
    Start-Process -FilePath $emulator -ArgumentList @('-avd', ('"' + $avd + '"')) -WindowStyle Normal | Out-Null
  }

  $bootDeadline = (Get-Date).AddMinutes(3)
  do {
    if (-not $deviceId) { $deviceId = Get-RunningClinicEmulator }
    if ($deviceId) {
      $booted = & $adb -s $deviceId shell getprop sys.boot_completed
      if ($LASTEXITCODE -eq 0 -and $booted -eq '1') { break }
      $deviceId = $null
    }
    if ((Get-Date) -ge $bootDeadline) { throw 'Android Emulator did not finish booting within three minutes.' }
    Start-Sleep -Seconds 2
  } while ($true)

  & $flutter run -d $deviceId "--dart-define=CLINIC_API_URL=http://10.0.2.2:$port"
  if ($LASTEXITCODE -ne 0) { throw "Flutter exited with code $LASTEXITCODE." }
} finally {
  Pop-Location
  if ($apiProcess -and -not $apiProcess.HasExited) { Stop-Process -InputObject $apiProcess }
}
