# GoldFeedSync.ps1 - hantar fail EA GoldFeed (MT5) ke branch `data` repo hamzahkojai/Backtest
# App Backtest Gold (hamzahkojai.github.io/Backtest) tarik data dari situ.
#   Pasang : klik dua kali SETUP.bat (sekali je)
#   Manual : powershell -ExecutionPolicy Bypass -File GoldFeedSync.ps1 -Force
param([switch]$Setup, [switch]$Force)

$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$Repo    = 'hamzahkojai/Backtest'
$Branch  = 'data'
$Prefix  = 'GOLDmicro'
$Api     = if ($env:GOLDSYNC_API) { $env:GOLDSYNC_API.TrimEnd('/') } else { 'https://api.github.com' }
$Here    = Split-Path -Parent $MyInvocation.MyCommand.Path
$CfgFile = Join-Path $Here 'config.json'
$StateF  = Join-Path $Here 'state.json'
$LogF    = Join-Path $Here 'goldsync.log'

function Log([string]$m) {
  $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $m
  try { Add-Content -Path $LogF -Value $line -Encoding UTF8 } catch {}
  Write-Host $line
}

function Find-FilesDir {
  if ($env:GOLDSYNC_DIR) { return $env:GOLDSYNC_DIR }
  $base = Join-Path $env:APPDATA 'MetaQuotes\Terminal'
  if (-not (Test-Path $base)) { return $null }
  $found = @()
  foreach ($d in Get-ChildItem -Path $base -Directory -ErrorAction SilentlyContinue) {
    $f = Join-Path $d.FullName ('MQL5\Files\' + $Prefix + '_M15_ohlc.csv')
    if (Test-Path $f) { $found += [pscustomobject]@{ Dir = (Split-Path $f -Parent); Time = (Get-Item $f).LastWriteTime } }
  }
  if ($found.Count -eq 0) { return $null }
  return ($found | Sort-Object Time -Descending | Select-Object -First 1).Dir
}

function Read-Shared([string]$p) {
  # MT5 mungkin tengah tulis fail ni, jadi buka dengan share Read+Write
  $fs = [IO.File]::Open($p, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
  try { $ms = New-Object IO.MemoryStream; $fs.CopyTo($ms); return ,$ms.ToArray() } finally { $fs.Dispose() }
}

function Gzip([byte[]]$b) {
  $ms = New-Object IO.MemoryStream
  $gz = New-Object IO.Compression.GZipStream($ms, [IO.Compression.CompressionLevel]::Optimal)
  $gz.Write($b, 0, $b.Length); $gz.Dispose()
  return ,$ms.ToArray()
}

function Sha([byte[]]$b) {
  $h = [Security.Cryptography.SHA256]::Create()
  return ([BitConverter]::ToString($h.ComputeHash($b)) -replace '-', '').ToLower()
}

function Get-Token {
  if ($env:GOLDSYNC_TOKEN) { return $env:GOLDSYNC_TOKEN }
  if (-not (Test-Path $CfgFile)) { throw 'config.json takde - jalankan SETUP.bat dulu' }
  $cfg = Get-Content $CfgFile -Raw | ConvertFrom-Json
  $sec = ConvertTo-SecureString $cfg.token_enc
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

function Gh([string]$Method, [string]$Path, [string]$Json) {
  $h = @{ Authorization = "Bearer $script:Tok"; Accept = 'application/vnd.github+json'; 'X-GitHub-Api-Version' = '2022-11-28'; 'User-Agent' = 'GoldFeedSync' }
  $p = @{ Method = $Method; Uri = "$Api$Path"; Headers = $h; ContentType = 'application/json'; UseBasicParsing = $true }
  if ($Json) { $p.Body = [Text.Encoding]::UTF8.GetBytes($Json) }
  return Invoke-RestMethod @p
}

function JStr([string]$s) { return '"' + ($s -replace '\\', '\\' -replace '"', '\"') + '"' }

function Push-Data($files) {
  # $files: ordered hashtable name -> byte[]. Satu commit tanpa parent, branch dipaksa (force) -> repo tak membengkak.
  $entries = @()
  foreach ($k in $files.Keys) {
    $b64 = [Convert]::ToBase64String($files[$k])
    $blob = Gh 'POST' "/repos/$Repo/git/blobs" ('{"content":"' + $b64 + '","encoding":"base64"}')
    $entries += '{"path":' + (JStr $k) + ',"mode":"100644","type":"blob","sha":' + (JStr $blob.sha) + '}'
  }
  $tree = Gh 'POST' "/repos/$Repo/git/trees" ('{"tree":[' + ($entries -join ',') + ']}')
  $msg = 'GoldFeed ' + (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm') + ' UTC'
  $commit = Gh 'POST' "/repos/$Repo/git/commits" ('{"message":' + (JStr $msg) + ',"tree":' + (JStr $tree.sha) + ',"parents":[]}')
  try {
    $null = Gh 'PATCH' "/repos/$Repo/git/refs/heads/$Branch" ('{"sha":' + (JStr $commit.sha) + ',"force":true}')
  } catch {
    $null = Gh 'POST' "/repos/$Repo/git/refs" ('{"ref":"refs/heads/' + $Branch + '","sha":' + (JStr $commit.sha) + '}')
  }
  return $commit.sha
}

function Do-Setup {
  Write-Host ''
  Write-Host '=== GoldFeedSync setup ===' -ForegroundColor Yellow
  $dir = Find-FilesDir
  if (-not $dir) { Write-Host 'Tak jumpa GOLDmicro_M15_ohlc.csv. Pastikan EA GoldFeed jalan kat MT5 dulu.' -ForegroundColor Red; return }
  Write-Host "Folder GoldFeed: $dir"
  Write-Host ''
  Write-Host 'Paste token GitHub (klik kanan untuk paste, tulisan takkan nampak), lepas tu tekan Enter:'
  $sec = Read-Host -AsSecureString
  $enc = ConvertFrom-SecureString $sec
  @{ token_enc = $enc; files_dir = $dir } | ConvertTo-Json | Set-Content -Path $CfgFile -Encoding UTF8
  $script:Tok = Get-Token
  try { $r = Gh 'GET' "/repos/$Repo" $null; Write-Host ("Token OK - repo " + $r.full_name) -ForegroundColor Green }
  catch { Write-Host ('Token tak boleh guna: ' + $_.Exception.Message) -ForegroundColor Red; Remove-Item $CfgFile -ErrorAction SilentlyContinue; return }

  $vbs = Join-Path $Here 'run-hidden.vbs'
  try {
    $act = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ('"' + $vbs + '"')
    $trg = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(2) -RepetitionInterval (New-TimeSpan -Minutes 60) -RepetitionDuration (New-TimeSpan -Days 3650)
    $set = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 15)
    $null = Register-ScheduledTask -TaskName 'GoldFeedSync' -Action $act -Trigger $trg -Settings $set -Description 'Hantar data GoldFeed MT5 ke app Backtest Gold setiap jam' -Force
    Write-Host 'Task Scheduler: GoldFeedSync jalan setiap 1 jam.' -ForegroundColor Green
  } catch {
    $tr = 'wscript.exe "' + $vbs + '"'
    cmd /c ('schtasks /Create /F /TN GoldFeedSync /SC MINUTE /MO 60 /TR "' + $tr.Replace('"', '\"') + '"') | Out-Null
    Write-Host 'Task Scheduler (schtasks): GoldFeedSync jalan setiap 1 jam.' -ForegroundColor Green
  }
  Write-Host ''
  Write-Host 'Hantar data kali pertama...'
  Do-Sync $true
}

function Do-Sync([bool]$force) {
  $dir = $null
  if (Test-Path $CfgFile) { $dir = (Get-Content $CfgFile -Raw | ConvertFrom-Json).files_dir }
  if (-not $dir -or -not (Test-Path $dir)) { $dir = Find-FilesDir }
  if (-not $dir) { Log 'GAGAL: folder GoldFeed tak jumpa'; return }
  $ohlcP = Join-Path $dir ($Prefix + '_M15_ohlc.csv')
  $newsP = Join-Path $dir ($Prefix + '_news.csv')
  $feedP = Join-Path $dir ($Prefix + '_feed.json')
  if (-not (Test-Path $ohlcP)) { Log "GAGAL: $ohlcP takde"; return }

  $ohlc = Read-Shared $ohlcP
  $newsB = if (Test-Path $newsP) { Read-Shared $newsP } else { $null }
  $feedB = if (Test-Path $feedP) { Read-Shared $feedP } else { $null }
  $h1 = Sha $ohlc; $h2 = if ($newsB) { Sha $newsB } else { '' }

  $state = $null
  if (Test-Path $StateF) { try { $state = Get-Content $StateF -Raw | ConvertFrom-Json } catch {} }
  if (-not $force -and $state -and $state.ohlc_sha -eq $h1 -and $state.news_sha -eq $h2) { Log 'Takde perubahan, langkau.'; return }

  $feed = $null
  if ($feedB) { try { $feed = [Text.Encoding]::UTF8.GetString($feedB) | ConvertFrom-Json } catch {} }
  $lastBar = if ($feed) { [string]$feed.last_bar } else { '' }
  $gmtOff = if ($feed) { [string]$feed.gmt_offset } else { '' }
  $sym = if ($feed) { [string]$feed.symbol } else { $Prefix }
  $now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

  $files = [ordered]@{}
  $files['GOLDmicro_M15_ohlc.csv.gz'] = Gzip $ohlc
  if ($newsB) { $files['GOLDmicro_news.csv.gz'] = Gzip $newsB }
  if ($feedB) { $files['GOLDmicro_feed.json'] = $feedB }
  $meta = '{"uploaded_at":' + (JStr $now) + ',"symbol":' + (JStr $sym) + ',"last_bar":' + (JStr $lastBar) +
          ',"gmt_offset":' + (JStr $gmtOff) + ',"ohlc":"GOLDmicro_M15_ohlc.csv.gz","ohlc_sha":' + (JStr $h1) +
          ',"ohlc_bytes":' + $ohlc.Length + ',"news":' + ($(if ($newsB) { '"GOLDmicro_news.csv.gz"' } else { 'null' })) + '}'
  $files['meta.json'] = [Text.Encoding]::UTF8.GetBytes($meta)

  $script:Tok = Get-Token
  $sha = Push-Data $files
  @{ ohlc_sha = $h1; news_sha = $h2; at = $now; commit = $sha } | ConvertTo-Json | Set-Content -Path $StateF -Encoding UTF8
  $mb = [Math]::Round($files['GOLDmicro_M15_ohlc.csv.gz'].Length / 1MB, 2)
  Log "OK: hantar data (candle akhir $lastBar, $mb MB dimampatkan) -> branch $Branch"
}

try {
  if ($Setup) { Do-Setup } else { Do-Sync ([bool]$Force) }
} catch {
  Log ('GAGAL: ' + $_.Exception.Message)
  if ($Setup) { Write-Host 'Ada masalah - screenshot tetingkap ni dan hantar kat Claude.' -ForegroundColor Red }
  exit 1
}
