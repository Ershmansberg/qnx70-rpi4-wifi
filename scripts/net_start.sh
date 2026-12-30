#!/bin/sh
export PATH=/proc/boot:/bin:/usr/bin:/sbin:/usr/sbin
export LD_LIBRARY_PATH=/proc/boot:/lib:/usr/lib:/lib/dll

# No RTC: set the clock before DHCP so the lease timers are not in 1970.
date 122812002026 2>&1

echo "=== Starting io-pkt (BCM2711 GENET) ==="
/sbin/io-pkt-v6-hc -d genet verbose=1 &
sleep 2
ifconfig genet0 up 2>&1

echo "=== DHCP on genet0 ==="
rm -f /dev/shmem/dhclient.leases /dev/shmem/dhclient.pid /dev/shmem/dhclient.out
/sbin/dhclient -m -lf /dev/shmem/dhclient.leases -pf /dev/shmem/dhclient.pid -nw -sf /sbin/dhclient-script genet0 > /dev/shmem/dhclient.out 2>&1
DHCP_IP=
i=0
while [ $i -lt 30 ]; do
    sleep 1
    DHCP_IP=$(ifconfig genet0 | grep 'inet ' | grep -v 'inet 0.0.0.0' | cut -d' ' -f2 | head -1)
    if [ -n "$DHCP_IP" ]; then
        break
    fi
    i=$((i + 1))
done
if [ -n "$DHCP_IP" ]; then
    echo "DHCP: genet0 $DHCP_IP"
else
    echo "DHCP failed: falling back to static 192.168.2.131"
    ifconfig genet0 inet 192.168.2.131 netmask 255.255.255.0 up 2>&1
    route add default 192.168.2.1 2>&1
fi
ifconfig -a 2>&1
cat /dev/shmem/dhclient.out 2>&1
echo "=== io-pkt started ==="
