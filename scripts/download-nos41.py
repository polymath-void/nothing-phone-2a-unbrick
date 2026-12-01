#!/usr/bin/env python3
"""
High-Speed Parallel Downloader for Nothing OS 4.1 Stock Firmware Archives.
Downloads boot, firmware, and logical multi-part 7z archives using concurrent chunking.
"""

import os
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
    for attempt in range(max_retries):
        try:
            req = urllib.request.Request(url, headers={
                "Range": f"bytes={start_byte}-{end_byte}",
                "User-Agent": "curl/7.88.1"
            })
            with urllib.request.urlopen(req, timeout=45) as resp:
                if resp.status not in (200, 206):
                    raise RuntimeError(f"Unexpected status code {resp.status}")
                
                curr_pos = start_byte
                buffer_size = 512 * 1024
                while True:
                    data = resp.read(buffer_size)
                    if not data:
                        break
                    os.pwrite(fd, data, curr_pos)
                    curr_pos += len(data)
                    tracker.update(len(data))
            return True
        except Exception as e:
            if attempt < max_retries - 1:
                time.sleep(1)
            else:
                print(f"\n[-] Chunk {chunk_idx} failed: {e}")
                return False

def download_file(filename):
    url = f"{BASE_URL}/{filename}"
    out_path = os.path.join(TARGET_DIR, filename)
    print(f"\n[*] Resolving {filename}...")
    final_url, total_size = resolve_url_and_size(url)
    
    if os.path.exists(out_path) and os.path.getsize(out_path) == total_size:
        print(f"[+] {filename} already fully downloaded ({total_size:,} bytes). Skipping.")
        return True

    print(f"[+] Total size: {total_size / (1024**2):.1f} MB ({total_size:,} bytes)")
    
    fd = os.open(out_path, os.O_RDWR | os.O_CREAT)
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
    if all(results):
        print(f"[SUCCESS] {filename} downloaded in {int(time.time() - start_time)}s.")
        return True
    else:
        print(f"[-] FAILED {filename}.")
        return False

def main():
    os.makedirs(TARGET_DIR, exist_ok=True)
    print("====================================================================")
    print(" Nothing OS 4.1 Stock Firmware Downloader (Nothing Phone 2a)")
    print(f" Target Directory: {TARGET_DIR}")
    print("====================================================================")
    
    for filename in FILES_TO_DOWNLOAD:
        success = download_file(filename)
        if not success:
            print(f"[-] Aborting due to download failure on {filename}")
            sys.exit(1)
            
    print("\n====================================================================")
    print(" [ALL DOWNLOADS COMPLETE]")
    print(" Next step: Extract 7z archives and verify SHA-256 partition images.")
    print("====================================================================")

if __name__ == "__main__":
    main()
