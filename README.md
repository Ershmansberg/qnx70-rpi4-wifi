# QNX 7.0 Raspberry Pi 4 WiFi Driver (BCM43455 SDIO, io-pkt)

WiFi driver for the Broadcom BCM43455 (CYW43455) SDIO chip on Raspberry Pi 4
(BCM2711), built for QNX Neutrino 7.0 (`aarch64le`) and the QNX `io-pkt`
network stack. On QNX 7.0 both Ethernet (`genet0`) and WiFi (`bwfm0`) run on
the same io-pkt stack; this package contains the NetBSD `bwfm(4)` driver with a
polled BCM2711 SDHCI host, probe/firmware-load utilities, DHCP scripts and
example integration scripts.

QNX SDK binaries, headers, firmware, logs and prebuilt artifacts are not
included.

## Files

- `src/sdhc.c`, `src/sdhc.h` — polled SDHCI host for the Arasan SDIO controller
  at `0xfe300000`, GPIO34–39 ALT3, WL_ON expgpio 1, clock setup and PIO
  transfers.
- `src/wifi-probe.c` — SDIO/CYW43455 probe utility.
- `src/wifi-fwload.c`, `src/bwfm_chip.c`, `src/fwcompat.h` — CYW43455 firmware
  load tool and compatibility layer.
- `src/bwfm/` — NetBSD `bwfm` sources and QNX io-pkt glue (`if_bwfm_qnx.c`,
  `bwfm_qnx.c`, `bwfm_qnx.h`, headers).
- `scripts/wifi_start.sh` — example WiFi bring-up for QNX 7.0; includes the
  `ifconfig bwfm0 addfib 1` workaround for dual-interface same-subnet ARP.
- `scripts/dhclient-script`, `scripts/dhclient-script-wifi` — DHCP scripts that
  skip re-running `ifconfig` on renew when the address is already configured.
- `scripts/net_start.sh` — example Ethernet/io-pkt DHCP startup.
- `wifi.conf.example` — configuration template; real `wifi.conf` is private.
- `build-wifi.ps1` — standalone build script.
- `LICENSE`, `NOTICE` — Apache-2.0 license and provenance notes.

## Build

Requirements:
- QNX host tools with AArch64 GCC (for example QNX SDP 7.1 host compiler);
- QNX 7.0 `target\qnx7` headers/libraries (`aarch64le/usr/include/io-pkt`,
  `libnetdrvrS.a`, `libdrvrS.a`, `libcacheS.a`);
- PowerShell 5+.

```powershell
.\build-wifi.ps1 -HostRoot C:\qnx710 -TargetRoot C:\qnx700\target\qnx7
```

`HostRoot` can be the SDP root or its host directory; `TargetRoot` can be the
QNX 7.0 `target\qnx7` directory (or its parent). Environment variables
`QNX710_HOST_ROOT` / `QNX700_TARGET_ROOT` are used when arguments are omitted.

Outputs in `out/`: `devnp-bwfm.so`, `wifi-probe`, `wifi-fwload` (logs in
`out/logs/`; `out/` is gitignored).

## Firmware and configuration

Firmware is not included. Provide the three BCM43455 files from your
Broadcom/Raspberry Pi firmware package (for example the `linux-firmware`
`brcm/brcmfmac43455-sdio.*` files):

- `/etc/firmware/brcmfmac43455-sdio.bin`
- `/etc/firmware/brcmfmac43455-sdio.txt`
- `/etc/firmware/brcmfmac43455-sdio.clm_blob`

Copy `wifi.conf.example` to `/etc/wifi.conf` (mode 0600) and fill in your WPA2
SSID/passphrase. WPA2 is handled by the `bwfm` firmware supplicant through the
driver option `conf=<path>`.

## Usage on QNX 7.0

1. Start the stock `io-pkt-v6-hc` with your Ethernet driver (for example
   `io-pkt-v6-hc -d genet &`) and bring up `genet0` with DHCP.
2. Copy `devnp-bwfm.so` to `/lib/dll/`, the firmware files to
   `/etc/firmware/`, `wifi.conf` to `/etc/wifi.conf`, and the scripts to
   `/sbin/` (or adapt paths in `scripts/wifi_start.sh`).
3. Load and start WiFi:

```sh
mount -T io-pkt -o fwdir=/etc/firmware,conf=/etc/wifi.conf,verbose=1 \
    /lib/dll/devnp-bwfm.so
ifconfig bwfm0 up
ifconfig bwfm0 addfib 1
```

Why `addfib 1`: with Ethernet and WiFi in the same subnet in one io-pkt stack,
QNX 7.0's ARP input rejects ARP requests seen on the second interface when the
sender's ARP entry belongs to the first interface (`... on bwfm0 tried to
write arp info ... on genet0`). Adding FIB 1 to `bwfm0` makes ARP input fall
through to the unused FIB and answer on `bwfm0`.

4. Run DHCP on `bwfm0`:

```sh
dhclient -m -lf /dev/shmem/dhclient-wifi.leases \
    -pf /dev/shmem/dhclient-wifi.pid -nw \
    -sf /sbin/dhclient-script-wifi bwfm0
```

5. The DHCP scripts deliberately avoid repeating `ifconfig inet ...` during
   renew when the address is already present, avoiding the QNX
   `SIOCAIFADDR: File exists` error that can drop the primary address once two
   interfaces share a subnet.

## Verified configuration

Tested on Raspberry Pi 4 running QNX Neutrino 7.0 (`aarch64le`):
- BCM43455 chip ID `0x15264345`, firmware `7.45.234`;
- SDHCI `0xfe300000`, IRQ 158, GPIO34–39 ALT3, 250 MHz base clock, PIO;
- Ethernet DHCP and WiFi DHCP active simultaneously, ping 0% loss, SSH over
  both interfaces, DHCP renew stable (`bwfm0 fibmask = 3`);
- example startup uses `io-pkt`/Genet from the board's existing QNX 7.0 BSP.

## License

Apache License 2.0 (`LICENSE`). Portions and third-party notices are described
in `NOTICE`; NetBSD/OpenBSD `bwfm` files retain their original ISC/BSD headers.
