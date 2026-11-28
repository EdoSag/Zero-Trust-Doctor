import 'finding.dart';
import 'texts.dart';

const String _fine = 'Nothing wrong was found in what Doctor checked here.';

const DoctorTexts doctorTextsEn = DoctorTexts(
  languageCode: 'en',
  rightToLeft: false,
  areas: {
    CheckArea.remote: 'Remote access',
    CheckArea.printing: 'Printing',
    CheckArea.network: 'Network',
    CheckArea.services: 'Services',
    CheckArea.system: 'System',
    CheckArea.battery: 'Battery',
  },
  severities: {
    Severity.problem: 'Problem',
    Severity.warning: 'Worth a look',
    Severity.info: 'Good to know',
    Severity.ok: 'Fine',
  },
  confidences: {
    Confidence.high: 'High',
    Confidence.medium: 'Medium',
    Confidence.low: 'Low',
  },
  words: {
    'reportTitle': 'Zero-Trust Doctor report',
    'madeBy': 'Made by Zero-Trust Doctor {version} on {date}',
    'device': 'Device',
    'system': 'System',
    'summary': 'Problems: {problems}. Worth a look: {warnings}.',
    'noProblems': 'No problems found',
    'readOnly': 'Doctor only reads. Nothing on this device was changed.',
    'namesRemoved':
        'The names of the device, its users and its printers were left out '
        'of this report.',
    'sentTested':
        'The internet test looked up the name zerotrust.bz, then opened and '
        'closed one connection to zerotrust.bz and one to 9.9.9.9. No data '
        'was sent. On a computer, the router of your own network was also '
        'pinged once. Nothing else left this device.',
    'sentNothing': 'The internet test was off. Nothing left this device.',
    'evidence': 'What Doctor saw',
    'meaning': 'What it likely means',
    'next': 'What to do',
    'confidence': 'How sure',
  },
  rules: {
    Rule.rdpOff: RuleText(
      'Remote Desktop is turned off',
      'Nobody can connect to this computer with Remote Desktop until it is '
          'turned on.',
      'If people should connect: open Settings > System > Remote Desktop '
          'and turn it on. If not, there is nothing to do.',
    ),
    Rule.rdpOffByPolicy: RuleText(
      'Remote Desktop is turned off by a policy',
      'A group policy on this computer or from the domain blocks Remote '
          'Desktop. The switch in Settings cannot turn it on.',
      'Ask whoever manages the policies, or look at "Allow users to connect '
          'remotely by using Remote Desktop Services" in the Group Policy '
          'editor (gpedit.msc).',
    ),
    Rule.rdpServiceStopped: RuleText(
      'The Remote Desktop service is not running',
      'Remote Desktop is turned on, but the Windows service behind it '
          '({service}) is stopped, so no connection can be made.',
      'Start "Remote Desktop Services" in the Services app (services.msc). '
          'If it will not start, the System log in Event Viewer says why.',
    ),
    Rule.rdpNotListening: RuleText(
      'Nothing is listening on the Remote Desktop port',
      'Remote Desktop is on and its service runs, but no program is waiting '
          'for connections on port {port}. The listener may be broken, or '
          'the port was changed and the service not restarted.',
      'Restart the "Remote Desktop Services" service or the computer, then '
          'run the check again.',
    ),
    Rule.rdpFirewallBlocked: RuleText(
      'Windows Firewall blocks Remote Desktop on this network',
      'This computer is on a {network} network, and no Remote Desktop rule '
          'in Windows Firewall is switched on for that kind of network. '
          'Connections are dropped before they reach Remote Desktop. A '
          'firewall from another maker, if one is installed, was not '
          'checked.',
      'In Windows Security > Firewall & network protection > Allow an app '
          'through firewall, tick Remote Desktop for this kind of network. '
          'Or set the network to Private if it is a trusted one.',
    ),
    Rule.rdpCustomPort: RuleText(
      'Remote Desktop uses port {port}, not 3389',
      'Whoever connects has to add the port to the address, as in '
          'name:{port}. A router that forwards connections has to use the '
          'same port.',
      'Nothing to fix if this was done on purpose.',
    ),
    Rule.rdpNlaOff: RuleText(
      'Network Level Authentication is off',
      'The computer shows its sign-in screen to anyone who reaches the '
          'port, before they prove who they are. That makes password '
          'guessing and some attacks easier.',
      'Turn on "Require devices to use Network Level Authentication" in '
          'Settings > System > Remote Desktop, unless very old computers '
          'have to connect.',
    ),
    Rule.rdpLicensingEvents: RuleText(
      'Remote Desktop licensing problems were logged',
      'Licensing messages in the last 7 days: {count}. When a Remote '
          'Desktop server cannot reach its license server, or its grace '
          'period is over, users are refused.',
      'Open Remote Desktop Licensing Diagnoser on the server and check that '
          'the license server is set, can be reached and has free licenses.',
    ),
    Rule.remoteNone: RuleText(
      'No remote access service is running',
      'Neither SSH nor a remote desktop server (xrdp) is running on this '
          'computer, so it cannot be reached that way from another one.',
      'Nothing to do unless remote access is wanted. Then install and start '
          'the OpenSSH server or xrdp.',
    ),
    Rule.remoteServiceStopped: RuleText(
      '{service} should be running but is not',
      'The service is enabled, so it is meant to run. It stopped or failed '
          'to start, and connections to it are refused.',
      'Run "systemctl status {service}" and "journalctl -u {service}" to '
          'see why, then start it with "sudo systemctl start {service}".',
    ),
    Rule.remoteFirewallOn: RuleText(
      'A firewall is on ({firewall})',
      'Doctor cannot read the firewall\'s rules without administrator '
          'rights. If connections from other computers fail while the '
          'service runs, the firewall is the next thing to look at.',
      'Check that the port is allowed, for example with "sudo ufw status" '
          'or "sudo firewall-cmd --list-all".',
    ),
    Rule.remoteOk: RuleText('Remote access looks fine', _fine),

    Rule.spoolerStopped: RuleText(
      'The print service is not running',
      'Every printer on this computer depends on the print service '
          '({service}). While it is stopped, nothing prints and the list of '
          'printers can look empty.',
      'Start it: on Windows, "Print Spooler" in the Services app '
          '(services.msc); on Linux, "sudo systemctl start cups". If it '
          'stops again, its log says why.',
    ),
    Rule.printingNotInstalled: RuleText(
      'No print system is installed',
      'This computer has no print service (CUPS), so it cannot print.',
      'Nothing to do unless it should print. Then install CUPS.',
    ),
    Rule.noPrinters: RuleText(
      'No printers are set up',
      'The print service runs, but this computer has no printer.',
      'Add the printer in the system\'s printer settings.',
    ),
    Rule.printerOffline: RuleText(
      'Printer {printer} is offline',
      'The computer cannot reach the printer: it is switched off, '
          'unplugged, on another network, or its address changed. A printer '
          'set to "Use Printer Offline" also shows this way.',
      'Check power, cable or Wi-Fi, and that the printer\'s address still '
          'matches its port. On Windows, open the printer\'s queue and '
          'untick "Use Printer Offline".',
    ),
    Rule.printerPaused: RuleText(
      'Printer {printer} is paused',
      'The printer takes jobs but prints none of them until it is resumed. '
          'This happens after an error, or when someone paused it.',
      'Resume it: in the printer\'s queue on Windows, or with '
          '"cupsenable" and the printer\'s name on Linux.',
    ),
    Rule.printJobsStuck: RuleText(
      'Print jobs are stuck in the queue',
      'Jobs waiting: {count}. The oldest has been there for more than an '
          'hour. A stuck job at the front holds back every job behind it.',
      'Cancel the oldest job. If it will not go away, restart the print '
          'service.',
    ),
    Rule.printJobsWaiting: RuleText(
      'Print jobs are waiting',
      'Jobs in the queue: {count}. That is normal while printing, and a '
          'problem only if they stay there.',
      'If nothing comes out, check the printer itself and cancel the first '
          'job.',
    ),
    Rule.printErrorsLogged: RuleText(
      'The print service logged errors',
      'Errors in the last 7 days: {count}. The messages below often name '
          'the printer or the driver that failed.',
      'Read the messages. A driver named again and again is worth '
          'installing again.',
    ),
    Rule.noDefaultPrinter: RuleText(
      'No default printer is set',
      'Programs that print without asking which printer to use have nowhere '
          'to send the job.',
      'Choose a default printer in the system\'s printer settings.',
    ),
    Rule.printingOk: RuleText('Printing looks fine', _fine),

    Rule.noNetwork: RuleText(
      'This device is not connected to a network',
      'No network adapter has an address. The cable is out, Wi-Fi is off or '
          'not joined, or the adapter is disabled.',
      'Check the cable or Wi-Fi first, then that the network adapter is '
          'enabled.',
    ),
    Rule.selfAssignedAddress: RuleText(
      'The network gave this device no address',
      'The adapter {adapter} has an address that starts with 169.254. A '
          'device gives itself such an address when it asked the network '
          'for one (DHCP) and nobody answered.',
      'Check that the router or DHCP server is on and has free addresses, '
          'then reconnect. If other devices on the network have the same '
          'problem, it is the router.',
    ),
    Rule.noGateway: RuleText(
      'No way out of the local network is set',
      'The device has an address but no default gateway, so it can reach '
          'only devices on its own network, not the internet.',
      'Check the network settings. With automatic settings (DHCP) the '
          'router supplies the gateway; with manual settings it has to be '
          'typed in.',
    ),
    Rule.gatewayUnreachable: RuleText(
      'The router does not answer',
      'The gateway {gateway} did not answer, and the internet cannot be '
          'reached. The problem is between this device and the router: a '
          'cable, Wi-Fi, a switch, or the router itself.',
      'Check the connection to the router. Restart the router if other '
          'devices have the same problem.',
    ),
    Rule.noDnsServers: RuleText(
      'No DNS server is set',
      'Without a DNS server the device cannot turn names like example.com '
          'into addresses, so almost nothing on the internet opens.',
      'Check the network settings. With automatic settings the router '
          'supplies the DNS servers.',
    ),
    Rule.dnsFailing: RuleText(
      'Names cannot be looked up (DNS)',
      'The internet can be reached by address, but looking up a name '
          'failed. Web pages do not open although the connection itself '
          'works. The DNS servers in use are listed below.',
      'Try another DNS server, or restart the router if it is the DNS '
          'server. If a filter or a VPN is in use, check it.',
    ),
    Rule.noInternet: RuleText(
      'The internet cannot be reached',
      'Connections beyond the local network fail. The problem is at the '
          'router, the modem or the internet provider, or a firewall blocks '
          'outgoing connections.',
      'Check whether other devices on the same network are online. If none '
          'are, restart the router and the modem, then call the provider.',
    ),
    Rule.internetNotTested: RuleText(
      'The internet test was skipped',
      'The test is switched off, so nothing was sent from this device and '
          'the way to the internet was not checked.',
    ),
    Rule.proxySet: RuleText(
      'A proxy is in use',
      'Programs send their web traffic through {proxy}. If the proxy is '
          'down or wrong, pages fail although the network is fine.',
      'Nothing to fix if the proxy is meant to be there. If not, turn it '
          'off in the system\'s proxy settings.',
    ),
    Rule.notValidated: RuleText(
      'Android says this network has no internet',
      'The phone is connected, but its own check could not reach the '
          'internet through this network.',
      'Try another network to compare. On Wi-Fi, forget the network and '
          'join it again, or restart the router.',
    ),
    Rule.captivePortal: RuleText(
      'This network wants you to sign in first',
      'The Wi-Fi shows a sign-in page, as in hotels and cafes. Until that '
          'is done, nothing else gets through.',
      'Open the browser or the network\'s notification and finish signing '
          'in.',
    ),
    Rule.privateDnsFailing: RuleText(
      'Private DNS is not working',
      'Private DNS is set to a provider\'s name, but it is not active on '
          'this network. Android then refuses to look up names, and nothing '
          'opens.',
      'In Settings > Network & internet > Private DNS, check the name for '
          'typing mistakes or choose Automatic.',
    ),
    Rule.vpnOn: RuleText(
      'A VPN is on',
      'Traffic goes through the VPN. If something does not load, the VPN or '
          'its server may be the reason.',
      'To compare, turn the VPN off for a moment and try again.',
    ),
    Rule.weakWifi: RuleText(
      'The Wi-Fi signal is weak',
      'The signal is {signal} dBm. Below about -75 dBm connections get slow '
          'and drop.',
      'Move closer to the router or access point, or connect to a nearer '
          'one.',
    ),
    Rule.airplaneMode: RuleText(
      'Airplane mode is on',
      'The mobile network is off, and Wi-Fi may be off too.',
      'Turn airplane mode off if the phone should be online.',
    ),
    Rule.dataSaverOn: RuleText(
      'Data Saver is on',
      'Apps in the background are kept from using mobile data, so messages '
          'and sync can arrive late.',
      'Turn Data Saver off, or let the apps that matter use data without '
          'limits.',
    ),
    Rule.networkOk: RuleText('The network looks fine', _fine),

    Rule.servicesFailed: RuleText(
      'Services stopped with an error',
      'Services: {count}. They are meant to run and ended with an error. '
          'Whatever depends on them does not work.',
      'Look up each service\'s error in the system log (Event Viewer on '
          'Windows, "journalctl -u" and the name on Linux), then start it '
          'again.',
    ),
    Rule.servicesNotRunning: RuleText(
      'Some automatic services are not running',
      'Services: {count}. They are set to start with the system but are '
          'stopped, without an '
          'error. Some services stop by themselves when they have nothing '
          'to do, so this is often normal.',
      'Look at the list only if something that depends on one of them does '
          'not work.',
    ),
    Rule.serviceErrorsLogged: RuleText(
      'Windows logged service errors',
      'Errors from the Service Control Manager in the last 7 days: '
          '{count}. These are services that failed to start, crashed or '
          'took too long.',
      'A service named again and again is the one to look at.',
    ),
    Rule.servicesNotChecked: RuleText(
      'Services could not be checked',
      'This system does not use systemd, and Doctor does not know its '
          'service manager.',
    ),
    Rule.servicesOk: RuleText('Services look fine', _fine),

    Rule.diskFull: RuleText(
      'Disk {disk} is almost full',
      'Only {free} are free. With a full disk, updates fail, programs '
          'crash, and printing or signing in can stop working.',
      'Free some space: empty the recycle bin and temporary files, remove '
          'what is not needed, or move data to another disk.',
    ),
    Rule.diskLow: RuleText(
      'Disk {disk} is getting full',
      '{free} are free, less than a tenth of the disk.',
      'Plan to free space or add storage before it fills up.',
    ),
    Rule.pendingRestart: RuleText(
      'A restart is waiting',
      'The system installed updates or changes that take effect only after '
          'a restart. Until then, odd behaviour is common.',
      'Restart the device at a good moment, then run the check again.',
    ),
    Rule.longUptime: RuleText(
      'Running for {days} days without a restart',
      'That is fine for a server. On a personal computer, a restart clears '
          'many small problems. On Windows, "Shut down" is not a restart '
          'while Fast Startup is on.',
      'If the device misbehaves, restart it first.',
    ),
    Rule.lowMemory: RuleText(
      'Memory is almost used up',
      'Only {free} of memory are available. The device gets slow and '
          'programs may close.',
      'Close programs that are not needed, and see which one uses the most '
          'memory.',
    ),
    Rule.oldSecurityPatch: RuleText(
      'Security updates are old',
      'The last security update is from {date}. Known security holes stay '
          'open until the phone is updated.',
      'Check for a system update in Settings. If the maker no longer sends '
          'updates, consider replacing the phone or its system.',
    ),
    Rule.autoTimeOff: RuleText(
      'The clock is set by hand',
      'Automatic time is off, so the clock can drift. A wrong clock breaks '
          'secure connections and sign-ins.',
      'Turn on automatic date and time in Settings.',
    ),
    Rule.systemOk: RuleText('The system looks fine', _fine),

    Rule.batteryUnhealthy: RuleText(
      'The battery reports a problem',
      'Android reports the battery\'s state as: {health}.',
      'If it shows again, have the battery checked or replaced. A swollen '
          'or very hot battery should not be used.',
    ),
    Rule.batteryHot: RuleText(
      'The battery is hot',
      'The battery is at {temperature} °C. Heat wears a battery out, and '
          'the phone slows down to protect it.',
      'Take the phone out of the sun or its case, and stop charging until '
          'it cools.',
    ),
    Rule.batterySaverOn: RuleText(
      'Battery Saver is on',
      'The phone limits background work to save power, so sync and '
          'notifications can be late.',
      'Turn it off if things arrive late.',
    ),
    Rule.batteryOk: RuleText('The battery looks fine', _fine),

    Rule.couldNotCheck: RuleText(
      'One part could not be read: {part}',
      'Doctor could not read this part of the device, so it is missing from '
          'the report. The reason is below. Some parts need administrator '
          'rights.',
      'Run Doctor as administrator to include it, or ignore it if this part '
          'is not what you are looking into.',
    ),
  },
);
