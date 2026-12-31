# Installs Oolha on Windows, for this person only and without an administrator:
#
#   irm https://iknevo.github.io/oolha-downloads/install.ps1 | iex
#
# Running it again updates Oolha. Remove it from Settings > Apps, like any
# other app. Settings, history and models are never touched.

function Install-Oolha {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  $downloads = if ($env:OOLHA_DOWNLOADS) { $env:OOLHA_DOWNLOADS } else { 'https://github.com/iknevo/oolha-downloads/releases/latest/download' }
  $file = 'Oolha-windows-x64.zip'
  $folder = Join-Path $env:LOCALAPPDATA 'Programs\Oolha'
  $program = Join-Path $folder 'Oolha.exe'

  $arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
  if ($arch -ne 'AMD64') { throw 'Oolha needs a 64-bit Intel or AMD PC.' }

  $work = Join-Path ([IO.Path]::GetTempPath()) ('oolha-install-' + [Guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory $work | Out-Null
  try {
    Write-Host 'Downloading Oolha...'
    $zip = Join-Path $work $file
    $sums = Join-Path $work 'SHA256SUMS'
    Invoke-WebRequest -UseBasicParsing "$downloads/$file" -OutFile $zip
    Invoke-WebRequest -UseBasicParsing "$downloads/SHA256SUMS" -OutFile $sums
    $expected = Get-Content $sums | ForEach-Object {
      $hash, $name = $_ -split '\s+', 2
      # Some tools mark a binary file with a star before its name.
      if ($name -and $name.TrimStart('*') -eq $file) { $hash }
    }
    if (-not $expected -or (Get-FileHash $zip -Algorithm SHA256).Hash -ne $expected) {
      throw 'The download is damaged or is not the published file. Try again.'
    }
    $new = Join-Path $work 'new'
    Expand-Archive $zip $new
    if (-not (Test-Path (Join-Path $new 'Oolha.exe'))) { throw 'The downloaded file is not what was expected.' }

    # Quitting while the speech model loads can take 20 seconds.
    # Only the copy being replaced; one running from elsewhere is left alone.
    if (Get-Process | Where-Object { $_.Path -eq $program }) {
      Write-Host 'Closing the running Oolha...'
      Start-Process $program 'quit' -Wait -WindowStyle Hidden
      for ($i = 0; $i -lt 40 -and (Get-Process | Where-Object { $_.Path -eq $program }); $i++) { Start-Sleep 1 }
      if (Get-Process | Where-Object { $_.Path -eq $program }) {
        throw 'Oolha is still open. Quit it from the tray, then try again.'
      }
    }

    New-Item -ItemType Directory -Force $folder | Out-Null
    Copy-Item (Join-Path $new '*') $folder -Recurse -Force
    # What an update made in the app may have left beside it.
    Get-ChildItem (Split-Path $folder) -Directory -Force -Filter '.Oolha-update-*' | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

    $shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Oolha.lnk'
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
    $link.TargetPath = $program
    $link.WorkingDirectory = $folder
    $link.Save()

    # What Settings > Apps runs to remove it: only the files installed here.
    $remove = Join-Path $folder 'uninstall.ps1'
    @'
$folder = Split-Path -Parent $MyInvocation.MyCommand.Path
$program = Join-Path $folder 'Oolha.exe'
if (Get-Process | Where-Object { $_.Path -eq $program }) {
  Start-Process $program 'quit' -Wait -WindowStyle Hidden
  for ($i = 0; $i -lt 40 -and (Get-Process | Where-Object { $_.Path -eq $program }); $i++) { Start-Sleep 1 }
  if (Get-Process | Where-Object { $_.Path -eq $program }) {
    Write-Host 'Quit Oolha from the tray, then try again.'
    Start-Sleep 5
    exit 1
  }
}
Remove-Item (Join-Path ([Environment]::GetFolderPath('Programs')) 'Oolha.lnk') -ErrorAction SilentlyContinue
Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' 'Oolha' -ErrorAction SilentlyContinue
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Oolha' -Recurse -ErrorAction SilentlyContinue
foreach ($name in 'Oolha.exe', 'LICENSE', 'THIRD_PARTY_NOTICES.md', 'uninstall.ps1') {
  Remove-Item (Join-Path $folder $name) -Force -ErrorAction SilentlyContinue
}
Get-ChildItem (Split-Path $folder) -Directory -Force -Filter '.Oolha-update-*' | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Set-Location ([IO.Path]::GetTempPath())
if (-not (Get-ChildItem $folder)) { Remove-Item $folder }
'@ | Set-Content $remove -Encoding UTF8

    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Oolha'
    New-Item $key -Force | Out-Null
    $size = [int]((Get-ChildItem $folder -Recurse | Measure-Object Length -Sum).Sum / 1KB)
    Set-ItemProperty $key DisplayName 'Oolha'
    Set-ItemProperty $key DisplayIcon $program
    Set-ItemProperty $key InstallLocation $folder
    Set-ItemProperty $key UninstallString "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$remove`""
    Set-ItemProperty $key EstimatedSize $size -Type DWord
    Set-ItemProperty $key NoModify 1 -Type DWord
    Set-ItemProperty $key NoRepair 1 -Type DWord

    Write-Host "Oolha is installed in $folder. You can also open it from the Start menu."
    if (-not $env:OOLHA_NO_OPEN) { Start-Process $program }
  } finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
  }
}

Install-Oolha
