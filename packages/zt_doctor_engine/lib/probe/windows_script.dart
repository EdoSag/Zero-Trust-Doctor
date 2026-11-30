/// The one PowerShell script Doctor runs on Windows. It only reads:
/// registry values, service states, the printer list, the firewall's
/// rules, and entries of the event log. It writes nothing and changes
/// nothing, and prints what it read as one line of JSON.
///
/// Rules for editing it:
/// - Windows PowerShell 5.1 syntax only (the one every Windows 10 and 11
///   has), no modules that are not part of Windows.
/// - No double quotes anywhere: the script is handed to PowerShell as one
///   command-line argument, in plain sight of anyone who looks at the
///   process list, and double quotes would need escaping there.
/// - Nothing here may depend on the language of Windows: numbers, registry
///   values and fixed names, never the words Windows shows on screen.
/// - Every part runs in `Part`, so one part that fails (no rights, a
///   missing feature) is reported by name and the rest still runs.
/// - The gateway ping is part of the internet test: [windowsCommand] sets
///   `$ztTestNetwork` to say whether it may run.
const String windowsScript = r"""
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$r = @{ errors = @{} }
$since = (Get-Date).AddDays(-7)

function Part($name, $block) {
  try { & $block } catch { $r.errors[$name] = [string]$_.Exception.Message }
}

function Reg($path, $name) {
  try { (Get-ItemProperty -LiteralPath $path -Name $name -ErrorAction Stop).$name } catch { $null }
}

function Svc($name) {
  $s = Get-CimInstance Win32_Service -Filter ('Name=''' + $name + '''')
  if ($s) {
    @{ name = [string]$s.Name; displayName = [string]$s.DisplayName; state = [string]$s.State; startMode = [string]$s.StartMode; exitCode = [int]$s.ExitCode }
  } else { $null }
}

function Events($filter, $max, $quiet) {
  $list = @()
  try {
    foreach ($e in (Get-WinEvent -FilterHashtable $filter -MaxEvents $max -ErrorAction Stop)) {
      $list += @{ time = $e.TimeCreated.ToUniversalTime().ToString('o'); id = [int]$e.Id; source = [string]$e.ProviderName; message = [string]$e.Message }
    }
  } catch {
    if (-not $quiet -and ([string]$_.FullyQualifiedErrorId) -notlike 'NoMatchingEventsFound*') { throw }
  }
  return ,$list
}

Part 'system.os' {
  $os = Get-CimInstance Win32_OperatingSystem
  $cs = Get-CimInstance Win32_ComputerSystem
  $r.system = @{
    osName = [string]$os.Caption
    osVersion = [string]$os.Version
    deviceName = [string]$cs.Name
    uptimeSeconds = [int64]((Get-Date) - $os.LastBootUpTime).TotalSeconds
    memoryTotal = [int64]$os.TotalVisibleMemorySize * 1024
    memoryAvailable = [int64]$os.FreePhysicalMemory * 1024
  }
}

Part 'system.disks' {
  $disks = @()
  foreach ($d in (Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')) {
    if ($d.Size -gt 0) { $disks += @{ name = [string]$d.DeviceID; totalBytes = [int64]$d.Size; freeBytes = [int64]$d.FreeSpace } }
  }
  $r.disks = $disks
}

Part 'system.restart' {
  $reasons = @()
  if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $reasons += 'Component Based Servicing: RebootPending' }
  if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $reasons += 'Windows Update: RebootRequired' }
  $r.pendingRestartReasons = $reasons
}

Part 'network.interfaces' {
  $nics = @{}
  foreach ($n in (Get-CimInstance Win32_NetworkAdapter)) { $nics[[int]$n.Index] = $n }
  $adapters = @()
  $gateways = @()
  $dns = @()
  foreach ($c in (Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True')) {
    $n = $nics[[int]$c.Index]
    $name = [string]$c.Description
    if ($n -and $n.NetConnectionID) { $name = [string]$n.NetConnectionID }
    $up = $true
    if ($n -and $n.NetConnectionStatus -ne $null) { $up = ($n.NetConnectionStatus -eq 2) }
    $ips = @()
    foreach ($a in $c.IPAddress) { if ($a -and -not ([string]$a).StartsWith('fe80')) { $ips += [string]$a } }
    $adapters += @{ name = $name; up = $up; addresses = $ips }
    if ($up) {
      foreach ($g in $c.DefaultIPGateway) { if ($g) { $gateways += [string]$g } }
      foreach ($s in $c.DNSServerSearchOrder) { if ($s) { $dns += [string]$s } }
    }
  }
  $r.interfaces = $adapters
  $r.gateways = $gateways
  $r.dnsServers = $dns
}

Part 'network.ping' {
  if ($ztTestNetwork -ne $false -and $r.gateways -and $r.gateways.Count -gt 0) {
    $r.gatewayReachable = [bool](Test-Connection -ComputerName $r.gateways[0] -Count 1 -Quiet)
  }
}

Part 'network.proxy' {
  $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
  if ((Reg $key 'ProxyEnable') -eq 1) { $r.proxy = [string](Reg $key 'ProxyServer') }
}

Part 'remote.settings' {
  $ts = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
  $policy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
  $r.remote = @{
    deny = Reg $ts 'fDenyTSConnections'
    denyPolicy = Reg $policy 'fDenyTSConnections'
    port = Reg ($ts + '\WinStations\RDP-Tcp') 'PortNumber'
    nla = Reg ($ts + '\WinStations\RDP-Tcp') 'UserAuthentication'
    nlaPolicy = Reg $policy 'UserAuthentication'
  }
}

Part 'remote.service' { $r.rdpService = Svc 'TermService' }

Part 'remote.listening' {
  $port = 3389
  if ($r.remote -and $r.remote.port) { $port = [int]$r.remote.port }
  $r.rdpListening = [bool](Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue)
}

Part 'remote.firewall' {
  $port = '3389'
  if ($r.remote -and $r.remote.port) { $port = [string][int]$r.remote.port }
  $fw = New-Object -ComObject HNetCfg.FwPolicy2
  $rules = @()
  foreach ($x in $fw.Rules) {
    if ($x.Direction -ne 1 -or $x.Action -ne 1 -or $x.Protocol -ne 6) { continue }
    $ports = [string]$x.LocalPorts
    $match = $false
    if ($ports -eq '*' -or $ports -eq '') {
      $match = (-not $x.ApplicationName) -and (-not $x.serviceName)
    } else {
      foreach ($p in $ports.Split(',')) {
        $p = $p.Trim()
        if ($p -eq $port) { $match = $true }
        elseif ($p -match '^(\d+)-(\d+)$') {
          if ([int]$Matches[1] -le [int]$port -and [int]$port -le [int]$Matches[2]) { $match = $true }
        }
      }
    }
    if ($match) { $rules += @{ name = [string]$x.Name; enabled = [bool]$x.Enabled; profiles = [int]$x.Profiles } }
  }
  $r.firewallRules = $rules
  $current = [int]$fw.CurrentProfileTypes
  $kinds = @()
  if ($current -band 1) { $kinds += 'DomainAuthenticated' }
  if ($current -band 2) { $kinds += 'Private' }
  if ($current -band 4) { $kinds += 'Public' }
  $r.categories = $kinds
  $r.firewallOnFor = @{ Domain = [bool]$fw.FirewallEnabled(1); Private = [bool]$fw.FirewallEnabled(2); Public = [bool]$fw.FirewallEnabled(4) }
}

Part 'remote.licensing' {
  $r.licensingEvents = Events @{ LogName = 'Microsoft-Windows-TerminalServices-RemoteConnectionManager/Admin'; Id = 1128, 1129, 1130, 1068, 1069; StartTime = $since } 20 $true
}

Part 'printing.service' { $r.spooler = Svc 'Spooler' }

Part 'printing.printers' {
  $printers = @()
  foreach ($p in (Get-CimInstance Win32_Printer)) {
    $printers += @{ name = [string]$p.Name; driver = [string]$p.DriverName; port = [string]$p.PortName; workOffline = [bool]$p.WorkOffline; status = [int]$p.PrinterStatus; extended = [int]$p.ExtendedPrinterStatus; state = [int64]$p.PrinterState; isDefault = [bool]$p.Default }
  }
  $r.printers = $printers
}

Part 'printing.jobs' {
  $jobs = @(Get-CimInstance Win32_PrintJob)
  $r.jobsWaiting = $jobs.Count
  $oldest = $null
  foreach ($j in $jobs) {
    if ($j.TimeSubmitted -and ($oldest -eq $null -or $j.TimeSubmitted -lt $oldest)) { $oldest = $j.TimeSubmitted }
  }
  if ($oldest) { $r.oldestJobMinutes = [int]((Get-Date) - $oldest).TotalMinutes }
}

Part 'printing.log' {
  $r.printErrors = Events @{ LogName = 'Microsoft-Windows-PrintService/Admin'; Level = 1, 2; StartTime = $since } 20 $false
}

Part 'services.list' {
  $stopped = @()
  foreach ($s in (Get-CimInstance Win32_Service -Filter 'StartMode=''Auto'' AND State<>''Running''')) {
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $s.Name
    $clean = ($s.ExitCode -eq 0 -or $s.ExitCode -eq 1077)
    $onDemand = ((Reg $key 'DelayedAutostart') -eq 1) -or (Test-Path -LiteralPath ($key + '\TriggerInfo'))
    if ($clean -and $onDemand) { continue }
    $stopped += @{ name = [string]$s.Name; displayName = [string]$s.DisplayName; state = [string]$s.State; startMode = [string]$s.StartMode; exitCode = [int]$s.ExitCode }
  }
  $r.stoppedServices = $stopped
}

Part 'services.log' {
  $r.serviceErrors = Events @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Level = 1, 2; StartTime = $since } 20 $false
}

$json = $r | ConvertTo-Json -Depth 6 -Compress
# Plain ASCII on the way out, whatever code page the console uses: every
# other character becomes a JSON escape. Where that is not allowed (a
# locked-down PowerShell), UTF-8 is asked for and the text goes out as is.
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
try { $json = [regex]::Replace($json, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value }) } catch { }
'ZT-DOCTOR-BEGIN'
$json
'ZT-DOCTOR-END'
""";

/// The whole command for one check: the script, told first whether the
/// internet test is on. With it off, the script sends no packet at all.
String windowsCommand({required bool testInternet}) {
  final allowed = testInternet ? r'$true' : r'$false';
  return '\$ztTestNetwork = $allowed\n$windowsScript';
}
