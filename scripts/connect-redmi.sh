#!/usr/bin/env bash
# ==============================================================================
# Auto-Connect Script for Xiaomi Redmi 12C (192.168.0.105)
# Automatically re-establishes ADB over Wi-Fi without manual pairing codes.
# ==============================================================================
set -e

IP="192.168.0.105"

echo "[*] Checking if ADB is already reachable on standard port 5555..."
if adb connect "$IP:5555" 2>&1 | grep -q "connected to"; then
    echo "[+] Successfully connected to $IP:5555!"
    exit 0
fi

echo "[*] Port 5555 offline. Scanning for active Wireless Debugging port..."
ACTIVE_PORT=$(python3 -c "
import socket
from concurrent.futures import ThreadPoolExecutor

target = '$IP'
def check(p):
    s = socket.socket()
    s.settimeout(0.1)
    try:
        if s.connect_ex((target, p)) == 0:
            return p
    except:
        pass
    finally:
        s.close()
    return None

with ThreadPoolExecutor(max_workers=200) as ex:
    for res in ex.map(check, range(30000, 50000)):
        if res:
            print(res)
            break
")

if [ -n "$ACTIVE_PORT" ]; then
    echo "[+] Found Wireless Debugging port: $ACTIVE_PORT"
    adb connect "$IP:$ACTIVE_PORT"
    echo "[*] Switching ADB back to permanent port 5555..."
    adb -s "$IP:$ACTIVE_PORT" tcpip 5555
    sleep 2
    adb connect "$IP:5555"
    adb disconnect "$IP:$ACTIVE_PORT" 2>/dev/null || true
    echo "[+] Connected permanently to $IP:5555!"
else
    echo "[-] No Wireless Debugging port found. Make sure 'Wireless debugging' toggle is ON in Developer options."
    exit 1
fi
