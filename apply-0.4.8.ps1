$ErrorActionPreference = 'Continue'
$NewVersion = '0.4.8'
$OldVersion = '0.4.6'
$NewSetup = 'C:\ProgramData\SightoraEdge\update\SightoraEdge-Setup-0.4.8.exe'
$OldSetup = 'C:\ProgramData\SightoraEdge\update\installed-setup.exe'
$ResultFile = 'C:\ProgramData\SightoraEdge\update\result.json'
$StatusUrl = 'http://127.0.0.1:8765/status.json'
$TaskName = 'Sightora Edge Update'
$SetupArgs = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-')

function Write-Result([string]$State, [string]$Reason) {
  $o = [ordered]@{ state = $State; from = $OldVersion; to = $NewVersion; at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'); reason = $Reason; reported = $false }
  $tmp = $ResultFile + '.tmp'
  Set-Content -LiteralPath $tmp -Value ($o | ConvertTo-Json -Compress) -Encoding ASCII
  Move-Item -LiteralPath $tmp -Destination $ResultFile -Force
}

function Wait-Version([string]$Version) {
  $end = (Get-Date).AddSeconds(180)
  while ((Get-Date) -lt $end) {
    try {
      $s = Invoke-RestMethod -Uri $StatusUrl -UseBasicParsing -TimeoutSec 5
      if ($s.version -eq $Version) { return $true }
    } catch { }
    Start-Sleep -Seconds 3
  }
  return $false
}

function Run-Setup([string]$Path) {
  try {
    $p = Start-Process -FilePath $Path -ArgumentList $SetupArgs -Wait -PassThru
    return $p.ExitCode
  } catch { return -1 }
}

try {
  Write-Result 'installing' ''
  $code = Run-Setup $NewSetup
  if ($code -eq 0 -and (Wait-Version $NewVersion)) {
    Copy-Item -LiteralPath $NewSetup -Destination $OldSetup -Force
    Write-Result 'ok' ''
  } else {
    if ($code -ne 0) { $reason = "The new setup stopped with code $code" } else { $reason = 'The new version did not answer within 3 minutes' }
    if ($code -ne 0 -and (Wait-Version $OldVersion)) {
      # a setup that breaks off puts the old version back by itself
      Write-Result 'rolled-back' ($reason + '. The old version was put back.')
    } elseif (Test-Path -LiteralPath $OldSetup) {
      $null = Run-Setup $OldSetup
      if (Wait-Version $OldVersion) { Write-Result 'rolled-back' ($reason + '. The old version was put back.') }
      else { Write-Result 'failed' ($reason + '. The old version did not start either.') }
    } else {
      Write-Result 'failed' ($reason + '. There was no earlier setup to go back to.')
    }
  }
} finally {
  schtasks.exe /Delete /TN $TaskName /F | Out-Null
}
