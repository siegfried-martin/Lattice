#!/usr/bin/env python3
"""Runs the simulation's tests a case to a process, as many at once as there are cores: tests.py sim/build/dev/lattice-tests"""

import concurrent.futures
import os
import re
import subprocess
import sys


def main() -> int:
    tests = sys.argv[1]
    count = int(subprocess.run([tests, "-c", "--no-version"], capture_output=True, text=True, check=True).stdout.split()[-1])

    def one(i: int) -> subprocess.CompletedProcess:
        return subprocess.run([tests, "--no-version", f"--first={i}", f"--last={i}"], capture_output=True, text=True)

    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        ran = list(pool.map(one, range(1, count + 1)))
    failed = [r for r in ran if r.returncode != 0]
    for r in failed:
        print(r.stdout + r.stderr)
    checked = sum(int(n) for r in ran for n in re.findall(r"assertions: *(\d+)", r.stdout))
    print(f"sim tests: {len(failed)} of {count} failed" if failed or count == 0 else f"sim tests: ok, {count} cases, {checked} assertions")
    return 1 if failed or count == 0 else 0


if __name__ == "__main__":
    sys.exit(main())
