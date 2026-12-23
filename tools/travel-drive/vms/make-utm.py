#!/usr/bin/env python3
"""Make 'Work VM.utm' (UTM 5, QEMU backend) around a qcow2 disk. Usage: make-utm.py DISK.qcow2 OUTDIR"""
import plistlib, shutil, sys, uuid
from pathlib import Path
disk, out = Path(sys.argv[1]), Path(sys.argv[2]) / "Work VM.utm"
(out / "Data").mkdir(parents=True)
# UTM saves a picture of the VM's screen here when it stops. A folder of that name makes the save fail, so nothing readable stays on the drive.
(out / "screenshot.png").mkdir(); (out / "screenshot.png" / "keep").write_text("This folder stops UTM saving a picture of the screen.\n")
shutil.copyfile(disk, out / "Data" / "work.qcow2")
cfg = {
    "Backend": "QEMU", "ConfigurationVersion": 4,
    "Information": {"Name": "Work VM", "UUID": str(uuid.uuid4()).upper(), "IconCustom": False, "Icon": "arch-linux",
                    "Notes": "Encrypted Arch Linux work desktop. See StartHere.html."},
    "System": {"Architecture": "aarch64", "Target": "virt", "CPU": "default", "CPUFlagsAdd": [], "CPUFlagsRemove": [],
               "CPUCount": 4, "ForceMulticore": False, "MemorySize": 4096, "JITCacheSize": 0},
    "QEMU": {"DebugLog": False, "UEFIBoot": True, "RNGDevice": True, "BalloonDevice": False, "TPMDevice": False, "Hypervisor": True,
             "TSO": False, "RTCLocalTime": False, "PS2Controller": False, "AdditionalArguments": []},
    "Input": {"UsbBusSupport": "3.0", "UsbSharing": False, "MaximumUsbShare": 3},
    # Isolation: no clipboard, no shared folder.
    "Sharing": {"DirectoryShareMode": "None", "DirectoryShareReadOnly": True, "ClipboardSharing": False},
    # Not a -gl display: UTM 5.0.9 with one froze the guest on full-screen video ("flip_done timed out").
    "Display": [{"Hardware": "virtio-ramfb", "DynamicResolution": True, "UpscalingFilter": "Linear", "DownscalingFilter": "Linear", "NativeResolution": False}],
    # NVMe stops UTM suspending the VM, which would write its memory and disk key to the drive.
    "Drive": [{"ImageName": "work.qcow2", "ImageType": "Disk", "Interface": "NVMe", "InterfaceVersion": 1, "Identifier": str(uuid.uuid4()).upper(), "ReadOnly": False}],
    "Network": [{"Mode": "Emulated", "Hardware": "virtio-net-pci", "MacAddress": "02:00:00:57:4F:52", "IsolateFromHost": False, "PortForward": []}],
    "Serial": [], "Sound": [{"Hardware": "intel-hda"}],
}
with open(out / "config.plist", "wb") as f: plistlib.dump(cfg, f)
print(out)
