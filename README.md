# Zero-Trust Doctor

A free, read-only check-up for a computer or a phone, part of the
[Zero-Trust apps](https://zerotrust.bz). On the device it is called
**ZT Doctor**; in stores and on release pages, **Zero-Trust Doctor**.

Run it on the device that misbehaves. It reads how the device is set up and
how it is doing, and tells you in plain words what looks wrong, why, and what
to do about it. Every finding shows what Doctor saw (a registry value, a
service state, a log line), so that whoever fixes it can check for themselves.

It runs on **Windows 10 and 11**, on **Linux**, and on **Android 9 and later**.
English and Hebrew.

Doctor only reads. It changes no setting, starts and stops no service, and
writes nothing but the report you save yourself. It has no account and keeps
nothing between two checks.

## What it checks

| | Windows | Linux | Android |
|---|---|---|---|
| **Remote access** | Remote Desktop: on or off (also by policy), port, Network Level Authentication, the service, whether anything listens, the firewall rules for the network in use, licensing messages | SSH server and xrdp: installed, enabled, running; listening ports; ufw or firewalld | |
| **Printing** | Print Spooler, printers that are offline or paused, jobs that are stuck, the print service's errors of the last 7 days | CUPS, printers that are paused or not connected, the default printer, waiting jobs | |
| **Network** | Adapters and addresses, self-assigned addresses, gateway and whether it answers, DNS servers, proxy, the internet test | The same, from `/proc` and `/etc` | Active network, whether Android found internet on it, sign-in pages, Private DNS, VPN, Wi-Fi signal, airplane mode, Data Saver, the internet test |
| **Services** | Automatic services that are not running, with exit codes; Service Control Manager errors of the last 7 days | systemd units in the failed state | |
| **System** | Disk space, memory, pending restart, time since the last start | The same | Storage, memory, security update date, automatic time |
| **Battery** | | | Health, temperature, charge cycles, Battery Saver |

Each finding is one of four kinds: a **problem** (very likely why something is
broken), **worth a look**, **good to know**, or **fine**. Each says how sure
Doctor is. A part that could not be read is listed as such with the reason,
so a report never looks cleaner than it is. Nothing is ever fixed for you.

Some parts need administrator rights (on Windows, some event logs). Without
them Doctor reads the rest and names what is missing.

## What leaves the device

**The internet test.** To tell "no internet" from "DNS is broken", a check
looks up the name `zerotrust.bz`, then opens and closes one connection to
`zerotrust.bz` and one to `9.9.9.9` (Quad9), both on port 443. No data is
sent over them. On Windows and Linux the gateway is also pinged once, inside
your own network, as part of the same test. The test can be switched off in
Settings, or with `--no-internet-test` on the command line. Then a check
sends nothing at all, not even that ping.

**The update check, on Android only.** Like every Zero-Trust app installed
from GitHub, the phone app asks GitHub whether a newer release is out when
Settings is opened. "Check for updates" in Settings switches that off.

Nothing else. What Doctor reads is shown on the screen and stays there. A
report goes only where you save or share it yourself, and "Leave names out"
replaces the names of the device, its user and its printers first. There is
no account, no analytics and no crash reporting.

## The report

**Save report** (on a phone: **Share report**) writes either

- a **web page**: one file with no script and no picture that loads nothing
  from anywhere, to read, print or send to whoever helps you, or
- **JSON** for other tools: every finding with its id, area, severity,
  confidence, texts and evidence, and the facts they were made from.
  `schema` is 1; fields are only ever added.

## The command-line tool

For a server without a screen, for a script, or over SSH. Same checks, same
texts, same report. On Windows it is `zt-doctor.exe` in the app's folder, on
Linux `zt-doctor`. It is one file and needs nothing installed.

```
zt-doctor                         the findings, as text
zt-doctor --all                   also what was checked and found fine
zt-doctor --html report.html      also save the web page
zt-doctor --json report.json      also save the JSON
zt-doctor --json -                print only the JSON
zt-doctor --no-names              leave the device's, user's and printers' names out
zt-doctor --no-internet-test      send nothing off this computer
zt-doctor --lang he               Hebrew (default: the system's language, else English)
```

The exit code is 0 when the computer was read and 2 when it could not be
read at all. Findings, however heavy, are not an error of the tool.

## How it reads

- **Windows:** one Windows PowerShell script, started once per check by its
  full path with no profile. It is in
  `packages/zt_doctor_engine/lib/probe/windows_script.dart`, in plain sight,
  and uses only what every Windows 10 and 11 has. A test fails if it ever
  contains a command that changes something.
- **Linux:** `/proc`, `/etc` and the system's own tools (`systemctl show` and
  `list-units`, `df`, `ss`, `lpstat`, `ping`), started directly and never
  through a shell. A tool that is missing leaves its part out, by name.
- **Android:** only what Android lets any app read. The app asks for the
  network permissions and nothing else, and the build fails if a library
  ever adds another one.

