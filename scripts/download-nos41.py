#!/usr/bin/env python3
"""
High-Speed Parallel Downloader for Nothing OS 4.1 Stock Firmware Archives.
Downloads boot, firmware, and logical multi-part 7z archives using concurrent chunking.
"""

import os
import subprocess
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
import threading

BASE_URL = "https://github.com/spike0en/nothing_archive/releases/download/Pacman_B4.1-260928-1157"
TARGET_DIR = "/media/polymath/USRDATA/firmware/Pacman_B4.1-260928-1157"

FILES_TO_DOWNLOAD = [
    "Pacman_B4.1-260928-1157-image-boot.7z",
    "Pacman_B4.1-260928-1157-image-firmware.7z",
    "Pacman_B4.1-260928-1157-image-logical.7z.001",
    "Pacman_B4.1-260928-1157-image-logical.7z.002",
]

NUM_THREADS = 8

def resolve_url_and_size(url):
    req = urllib.request.Request(url, headers={"User-Agent": "curl/7.88.1"})
    opener = urllib.request.build_opener(urllib.request.HTTPRedirectHandler)
    with opener.open(req) as resp:
        final_url = resp.geturl()
        total_size = int(resp.headers.get("Content-Length", 0))
    return final_url, total_size

class ProgressTracker:
    def __init__(self, filename, total_size):
        self.filename = filename
        self.total_size = total_size
        self.downloaded = 0
        self.lock = threading.Lock()
        self.start_time = time.time()
        self.last_print = 0

    def update(self, count):
        with self.lock:
            self.downloaded += count
            now = time.time()
            if now - self.last_print >= 0.5 or self.downloaded == self.total_size:
                elapsed = now - self.start_time
                speed_mb = (self.downloaded / (1024 * 1024)) / elapsed if elapsed > 0 else 0
                pct = (self.downloaded / self.total_size) * 100 if self.total_size > 0 else 0
                rem_bytes = max(0, self.total_size - self.downloaded)
                eta_sec = (rem_bytes / (speed_mb * 1024 * 1024)) if speed_mb > 0 else 0
                sys.stdout.write(
                    f"\r[{self.filename[:22]:22}] {pct:5.1f}% | "
                    f"{self.downloaded / (1024**2):7.1f} / {self.total_size / (1024**2):7.1f} MB | "
                    f"{speed_mb:5.2f} MB/s | ETA: {int(eta_sec // 60):02d}:{int(eta_sec % 60):02d}  "
                )
                sys.stdout.flush()
                self.last_print = now

def download_chunk(url, fd, start_byte, end_byte, chunk_idx, tracker):
    max_retries = 5
    expected_len = end_byte - start_byte + 1
    for attempt in range(max_retries):
        written = 0
        try:
            req = urllib.request.Request(url, headers={
                "Range": f"bytes={start_byte}-{end_byte}",
                "User-Agent": "curl/7.88.1"
            })
            with urllib.request.urlopen(req, timeout=45) as resp:
                if resp.status != 206:
                    raise RuntimeError(f"Expected HTTP 206 Partial Content, got {resp.status}")

                curr_pos = start_byte
                buffer_size = 512 * 1024
                while written < expected_len:
                    to_read = min(buffer_size, expected_len - written)
                    data = resp.read(to_read)
                    if not data:
                        break
                    os.pwrite(fd, data, curr_pos)
                    curr_pos += len(data)
                    written += len(data)
                    tracker.update(len(data))

            if written != expected_len:
                raise RuntimeError(f"Short read: got {written}/{expected_len} bytes")
            return True
        except Exception as e:
            if written:
                tracker.update(-written)
            if attempt < max_retries - 1:
                time.sleep(1)
            else:
                print(f"\n[-] Chunk {chunk_idx} failed: {e}")
                return False

def download_file(filename, force=False):
    url = f"{BASE_URL}/{filename}"
    out_path = os.path.join(TARGET_DIR, filename)
    part_path = f"{out_path}.part"
    print(f"\n[*] Resolving {filename}...")
    final_url, total_size = resolve_url_and_size(url)

    if not force and os.path.exists(out_path) and os.path.getsize(out_path) == total_size:
        print(f"[+] {filename} already present ({total_size:,} bytes). Skipping.")
        return True

    print(f"[+] Total size: {total_size / (1024**2):.1f} MB ({total_size:,} bytes)")

    if os.path.exists(part_path):
        os.remove(part_path)

    fd = os.open(part_path, os.O_RDWR | os.O_CREAT | os.O_TRUNC, 0o644)
    os.ftruncate(fd, total_size)
    tracker = ProgressTracker(filename, total_size)

    threads = min(NUM_THREADS, max(1, total_size // (5 * 1024 * 1024)))
    chunk_size = total_size // threads
    chunks = []
    for i in range(threads):
        start = i * chunk_size
        end = total_size - 1 if i == threads - 1 else (i + 1) * chunk_size - 1
        chunks.append((i, start, end))

    start_time = time.time()
    try:
        with ThreadPoolExecutor(max_workers=threads) as executor:
            futures = [
                executor.submit(download_chunk, final_url, fd, start, end, idx, tracker)
                for idx, start, end in chunks
            ]
            results = [f.result() for f in as_completed(futures)]
    finally:
        os.close(fd)

    print()
    if all(results) and os.path.getsize(part_path) == total_size:
        os.replace(part_path, out_path)
        print(f"[SUCCESS] {filename} downloaded in {int(time.time() - start_time)}s.")
        return True
    else:
        if os.path.exists(part_path):
            os.remove(part_path)
        print(f"[-] FAILED {filename}.")
        return False

def verify_7z_archives():
    """Verify integrity of downloaded 7z archives (including split .001/.002 volumes)."""
    archives = [
        "Pacman_B4.1-260928-1157-image-boot.7z",
        "Pacman_B4.1-260928-1157-image-firmware.7z",
        "Pacman_B4.1-260928-1157-image-logical.7z.001",
    ]
    failed = []
    for archive in archives:
        path = os.path.join(TARGET_DIR, archive)
        print(f"[*] Verifying {archive} via 7z t...")
        proc = subprocess.run(["7z", "t", path], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if proc.returncode != 0:
            print(f"[-] Integrity check FAILED for {archive}")
            failed.append(archive)
        else:
            print(f"[+] {archive} integrity OK.")
    return failed

def main():
    os.makedirs(TARGET_DIR, exist_ok=True)
    print("====================================================================")
    print(" Nothing OS 4.1 Stock Firmware Downloader (Nothing Phone 2a)")
    print(f" Target Directory: {TARGET_DIR}")
    print("====================================================================")

    for filename in FILES_TO_DOWNLOAD:
        if not download_file(filename):
            print(f"[-] Aborting due to download failure on {filename}")
            sys.exit(1)

    failed = verify_7z_archives()
    if failed:
        print("[!] Re-downloading failed archive group(s)...")
        for archive in failed:
            if archive.endswith(".001"):
                targets = [f for f in FILES_TO_DOWNLOAD if ".7z." in f]
            else:
                targets = [archive]
            for f in targets:
                if not download_file(f, force=True):
                    sys.exit(1)
        if verify_7z_archives():
            print("[-] Archive verification still failing after retry.")
            sys.exit(1)

    print("\n====================================================================")
    print(" [ALL DOWNLOADS COMPLETE & VERIFIED]")
    print(" Next step: Extract 7z archives and verify SHA-256 partition images.")
    print("====================================================================")

if __name__ == "__main__":
    main()
