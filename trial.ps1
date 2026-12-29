# The setup on a real Windows, the way a customer does it: the file from the page, the script, the real program from GitHub. PASS or FAIL per check.
$ErrorActionPreference = 'Continue'; $bad = 0; $here = $PWD.Path
$App = 'C:\Program Files\SightoraEdge'; $Data = 'C:\ProgramData\SightoraEdge'
function Say($t) { Write-Host "$(Get-Date -Format HH:mm:ss) $t" }
function Check($ok, $t) { if ($ok) { Say "PASS $t" } else { Say "FAIL $t"; $script:bad++ } }
function State { try { Invoke-RestMethod 'http://127.0.0.1:8765/status.json' -TimeoutSec 5 } catch { $null } }
function Phase($want, $sec = 90) { $e = (Get-Date).AddSeconds($sec); do { $s = State; if ($s.phase -eq $want) { return $true }; Start-Sleep 2 } while ((Get-Date) -lt $e); return $false }
function Mode($m) { [IO.File]::WriteAllText("$here\mode.txt", $m) }
function Left { @(Get-ChildItem 'C:\ProgramData' -Directory -Filter 'sightora-setup-*').Count }
function Page($code) {      # the file of the page with this code in it, started like a double click by an administrator
  [IO.File]::WriteAllText("$here\Sightora-qurasdirma.cmd", [IO.File]::ReadAllText("$here\page.cmd.txt").Replace('CODE-HERE', $code)); $t0 = Get-Date
  cmd.exe /c 'Sightora-qurasdirma.cmd < NUL > said.txt 2>&1'; $script:said = [IO.File]::ReadAllText("$here\said.txt", [Text.Encoding]::UTF8)
  Say "the file ran $([int]((Get-Date) - $t0).TotalSeconds) s and said:"; Write-Host (($said -split "[\r\n]+" | Where-Object { $_ -match '[^\s#=\-0-9.%O]' } | Select-Object -Last 14) -join "`n") }
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Say "== Windows: $((Get-CimInstance Win32_OperatingSystem).Caption) $((Get-CimInstance Win32_OperatingSystem).BuildNumber), PowerShell $($PSVersionTable.PSVersion)"
$env:PYTHONUTF8 = '1'; $py = Start-Process python 'site.py' -PassThru -WindowStyle Hidden; Start-Sleep 3
Check ((Invoke-RestMethod 'http://localhost:9180/api/setup').windows.version -eq '0.4.9') 'the stand-in site answers'
# the program must talk to the stand-in site, not to sightora.si
New-Item $Data -ItemType Directory -Force | Out-Null; [IO.File]::WriteAllText("$Data\edge.json", '{"url":"http://localhost:9180"}')

Say '== 1. a damaged download'
Mode 'wrong'; Page 'ABCD-2345'; Check ($said -match 'fayl düzgün deyil') 'it says the file is not right'; Check (-not (Test-Path "$App\sightora-edge.exe")) 'nothing was installed'; Check ((Left) -eq 0) 'nothing is left behind'

Say '== 2. a code with a wrong sign'
Page 'ABCD-23'; Check ($said -match 'kodu yoxdur') 'it says the code is wrong'; Check (-not (Test-Path "$App\sightora-edge.exe")) 'nothing was installed'

Say '== 3. a code the site does not know: the real program comes from GitHub'
Mode ''; Page 'ZZZZ-9999'; Check ($said -match 'artıq istifadə olunub') 'it says the code does not work'; Check (Test-Path "$App\sightora-edge.exe") 'the program is there'; Check ((Left) -eq 0) 'nothing is left behind'

Say '== 4. the right code'
Page 'ABCD-2345'; Check ($said -match 'Hazırdır.*Sınaq şirkəti, Sınaq obyekti') 'it says done, with the company and the place'; Check ((State).phase -eq 'connected') 'the program is connected'; Check ((Left) -eq 0) 'nothing is left behind'
$s = State; Say "status: $($s.version), fire $($s.fire.ready), helmet $($s.ppe.ready), counting $($s.counting.ready), computer '$($s.site.computer)'"
Check ($s.fire.ready -and $s.ppe.ready -and $s.counting.ready) 'the models are ready'
$conf = [IO.File]::ReadAllText("$Data\edge.json"); Check ($conf -match '"site_key":\s*"sk_' -and $conf -notmatch 'ABCD') 'the key is kept, the code is not'
$acl = (Get-Acl $Data).Access | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique; Check (@($acl).Count -eq 2) "the settings folder opens for: $($acl -join ', ')"
$log = "$env:SystemRoot\Logs\SightoraEdge-setup.log"; Check (Test-Path $log) 'the setup log is there'; Check (-not (Select-String -Path $log, "$Data\*.log" -Pattern 'ABCD-?2345|sk_[0-9a-zA-Z_]{12}' -Quiet)) 'no code and no key in the logs'
$sleep = powercfg.exe /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE | Select-String '0x[0-9a-f]{8}' | Select-Object -Last 2 | Select-Object -First 1; Check ("$sleep" -match '0x00000000') 'the computer does not fall asleep on mains power'
$t = Get-ScheduledTask 'Sightora Edge'; Check ($t.Principal.UserId -match 'SYSTEM|S-1-5-18' -and $t.Settings.Enabled) 'it starts with Windows, without anybody signed in'

Say '== 5. the computer starts again'
$was = @(Get-Process SightoraEdge -ErrorAction SilentlyContinue).Id; Say "it runs as $($was -join ', ')"; $cut = Get-Date
Stop-ScheduledTask 'Sightora Edge'; Get-Process -Id $was -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3
$now = Get-Process SightoraEdge -ErrorAction SilentlyContinue; Check ($was.Count -gt 0 -and -not ($now | Where-Object { $was -contains $_.Id })) 'the program is stopped'
Say "stopped at $($cut.ToString('HH:mm:ss.f')); since then: $(if ($now) { ($now | ForEach-Object { "$($_.Id) started $($_.StartTime.ToString('HH:mm:ss.f'))" }) -join ', ' } else { 'nothing runs' }); the 5 minute task last ran $((Get-ScheduledTaskInfo 'Sightora Edge').LastRunTime.ToString('HH:mm:ss'))"
Start-ScheduledTask 'Sightora Edge'; Check (Phase 'connected' 120) 'it connects again by itself'

Say '== 5b. it dies and nobody starts it: Windows itself brings it back within 5 minutes'
Get-Process SightoraEdge | Stop-Process -Force; $t0 = Get-Date; Check (Phase 'connected' 330) "it came back by itself after $([int]((Get-Date) - $t0).TotalSeconds) s"

Say '== 6. the same computer once more, and the internet breaks in the middle of the download'
curl.exe -sL -o whole.sup (Get-Content offer.json -Raw | ConvertFrom-Json).windows.url; Mode 'cut'; Page 'BCDE-3456'; Check ($said -match 'Hazırdır') 'it goes on where it stopped and says done'
Check (@(Select-String site.log -Pattern 'cut.sup from [1-9]').Count -gt 0) 'the second try did not start from the beginning'; Check ((State).phase -eq 'connected') 'connected'
Say 'what the site was asked:'; Get-Content site.log -Encoding UTF8 | Select-Object -Last 14 | ForEach-Object { $_.Substring(0, [Math]::Min(300, $_.Length)) }
Stop-Process $py.Id -Force -ErrorAction SilentlyContinue
Say "== $(if ($bad) { "RED, $bad failed" } else { 'GREEN' })"; exit $bad
