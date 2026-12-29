# Sightora: puts the program on this computer by itself and connects it (the page sightora.si/setup hands out the one line that runs this).
#
#   $env:SIGHTORA_CODE='ABCD-EFGH'; irm https://sightora.si/setup.ps1 | iex
#
# What it does, in this order: asks Windows for administrator rights, looks at the computer, downloads the signed Sightora Edge package
# from the address the site names, compares its size and SHA-256 with what the site says, installs it without questions, gives it the
# one-time setup code, keeps the computer from falling asleep on mains power, and waits until the program is connected.
# It sends nothing about this computer anywhere and opens no port. Windows PowerShell 5.1 and newer.
& {
  $ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
  $site = if ($env:SIGHTORA_FROM -match '^https://[a-z0-9.-]+$|^http://(localhost|127\.0\.0\.1)(:\d+)?$') { $env:SIGHTORA_FROM } else { 'https://sightora.si' }
  $code = ([string]$env:SIGHTORA_CODE).ToUpper() -replace '[\s-]', ''
  $lang = if ('az', 'ru', 'en' -contains $env:SIGHTORA_LANG) { $env:SIGHTORA_LANG } else { 'az' }
  try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
  try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 } catch {}

  $words = @{
    title   = @{ az = 'Sightora bu kompüterdə qurulur'; ru = 'Sightora устанавливается на этот компьютер'; en = 'Setting up Sightora on this computer' }
    admin   = @{ az = 'Windows icazə soruşacaq: "Bəli" basın.'; ru = 'Windows спросит разрешение: нажмите "Да".'; en = 'Windows will ask for permission: press "Yes".' }
    look    = @{ az = '1/5  Kompüter yoxlanır'; ru = '1/5  Проверяем компьютер'; en = '1/5  Looking at the computer' }
    load    = @{ az = '2/5  Proqram yüklənir ({0} MB), bir neçə dəqiqə çəkə bilər'; ru = '2/5  Скачиваем программу ({0} МБ), это может занять несколько минут'; en = '2/5  Downloading the program ({0} MB), this can take a few minutes' }
    check   = @{ az = '3/5  Yüklənən fayl yoxlanır'; ru = '3/5  Проверяем скачанный файл'; en = '3/5  Checking the downloaded file' }
    install = @{ az = '4/5  Proqram qurulur, pəncərəni bağlamayın'; ru = '4/5  Устанавливаем программу, не закрывайте окно'; en = '4/5  Installing, please keep this window open' }
    connect = @{ az = '5/5  Sightora-ya qoşulur'; ru = '5/5  Подключаемся к Sightora'; en = '5/5  Connecting to Sightora' }
    done    = @{ az = 'Hazırdır. Bu kompüter qoşuldu: {0}'; ru = 'Готово. Этот компьютер подключён: {0}'; en = 'Done. This computer is connected: {0}' }
    keep    = @{ az = 'Kompüteri söndürməyin: o işləməsə, kameralara heç kim baxmır. Bu pəncərəni bağlaya bilərsiniz.'; ru = 'Не выключайте компьютер: без него за камерами никто не следит. Это окно можно закрыть.'; en = 'Keep the computer on: without it nobody watches the cameras. You can close this window.' }
    noCode  = @{ az = 'Quraşdırma kodu yoxdur və ya səhvdir. Sizə göndərilən linki yenidən açın.'; ru = 'Кода установки нет или он неверный. Откройте присланную ссылку ещё раз.'; en = 'The setup code is missing or wrong. Open the link you were sent again.' }
    noAdmin = @{ az = 'İcazə verilmədi. Yenidən başladın və "Bəli" basın.'; ru = 'Разрешение не дано. Запустите ещё раз и нажмите "Да".'; en = 'Permission was not given. Start again and press "Yes".' }
    noWin   = @{ az = 'Bu kompüter uyğun deyil: 64 bitlik Windows 10, Windows 11 və ya Windows Server 2019 və daha yenisi lazımdır.'; ru = 'Этот компьютер не подходит: нужна 64-битная Windows 10, Windows 11 или Windows Server 2019 и новее.'; en = 'This computer does not fit: it needs 64-bit Windows 10, Windows 11, or Windows Server 2019 or newer.' }
    noRoom  = @{ az = 'Diskdə yer azdır: ən azı 3 GB boş yer lazımdır, indi {0} GB var.'; ru = 'Мало места на диске: нужно не меньше 3 ГБ, сейчас {0} ГБ.'; en = 'The disk is nearly full: 3 GB must be free, now there are {0} GB.' }
    noNet   = @{ az = 'Sightora-ya qoşulmaq olmadı. İnterneti yoxlayın və yenidən başladın. Şirkət şəbəkəsində sightora.si, github.com və *.githubusercontent.com ünvanları 443 portu ilə açıq olmalıdır.'; ru = 'Не удалось связаться с Sightora. Проверьте интернет и запустите ещё раз. В сети компании должны быть открыты адреса sightora.si, github.com и *.githubusercontent.com, порт 443.'; en = 'Sightora could not be reached. Check the internet and start again. A company network must allow sightora.si, github.com and *.githubusercontent.com on port 443.' }
    noFile  = @{ az = 'Yüklənən fayl düzgün deyil və silindi. Yenidən başladın.'; ru = 'Скачанный файл повреждён и удалён. Запустите ещё раз.'; en = 'The downloaded file is not right and was removed. Start again.' }
    noSetup = @{ az = 'Proqram qurulmadı (kod {0}). Bu faylı bizə göndərin: {1}'; ru = 'Программа не установилась (код {0}). Пришлите нам этот файл: {1}'; en = 'The program was not installed (code {0}). Send us this file: {1}' }
    used    = @{ az = 'Bu kod artıq istifadə olunub və ya vaxtı keçib. Yeni link istəyin.'; ru = 'Этот код уже использован или устарел. Попросите новую ссылку.'; en = 'This code was already used or is too old. Ask for a new link.' }
    slow    = @{ az = 'Proqram qurulub, amma hələ qoşulmayıb. İnternet olan kimi özü qoşulacaq. Vəziyyəti burada görmək olar: http://localhost:8765'; ru = 'Программа установлена, но ещё не подключилась. Она подключится сама, когда появится интернет. Состояние видно здесь: http://localhost:8765'; en = 'The program is installed but not connected yet. It connects by itself as soon as there is internet. See its state here: http://localhost:8765' }
  }
  function Say($key, $a = '', $b = '', $color = 'Gray') { Write-Host ('  ' + ($words[$key][$lang] -f $a, $b)) -ForegroundColor $color }
  function Stop-Here($key, $a = '', $b = '') { Write-Host ''; Say $key $a $b 'Yellow'; throw 'sightora-stop' }

  # folders asked from Windows itself, not from the environment, which any program of this user could have changed
  $win = [Environment]::GetFolderPath('Windows'); $data = [Environment]::GetFolderPath('CommonApplicationData')
  $programs = if ([Environment]::Is64BitProcess) { [Environment]::GetFolderPath('ProgramFiles') } else { $env:ProgramW6432 }
  $shell = Join-Path $win 'System32\WindowsPowerShell\v1.0\powershell.exe'; $work = ''
  try {
    Write-Host ''; Say 'title' '' '' 'Cyan'; Write-Host ''
    if ($code -notmatch '^[2-9A-HJKMNP-Z]{8}$') { Stop-Here 'noCode' }

    $me = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
      Say 'admin'
      # code, lang and site were checked above: nothing else can stand in this line
      $line = "`$env:SIGHTORA_CODE='$code'; `$env:SIGHTORA_LANG='$lang'; `$env:SIGHTORA_FROM='$site'; [Net.ServicePointManager]::SecurityProtocol=3072; irm $site/setup.ps1 | iex"
      try { Start-Process $shell -Verb RunAs -ArgumentList '-NoProfile', '-NoExit', '-ExecutionPolicy', 'Bypass', '-Command', $line } catch { Stop-Here 'noAdmin' }
      return
    }

    Say 'look'
    $os = Get-CimInstance Win32_OperatingSystem
    if (-not [Environment]::Is64BitOperatingSystem -or [int]$os.BuildNumber -lt 17763) { Stop-Here 'noWin' }
    $free = [math]::Round((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'").FreeSpace / 1GB, 1)
    if ($free -lt 3) { Stop-Here 'noRoom' $free }
    try { $new = Invoke-RestMethod "$site/api/setup" -TimeoutSec 30 } catch { Stop-Here 'noNet' }
    $new = $new.windows
    if (-not $new -or $new.url -notmatch '^https://|^http://(localhost|127\.0\.0\.1)[:/]' -or $new.sha256 -notmatch '^[0-9a-f]{64}$') { Stop-Here 'noNet' }

    Say 'load' ([math]::Round($new.size / 1MB))
    # a new folder with a name nobody can guess, where only administrators and Windows itself can write: no other program of
    # this computer can put its own file in place of the one that was checked
    $work = Join-Path $data ('sightora-setup-' + [Guid]::NewGuid().ToString('N')); if (Test-Path $work) { throw 'The setup folder is there already.' }
    $only = New-Object Security.AccessControl.DirectorySecurity; $only.SetSecurityDescriptorSddlForm('O:BAG:BAD:P(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)')
    if ($PSVersionTable.PSVersion.Major -ge 6) { [IO.FileSystemAclExtensions]::Create((New-Object IO.DirectoryInfo $work), $only) } else { [void][IO.Directory]::CreateDirectory($work, $only) }
    $pack = Join-Path $work ('sightora-' + $new.version + '.sup'); $setup = Join-Path $work 'SightoraEdge-Setup.exe'
    $curl = Join-Path $win 'System32\curl.exe'; $whole = { (Test-Path $pack) -and (Get-Item $pack).Length -gt $new.size }
    for ($try = 1; $try -le 5 -and -not (& $whole); $try++) {
      # curl goes on where a broken download stopped; without curl (old servers) the file is loaded in one piece
      try { if (Test-Path $curl) { & $curl -fL --progress-bar --connect-timeout 30 -C - -o $pack $new.url } else { (New-Object Net.WebClient).DownloadFile($new.url, $pack) } } catch {}
      if (-not (& $whole)) { Start-Sleep -Seconds (3 * $try) }
    }
    if (-not (& $whole)) { Stop-Here 'noNet' }

    Say 'check'
    # a package is one line "SIGHTORA-SUP-1", one line with its signed record, then the setup program itself
    $in = [IO.File]::OpenRead($pack); $good = $false
    try {
      $head = New-Object byte[] 4096; $n = $in.Read($head, 0, 4096); $end1 = [Array]::IndexOf($head, [byte]10, 0, $n); $end2 = if ($end1 -gt 0) { [Array]::IndexOf($head, [byte]10, $end1 + 1, $n - $end1 - 1) } else { -1 }
      if ($end2 -gt 0 -and [Text.Encoding]::ASCII.GetString($head, 0, $end1) -eq 'SIGHTORA-SUP-1') {
        [void]$in.Seek($end2 + 1, 'Begin'); $out = [IO.File]::Create($setup)
        try { $in.CopyTo($out, 1048576) } finally { $out.Dispose() }
        $good = (Get-Item $setup).Length -eq $new.size -and (Get-FileHash $setup -Algorithm SHA256).Hash -eq $new.sha256
      }
    } finally { $in.Dispose() }
    if (-not $good) { Remove-Item $pack, $setup -Force -ErrorAction SilentlyContinue; Stop-Here 'noFile' }

    Say 'install'
    $logs = Join-Path $win 'Logs\SightoraEdge-setup.log'            # a folder only administrators write to
    $p = Start-Process $setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', ('/LOG="' + $logs + '"') -PassThru; $null = $p.Handle; $p.WaitForExit()
    $app = Join-Path $programs 'SightoraEdge\sightora-edge.exe'
    if ($p.ExitCode -ne 0 -or -not (Test-Path $app)) { Stop-Here 'noSetup' $p.ExitCode $logs }
    # the code goes to the program in a file, never on a command line that other programs can read
    $file = Join-Path $work ([Guid]::NewGuid().ToString('N')); [IO.File]::WriteAllText($file, $code)
    try { $p = Start-Process $app -ArgumentList '--windows-install', '--key-file', ('"' + $file + '"') -WindowStyle Hidden -PassThru; $null = $p.Handle; $p.WaitForExit() } finally { Remove-Item $file -Force -ErrorAction SilentlyContinue }
    if (0, 4 -notcontains $p.ExitCode) { Stop-Here 'noSetup' $p.ExitCode (Join-Path $data 'SightoraEdge\edge.log') }
    foreach ($what in 'standby-timeout-ac', 'hibernate-timeout-ac') { try { & (Join-Path $win 'System32\powercfg.exe') /change $what 0 | Out-Null } catch {} }

    Say 'connect'
    $at = $null; $till = (Get-Date).AddMinutes(4)
    while ((Get-Date) -lt $till) {
      try { $at = Invoke-RestMethod 'http://127.0.0.1:8765/status.json' -TimeoutSec 5 } catch { $at = $null }
      if ($at -and ($at.phase -eq 'connected' -or $at.phase -match '^code_(used|expired|unknown)$')) { break }
      Start-Sleep -Seconds 2
    }
    if ($at -and $at.phase -eq 'connected') { Write-Host ''; Say 'done' ((@($at.site.company, $at.site.name) | Where-Object { $_ }) -join ', ') '' 'Green'; Say 'keep'; Write-Host ''
      try { Start-Process 'http://localhost:8765' } catch {} }      # the program's own page: the cameras and their passwords
    elseif ($at -and $at.phase -match '^code_(used|expired|unknown)$') { Stop-Here 'used' }
    else { Stop-Here 'slow' }
  } catch {
    if ($_.Exception.Message -ne 'sightora-stop') { Write-Host ''; Write-Host ('  ' + $_.Exception.Message) -ForegroundColor Yellow }
  } finally {
    if ($work -and (Test-Path $work)) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }      # also after a stop: 300 MB stay nowhere
    Remove-Item Env:SIGHTORA_CODE -ErrorAction SilentlyContinue
  }
}
