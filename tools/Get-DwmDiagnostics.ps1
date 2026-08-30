[CmdletBinding()]
param(
    [string]$OutputPath,
    [switch]$AsJson
)

$ErrorActionPreference = 'Stop'
$collectionWarnings = New-Object 'System.Collections.Generic.List[string]'

function Get-SafeProcessMetric {
    param([Parameter(Mandatory)]$Process)

    $startTime = $null
    $age = $null
    try {
        $startTime = $Process.StartTime
        $age = [math]::Round(((Get-Date) - $startTime).TotalHours, 2)
    }
    catch {
        $startTime = $null
        $age = $null
    }

    $threadCount = $null
    try { $threadCount = $Process.Threads.Count } catch {}

    $handleCount = $null
    try { $handleCount = $Process.HandleCount } catch {}

    return [pscustomobject]@{
        Name = $Process.ProcessName
        Pid = $Process.Id
        SessionId = $Process.SessionId
        StartTime = if ($null -ne $startTime) { $startTime.ToString('o') } else { $null }
        AgeHours = $age
        PrivateMB = [math]::Round($Process.PrivateMemorySize64 / 1MB, 1)
        WorkingSetMB = [math]::Round($Process.WorkingSet64 / 1MB, 1)
        Handles = $handleCount
        Threads = $threadCount
    }
}

function Get-MatchingApplicationProcesses {
    param([Parameter(Mandatory)][int]$SessionId)

    $namePattern = '(?i)(chatgpt|codex|claude)'
    $results = New-Object 'System.Collections.Generic.List[object]'

    foreach ($process in @(Get-Process -ErrorAction SilentlyContinue |
        Where-Object { $_.SessionId -eq $SessionId -and $_.ProcessName -match $namePattern })) {
        try {
            $results.Add((Get-SafeProcessMetric -Process $process))
        }
        catch {
            # A process can exit between enumeration and measurement.
        }
    }

    return @($results.ToArray() | Sort-Object Name,Pid)
}

$currentSessionId = [Diagnostics.Process]::GetCurrentProcess().SessionId

