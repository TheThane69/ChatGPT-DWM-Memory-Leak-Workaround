[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'
$exitCode = 0
$transcriptStarted = $false
$mutex = $null
$mutexAcquired = $false
$before = $null
$afterInitial = $null
$final = $null
$mutationStarted = $false
$warnings = New-Object 'System.Collections.Generic.List[string]'
$stepResults = New-Object 'System.Collections.Generic.List[object]'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Pause-IfNeeded {
    if (-not $NoPause) {
        [void](Read-Host 'Premi INVIO per chiudere')
    }
}

if (-not (Test-IsAdministrator) -and -not $DryRun) {
    $arguments = @(
        '-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', ('"{0}"' -f $PSCommandPath)
    )
    if ($NoPause) { $arguments += '-NoPause' }

    try {
        Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList $arguments -Verb RunAs
    }
    catch {
        Write-Host "Elevazione annullata: $($_.Exception.Message)" -ForegroundColor Red
        Pause-IfNeeded
    }
    exit
}

$desktopPath = [Environment]::GetFolderPath('Desktop')
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath = Join-Path $desktopPath "DWM-Protected-Reset-$stamp.log"
$snapshotPath = Join-Path $desktopPath "DWM-Protected-Reset-$stamp.json"

try {
    Start-Transcript -LiteralPath $logPath -Force | Out-Null
    $transcriptStarted = $true

    Write-Host ''
    Write-Host 'DWM PROTECTED SESSION RESET v2' -ForegroundColor Cyan
    Write-Host 'Ricrea DWM e rilancia Display Policy, Display Enhancement e Calibration Loader.'
    Write-Host 'Non modifica registro o associazione dei profili colore e non chiama SetDeviceGammaRamp.'
    Write-Host 'Calibration Loader puo ricaricare la calibrazione ICC gia configurata in Windows.'
    Write-Host ''

    if (-not ('DwmProtectedDisplayProbeV2' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class DwmProtectedDisplayProbeV2
{
    [StructLayout(LayoutKind.Sequential)]
    public struct LUID { public UInt32 LowPart; public Int32 HighPart; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RATIONAL { public UInt32 Numerator; public UInt32 Denominator; }

    [StructLayout(LayoutKind.Sequential)]
    public struct PATH_SOURCE_INFO {
        public LUID adapterId; public UInt32 id; public UInt32 modeInfoIdx; public UInt32 statusFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct PATH_TARGET_INFO {
        public LUID adapterId;
        public UInt32 id;
        public UInt32 modeInfoIdx;
        public Int32 outputTechnology;
        public Int32 rotation;
        public Int32 scaling;
        public RATIONAL refreshRate;
        public Int32 scanLineOrdering;
        [MarshalAs(UnmanagedType.Bool)] public bool targetAvailable;
        public UInt32 statusFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct PATH_INFO {
        public PATH_SOURCE_INFO sourceInfo; public PATH_TARGET_INFO targetInfo; public UInt32 flags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINTL { public Int32 x; public Int32 y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct SOURCE_MODE {
        public UInt32 width; public UInt32 height; public Int32 pixelFormat; public POINTL position;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct TWO_D_REGION { public UInt32 cx; public UInt32 cy; }

    [StructLayout(LayoutKind.Sequential)]
    public struct VIDEO_SIGNAL_INFO {
        public UInt64 pixelRate;
        public RATIONAL hSyncFreq;
        public RATIONAL vSyncFreq;
        public TWO_D_REGION activeSize;
        public TWO_D_REGION totalSize;
        public UInt32 videoStandard;
        public Int32 scanLineOrdering;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct TARGET_MODE { public VIDEO_SIGNAL_INFO targetVideoSignalInfo; }

    [StructLayout(LayoutKind.Explicit, Size = 48)]
    public struct MODE_UNION {
        [FieldOffset(0)] public TARGET_MODE targetMode;
        [FieldOffset(0)] public SOURCE_MODE sourceMode;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MODE_INFO {
        public Int32 infoType; public UInt32 id; public LUID adapterId; public MODE_UNION modeInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct DEVICE_HEADER {
        public UInt32 type; public UInt32 size; public LUID adapterId; public UInt32 id;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct ADVANCED_COLOR_INFO {
        public DEVICE_HEADER header;
        public UInt32 value;
        public UInt32 colorEncoding;
        public UInt32 bitsPerColorChannel;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct SDR_WHITE_LEVEL { public DEVICE_HEADER header; public UInt32 SDRWhiteLevel; }

    [StructLayout(LayoutKind.Sequential)]
    public struct SET_ADVANCED_COLOR_STATE { public DEVICE_HEADER header; public UInt32 value; }

    public sealed class Result {
        public String AdapterLuid { get; set; }
        public UInt32 AdapterLow { get; set; }
        public Int32 AdapterHigh { get; set; }
        public UInt32 SourceId { get; set; }
        public UInt32 TargetId { get; set; }
        public UInt32 SourceWidth { get; set; }
        public UInt32 SourceHeight { get; set; }
        public Double RefreshHz { get; set; }
        public Boolean AdvancedColorQuerySucceeded { get; set; }
        public Boolean AdvancedColorSupported { get; set; }
        public Boolean AdvancedColorEnabled { get; set; }
        public Boolean WideColorEnforced { get; set; }
        public Boolean AdvancedColorForceDisabled { get; set; }
        public UInt32 BitsPerColorChannel { get; set; }
        public UInt32 ColorEncoding { get; set; }
        public Boolean SdrWhiteQuerySucceeded { get; set; }
        public UInt32 SDRWhiteLevelRaw { get; set; }
        public Double SDRWhiteLevelNits { get; set; }
    }

    public sealed class ColorProfileResult {
        public Int32 Scope { get; set; }
        public Int32 SubType { get; set; }
        public Boolean Succeeded { get; set; }
        public Int32 HResult { get; set; }
        public String ProfileName { get; set; }
    }

    [DllImport("user32.dll")]
    static extern Int32 GetDisplayConfigBufferSizes(UInt32 flags, out UInt32 pathCount, out UInt32 modeCount);

    [DllImport("user32.dll")]
    static extern Int32 QueryDisplayConfig(
        UInt32 flags, ref UInt32 pathCount, [Out] PATH_INFO[] paths,
        ref UInt32 modeCount, [Out] MODE_INFO[] modes, IntPtr topologyId);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
    static extern Int32 GetAdvancedColorInfo(ref ADVANCED_COLOR_INFO info);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigGetDeviceInfo")]
    static extern Int32 GetSdrWhiteLevel(ref SDR_WHITE_LEVEL info);

    [DllImport("user32.dll", EntryPoint = "DisplayConfigSetDeviceInfo")]
    static extern Int32 SetAdvancedColorInfo(ref SET_ADVANCED_COLOR_STATE info);

    [DllImport("mscms.dll", CharSet = CharSet.Unicode, PreserveSig = true)]
    static extern Int32 ColorProfileGetDisplayDefault(
        Int32 scope, LUID targetAdapterID, UInt32 sourceID,
        Int32 profileType, Int32 profileSubType, out IntPtr profileName);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr LocalFree(IntPtr memory);

    [DllImport("kernel32.dll")]
    public static extern UInt32 WTSGetActiveConsoleSessionId();

    public static Result[] GetActive()
    {
        const UInt32 QDC_ONLY_ACTIVE_PATHS = 2;
        const UInt32 GET_ADVANCED_COLOR_INFO = 9;
        const UInt32 GET_SDR_WHITE_LEVEL = 11;
        const UInt32 INVALID_MODE_INDEX = 0xFFFFFFFF;

        UInt32 pathCount, modeCount;
        Int32 error = GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, out pathCount, out modeCount);
        if (error != 0) throw new Exception("GetDisplayConfigBufferSizes=" + error);

        PATH_INFO[] paths = new PATH_INFO[pathCount];
        MODE_INFO[] modes = new MODE_INFO[modeCount];
        error = QueryDisplayConfig(
            QDC_ONLY_ACTIVE_PATHS, ref pathCount, paths, ref modeCount, modes, IntPtr.Zero);
        if (error != 0) throw new Exception("QueryDisplayConfig=" + error);

        List<Result> results = new List<Result>();
        for (Int32 index = 0; index < pathCount; index++) {
            PATH_INFO path = paths[index];
            Result result = new Result {
                AdapterLuid = String.Format(
                    "0x{0:X8}_0x{1:X8}",
                    unchecked((UInt32)path.targetInfo.adapterId.HighPart),
                    path.targetInfo.adapterId.LowPart),
                AdapterLow = path.targetInfo.adapterId.LowPart,
                AdapterHigh = path.targetInfo.adapterId.HighPart,
                SourceId = path.sourceInfo.id,
                TargetId = path.targetInfo.id,
                RefreshHz = path.targetInfo.refreshRate.Denominator == 0
                    ? 0
                    : (Double)path.targetInfo.refreshRate.Numerator /
                      path.targetInfo.refreshRate.Denominator
            };

            UInt32 sourceModeIndex = path.sourceInfo.modeInfoIdx;
            if (sourceModeIndex != INVALID_MODE_INDEX && sourceModeIndex < modeCount) {
                MODE_INFO sourceMode = modes[sourceModeIndex];
                if (sourceMode.infoType == 1) {
                    result.SourceWidth = sourceMode.modeInfo.sourceMode.width;
                    result.SourceHeight = sourceMode.modeInfo.sourceMode.height;
                }
            }

            ADVANCED_COLOR_INFO color = new ADVANCED_COLOR_INFO();
            color.header.type = GET_ADVANCED_COLOR_INFO;
            color.header.size = (UInt32)Marshal.SizeOf(typeof(ADVANCED_COLOR_INFO));
            color.header.adapterId = path.targetInfo.adapterId;
            color.header.id = path.targetInfo.id;
            if (GetAdvancedColorInfo(ref color) == 0) {
                result.AdvancedColorQuerySucceeded = true;
                result.AdvancedColorSupported = (color.value & 1) != 0;
                result.AdvancedColorEnabled = (color.value & 2) != 0;
                result.WideColorEnforced = (color.value & 4) != 0;
                result.AdvancedColorForceDisabled = (color.value & 8) != 0;
                result.BitsPerColorChannel = color.bitsPerColorChannel;
                result.ColorEncoding = color.colorEncoding;
            }

            SDR_WHITE_LEVEL white = new SDR_WHITE_LEVEL();
            white.header.type = GET_SDR_WHITE_LEVEL;
            white.header.size = (UInt32)Marshal.SizeOf(typeof(SDR_WHITE_LEVEL));
            white.header.adapterId = path.targetInfo.adapterId;
            white.header.id = path.targetInfo.id;
            if (GetSdrWhiteLevel(ref white) == 0) {
                result.SdrWhiteQuerySucceeded = true;
                result.SDRWhiteLevelRaw = white.SDRWhiteLevel;
                result.SDRWhiteLevelNits = white.SDRWhiteLevel / 1000.0 * 80.0;
            }
            results.Add(result);
        }
        return results.ToArray();
    }

    public static Int32 SetAdvancedColor(Result result, Boolean enable)
    {
        const UInt32 SET_ADVANCED_COLOR_STATE_TYPE = 10;
        SET_ADVANCED_COLOR_STATE state = new SET_ADVANCED_COLOR_STATE();
        state.header.type = SET_ADVANCED_COLOR_STATE_TYPE;
        state.header.size = (UInt32)Marshal.SizeOf(typeof(SET_ADVANCED_COLOR_STATE));
        state.header.adapterId.LowPart = result.AdapterLow;
        state.header.adapterId.HighPart = result.AdapterHigh;
        state.header.id = result.TargetId;
        state.value = enable ? 1u : 0u;
        return SetAdvancedColorInfo(ref state);
    }

    public static ColorProfileResult GetDefaultColorProfile(
        Result result, Int32 scope, Int32 profileSubType)
    {
        const Int32 CPT_ICC = 0;
        IntPtr profileName = IntPtr.Zero;
        Int32 hr = ColorProfileGetDisplayDefault(
            scope,
            new LUID { LowPart = result.AdapterLow, HighPart = result.AdapterHigh },
            result.SourceId,
            CPT_ICC,
            profileSubType,
            out profileName);

        String name = null;
        try {
            if (hr == 0 && profileName != IntPtr.Zero) {
                name = Marshal.PtrToStringUni(profileName);
            }
        }
        finally {
            if (profileName != IntPtr.Zero) LocalFree(profileName);
        }

        return new ColorProfileResult {
            Scope = scope,
            SubType = profileSubType,
            Succeeded = hr == 0,
            HResult = hr,
            ProfileName = name
        };
    }
}
'@
    }

    function Get-OnlyActiveDisplay {
        $active = @([DwmProtectedDisplayProbeV2]::GetActive())
        if ($active.Count -ne 1) {
            throw "Fail-safe: rilevati $($active.Count) percorsi display attivi; ne serve esattamente uno."
        }
        $display = $active[0]
        if ($display.SourceWidth -le 0 -or $display.SourceHeight -le 0 -or $display.RefreshHz -le 0) {
            throw 'Fail-safe: risoluzione o refresh non leggibili tramite DisplayConfig.'
        }
        if (-not $display.AdvancedColorQuerySucceeded -or -not $display.AdvancedColorSupported) {
            throw 'Fail-safe: stato HDR/Advanced Color non leggibile o non supportato.'
        }
        if (-not $display.SdrWhiteQuerySucceeded) {
            throw 'Fail-safe: livello bianco SDR non leggibile.'
        }
        return $display
    }

    function Get-OnlyActiveBrightness {
        $items = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBrightness -ErrorAction Stop |
            Where-Object { $_.Active })
        if ($items.Count -ne 1) {
            throw "Fail-safe: rilevati $($items.Count) monitor attivi con luminosita WMI; ne serve uno."
        }
        return [pscustomobject]@{
            InstanceName = $items[0].InstanceName
            Value = [int]$items[0].CurrentBrightness
        }
    }

    function Get-DisplayColorProfiles {
        param($DisplayNative)

        $profiles = @()
        foreach ($scope in @(0, 1)) {
            foreach ($subType in @(7, 8)) {
                $profile = [DwmProtectedDisplayProbeV2]::GetDefaultColorProfile(
                    $DisplayNative, $scope, $subType)
                $profiles += [pscustomobject]@{
                    Scope = if ($scope -eq 0) { 'SystemWide' } else { 'CurrentUser' }
                    SubType = if ($subType -eq 7) { 'Standard' } else { 'Extended' }
                    Succeeded = $profile.Succeeded
                    HResult = $profile.HResult
                    ProfileName = $profile.ProfileName
                }
            }
        }
        return $profiles
    }

    function Get-ColorProfileFingerprint {
        param($Profiles)

        return (($Profiles | Sort-Object Scope,SubType | ForEach-Object {
            '{0}|{1}|{2}|{3}|{4}' -f $_.Scope,$_.SubType,$_.Succeeded,$_.HResult,$_.ProfileName
        }) -join ';')
    }

    function Set-InternalBrightness {
        param([int]$Value, [string]$InstanceName)

        $methods = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBrightnessMethods -ErrorAction Stop |
            Where-Object { $_.InstanceName -eq $InstanceName })
        if ($methods.Count -ne 1) {
            throw "Ripristino luminosita: istanza WMI non univoca ($($methods.Count))."
        }
        $arguments = @{ Timeout = [uint32]1; Brightness = [byte]$Value }
        $result = Invoke-CimMethod -InputObject $methods[0] -MethodName WmiSetBrightness -Arguments $arguments
        if ($result.ReturnValue -ne 0) {
            throw "Ripristino luminosita fallito, ReturnValue=$($result.ReturnValue)."
        }
    }

    function Test-BrightnessSetterPreflight {
        param($BrightnessState)

        $methods = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBrightnessMethods -ErrorAction Stop |
            Where-Object { $_.InstanceName -eq $BrightnessState.InstanceName })
        if ($methods.Count -ne 1) {
            throw "Fail-safe: setter luminosita non univoco per il monitor attivo ($($methods.Count))."
        }
        return [pscustomobject]@{
            InstanceName = $methods[0].InstanceName
            SetterAvailable = $true
        }
    }

    function Get-OnlySessionDwm {
        param([int]$SessionId)

        $items = @(Get-Process -Name dwm -ErrorAction SilentlyContinue |
            Where-Object { $_.SessionId -eq $SessionId })
        if ($items.Count -ne 1) {
            throw "Fail-safe: rilevati $($items.Count) DWM nella sessione $SessionId; ne serve uno."
        }
        return $items[0]
    }

    function Get-StrictDwmIdentity {
        param([int]$SessionId)

        $process = Get-OnlySessionDwm -SessionId $SessionId
        $processPath = $process.Path
        if ([string]::IsNullOrWhiteSpace($processPath)) {
            throw 'Fail-safe: percorso del processo DWM non leggibile.'
        }
        $expectedPath = [IO.Path]::GetFullPath((Join-Path $env:SystemRoot 'System32\dwm.exe'))
        $actualPath = [IO.Path]::GetFullPath($processPath)
        if (-not [string]::Equals($actualPath, $expectedPath, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Fail-safe: DWM ha un percorso inatteso: $actualPath"
        }
        return [pscustomobject]@{
            Process = $process
            Pid = $process.Id
            SessionId = $process.SessionId
            StartTimeUtc = $process.StartTime.ToUniversalTime().ToString('o')
            StartTimeTicks = $process.StartTime.ToUniversalTime().Ticks
            Path = $actualPath
        }
    }

    function Get-StateSnapshot {
        param([int]$SessionId)

        $display = Get-OnlyActiveDisplay
        $brightness = Get-OnlyActiveBrightness
        $colorProfiles = @(Get-DisplayColorProfiles -DisplayNative $display)
        $dwm = Get-OnlySessionDwm -SessionId $SessionId
        $dwmStartTimeUtc = $null
        try {
            if ($null -ne $dwm.StartTime) {
                $dwmStartTimeUtc = $dwm.StartTime.ToUniversalTime().ToString('o')
            }
        }
        catch {
            $dwmStartTimeUtc = $null
        }
        return [pscustomobject]@{
            Timestamp = (Get-Date).ToString('o')
            SessionId = $SessionId
            Dwm = [pscustomobject]@{
                Pid = $dwm.Id
                StartTimeUtc = $dwmStartTimeUtc
                Threads = $dwm.Threads.Count
                Handles = $dwm.HandleCount
                PrivateMB = [math]::Round($dwm.PrivateMemorySize64 / 1MB, 1)
            }
            Display = [pscustomobject]@{
                AdapterLuid = $display.AdapterLuid
                SourceId = $display.SourceId
                TargetId = $display.TargetId
                Width = [int]$display.SourceWidth
                Height = [int]$display.SourceHeight
                RefreshHz = [math]::Round($display.RefreshHz, 3)
                AdvancedColorEnabled = $display.AdvancedColorEnabled
                BitsPerColorChannel = $display.BitsPerColorChannel
                ColorEncoding = $display.ColorEncoding
                SDRWhiteLevelRaw = $display.SDRWhiteLevelRaw
                SDRWhiteLevelNits = [math]::Round($display.SDRWhiteLevelNits, 2)
            }
            DisplayNative = $display
            ColorProfiles = $colorProfiles
            Brightness = $brightness
        }
    }

    function Test-ServicePreflight {
        $results = @()
        foreach ($name in @('DispBrokerDesktopSvc', 'DisplayEnhancementService')) {
            $service = Get-Service -Name $name -ErrorAction Stop
            if ($service.Status -ne 'Running') {
                throw "Fail-safe: il servizio $name non e Running (stato $($service.Status))."
            }
            if (-not $service.CanStop) {
                throw "Fail-safe: il servizio $name non e arrestabile."
            }
            $results += [pscustomobject]@{
                Name = $service.Name
                Status = $service.Status.ToString()
                StartType = $service.StartType.ToString()
                CanStop = $service.CanStop
            }
        }
        return $results
    }

    function Get-CalibrationTaskState {
        $taskPath = '\Microsoft\Windows\WindowsColorSystem\'
        $taskName = 'Calibration Loader'
        $task = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
        if ($task.State.ToString() -eq 'Disabled') {
            throw 'Fail-safe: Calibration Loader e disabilitato.'
        }
        if ($task.State.ToString() -eq 'Running') {
            throw 'Fail-safe: Calibration Loader e gia in esecuzione.'
        }
        $info = Get-ScheduledTaskInfo -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
        return [pscustomobject]@{
            TaskPath = $taskPath
            TaskName = $taskName
            State = $task.State.ToString()
            LastRunTime = $info.LastRunTime.ToString('o')
            LastTaskResult = $info.LastTaskResult
        }
    }

    function Restart-DisplayService {
        param([string]$Name)

        $service = Get-Service -Name $Name -ErrorAction Stop
        if ($service.Status -ne 'Running' -or -not $service.CanStop) {
            throw "Il servizio $Name non e piu nello stato verificato dal preflight."
        }
        Restart-Service -Name $Name -Force -ErrorAction Stop
        $service = Get-Service -Name $Name -ErrorAction Stop
        $service.WaitForStatus('Running', [TimeSpan]::FromSeconds(15))
        Write-Host "${Name}: Running" -ForegroundColor Green
    }

    function Invoke-CalibrationLoader {
        $taskPath = '\Microsoft\Windows\WindowsColorSystem\'
        $taskName = 'Calibration Loader'
        $beforeInfo = Get-ScheduledTaskInfo -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
        $beforeRunTime = $beforeInfo.LastRunTime
        Start-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop

        $task = $null
        $info = $null
        for ($attempt = 0; $attempt -lt 40; $attempt++) {
            Start-Sleep -Milliseconds 250
            $task = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
            $info = Get-ScheduledTaskInfo -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop
            if ($task.State.ToString() -ne 'Running' -and $info.LastRunTime -gt $beforeRunTime) {
                break
            }
        }
        if ($task.State.ToString() -eq 'Running' -or $info.LastRunTime -le $beforeRunTime) {
            throw 'Calibration Loader non ha completato una nuova esecuzione entro 10 secondi.'
        }
        if ($info.LastTaskResult -ne 0) {
            throw "Calibration Loader ha restituito $($info.LastTaskResult)."
        }
        Write-Host 'Calibration Loader: completato con codice 0' -ForegroundColor Green
        return [pscustomobject]@{
            LastRunTime = $info.LastRunTime.ToString('o')
            LastTaskResult = $info.LastTaskResult
        }
    }

    function Test-SameDisplayTarget {
        param($First, $Second)
        return (
            $First.AdapterLuid -eq $Second.AdapterLuid -and
            $First.SourceId -eq $Second.SourceId -and
            $First.TargetId -eq $Second.TargetId
        )
    }

    function Restore-ProtectedState {
        param(
            $BeforeState,
            [bool]$CalibrationAlreadySucceeded,
            [System.Collections.Generic.List[string]]$WarningList
        )

        $hdrChanged = $false
        try {
            $currentDisplay = Get-OnlyActiveDisplay
            if ($currentDisplay.AdvancedColorEnabled -ne $BeforeState.Display.AdvancedColorEnabled) {
                if (-not (Test-SameDisplayTarget -First $BeforeState.DisplayNative -Second $currentDisplay)) {
                    throw 'Identita del target display cambiata: HDR non viene forzato sul target sbagliato.'
                }
                Write-Host "Ripristino HDR/Advanced Color a $($BeforeState.Display.AdvancedColorEnabled)..." -ForegroundColor Yellow
                $setResult = [DwmProtectedDisplayProbeV2]::SetAdvancedColor(
                    $currentDisplay, [bool]$BeforeState.Display.AdvancedColorEnabled)
                if ($setResult -ne 0) {
                    throw "DisplayConfigSetDeviceInfo=$setResult."
                }
                $hdrChanged = $true
                Start-Sleep -Seconds 5
            }
        }
        catch {
            $WarningList.Add("Ripristino HDR: $($_.Exception.Message)")
        }

        if ($hdrChanged -or -not $CalibrationAlreadySucceeded) {
            try {
                [void](Invoke-CalibrationLoader)
            }
            catch {
                $WarningList.Add("Ricaricamento calibrazione: $($_.Exception.Message)")
            }
        }

        try {
            $currentBrightness = Get-OnlyActiveBrightness
            if ($currentBrightness.InstanceName -ne $BeforeState.Brightness.InstanceName) {
                throw 'Istanza monitor cambiata: luminosita non viene applicata al monitor sbagliato.'
            }
            if ($currentBrightness.Value -ne $BeforeState.Brightness.Value) {
                Write-Host "Ripristino luminosita $($currentBrightness.Value) -> $($BeforeState.Brightness.Value)..." -ForegroundColor Yellow
                Set-InternalBrightness -Value $BeforeState.Brightness.Value -InstanceName $BeforeState.Brightness.InstanceName
                Start-Sleep -Seconds 2
            }
        }
        catch {
            $WarningList.Add("Ripristino luminosita: $($_.Exception.Message)")
        }
    }

    $sessionId = [System.Diagnostics.Process]::GetCurrentProcess().SessionId
    $consoleSessionId = [DwmProtectedDisplayProbeV2]::WTSGetActiveConsoleSessionId()
    if ($consoleSessionId -eq [uint32]::MaxValue -or $sessionId -ne [int]$consoleSessionId) {
        throw "Fail-safe: sessione corrente $sessionId, sessione console attiva $consoleSessionId. Esegui localmente, non via RDP/Fast User Switching."
    }

    $mutex = New-Object System.Threading.Mutex($false, "Local\DwmProtectedReset-$sessionId")
    try {
        $mutexAcquired = $mutex.WaitOne(0)
    }
    catch [System.Threading.AbandonedMutexException] {
        $mutexAcquired = $true
    }
    if (-not $mutexAcquired) {
        throw 'Fail-safe: un altro reset DWM protetto e gia in esecuzione.'
    }

    $before = Get-StateSnapshot -SessionId $sessionId
    $beforePublic = $before | Select-Object Timestamp,SessionId,Dwm,Display,ColorProfiles,Brightness
    $beforePublic | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $snapshotPath -Encoding UTF8

    Write-Host 'STATO PRIMA' -ForegroundColor Cyan
    $beforePublic | Format-List | Out-Host
    Write-Host "Snapshot: $snapshotPath"

    if ($DryRun) {
        Write-Host ''
        Write-Host 'DRY RUN: nessun processo o servizio e stato modificato.' -ForegroundColor Yellow
    }
    else {
        $servicePreflight = @(Test-ServicePreflight)
        $taskPreflight = Get-CalibrationTaskState
        $brightnessSetterPreflight = Test-BrightnessSetterPreflight -BrightnessState $before.Brightness
        $dwmPreflight = Get-StrictDwmIdentity -SessionId $sessionId

        if ($dwmPreflight.Pid -ne $before.Dwm.Pid -or
            $dwmPreflight.StartTimeUtc -ne $before.Dwm.StartTimeUtc) {
            throw 'Fail-safe: identita DWM cambiata dopo lo snapshot.'
        }

        $preflight = [pscustomobject]@{
            CurrentSessionId = $sessionId
            ActiveConsoleSessionId = $consoleSessionId
            Dwm = ($dwmPreflight | Select-Object Pid,SessionId,StartTimeUtc,Path)
            Services = $servicePreflight
            CalibrationTask = $taskPreflight
            BrightnessSetter = $brightnessSetterPreflight
        }

        [pscustomobject]@{ Before = $beforePublic; Preflight = $preflight } |
            ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $snapshotPath -Encoding UTF8

        $calibrationSucceeded = $false
        $mutationError = $null

        try {
            $dwmCheck = Get-StrictDwmIdentity -SessionId $sessionId
            if ($dwmCheck.Pid -ne $dwmPreflight.Pid -or
                $dwmCheck.StartTimeTicks -ne $dwmPreflight.StartTimeTicks -or
                $dwmCheck.SessionId -ne $dwmPreflight.SessionId -or
                -not [string]::Equals($dwmCheck.Path, $dwmPreflight.Path, [StringComparison]::OrdinalIgnoreCase)) {
                throw 'Fail-safe TOCTOU: DWM non coincide piu con quello validato.'
            }

            Write-Host ''
            Write-Host "Riciclo DWM PID $($dwmCheck.Pid), sessione $sessionId..." -ForegroundColor Yellow
            Stop-Process -Id $dwmCheck.Pid -Force -ErrorAction Stop
            $mutationStarted = $true

            $newDwm = $null
            for ($attempt = 0; $attempt -lt 80; $attempt++) {
                Start-Sleep -Milliseconds 250
                $candidate = @(Get-Process -Name dwm -ErrorAction SilentlyContinue |
                    Where-Object { $_.SessionId -eq $sessionId -and $_.Id -ne $dwmCheck.Pid })
                if ($candidate.Count -eq 1) {
                    $newDwm = $candidate[0]
                    break
                }
            }
            if ($null -eq $newDwm) {
                throw 'Il nuovo DWM non e comparso entro 20 secondi. Usa Ctrl+Alt+Canc o riavvia Windows.'
            }

            $newIdentity1 = Get-StrictDwmIdentity -SessionId $sessionId
            Start-Sleep -Seconds 1
            $newIdentity2 = Get-StrictDwmIdentity -SessionId $sessionId
            if ($newIdentity1.Pid -ne $newIdentity2.Pid -or
                $newIdentity1.StartTimeTicks -ne $newIdentity2.StartTimeTicks -or
                $newIdentity2.Pid -eq $dwmCheck.Pid) {
                throw 'Il nuovo DWM non e stabile dopo il respawn.'
            }
            $stepResults.Add([pscustomobject]@{
                Step = 'DWM respawn'; Success = $true; Detail = "PID $($newIdentity2.Pid)"
            })
            Write-Host "Nuovo DWM PID $($newIdentity2.Pid), stabile." -ForegroundColor Green

            Write-Host 'Riapplico la sequenza display di accesso...' -ForegroundColor Cyan
            foreach ($serviceName in @('DispBrokerDesktopSvc', 'DisplayEnhancementService')) {
                try {
                    Restart-DisplayService -Name $serviceName
                    $stepResults.Add([pscustomobject]@{
                        Step = $serviceName; Success = $true; Detail = 'Running'
                    })
                }
                catch {
                    $exitCode = 1
                    $message = $_.Exception.Message
                    $warnings.Add("${serviceName}: $message")
                    $stepResults.Add([pscustomobject]@{
                        Step = $serviceName; Success = $false; Detail = $message
                    })
                }
            }

            try {
                $calibrationResult = Invoke-CalibrationLoader
                $calibrationSucceeded = $true
                $stepResults.Add([pscustomobject]@{
                    Step = 'Calibration Loader'; Success = $true
                    Detail = "LastTaskResult=$($calibrationResult.LastTaskResult)"
                })
            }
            catch {
                $exitCode = 1
                $message = $_.Exception.Message
                $warnings.Add("Calibration Loader: $message")
                $stepResults.Add([pscustomobject]@{
                    Step = 'Calibration Loader'; Success = $false; Detail = $message
                })
            }

            Start-Sleep -Seconds 3
            try {
                $afterInitial = Get-StateSnapshot -SessionId $sessionId
                if ($afterInitial.Display.SDRWhiteLevelRaw -ne $before.Display.SDRWhiteLevelRaw) {
                    $warnings.Add(
                        "Il livello bianco SDR e cambiato subito dopo la sequenza: $($before.Display.SDRWhiteLevelRaw) -> $($afterInitial.Display.SDRWhiteLevelRaw)."
                    )
                }
                if ((Get-ColorProfileFingerprint -Profiles $afterInitial.ColorProfiles) -ne
                    (Get-ColorProfileFingerprint -Profiles $before.ColorProfiles)) {
                    $warnings.Add('Le associazioni dei profili colore sono cambiate subito dopo la sequenza.')
                }
            }
            catch {
                $exitCode = 1
                $warnings.Add("Snapshot subito dopo la sequenza: $($_.Exception.Message)")
            }
        }
        catch {
            $exitCode = 1
            $mutationError = $_.Exception.Message
            $stepResults.Add([pscustomobject]@{
                Step = 'DWM reset'; Success = $false; Detail = $mutationError
            })
            Write-Host "Errore durante il reset: $mutationError" -ForegroundColor Red
        }
        finally {
            if ($mutationStarted) {
                Write-Host 'Verifica e ripristino protetto dello stato display...' -ForegroundColor Cyan
                Restore-ProtectedState -BeforeState $before `
                    -CalibrationAlreadySucceeded $calibrationSucceeded -WarningList $warnings
            }
        }

        try {
            $final = Get-StateSnapshot -SessionId $sessionId
        }
        catch {
            $exitCode = 1
            $warnings.Add("Snapshot finale: $($_.Exception.Message)")
        }

        $stateMismatch = $false
        if ($null -ne $final) {
            if ($final.Dwm.Pid -eq $before.Dwm.Pid) {
                $warnings.Add('Il PID DWM non e cambiato.')
                $stateMismatch = $true
            }
            if ($final.Display.Width -ne $before.Display.Width -or
                $final.Display.Height -ne $before.Display.Height) {
                $warnings.Add('Risoluzione diversa dallo snapshot.')
                $stateMismatch = $true
            }
            if ([math]::Abs($final.Display.RefreshHz - $before.Display.RefreshHz) -gt 0.5) {
                $warnings.Add('Refresh diverso dallo snapshot.')
                $stateMismatch = $true
            }
            if ($final.Display.AdvancedColorEnabled -ne $before.Display.AdvancedColorEnabled) {
                $warnings.Add('Stato HDR diverso dallo snapshot.')
                $stateMismatch = $true
            }
            if ($final.Display.BitsPerColorChannel -ne $before.Display.BitsPerColorChannel) {
                $warnings.Add('Profondita colore diversa dallo snapshot.')
                $stateMismatch = $true
            }
            if ($final.Display.ColorEncoding -ne $before.Display.ColorEncoding) {
                $warnings.Add('Codifica colore diversa dallo snapshot.')
                $stateMismatch = $true
            }
            if ($final.Display.SDRWhiteLevelRaw -ne $before.Display.SDRWhiteLevelRaw) {
                $warnings.Add('Livello bianco SDR finale diverso dallo snapshot.')
                $stateMismatch = $true
            }
            if ($final.Brightness.Value -ne $before.Brightness.Value) {
                $warnings.Add('Luminosita hardware finale diversa dallo snapshot.')
                $stateMismatch = $true
            }
            if ((Get-ColorProfileFingerprint -Profiles $final.ColorProfiles) -ne
                (Get-ColorProfileFingerprint -Profiles $before.ColorProfiles)) {
                $warnings.Add('Associazioni dei profili colore finali diverse dallo snapshot.')
                $stateMismatch = $true
            }
        }
        if ($stateMismatch) { $exitCode = 1 }

        $report = [pscustomobject]@{
            Before = $beforePublic
            Preflight = $preflight
            Steps = @($stepResults.ToArray())
            AfterInitial = if ($null -ne $afterInitial) {
                $afterInitial | Select-Object Timestamp,SessionId,Dwm,Display,ColorProfiles,Brightness
            } else { $null }
            Final = if ($null -ne $final) {
                $final | Select-Object Timestamp,SessionId,Dwm,Display,ColorProfiles,Brightness
            } else { $null }
            MutationError = $mutationError
            Warnings = @($warnings.ToArray())
        }
        $report | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $snapshotPath -Encoding UTF8

        if ($null -ne $final) {
            Write-Host ''
            Write-Host 'STATO FINALE' -ForegroundColor Cyan
            ($final | Select-Object Timestamp,SessionId,Dwm,Display,ColorProfiles,Brightness) |
                Format-List | Out-Host
        }

        if ($warnings.Count -eq 0 -and $exitCode -eq 0) {
            Write-Host ''
            Write-Host 'RESET COMPLETATO: tutti i parametri display controllati coincidono.' -ForegroundColor Green
        }
        else {
            if ($exitCode -eq 0) { $exitCode = 2 }
            Write-Host ''
            Write-Host 'RESET TERMINATO CON AVVISI/ERRORI:' -ForegroundColor Yellow
            $warnings | ForEach-Object { Write-Host "- $_" -ForegroundColor Yellow }
            if ($mutationError) { Write-Host "- $mutationError" -ForegroundColor Red }
        }
        Write-Host "Log: $logPath"
        Write-Host "Snapshot: $snapshotPath"
    }
}
catch {
    $exitCode = 1
    Write-Host ''
    Write-Host 'ERRORE / OPERAZIONE INTERROTTA' -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray
    Write-Host "Log: $logPath"
}
finally {
    if ($mutexAcquired -and $null -ne $mutex) {
        try { $mutex.ReleaseMutex() } catch {}
    }
    if ($null -ne $mutex) {
        try { $mutex.Dispose() } catch {}
    }
    if ($transcriptStarted) {
        try { Stop-Transcript | Out-Null } catch {}
    }
    Pause-IfNeeded
}

exit $exitCode
