# Clean-launch helper for Silver Palace (白銀之城 防殭屍啟動腳本)
# Kills deadlocked zombie instances (0 CPU + no window / not responding)
# without touching a live running game, waits for file locks to release,
# then starts the official Launcher.exe.
# MIT License - RoiPalahonpo (palahonpo.com)

param(
    [string]$LauncherPath = ''
)

$ErrorActionPreference = 'SilentlyContinue'

function Resolve-SilverPalaceLauncher {
    param([string]$PreferredPath)

    if ($PreferredPath -and (Test-Path -LiteralPath $PreferredPath)) {
        return $PreferredPath
    }

    $candidates = New-Object System.Collections.Generic.List[string]
    [void]$candidates.Add('C:\Program Files\SilverPalaceLauncherGlobal\Launcher.exe')
    [void]$candidates.Add('C:\Program Files (x86)\SilverPalaceLauncherGlobal\Launcher.exe')

    $drives = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Root -match '^[A-Z]:\\$' }
    foreach ($d in $drives) {
        $r = $d.Root
        [void]$candidates.Add("${r}Program Files\SilverPalaceLauncherGlobal\Launcher.exe")
        [void]$candidates.Add("${r}SilverPalaceLauncherGlobal\Launcher.exe")
        [void]$candidates.Add("${r}Games\SilverPalaceLauncherGlobal\Launcher.exe")
        [void]$candidates.Add("${r}Game\SilverPalaceLauncherGlobal\Launcher.exe")
    }

    foreach ($path in $candidates) {
        if (Test-Path -LiteralPath $path) {
            return $path
        }
    }

    # Fallback: check Windows Uninstall registry entries
    $regPaths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    foreach ($rp in $regPaths) {
        $items = Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -match 'Silver\s*Palace|白銀之城' }
        foreach ($item in $items) {
            if ($item.InstallLocation) {
                $p = Join-Path $item.InstallLocation 'Launcher.exe'
                if (Test-Path -LiteralPath $p) { return $p }
            }
            if ($item.DisplayIcon) {
                $iconExe = ($item.DisplayIcon -split ',')[0].Trim('"')
                if ($iconExe -match 'Launcher\.exe$' -and (Test-Path -LiteralPath $iconExe)) {
                    return $iconExe
                }
            }
        }
    }

    return $null
}

# Self-elevate only if invoked without Administrator privileges (avoids double UAC).
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', $PSCommandPath)
    if ($LauncherPath) {
        $argList += @('-LauncherPath', $LauncherPath)
    }
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -ArgumentList $argList
    exit 0
}

$launcher = Resolve-SilverPalaceLauncher -PreferredPath $LauncherPath
$workDir  = if ($launcher) { Split-Path -Parent $launcher } else { '' }

$killed = New-Object System.Collections.Generic.List[int]
$liveShippingIds = New-Object System.Collections.Generic.HashSet[int]

$shipping = @(Get-Process -Name 'SilverPalaceClient-Win64-Shipping' -ErrorAction SilentlyContinue)
if ($shipping.Count -gt 0) {
    $cpuBefore = @{}
    foreach ($p in $shipping) {
        try { $cpuBefore[$p.Id] = $p.TotalProcessorTime.TotalMilliseconds } catch {}
    }
    Start-Sleep -Milliseconds 1000
    foreach ($p in $shipping) {
        $cur = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
        if (-not $cur) { continue }
        $dCpu = 0.0
        try {
            if ($cpuBefore.ContainsKey($cur.Id)) {
                $dCpu = $cur.TotalProcessorTime.TotalMilliseconds - $cpuBefore[$cur.Id]
            } else {
                $dCpu = 9999.0
            }
        } catch { $dCpu = 9999.0 }

        $hasWindow = ($cur.MainWindowHandle -ne [IntPtr]::Zero)
        if ($dCpu -lt 5.0 -and (-not $hasWindow -or -not $cur.Responding)) {
            Stop-Process -Id $cur.Id -Force -ErrorAction SilentlyContinue
            [void]$killed.Add($cur.Id)
        } else {
            [void]$liveShippingIds.Add($cur.Id)
        }
    }
}

# Remove orphaned wrapper shells (SilverPalaceClient.exe) not owning any live Shipping process.
if (Get-Process -Name 'SilverPalaceClient' -ErrorAction SilentlyContinue) {
    $liveWrapperIds = New-Object System.Collections.Generic.HashSet[int]
    if ($liveShippingIds.Count -gt 0) {
        Get-CimInstance Win32_Process -Filter "Name='SilverPalaceClient-Win64-Shipping.exe'" -ErrorAction SilentlyContinue |
            ForEach-Object {
                if ($liveShippingIds.Contains([int]$_.ProcessId)) {
                    [void]$liveWrapperIds.Add([int]$_.ParentProcessId)
                }
            }
    }
    Get-CimInstance Win32_Process -Filter "Name='SilverPalaceClient.exe'" -ErrorAction SilentlyContinue |
        ForEach-Object {
            $pidInt = [int]$_.ProcessId
            if (-not $liveWrapperIds.Contains($pidInt)) {
                Stop-Process -Id $pidInt -Force -ErrorAction SilentlyContinue
                [void]$killed.Add($pidInt)
            }
        }
}

# Remove orphaned monitor helpers whose parent launcher is gone.
if (Get-Process -Name 'SilverPalaceMonitorGlobal' -ErrorAction SilentlyContinue) {
    $liveLauncherIds = New-Object System.Collections.Generic.HashSet[int]
    Get-Process -Name 'SilverPalaceLauncherGlobal','Launcher' -ErrorAction SilentlyContinue |
        ForEach-Object { [void]$liveLauncherIds.Add([int]$_.Id) }

    Get-CimInstance Win32_Process -Filter "Name='SilverPalaceMonitorGlobal.exe'" -ErrorAction SilentlyContinue |
        ForEach-Object {
            $pidInt = [int]$_.ProcessId
            if (-not $liveLauncherIds.Contains([int]$_.ParentProcessId)) {
                Stop-Process -Id $pidInt -Force -ErrorAction SilentlyContinue
                [void]$killed.Add($pidInt)
            }
        }
}

# Wait briefly for terminated processes to exit so webcache locks are freed.
if ($killed.Count -gt 0) {
    $deadline = [DateTime]::UtcNow.AddSeconds(5)
    while ([DateTime]::UtcNow -lt $deadline) {
        $stillAlive = @(foreach ($k in $killed) { Get-Process -Id $k -ErrorAction SilentlyContinue })
        if ($stillAlive.Count -eq 0) { break }
        Start-Sleep -Milliseconds 200
    }
}

# Launch official launcher only when no live game instance is already running.
if ($launcher -and (Test-Path -LiteralPath $launcher) -and ($liveShippingIds.Count -eq 0)) {
    Start-Process -FilePath $launcher -ArgumentList '--from-shortcut' -WorkingDirectory $workDir
}