## Install

Get the latest release from this repository's
[Releases](https://github.com/EdoSag/Zero-Trust-Doctor/releases/latest). GitHub
Releases are the main way the apps are published.

- **Android 9 and later:** the signed APK. It is also on
  [zerotrust.bz/install](https://zerotrust.bz/install/#doctor), which shows
  each file's SHA-256, the signing fingerprint and an Obtainium link.
- **Windows 10 and 11:** `zero-trust-doctor-windows-<version>-build<number>.zip`.
  Unzip it into its own folder and start `zerotrust_doctor.exe`. `zt-doctor.exe`
  in the same folder is the command-line tool. The app is not code-signed yet,
  so Windows shows "unknown publisher" the first time.
- **Linux (x64):** `zero-trust-doctor-linux-x64-<version>-build<number>.tar.gz`.
  Unpack it and start `zerotrust_doctor` (it needs GTK 3). `zt-doctor` in the
  same folder is the command-line tool.

## Layout

| Path | What is there |
|---|---|
| `packages/zt_doctor_engine/` | The checks, in plain Dart with no Flutter: the facts read from a device, the rules that judge them, the texts in both languages, the report, and the readers for Windows and Linux. `bin/zt_doctor.dart` is the command-line tool. |
| `lib/app/` | The app on the shared Zero-Trust core (look, languages, settings), the Android reader's Dart side, and saving a report. |
| `lib/ui/` | The screens. |
| `lib/l10n/` | The screens' own words, English and Hebrew. The findings' texts are in the engine, so that the command-line tool has them too. |
| `android/app/src/main/kotlin/` | The Android reader, `DeviceHealth.kt`. |
| `windows/`, `linux/` | The desktop shells. |

A new check is a fact in `facts.dart`, a rule in `rules.dart` with its entry
in `finding.dart`, and its texts in `texts_en.dart` and `texts_he.dart`. The
tests fail when a rule has no text in one language, or when a text asks for a
value its rule does not give.

## Building

Flutter 3.47.9.

```
flutter pub get
flutter analyze
flutter test test/

cd packages/zt_doctor_engine
dart pub get
dart test
dart compile exe bin/zt_doctor.dart -o zt-doctor
```

```
flutter build apk --release --target-platform android-arm64
flutter build windows --release
flutter build linux --release
```

A Linux build needs `libgtk-3-dev`, `libsecret-1-dev` and `libjsoncpp-dev`.

Every pull request builds all three and attaches them to its checks page. On
Windows and on Linux the build also runs the command-line tool on the build
machine and fails when the machine could not be read, which is how the
checks meet a real Windows before a person tries them. A push to `main`
publishes the signed APK, the Windows zip and the Linux archive as one
GitHub release. The APK is checked for tracker code (there must be none) and
its permissions against a fixed list.

The Windows app is not code-signed yet, so Windows shows "unknown publisher"
the first time it is started.

## Branches and releases

Work happens on `Dev`: pull requests target `Dev`, never `main`, and get a
test build. A release is one `Dev` → `main` pull request. What a push to
`main` builds and publishes is described under Building above.

## Support and security

- Help centre: [zerotrust.bz/help](https://zerotrust.bz/help/). Questions:
  support@zerotrust.bz.
- Security problems: please report them privately to cyber@zerotrust.bz. How
  to report one is on [zerotrust.bz/security](https://zerotrust.bz/security/#report).
- [Privacy policy](https://zerotrust.bz/privacy/) and
  [terms](https://zerotrust.bz/terms/).

## Support the project

The Zero-Trust apps are free and open source, built by one developer. If they're
useful to you, you can sponsor the work on
[GitHub Sponsors](https://github.com/sponsors/EdoSag), once or every month.
Sponsoring is a thank-you, not a purchase: it doesn't unlock features or change
your account. More on [zerotrust.bz/support](https://zerotrust.bz/support/#sponsor).

## License

Copyright (C) 2026 Edo Sagron (https://zerotrust.bz)

Zero-Trust is open source under the [GNU Affero General Public License v3.0](LICENSE)
(AGPL-3.0-only), the same licence Signal uses.

- You may use, study, change and share the code, including in your own projects.
- If you share a changed version, or run it for other people over a network, you must
  publish your full source code under the same licence.
- This program comes with no warranty; see the licence for details.

Third-party libraries keep their own licences; the app lists them under
Settings > Open-source licences.

### Name and logo

The AGPL covers the code, not the brand. "Zero-Trust", "ZT", the app names and icons are
reserved. If you publish a fork, give it a different name and icon so nobody mistakes it
for an official Zero-Trust app.

### Contributing

Pull requests are welcome. By sending one you agree that your contribution is licensed
under the AGPL-3.0 and that the copyright holder may also license it under other terms,
including commercially. This keeps the project able to offer paid plans and other licences.
