[CmdletBinding()]
param(
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$logPath = Join-Path $PSScriptRoot 'DWM-Remote-Reset-Latest.log'
$transcriptStarted = $false

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-ActiveConsoleSessionId {
    if (-not ('Native.WtsApi' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Native {
    public static class WtsApi {
        [DllImport("kernel32.dll")]
        public static extern UInt32 WTSGetActiveConsoleSessionId();
    }
}
'@
    }

    return [int][Native.WtsApi]::WTSGetActiveConsoleSessionId()
}

function Get-SessionDwm {
    param([Parameter(Mandatory)][int]$SessionId)

    return @(Get-Process -Name 'dwm' -ErrorAction SilentlyContinue |
        Where-Object { $_.SessionId -eq $SessionId })
}

if (-not (Test-IsAdministrator)) {
    $arguments = @(
        '-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', ('"{0}"' -f $PSCommandPath)
    )
    if ($NoPause) { $arguments += '-NoPause' }

    try {
        Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList $arguments -Verb RunAs
    }
    catch {
        Write-Host "Elevation cancelled or blocked: $($_.Exception.Message)" -ForegroundColor Red
        if (-not $NoPause) {
            try { [void](Read-Host 'Press ENTER to close') } catch {}
        }
        exit 1
    }
    exit 0
}

try {
    Start-Transcript -LiteralPath $logPath -Force | Out-Null
    $transcriptStarted = $true

    if (-not (Test-IsAdministrator)) {
        throw 'La procedura non e stata avviata come amministratore.'
    }

    $currentSessionId = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $consoleSessionId = Get-ActiveConsoleSessionId

    Write-Host "Sessione corrente: $currentSessionId"
    Write-Host "Sessione console fisica: $consoleSessionId"

    if ($currentSessionId -eq $consoleSessionId) {
        throw 'Protezione attiva: questa procedura e riservata a una sessione remota e non agira sulla console fisica.'
    }

    $targets = Get-SessionDwm -SessionId $currentSessionId
    if ($targets.Count -ne 1) {
        throw "Protezione attiva: trovati $($targets.Count) processi DWM nella sessione $currentSessionId; atteso esattamente uno."
    }

    $target = $targets[0]
    $expectedPath = Join-Path $env:WINDIR 'System32\dwm.exe'
    $targetPath = $target.Path
    if ([string]::IsNullOrWhiteSpace($targetPath) -or
        -not [string]::Equals($targetPath, $expectedPath, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Protezione attiva: percorso DWM inatteso: '$targetPath'."
    }

    $oldPid = $target.Id
    $oldPrivateMb = [math]::Round($target.PrivateMemorySize64 / 1MB, 1)
    $oldHandles = $target.HandleCount
    $oldStartTime = $target.StartTime

    Write-Host "Prima: PID=$oldPid, privata=${oldPrivateMb} MB, handle=$oldHandles"

    # Ricontrollo immediatamente prima della terminazione per evitare di colpire
    # un PID riciclato o un processo appartenente a un'altra sessione.
    $verified = Get-Process -Id $oldPid -ErrorAction Stop
    if ($verified.ProcessName -ne 'dwm' -or
        $verified.SessionId -ne $currentSessionId -or
        $verified.StartTime -ne $oldStartTime -or
        -not [string]::Equals($verified.Path, $expectedPath, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Protezione attiva: il processo DWM e cambiato durante la verifica.'
    }

    Write-Host 'Reset del solo DWM della sessione remota in corso...'
    Stop-Process -Id $oldPid -Force -ErrorAction Stop

    $deadline = [DateTime]::UtcNow.AddSeconds(25)
    $replacement = $null
    do {
        Start-Sleep -Milliseconds 250
        $candidates = @(Get-SessionDwm -SessionId $currentSessionId |
            Where-Object { $_.Id -ne $oldPid })
        if ($candidates.Count -eq 1) {
            $replacement = $candidates[0]
            break
        }
    } while ([DateTime]::UtcNow -lt $deadline)

    if ($null -eq $replacement) {
        throw 'Il nuovo DWM non e comparso entro 25 secondi. Disconnettere e riconnettere la sessione RDP.'
    }

    Start-Sleep -Seconds 2
    $stable = @(Get-SessionDwm -SessionId $currentSessionId)
    if ($stable.Count -ne 1 -or $stable[0].Id -ne $replacement.Id) {
        throw 'Il nuovo DWM non risulta stabile dopo il riavvio.'
    }

    $newPrivateMb = [math]::Round($stable[0].PrivateMemorySize64 / 1MB, 1)
    $newHandles = $stable[0].HandleCount
    Write-Host "Dopo: PID=$($stable[0].Id), privata=${newPrivateMb} MB, handle=$newHandles"
    Write-Host 'ESITO: reset DWM della sessione remota completato.' -ForegroundColor Green
}
catch {
    Write-Host "ESITO: ERRORE - $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
finally {
    if ($transcriptStarted) {
        try { Stop-Transcript | Out-Null } catch {}
    }

    if (-not $NoPause) {
        Write-Host ''
        Write-Host 'Premere INVIO per chiudere questa finestra.'
        try { [void](Read-Host) } catch {}
    }
}
