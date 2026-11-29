#!/usr/bin/env python3
"""System information for the About page of the Settings window, as JSON.

Standard library only. A value that can't be read is left out, so the page
shows "-" for it instead of failing. No serial numbers or network addresses.
"""
import glob
import json
import os
import platform
import re
import shutil
import subprocess
import time


def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


def run(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=5,
                              check=True).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def os_name():
    values = dict(line.split("=", 1) for line in read("/etc/os-release").splitlines() if "=" in line)
    return values.get("PRETTY_NAME", "").strip('"')


def cpu():
    match = re.search(r"^model name\s*:\s*(.+)$", read("/proc/cpuinfo"), re.M)
    if not match:
        return ""
    name = re.sub(r"\((R|TM)\)", "", match.group(1))
    return "%s  ·  %d threads" % (" ".join(name.split()), os.cpu_count() or 1)


def gpus():
    found = []
    for line in run("lspci", "-mm").splitlines():
        fields = re.findall(r'"([^"]*)"', line)
        if len(fields) >= 3 and re.search("VGA|3D|Display", fields[0]):
            vendor = fields[1].replace(" Corporation", "")
            # prefer the marketing name in [brackets] when there is one
            bracket = re.search(r"\[(.+)\]", fields[2])
            name = bracket.group(1) if bracket else fields[2]
            found.append(name if name.startswith(vendor) else "%s %s" % (vendor, name))
    return found


def model():
    vendor = read("/sys/class/dmi/id/sys_vendor")
    # Lenovo puts the readable name in product_version, others in product_name
    name = read("/sys/class/dmi/id/product_version" if vendor == "LENOVO"
                else "/sys/class/dmi/id/product_name")
    return " ".join(p for p in (vendor.title() if vendor.isupper() else vendor, name) if p)


def memory():
    values = {k: int(v.split()[0]) * 1024 for k, v in
              (line.split(":", 1) for line in read("/proc/meminfo").splitlines())}
    total = values.get("MemTotal", 0)
    swap = values.get("SwapTotal", 0)
    return ({"used": total - values.get("MemAvailable", 0), "total": total},
            {"used": swap - values.get("SwapFree", 0), "total": swap})


def disk():
    usage = shutil.disk_usage("/")
    return {"used": usage.used, "total": usage.total}


def battery():
    for path in sorted(glob.glob("/sys/class/power_supply/BAT*")):
        for kind in ("energy", "charge"):
            full = read(path + "/%s_full" % kind)
            design = read(path + "/%s_full_design" % kind)
            if full.isdigit() and design.isdigit() and int(design) > 0:
                cycles = read(path + "/cycle_count")
                return {"health": round(100 * int(full) / int(design)),
                        "cycles": int(cycles) if cycles.isdigit() and int(cycles) > 0 else None}
    return None


def displays():
    try:
        monitors = json.loads(run("hyprctl", "monitors", "-j") or "[]")
    except ValueError:
        return []
    return [{"name": m["name"], "model": m.get("model", ""),
             "mode": "%d × %d @ %d Hz" % (m["width"], m["height"], round(m["refreshRate"]))}
            for m in monitors]


def setup_version():
    # this file is a stow link into the repo
    repo = os.path.dirname(os.path.realpath(__file__))
    return run("git", "-C", repo, "log", "-1", "--format=%h  ·  %cd", "--date=format:%d %b %Y")


def installed():
    # the root filesystem's creation time is the day this system was installed
    born = run("stat", "-c", "%W", "/")
    return int(born) if born.isdigit() and int(born) > 0 else None


def main():
    mem, swap = memory()
    packages = run("rpm", "-qa", "--qf", "x\n")
    hypr = re.search(r"Hyprland (\S+)", run("Hyprland", "--version"))
    quickshell = re.search(r"quickshell (\S+?),", run("qs", "--version"), re.I)
    info = {
        "os": os_name(),
        "user": "%s@%s" % (os.environ.get("USER", ""), platform.node()),
        "installed": installed(),
        "uptime": int(float(read("/proc/uptime").split()[0] or 0)),
        "now": int(time.time()),
        "kernel": platform.release(),
        "hyprland": hypr.group(1) if hypr else "",
        "quickshell": quickshell.group(1) if quickshell else "",
        "setup": setup_version(),
        "packages": len(packages.splitlines()),
        "model": model(),
        "cpu": cpu(),
        "gpus": gpus(),
        "memory": mem,
        "swap": swap,
        "disk": disk(),
        "battery": battery(),
        "displays": displays(),
    }
    print(json.dumps({k: v for k, v in info.items() if v not in ("", None, [])}))


if __name__ == "__main__":
    main()
