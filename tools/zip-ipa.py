#!/usr/bin/env python3
"""Zip a Payload directory into an IPA, deflating on every core.

usage: zip-ipa.py <directory containing Payload> <output.ipa> [level 1-9]

An Instagram build is one 400 MB executable plus a few thousand small files, so
handing whole files to workers would leave most cores idle. Files are cut into
blocks instead. Each block is primed with the 32 KB before it and ends on a sync
flush, so the joined blocks form a single ordinary deflate stream.

Hidden files are left out because installd can reject an app that contains them.
"""

import os
import stat
import struct
import sys
import time
import zlib
from collections import deque
from concurrent.futures import ThreadPoolExecutor

BLOCK = 1 << 20
WINDOW = 32 << 10
MAX_PENDING = 256 << 20
ZIP32_LIMIT = 0xFFFFFFFF


def entries():
    for directory, subdirs, files in os.walk("Payload"):
        subdirs[:] = sorted(d for d in subdirs if not d.startswith("."))
        yield directory + "/"
        for name in subdirs:
            path = os.path.join(directory, name)
            if os.path.islink(path):
                yield path
        for name in sorted(files):
            if not name.startswith("."):
                yield os.path.join(directory, name)


def read(path, info):
    if stat.S_ISDIR(info.st_mode):
        return b""
    if stat.S_ISLNK(info.st_mode):
        return os.fsencode(os.readlink(path))
    with open(path, "rb") as handle:
        return handle.read()


def deflate(block, dictionary, last, level):
    args = (level, zlib.DEFLATED, -15, 9, zlib.Z_DEFAULT_STRATEGY)
    packer = zlib.compressobj(*args, dictionary) if dictionary else zlib.compressobj(*args)
    return packer.compress(block) + packer.flush(zlib.Z_FINISH if last else zlib.Z_SYNC_FLUSH)


def dos_time(timestamp):
    t = time.localtime(timestamp)
    if t.tm_year < 1980:
        return 0, (1 << 5) | 1
    return (t.tm_hour << 11) | (t.tm_min << 5) | (t.tm_sec // 2), ((t.tm_year - 1980) << 9) | (t.tm_mon << 5) | t.tm_mday


def write_zip(out, level):
    central = []
    queue = deque()
    pending = 0
    offset = 0
    workers = os.cpu_count() or 4

    with ThreadPoolExecutor(workers) as pool:

        def write_next():
            nonlocal pending, offset
            path, info, raw, crc, blocks = queue.popleft()
            size = len(raw)
            pending -= size
            parts = [block.result() for block in blocks]
            packed = sum(map(len, parts))
            method = 8
            if packed >= size:
                parts, packed, method = [raw], size, 0

            name = path.encode("utf-8")
            flags = 0 if name.isascii() else 0x800
            clock, date = dos_time(info.st_mtime)
            common = struct.pack("<HHHHHIIIHH", 20, flags, method, clock, date, crc, packed, size, len(name), 0)
            attributes = (info.st_mode << 16) | (0x10 if stat.S_ISDIR(info.st_mode) else 0)
            central.append(
                struct.pack("<IH", 0x02014B50, 0x031E) + common
                + struct.pack("<HHHII", 0, 0, 0, attributes, offset) + name
            )
            out.write(struct.pack("<I", 0x04034B50) + common + name)
            for part in parts:
                out.write(part)
            offset += 30 + len(name) + packed
            if offset > ZIP32_LIMIT:
                sys.exit("zip-ipa: the IPA is over 4 GB, which needs zip64")

        for path in entries():
            info = os.lstat(path.rstrip("/"))
            raw = read(path, info)
            size = len(raw)
            view = memoryview(raw)
            blocks = [
                pool.submit(deflate, view[i:i + BLOCK], bytes(view[max(0, i - WINDOW):i]), i + BLOCK >= size, level)
                for i in range(0, size, BLOCK)
            ]
            queue.append((path, info, raw, zlib.crc32(raw), blocks))
            pending += size
            while pending > MAX_PENDING and len(queue) > 1:
                write_next()
        while queue:
            write_next()

    if len(central) > 0xFFFF:
        sys.exit("zip-ipa: too many files for a zip without zip64")
    directory = b"".join(central)
    out.write(directory)
    out.write(struct.pack("<IHHHHIIH", 0x06054B50, 0, 0, len(central), len(central), len(directory), offset, 0))


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    output = os.path.abspath(sys.argv[2])
    level = int(sys.argv[3]) if len(sys.argv) == 4 else 6
    os.chdir(sys.argv[1])
    if not os.path.isdir("Payload"):
        sys.exit("zip-ipa: no Payload directory in " + sys.argv[1])

    # Renamed into place at the end so a failed run never leaves a broken IPA.
    partial = output + ".partial"
    try:
        with open(partial, "wb") as out:
            write_zip(out, level)
        os.replace(partial, output)
    finally:
        if os.path.exists(partial):
            os.remove(partial)


if __name__ == "__main__":
    main()
