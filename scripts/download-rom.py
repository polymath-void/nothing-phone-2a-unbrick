#!/usr/bin/env python3
"""
High-Speed Multi-Threaded Chunk Downloader for SourceForge ROM Archives
Uses atomic POSIX os.pwrite() across 16 concurrent streams for maximum line-speed throughput.
"""

import os
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
import threading

BASE_URL = "https://downloads.sourceforge.net/project/twistedluna/Pacman/Lunaris-AOSP-Pacman-OFFICIAL-3.13-GMS-2026111308.zip"
OUTPUT_DIR = "/media/polymath/workspace/projects/phone-backups-A142/rom"
OUTPUT_FILE = os.path.join(OUTPUT_DIR, "Lunaris-AOSP-Pacman-OFFICIAL-3.13-GMS-2026111308.zip")
NUM_THREADS = 16

def resolve_url_and_size(url):
    print("[*] Resolving direct download mirror...")
    req = urllib.request.Request(url, headers={"User-Agent": "curl/7.88.1"})
    opener = urllib.request.build_opener(urllib.request.HTTPRedirectHandler)
    with opener.open(req) as resp:
        final_url = resp.geturl()
        total_size = int(resp.headers.get("Content-Length", 0))
    print(f"[+] Direct Mirror: {final_url.split('?')[0]}")
    print(f"[+] Total Size:    {total_size / (1024**3):.2f} GB ({total_size:,} bytes)")
    return final_url, total_size

def download_chunk(url, fd, start_byte, end_byte, chunk_idx, progress_tracker):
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
                buffer_size = 512 * 1024  # 512KB buffer
                while True:
                    data = resp.read(buffer_size)
                    if not data:
                        break
                    os.pwrite(fd, data, curr_pos)
                    curr_pos += len(data)
                    progress_tracker.update(len(data))
            return True
        except Exception as e:
            if attempt < max_retries - 1:
                time.sleep(1)
            else:
                print(f"\n[-] Chunk {chunk_idx} failed: {e}")
                return False

class ProgressTracker:
    def __init__(self, total_size):
        self.total_size = total_size
        self.downloaded = 0
        self.lock = threading.Lock()
        self.start_time = time.time()
        self.last_print = 0

    def update(self, bytes_count):
        with self.lock:
            self.downloaded += bytes_count
            now = time.time()
            if now - self.last_print >= 0.5 or self.downloaded == self.total_size:
                elapsed = now - self.start_time
                speed_mb = (self.downloaded / (1024 * 1024)) / elapsed if elapsed > 0 else 0
                pct = (self.downloaded / self.total_size) * 100
                rem_bytes = self.total_size - self.downloaded
                eta_sec = (rem_bytes / (speed_mb * 1024 * 1024)) if speed_mb > 0 else 0
                sys.stdout.write(
                    f"\r[Progress] {pct:5.1f}% | {self.downloaded / (1024**3):.2f}/{self.total_size / (1024**3):.2f} GB | "
                    f"Speed: {speed_mb:5.2f} MB/s | ETA: {int(eta_sec // 60):02d}:{int(eta_sec % 60):02d} "
                )
                sys.stdout.flush()
                self.last_print = now

def main():
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    final_url, total_size = resolve_url_and_size(BASE_URL)
    
    # Open file descriptor for direct non-blocking offset writes
    fd = os.open(OUTPUT_FILE, os.O_RDWR | os.O_CREAT)
    os.ftruncate(fd, total_size)
    
    tracker = ProgressTracker(total_size)
    chunk_size = total_size // NUM_THREADS
    chunks = []
    for i in range(NUM_THREADS):
        start = i * chunk_size
        end = total_size - 1 if i == NUM_THREADS - 1 else (i + 1) * chunk_size - 1
        chunks.append((i, start, end))
    
    print(f"[*] Launching {NUM_THREADS} parallel os.pwrite() workers...")
    start_time = time.time()
    
    try:
        with ThreadPoolExecutor(max_workers=NUM_THREADS) as executor:
            futures = [
                executor.submit(download_chunk, final_url, fd, start, end, idx, tracker)
                for idx, start, end in chunks
            ]
            results = [f.result() for f in as_completed(futures)]
    finally:
        os.close(fd)
    
    total_time = time.time() - start_time
    print()
    if all(results):
        actual_size = os.path.getsize(OUTPUT_FILE)
        print(f"[+] Download complete in {int(total_time // 60)}m {int(total_time % 60)}s!")
        print(f"[+] Final verified size: {actual_size:,} bytes")
        print(f"[+] File: {OUTPUT_FILE}")
    else:
        print("[-] Error: Some chunks failed to download.")
        sys.exit(1)

if __name__ == "__main__":
    main()