$windowsInfo = $null
try {
    $operatingSystem = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $windowsInfo = [pscustomobject]@{
        Caption = $operatingSystem.Caption
        Version = $operatingSystem.Version
        BuildNumber = $operatingSystem.BuildNumber
        Architecture = $operatingSystem.OSArchitecture
        LastBootUpTime = $operatingSystem.LastBootUpTime.ToString('o')
        Source = 'Win32_OperatingSystem'
    }
}
catch {
    $collectionWarnings.Add("Win32_OperatingSystem unavailable: $($_.Exception.Message)")
    try {
        $currentVersion = Get-ItemProperty -LiteralPath `
            'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $build = [string]$currentVersion.CurrentBuildNumber
        if ($null -ne $currentVersion.UBR) {
            $build = '{0}.{1}' -f $build,$currentVersion.UBR
        }
        $caption = [string]$currentVersion.ProductName
        if ([int]$currentVersion.CurrentBuildNumber -ge 22000 -and $caption -match 'Windows 10') {
            $caption = $caption -replace 'Windows 10','Windows 11'
        }
        if (-not [string]::IsNullOrWhiteSpace([string]$currentVersion.DisplayVersion)) {
            $caption = '{0} {1}' -f $caption,$currentVersion.DisplayVersion
        }
        $windowsInfo = [pscustomobject]@{
            Caption = $caption
            Version = [Environment]::OSVersion.Version.ToString()
            BuildNumber = $build
            Architecture = if ([Environment]::Is64BitOperatingSystem) { '64-bit' } else { '32-bit' }
            LastBootUpTime = $null
            Source = 'Windows registry fallback'
        }
    }
    catch {
        $collectionWarnings.Add("Windows registry fallback unavailable: $($_.Exception.Message)")
        $windowsInfo = [pscustomobject]@{
            Caption = 'Windows'
            Version = [Environment]::OSVersion.Version.ToString()
            BuildNumber = [Environment]::OSVersion.Version.Build.ToString()
            Architecture = if ([Environment]::Is64BitOperatingSystem) { '64-bit' } else { '32-bit' }
            LastBootUpTime = $null
            Source = '.NET environment fallback'
        }
    }
}

$videoControllers = @()
try {
    $videoControllers = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop |
        Select-Object Name,DriverVersion,DriverDate,VideoModeDescription,CurrentRefreshRate)
}
catch {
    $collectionWarnings.Add("Win32_VideoController unavailable: $($_.Exception.Message)")
    try {
        $videoControllers = @(Get-PnpDevice -Class Display -PresentOnly -ErrorAction Stop |
            Select-Object Name,
                @{ Name = 'DriverVersion'; Expression = { 'Unavailable without CIM' } },
                @{ Name = 'DriverDate'; Expression = { $null } },
                @{ Name = 'VideoModeDescription'; Expression = { $null } },
                @{ Name = 'CurrentRefreshRate'; Expression = { $null } })
    }
    catch {
        $collectionWarnings.Add("PnP display fallback unavailable: $($_.Exception.Message)")
    }
}

$sessionDwm = @(Get-Process -Name 'dwm' -ErrorAction SilentlyContinue |
    Where-Object { $_.SessionId -eq $currentSessionId })

$dwmMetrics = @()
foreach ($process in $sessionDwm) {
    try { $dwmMetrics += Get-SafeProcessMetric -Process $process } catch {}
}

$applicationMetrics = @(Get-MatchingApplicationProcesses -SessionId $currentSessionId)
$applicationSummary = @($applicationMetrics |
    Group-Object Name |
    ForEach-Object {
        [pscustomobject]@{
            Name = $_.Name
            Processes = $_.Count
            PrivateMB = [math]::Round(($_.Group | Measure-Object PrivateMB -Sum).Sum, 1)
            WorkingSetMB = [math]::Round(($_.Group | Measure-Object WorkingSetMB -Sum).Sum, 1)
            Handles = [int](($_.Group | Where-Object { $null -ne $_.Handles } |
                Measure-Object Handles -Sum).Sum)
        }
    } |
    Sort-Object Name)

$report = [pscustomobject]@{
    CapturedAt = (Get-Date).ToString('o')
    ReadOnly = $true
    CurrentSessionId = $currentSessionId
    Windows = $windowsInfo
    VideoControllers = $videoControllers
    Dwm = $dwmMetrics
    MatchingApplications = $applicationMetrics
    ApplicationSummary = $applicationSummary
    CollectionWarnings = @($collectionWarnings.ToArray())
    Notes = @(
        'Process command lines, user name, computer name, open files, and document contents are not collected.',
        'A high DWM value alone does not prove a leak; compare the same session before and after symptoms/reset.',
        'Applications are matched only when their process name contains ChatGPT, Codex, or Claude.'
    )
}

if ($AsJson) {
    $rendered = $report | ConvertTo-Json -Depth 8
}
else {
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add('DWM / CHATGPT-CODEX DIAGNOSTICS (READ-ONLY)')
    $lines.Add(('Captured: {0}' -f $report.CapturedAt))
    $lines.Add(('Session: {0}' -f $report.CurrentSessionId))
    $lines.Add(('Windows: {0} | Version {1} | Build {2} | {3}' -f
        $report.Windows.Caption,$report.Windows.Version,$report.Windows.BuildNumber,$report.Windows.Architecture))
    $lines.Add(('Windows data source: {0}' -f $report.Windows.Source))
    $lines.Add(('Last boot: {0}' -f $(if ($report.Windows.LastBootUpTime) {
        $report.Windows.LastBootUpTime
    } else {
        'Unavailable'
    })))
    $lines.Add('')
    $lines.Add('VIDEO CONTROLLERS')
    if ($report.VideoControllers.Count -eq 0) {
        $lines.Add('  No video-controller data returned.')
    }
    else {
        foreach ($gpu in $report.VideoControllers) {
            $lines.Add(('  {0} | Driver {1} | Driver date {2} | Mode {3} | Refresh {4}' -f
                $gpu.Name,$gpu.DriverVersion,$gpu.DriverDate,$gpu.VideoModeDescription,$gpu.CurrentRefreshRate))
        }
    }

    $lines.Add('')
    $lines.Add('DWM IN CURRENT SESSION')
    if ($report.Dwm.Count -eq 0) {
        $lines.Add('  No DWM process found in the current session.')
    }
    else {
        foreach ($item in $report.Dwm) {
            $ageLabel = if ($null -eq $item.AgeHours) { 'Unavailable' } else { "$($item.AgeHours) h" }
            $lines.Add(('  PID {0} | Private {1} MB | Working set {2} MB | Handles {3} | Threads {4} | Age {5}' -f
                $item.Pid,$item.PrivateMB,$item.WorkingSetMB,$item.Handles,$item.Threads,$ageLabel))
        }
    }

    $lines.Add('')
    $lines.Add('MATCHING APPLICATION PROCESSES')
    if ($report.MatchingApplications.Count -eq 0) {
        $lines.Add('  No current-session process name matched ChatGPT, Codex, or Claude.')
    }
    else {
        foreach ($item in $report.MatchingApplications) {
            $ageLabel = if ($null -eq $item.AgeHours) { 'Unavailable' } else { "$($item.AgeHours) h" }
            $lines.Add(('  {0} | PID {1} | Private {2} MB | Working set {3} MB | Handles {4} | Threads {5} | Age {6}' -f
                $item.Name,$item.Pid,$item.PrivateMB,$item.WorkingSetMB,$item.Handles,$item.Threads,$ageLabel))
        }
    }

    $lines.Add('')
    $lines.Add('APPLICATION SUMMARY')
    if ($report.ApplicationSummary.Count -eq 0) {
        $lines.Add('  No matching application processes to summarize.')
    }
    else {
        foreach ($item in $report.ApplicationSummary) {
            $lines.Add(('  {0} | Processes {1} | Private total {2} MB | Working set total {3} MB | Handles total {4}' -f
                $item.Name,$item.Processes,$item.PrivateMB,$item.WorkingSetMB,$item.Handles))
        }
    }

    $lines.Add('')
    if ($report.CollectionWarnings.Count -gt 0) {
        $lines.Add('COLLECTION WARNINGS')
        foreach ($warning in $report.CollectionWarnings) { $lines.Add(('  {0}' -f $warning)) }
        $lines.Add('')
    }

    foreach ($note in $report.Notes) { $lines.Add(('NOTE: {0}' -f $note)) }
    $rendered = $lines -join [Environment]::NewLine
}

$rendered | Write-Output

if (-not [string]::IsNullOrWhiteSpace($OutputPath)) {
    $resolvedParent = Split-Path -Parent $OutputPath
    if ([string]::IsNullOrWhiteSpace($resolvedParent)) {
        $resolvedParent = (Get-Location).Path
        $OutputPath = Join-Path $resolvedParent $OutputPath
    }
    if (-not (Test-Path -LiteralPath $resolvedParent -PathType Container)) {
        throw "Output directory does not exist: $resolvedParent"
    }
    Set-Content -LiteralPath $OutputPath -Value $rendered -Encoding UTF8
    Write-Host "Report saved to: $OutputPath" -ForegroundColor Green
}
