{ pkgs, ... }:

# Headless macOS VM (QEMU/KVM + OpenCore from OSX-KVM) for iMessage forwarding.
#
# State lives in /var/lib/macos-vm:
#   mac_hdd.qcow2   macOS system disk
#   OVMF_VARS.fd    UEFI NVRAM (startup disk, SIP state, ...)
#   smbios.env      generated serial/MLB/UUID/MAC; keep stable or iMessage re-registers
#   BaseSystem.img  macOS installer; delete after installing to detach it
#   shutdown_key    SSH key the service uses to shut macOS down cleanly
#   guest_authorized_key  line to append to the guest's ~/.ssh/authorized_keys
#
# Access (localhost only):
#   VNC  127.0.0.1:5901  (console; used for the initial install)
#   SSH  127.0.0.1:2222  (after enabling Remote Login in macOS)
#   1234 127.0.0.1:1234  (BlueBubbles server default port)

let
  macosVersion = "sequoia"; # fetch-macOS-v2.py --shortname
  smbiosModel = "iMac19,1"; # matches OSX-KVM's config.plist
  memoryMiB = 8192;
  diskSize = "128G";
  vncDisplay = 1; # 5900 + display
  sshPort = 2222;
  forwardedPorts = [ 1234 ];
  guestUser = "yoops"; # macOS account the shutdown key logs into

  stateDir = "/var/lib/macos-vm";
  runDir = "/run/macos-vm";

  osx-kvm = pkgs.fetchFromGitHub {
    owner = "kholia";
    repo = "OSX-KVM";
    rev = "4c378a4b5e0b219783683012bec680325eb40719";
    fetchSubmodules = true; # resources/OcBinaryData (OpenCanopy picker assets)
    hash = "sha256-v4X+vG/Ho5lyydJBKL1klqnCDPY34PT1b6Lyr7KO1Xs=";
  };

  # Only used for macserial (unique SMBIOS serials for iMessage).
  opencore-pkg = pkgs.fetchzip {
    url = "https://github.com/acidanthera/OpenCorePkg/releases/download/1.0.8/OpenCore-1.0.8-RELEASE.zip";
    stripRoot = false;
    hash = "sha256-9vAO8SrJNofScQ3XjTe4oH3eMcwKx7viavsNjSJB2Iw=";
  };

  # GPT disk with a FAT32 ESP holding OSX-KVM's OpenCore EFI tree. config.plist
  # is added at service start because it carries the per-machine serials.
  opencoreEsp = pkgs.runCommand "macos-vm-opencore-esp.img" {
    nativeBuildInputs = [ pkgs.gptfdisk pkgs.mtools ];
  } ''
    cp -r --no-preserve=mode ${osx-kvm}/OpenCore/EFI EFI
    cp -r --no-preserve=mode ${osx-kvm}/resources/OcBinaryData/Resources/. EFI/OC/Resources/

    truncate -s 128M $out
    sgdisk -n 1:2048:260095 -t 1:ef00 -c 1:EFI $out
    mformat -i $out@@1M -F -T 258048 -v EFI ::
    mcopy -s -i $out@@1M EFI ::/
  '';

  # Edits the values in place so the rest of OSX-KVM's config.plist stays byte-identical.
  patchPlist = pkgs.writeText "macos-vm-patch-plist.py" ''
    import base64
    import os
    import re
    import sys

    src, dst = sys.argv[1:]
    with open(src) as f:
        text = f.read()
    rom = base64.b64encode(bytes.fromhex(os.environ["MAC"].replace(":", ""))).decode()
    for key, tag, value in [
        ("SystemProductName", "string", os.environ["MODEL"]),
        ("SystemSerialNumber", "string", os.environ["SERIAL"]),
        ("MLB", "string", os.environ["MLB"]),
        ("SystemUUID", "string", os.environ["UUID"]),
        ("ROM", "data", rom),
    ]:
        pattern = rf"(<key>{key}</key>\s*<{tag}>)[^<]*(</{tag}>)"
        text, n = re.subn(pattern, rf"\g<1>{value}\g<2>", text)
        if n != 1:
            sys.exit(f"config.plist: expected one {key}, found {n}")
    with open(dst, "w") as f:
        f.write(text)
  '';

  prepare = pkgs.writeShellScript "macos-vm-prepare" ''
    set -euo pipefail
    PATH=${pkgs.lib.makeBinPath (with pkgs; [ coreutils gawk e2fsprogs python3 dmg2img qemu_kvm mtools openssh ])}
    cd ${stateDir}

    # VM images on btrfs: disable copy-on-write for files created here.
    chattr +C . 2>/dev/null || true

    if [ ! -e smbios.env ]; then
      read -r serial _ mlb < <(${opencore-pkg}/Utilities/macserial/macserial.linux -m ${smbiosModel} -n 1 2>/dev/null)
      [ -n "$serial" ] && [ -n "$mlb" ]
      uuid=$(tr a-f A-F < /proc/sys/kernel/random/uuid)
      mac=$(od -An -N3 -tx1 /dev/urandom | awk '{ printf "A8:5C:2C:%s:%s:%s", toupper($1), toupper($2), toupper($3) }')
      printf 'MODEL=%s\nSERIAL=%s\nMLB=%s\nUUID=%s\nMAC=%s\n' \
        ${smbiosModel} "$serial" "$mlb" "$uuid" "$mac" > smbios.env.tmp
      mv smbios.env.tmp smbios.env
    fi

    [ -e OVMF_VARS.fd ] || install -m 600 ${osx-kvm}/OVMF_VARS-1920x1080.fd OVMF_VARS.fd

    # macOS ignores the ACPI power button (it sleeps instead), so stopping the
    # service shuts the guest down over SSH. The key is restricted to that command.
    if [ ! -e shutdown_key ]; then
      ssh-keygen -q -t ed25519 -N "" -C macos-vm-shutdown -f shutdown_key
    fi
    printf 'command="sudo -n /sbin/shutdown -h now",restrict %s\n' "$(cat shutdown_key.pub)" > guest_authorized_key

    # First boot: fetch the installer, then create the system disk.
    if [ ! -e mac_hdd.qcow2 ]; then
      if [ ! -e BaseSystem.img ]; then
        rm -rf download && mkdir download
        (cd download && python3 ${osx-kvm}/fetch-macOS-v2.py --shortname=${macosVersion})
        dmg2img -i download/BaseSystem.dmg download/BaseSystem.img
        mv download/BaseSystem.img BaseSystem.img
        rm -rf download
      fi
      qemu-img create -f qcow2 mac_hdd.qcow2.tmp ${diskSize}
      mv mac_hdd.qcow2.tmp mac_hdd.qcow2
    fi

    set -a; . ./smbios.env; set +a
    install -m 600 ${opencoreEsp} ${runDir}/OpenCore.img
    python3 ${patchPlist} ${osx-kvm}/OpenCore/config.plist ${runDir}/config.plist
    mcopy -i ${runDir}/OpenCore.img@@1M ${runDir}/config.plist ::/EFI/OC/config.plist
  '';

  hostfwds = pkgs.lib.concatMapStrings
    (p: ",hostfwd=tcp:127.0.0.1:${toString p}-:${toString p}") forwardedPorts;

  # Based on OSX-KVM's OpenCore-Boot.sh (Sequoia CPU line) and boot-macOS-headless.sh.
  run = pkgs.writeShellScript "macos-vm-run" ''
    set -euo pipefail
    . ${stateDir}/smbios.env

    installer=()
    if [ -e ${stateDir}/BaseSystem.img ]; then
      installer=(
        -device ide-hd,bus=sata.3,drive=InstallMedia
        -drive id=InstallMedia,if=none,file=${stateDir}/BaseSystem.img,format=raw
      )
    fi

    exec ${pkgs.qemu_kvm}/bin/qemu-system-x86_64 \
      -name macos-vm \
      -accel kvm \
      -m ${toString memoryMiB} \
      -cpu Skylake-Client,-hle,-rtm,kvm=on,vendor=GenuineIntel,+invtsc,vmware-cpuid-freq=on,+ssse3,+sse4.2,+popcnt,+avx,+aes,+xsave,+xsaveopt,check \
      -machine q35 \
      -smp 4,cores=2,sockets=1 \
      -device qemu-xhci,id=xhci \
      -device usb-kbd,bus=xhci.0 -device usb-tablet,bus=xhci.0 \
      -device usb-ehci,id=ehci \
      -device isa-applesmc,osk="ourhardworkbythesewordsguardedpleasedontsteal(c)AppleComputerInc" \
      -drive if=pflash,format=raw,readonly=on,file=${osx-kvm}/OVMF_CODE_4M.fd \
      -drive if=pflash,format=raw,file=${stateDir}/OVMF_VARS.fd \
      -smbios type=2 \
      -device ich9-ahci,id=sata \
      -drive id=OpenCoreBoot,if=none,format=raw,file=${runDir}/OpenCore.img \
      -device ide-hd,bus=sata.2,drive=OpenCoreBoot \
      "''${installer[@]}" \
      -drive id=MacHDD,if=none,file=${stateDir}/mac_hdd.qcow2,format=qcow2 \
      -device ide-hd,bus=sata.4,drive=MacHDD \
      -netdev user,id=net0,hostfwd=tcp:127.0.0.1:${toString sshPort}-:22${hostfwds} \
      -device vmxnet3,netdev=net0,id=net0,mac="$MAC" \
      -device vmware-svga \
      -display none \
      -vnc 127.0.0.1:${toString vncDisplay} \
      -monitor unix:${runDir}/monitor.sock,server,nowait
  '';

  # Clean guest shutdown over SSH; fall back to the ACPI power button. systemd
  # kills QEMU after TimeoutStopSec if the guest does not power off.
  stop = pkgs.writeShellScript "macos-vm-stop" ''
    if ! ${pkgs.coreutils}/bin/timeout 15 ${pkgs.openssh}/bin/ssh \
        -i ${stateDir}/shutdown_key -p ${toString sshPort} \
        -o BatchMode=yes -o ConnectTimeout=5 -o LogLevel=ERROR \
        -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        ${guestUser}@127.0.0.1; then
      echo system_powerdown | ${pkgs.socat}/bin/socat - UNIX-CONNECT:${runDir}/monitor.sock >/dev/null || exit 0
    fi
    while kill -0 "$MAINPID" 2>/dev/null; do sleep 1; done
  '';
in
{
  boot.kernelModules = [ "kvm-amd" ];
  # macOS touches MSRs KVM doesn't emulate; required per OSX-KVM (kvm_amd.conf).
  boot.extraModprobeConfig = ''
    options kvm ignore_msrs=1 report_ignored_msrs=0
  '';

  systemd.services.macos-vm = {
    description = "macOS VM (iMessage)";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    serviceConfig = {
      DynamicUser = true;
      SupplementaryGroups = [ "kvm" ];
      StateDirectory = "macos-vm";
      StateDirectoryMode = "0700";
      RuntimeDirectory = "macos-vm";
      RuntimeDirectoryMode = "0700";

      ExecStartPre = prepare;
      ExecStart = run;
      ExecStop = stop;
      TimeoutStartSec = "1h"; # first boot downloads the installer
      TimeoutStopSec = 60;
      Restart = "on-failure";
      RestartSec = 30;

      # Keep earlyoom/systemd-oomd from picking the VM first.
      OOMScoreAdjust = -500;
      ManagedOOMPreference = "avoid";
    };
  };
}
