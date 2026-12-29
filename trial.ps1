# The update on a real Windows, the way the program does it. Every line that starts with PASS or FAIL is a check.
$ErrorActionPreference = 'Continue'; $bad = 0
$App = 'C:\Program Files\SightoraEdge'; $Upd = 'C:\ProgramData\SightoraEdge\update'; $Url = 'http://127.0.0.1:8765/status.json'
$Quiet = '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-'
function Say($t) { Write-Host "$(Get-Date -Format HH:mm:ss) $t" }
function Check($ok, $t) { if ($ok) { Say "PASS $t" } else { Say "FAIL $t"; $script:bad++ } }
function Ver { try { (Invoke-RestMethod $Url -TimeoutSec 5 -UseBasicParsing).version } catch { '' } }
function WaitVer($v, $sec = 120) { $e = (Get-Date).AddSeconds($sec); while ((Get-Date) -lt $e) { if ((Ver) -eq $v) { return $true }; Start-Sleep 2 }; return $false }
function Files { if (Test-Path "$App\_internal") { (Get-ChildItem "$App\_internal" -Recurse -File).Count } else { 0 } }
function Hand($exe, $v) { $p = Start-Process $exe $Quiet -Wait -PassThru; Say "setup $v by hand ended with $($p.ExitCode)"; Check (WaitVer $v) "$v installed by hand answers" }
function Live { Start-Process "$App\_internal\bin\go2rtc.exe" '-config', '{"api":{"listen":"127.0.0.1:19841"},"rtsp":{"listen":""},"webrtc":{"listen":""}}' -WindowStyle Hidden; Start-Sleep 3; Check (@(Get-Process go2rtc -ErrorAction SilentlyContinue).Count -ge 1) 'the live picture program runs' }
function Update($new) {
  New-Item $Upd -ItemType Directory -Force | Out-Null; Copy-Item ".\$new.exe" "$Upd\SightoraEdge-Setup-$new.exe" -Force; Copy-Item ".\apply-$new.ps1" "$Upd\apply.ps1" -Force; Remove-Item "$Upd\result.json" -ErrorAction SilentlyContinue
  schtasks.exe /Create /TN 'Sightora Edge Update' /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$Upd\apply.ps1`"" /SC ONCE /ST 00:00 /RU SYSTEM /RL HIGHEST /F | Out-Null; schtasks.exe /Run /TN 'Sightora Edge Update' | Out-Null
  $e = (Get-Date).AddMinutes(12); do { Start-Sleep 5; $r = try { Get-Content "$Upd\result.json" -Raw | ConvertFrom-Json } catch { $null } } while ((Get-Date) -lt $e -and (-not $r -or $r.state -eq 'installing'))
  Say "result: $($r.state) | $($r.reason) | version now '$(Ver)' | $(Files) files"; return $r.state }

Say '== 1. the customer today: 0.4.4, the live picture program runs, 0.4.5 comes'
Hand '.\0.4.4.exe' '0.4.4'; $n4 = Files; Live; $s = Update '0.4.5'; Check ($s -eq 'ok' -and (Ver) -eq '0.4.5') '0.4.5 took over while the live picture program ran'
Check ((Files) -ge $n4) "files: $n4 before, $(Files) now"
Check (-not (Get-Process go2rtc -ErrorAction SilentlyContinue)) 'the old live picture program is gone'; Check (-not (Test-Path "$App\_before")) 'the old folder is cleared away'
schtasks.exe /Query /TN 'Sightora Edge Back' 2>$null | Out-Null; Check ($LASTEXITCODE -ne 0) 'no way-back task is left'
Say '== 1b. the new page from the installed program'
foreach ($u in '', 'page/page.css', 'page/inter.woff2', 'page/hello.jpg', 'page/favicon-32.png') { $r = try { Invoke-WebRequest "http://127.0.0.1:8765/$u" -UseBasicParsing -TimeoutSec 10 } catch { $null }
  Check ($r -and $r.StatusCode -eq 200 -and $r.RawContentLength -gt 500) "/$u answers $($r.StatusCode), $($r.RawContentLength) bytes, $($r.Headers['Content-Type'])" }
Say '== 2. the live picture program of 0.4.5 and the demand to talk back'
$f = Start-Process python '-u', '.\asks.py', '15541' -PassThru -WindowStyle Hidden -RedirectStandardOutput asks.txt; Start-Sleep 2
[IO.File]::WriteAllText("$pwd\go.json", '{"api":{"listen":"127.0.0.1:19842"},"rtsp":{"listen":""},"webrtc":{"listen":""}}')
$g = Start-Process "$App\_internal\bin\go2rtc.exe" '-config', 'go.json' -PassThru -WindowStyle Hidden; Start-Sleep 3
foreach ($w in 'plain', 'switched') { $q = if ($w -eq 'switched') { '%23backchannel=0' } else { '' }
  curl.exe -s -X PATCH "http://127.0.0.1:19842/api/streams?name=$w&src=rtsp://127.0.0.1:15541/$w$q"; curl.exe -s -m 5 -o NUL "http://127.0.0.1:19842/api/streams?src=$w&video=all" }
Stop-Process $g.Id, $f.Id -Force; Start-Sleep 1; $asked = @(Get-Content asks.txt); $asked | Write-Host
Check (@($asked | Where-Object { $_ -match '/plain' -and $_ -match 'backchannel' }).Count -gt 0) 'without the switch it asks to talk back'
Check (@($asked | Where-Object { $_ -match 'PLAY.*/switched' }).Count -gt 0 -and @($asked | Where-Object { $_ -match '/switched' -and $_ -match 'backchannel' }).Count -eq 0) 'with the switch it does not'
Say '== 3. the setup is shot in the middle, then the computer starts again'
Hand '.\0.4.4.exe' '0.4.4'; $n = Files; $p = Start-Process '.\0.4.5.exe' $Quiet -PassThru
$e = (Get-Date).AddSeconds(90); while ((Get-Date) -lt $e -and -not ((Test-Path "$App\_before\_internal") -and (Files) -ge 25)) { Start-Sleep -Milliseconds 100 }
Get-Process | Where-Object { $_.Path -like '*0.4.5*' -or $_.Name -like '*0.4.5*' } | Stop-Process -Force; Start-Sleep 2; Say "after the shot: $(Files) of $n files, version '$(Ver)'"; Check ((Ver) -eq '') 'nothing runs now'
schtasks.exe /Query /TN 'Sightora Edge Back' /V /FO LIST | Select-String 'Task To Run|Schedule Type|Run As'; schtasks.exe /Run /TN 'Sightora Edge Back' | Out-Null
Check (WaitVer '0.4.4') 'the way-back task brought 0.4.4 back'; Check ((Files) -eq $n) "all $n files are back"
Say '== 4. a file that nobody can replace'
$h = [IO.File]::Open("$App\sightora-edge.exe", 'Open', 'Read', 'Read'); $p = Start-Process '.\0.4.5.exe' $Quiet -Wait -PassThru; Say "the setup ended with $($p.ExitCode)"; $h.Close()
Check ($p.ExitCode -ne 0) 'the setup gave up'; Check (WaitVer '0.4.4') '0.4.4 runs again by itself'; Check ((Files) -eq $n) "all $n files are there"
Say "== $(if ($bad) { "RED, $bad failed" } else { 'GREEN' })"; exit $bad
