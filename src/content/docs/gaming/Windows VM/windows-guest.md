---
title: "Windows guest"
---

Windows 11 Pro (build 26100) with the QEMU guest agent from the virtio-win ISO. Everything on this page was done from the host through the agent. Doing it by hand inside Windows works the same way.

## Running commands in the guest

[`qga`](https://github.com/tahmidul612/arch-config/blob/main/tools/win11-vm/qga/src/main.rs) talks to the guest agent through libvirt directly. `qga exec` sends a PowerShell script through `guest-exec`, prints its output, then `[exit N]` on stderr, and exits with the script's exit code. Build and install it once (the [resmon installer](https://github.com/tahmidul612/arch-config/blob/main/tools/resmon/install.sh) does this too):

```bash
cargo build --release --manifest-path tools/Cargo.toml -p qga
install -Dm755 -t ~/.local/bin tools/target/release/qga
qga exec 120 <<'EOF'
Get-CimInstance Win32_VideoController | Select Name, DriverVersion, Status
EOF
```

Check it: `qga exec <<<'$PSVersionTable.PSVersion'` prints the guest's PowerShell version and `[exit 0]`. `--vm <name>` (or `$VM`) picks another domain; the default is `win11`.

What to know about it:

- The script runs as **SYSTEM in session 0**. It cannot see the desktop: no windows, no screenshots, and XInput shows no controllers from there. For anything that needs the logged-in desktop, register a scheduled task with an `Interactive` principal for the Windows user and start it (the `IdleShutdown` task below is an example).
- Output can contain PowerShell CLIXML progress records; filter lines starting with `#< CLIXML` and `<Objs`.
- Large scripts fail with "Unable to encode message payload". Upload the `.ps1` with `qga push` and run the file instead.
- In Windows PowerShell 5.1, a hex literal like `0x80000000` is a negative Int32. Write `[uint32]2147483648`.

### Copying files

| Direction | Tool | Chunk size | Measured |
| --- | --- | --- | --- |
| Host → guest | `qga push <host file> <guest path>` | 64 KiB | ~28 MB/s |
| Guest → host | `qga pull <guest path> <host file>` | 1 MiB | ~37 MB/s |

Measured on 2026-11-22 with a 200 MB random file; the sha256 matched after the round trip. `qga pull` writes `<host file>.part` and renames it when the copy is complete.

Larger chunks fail. A 1 MiB write hangs the Windows agent and leaks the file handle, which keeps that file name locked until the guest reboots. 4 MiB exceeds libvirt's RPC limit, and 16 MiB reads time out. Check the hash on both sides after a big copy (`sha256sum` and `Get-FileHash`).

## Intel graphics driver

Once the [iGPU is in the VM](/gaming/windows-vm/vm-definition/#igpu-passthrough), Windows shows it as "Video Controller" with no driver. Windows Update offers *Intel Corporation Display Driver Update (32.0.101.7088)*.

1. Install it from Windows Update. Through the WU COM API this reported `0x80240016`; the cause was never found. The downloaded package was then installed with:

    ```powershell
    pnputil /add-driver C:\Windows\SoftwareDistribution\Download\Install\iigd_dch.inf /install
    ```

    pnputil answered "Already exists in the system", so it is unclear which of the two actually installed it.

2. Check: `Get-PnpDevice -Class Display` lists **Intel(R) UHD Graphics 770** with status OK. There is no Code 43.
3. **Fully stop and start the VM** ([how](/gaming/windows-vm/vm-definition/#restarting-so-changes-apply)). Until then Windows does not detect the monitor on the iGPU's HDMI port, even with the driver loaded. After the restart it showed up as "LG HDR 4K" on HDMI.

## PS Remote Play 8.5, patched

Use **8.5.0.08070**, patched to report itself as 9.5. Remote Play 9.5 crashes on launch in this VM (`0xc0000005`, see [Troubleshooting](/gaming/windows-vm/troubleshooting/#remote-play-closes-right-after-it-opens)). Sony has replaced the live 8.5 MSI with a 1-byte file, so it comes from the Internet Archive. It is still Sony-signed, which you check before installing.

1. Download the MSI and check the signature:

    ```powershell
    $d = 'C:\Users\Public\Downloads\psrp-setup'; New-Item -ItemType Directory -Force $d | Out-Null
    $m = "$d\RemotePlayInstaller_8.5.0.08070_x64.msi"
    Invoke-WebRequest 'https://web.archive.org/web/20260320131233id_/https://remoteplay.dl.playstation.net/remoteplay/module/win/RemotePlayInstaller_8.5.0.08070_x64.msi' -OutFile $m -UseBasicParsing
    $s = Get-AuthenticodeSignature $m; $s.Status; $s.SignerCertificate.Subject   # Valid, Sony Interactive Entertainment
    ```

    Stop if it is not `Valid` and signed by Sony. The file is 19,881,984 bytes.

2. Uninstall any other Remote Play version, then install:

    ```powershell
    Start-Process msiexec -ArgumentList "/i `"$m`" /qn /norestart" -Wait
    ```

3. Download the [xeropresence/remoteplay-version-patcher v1.0.4](https://github.com/xeropresence/remoteplay-version-patcher/releases/tag/v1.0.4) and check its hash. It is unsigned.

    ```powershell
    $p = "$d\remoteplay-version-patcher.exe"
    Invoke-WebRequest 'https://github.com/xeropresence/remoteplay-version-patcher/releases/download/v1.0.4/remoteplay-version-patcher-v1.0.4.exe' -OutFile $p -UseBasicParsing
    (Get-FileHash $p).Hash -eq '97A2483FB56EBDF632F274E27E69E72BFF8F0C9D7B2564D80F34ED03E0CD4A38'
    ```

4. Copy `C:\Program Files (x86)\Sony\PS Remote Play\RemotePlay.exe` somewhere safe, then run the patcher as administrator. It patches the installed exe and waits for a key press. Run without a console, it crashes at that prompt, but by then the patch is already applied.
5. Check: `(Get-Item 'C:\Program Files (x86)\Sony\PS Remote Play\RemotePlay.exe').VersionInfo.FileVersion` is Sony's current version (the patcher reads it from Sony's [`rp-version-win.json`](https://remoteplay.dl.playstation.net/remoteplay/module/win/rp-version-win.json); `9.5.0.8040` in November 2026, `9.5.1.11260` since 2026-12-03). The exe no longer carries Sony's signature, which is expected.

Sign in with the PSN account and connect to the console over the internet as usual. No hosts-file block of Sony's update servers was added; it is only worth adding if the patched app starts losing its pairing.

:::caution[After Sony releases a new version]
When Sony publishes a newer Remote Play, the patched app makes you install it, and the new version crashes in this VM. Undo that by repeating steps 2 to 5 with the MSI already in `psrp-setup`: uninstall the new version, install 8.5 again, and run the patcher again, which stamps the new version number onto 8.5. This happened on 2026-12-03 (9.5.0 to 9.5.1.11260); 8.5 patched to 9.5.1 launches fine.
:::

:::tip[Connecting]
Close the phone's Remote Play session first; the console accepts one session at a time. Repeatedly connecting and disconnecting the remote console can leave it in a bad state, so make each connection count.
:::

### Game Bar and the PS button

The PS button on the [virtual DualShock 4](/gaming/windows-vm/input/#virtual-dualshock-4) is the Xbox/Guide button, and Windows hands it to Game Bar. The Xbox Game Bar app is not installed in this guest, so each time the DS4 attached (every time Remote Play opened) Windows showed "Get an app to open this 'ms-gamebar' link". [`no-gamebar-popup.ps1`](https://github.com/tahmidul612/arch-config/blob/main/tools/win11-vm/guest/no-gamebar-popup.ps1) stops it in two ways:

- it sets `UseNexusForGameBarEnabled = 0` for the Windows user ("Open Game Bar using this button on a controller" off);
- it registers do-nothing handlers for the `ms-gamebar`, `ms-gamebarservices` and `ms-gamingoverlay` links under `HKLM\SOFTWARE\Classes`, pointing at `systray.exe`, which exits at once. Any other trigger then opens nothing instead of the Open-With dialog.

What it does: removes the popup. Why both: an earlier fix set only the first value, and on 2026-11-22 the guest had it back at 1 with the popup showing. Install and run it through the guest agent (it runs as SYSTEM and finds the user from the `Display-lgonly` task, or pass `-User`):

```bash
qga exec <<<'New-Item -ItemType Directory C:\Tools\controller -Force | Out-Null'
qga push guest/no-gamebar-popup.ps1 'C:\Tools\controller\no-gamebar-popup.ps1'
qga exec <<<'& C:\Tools\controller\no-gamebar-popup.ps1'
```

Check it: the script prints `UseNexusForGameBarEnabled=0` and `True` for the three links. Opening `ms-gamebar://` in the user's session (`cmd /c start "" ms-gamebar://` from a task that runs as that user) then starts no `OpenWith` process, the process behind the dialog. Undo with `no-gamebar-popup.ps1 -Undo`. Tested on 2026-11-22: without the fix that link opened `OpenWith`, with it nothing; the DS4 re-attaching afterwards showed no dialog either. Not yet watched on screen over several sessions.

## Idle shutdown

The VM shuts itself down after an hour of nobody using it. [`idle-shutdown.ps1`](https://github.com/tahmidul612/arch-config/blob/main/tools/win11-vm/guest/idle-shutdown.ps1) checks once a minute. "Idle" means both conditions hold for 60 minutes:

- no keyboard or mouse input (`GetLastInputInfo`, which counts Deskflow and Looking Glass input), and
- network receive below 125 KB/s. A Remote Play stream keeps the NIC well above that, so controller-only play counts as activity.

It then runs `shutdown /s /t 300` with a warning. Cancel with `shutdown /a`; it then waits another full hour. Create `C:\Tools\idle-shutdown\inhibit` to pause it. It logs to `C:\Tools\idle-shutdown\idle-shutdown.log`.

Install it as the logged-in user (replace `<WINDOWS_USER>`):

```powershell
New-Item -ItemType Directory -Force C:\Tools\idle-shutdown | Out-Null
# copy idle-shutdown.ps1 there (qga push), then:
$a = New-ScheduledTaskAction -Execute powershell.exe -Argument '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\Tools\idle-shutdown\idle-shutdown.ps1 -IdleMinutes 60'
$t = New-ScheduledTaskTrigger -AtLogOn -User <WINDOWS_USER>
$s = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName IdleShutdown -Action $a -Trigger $t -Settings $s -Principal (New-ScheduledTaskPrincipal -UserId <WINDOWS_USER> -LogonType Interactive) -Force
Start-ScheduledTask IdleShutdown
```

Check: `Get-ScheduledTask IdleShutdown` is `Running`, and the log has a `start:` line and a `status:` line every 15 minutes. Change the timeout by editing `-IdleMinutes` in the task.

:::note[Why not Windows' own idle trigger]
The VM had a task `ShutdownOnInactivity` using Task Scheduler's idle trigger. Windows 8 and later ignore the trigger's idle duration, so it fired a few minutes after boot, and it did not count controller play as activity. It is disabled. Whether the new task behaves right over days of real use has not been observed yet.
:::

The VM has no sleep or hibernate, so Windows' own sleep timer does nothing.
