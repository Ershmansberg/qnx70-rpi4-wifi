#!/bin/sh
export PATH=/proc/boot:/bin:/usr/bin:/sbin:/usr/sbin
export LD_LIBRARY_PATH=/proc/boot:/lib:/usr/lib:/lib/dll

exec >> /dev/shmem/wifi.log 2>&1
echo "=== WiFi start (QNX 7.0) ==="
date 2>&1

if [ ! -e /etc/firmware/brcmfmac43455-sdio.bin ]; then
    echo "WiFi: no firmware in /etc/firmware"
    exit 0
fi

if /bin/mount -T io-pkt -o fwdir=/etc/firmware,conf=/etc/wifi.conf,verbose=1 /lib/dll/devnp-bwfm.so; then
    echo "WiFi: bwfm driver loaded"
else
    echo "WiFi: mount -T io-pkt devnp-bwfm.so failed"
fi

i=0
while [ $i -lt 20 ]; do
    if /sbin/ifconfig bwfm0 >/dev/null 2>&1; then
        echo "WiFi: bwfm0 present after $i s"
        break
    fi
    sleep 1
    i=$((i+1))
done
/sbin/ifconfig bwfm0 up
# QNX 7.0 io-pkt: when Ethernet and WiFi share one subnet, ARP input drops
# requests seen on the second interface unless the incoming interface belongs
# to more than one FIB. Adding FIB 1 keeps FIB 0 but lets ARP fall through to
# an empty FIB and answer on bwfm0.
/sbin/ifconfig bwfm0 addfib 1
i=0
while [ $i -lt 30 ]; do
    if /sbin/ifconfig bwfm0 2>/dev/null | grep "status: active" >/dev/null 2>&1; then
        echo "WiFi: joined after $i s"
        break
    fi
    sleep 1
    i=$((i+1))
done
/sbin/ifconfig bwfm0

rm -f /dev/shmem/dhclient-wifi.leases /dev/shmem/dhclient-wifi.pid /dev/shmem/dhclient-wifi.out
/sbin/dhclient -m -lf /dev/shmem/dhclient-wifi.leases -pf /dev/shmem/dhclient-wifi.pid -nw -sf /sbin/dhclient-script-wifi bwfm0 > /dev/shmem/dhclient-wifi.out 2>&1

WIFI_IP=
i=0
while [ $i -lt 30 ]; do
    sleep 1
    WIFI_IP=$(/sbin/ifconfig bwfm0 | grep 'inet ' | grep -v 'inet 0.0.0.0' | cut -d' ' -f2 | head -1)
    if [ -n "$WIFI_IP" ]; then
        echo "WiFi: DHCP bwfm0 $WIFI_IP"
        break
    fi
    i=$((i+1))
done
if [ -z "$WIFI_IP" ]; then
    echo "WiFi: DHCP failed"
fi
/sbin/ifconfig bwfm0
cat /dev/shmem/dhclient-wifi.out
echo "=== WiFi start done ==="
