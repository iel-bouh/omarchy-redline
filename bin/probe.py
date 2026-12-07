#!/usr/bin/env python3
"""Lightweight, zero-dependency system telemetry probe for io.github.iel-bouh.model-monitor.

Reads local CPU, GPU (NVIDIA / AMD / Intel i915 & xe), RAM, swap, root disk
usage & block I/O, thermal sensors, thermal throttle counters, and active local
model runtimes. Performs no network I/O and no privileged operations. Outputs a
single bounded JSON object to stdout and exits immediately.
"""

from __future__ import annotations

import glob
import json
import os
import re
import shutil
import subprocess
import time
from pathlib import Path

MAX_STR_LEN = 64
MAX_MODELS = 8
MAX_READ_BYTES = 65536

LOCAL_MODEL_NAMES = {
    "ollama": "ollama",
    "ollama_llama_se": "ollama",
    "llama-server": "llama-server",
    "llama-cli": "llama-cli",
    "llama-run": "llama-run",
    "llama-bench": "llama-bench",
    "vllm": "vllm",
    "lmstudio": "LM Studio",
    "lms": "LM Studio",
    "koboldcpp": "koboldcpp",
    "tabby": "tabby",
    "whisper-cli": "whisper",
    "whisper-server": "whisper",
    "mlx_lm": "mlx",
    "comfyui": "ComfyUI",
    "text-generation": "TGI",
    "omarchy-models": "omarchy-models",
    "exo": "exo",
    "localai": "LocalAI",
    "jan": "Jan",
}

INTEL_PCI_NAMES = {
    "0x7d55": "Intel Arc Graphics",
    "0x7d45": "Intel Arc Graphics",
    "0x7d51": "Intel Arc Graphics",
    "0x7d41": "Intel Arc Graphics",
    "0x64a0": "Intel Arc 140V",
    "0x64b0": "Intel Arc 130V",
    "0x56a0": "Intel Arc A770",
    "0x56a1": "Intel Arc A750",
    "0x56a5": "Intel Arc A580",
    "0x56a6": "Intel Arc A380",
    "0xe20b": "Intel Arc B580",
    "0xe20c": "Intel Arc B570",
}

DISK_DEV_RE = re.compile(r"^(nvme\d+n\d+|sd[a-z]+|vd[a-z]+|mmcblk\d+)$")


def clean_str(value: object, max_len: int = MAX_STR_LEN) -> str:
    text = str(value or "")
    text = re.sub(r"[\x00-\x1f\x7f<>]", "", text).strip()
    return text[:max_len]


def read_text(path: str | Path, max_bytes: int = MAX_READ_BYTES) -> str:
    try:
        with open(path, "r", encoding="utf-8", errors="ignore") as handle:
            return handle.read(max_bytes).strip()
    except OSError:
        return ""


def read_int(path: str | Path, default: int = -1) -> int:
    raw = read_text(path, max_bytes=128)
    if not raw:
        return default
    try:
        return int(raw.split()[0])
    except (ValueError, IndexError):
        return default


def probe_cpu() -> dict:
    total = 0
    idle = 0
    raw = read_text("/proc/stat", max_bytes=4096)
    if raw:
        first = raw.splitlines()[0].split()
        if len(first) >= 5 and first[0] == "cpu":
            nums = []
            for tok in first[1:11]:
                try:
                    nums.append(int(tok))
                except ValueError:
                    nums.append(0)
            total = sum(nums)
            idle = nums[3] + (nums[4] if len(nums) > 4 else 0)

    load1 = 0.0
    load5 = 0.0
    load15 = 0.0
    load_raw = read_text("/proc/loadavg", max_bytes=256).split()
    if len(load_raw) >= 3:
        try:
            load1 = float(load_raw[0])
            load5 = float(load_raw[1])
            load15 = float(load_raw[2])
        except ValueError:
            pass

    throttle_count = read_int(
        "/sys/devices/system/cpu/cpu0/thermal_throttle/package_throttle_count",
        default=0,
    )
    if throttle_count < 0:
        throttle_count = 0

    return {
        "total": total,
        "idle": idle,
        "cores": os.cpu_count() or 1,
        "load1": round(load1, 2),
        "load5": round(load5, 2),
        "load15": round(load15, 2),
        "throttleCount": throttle_count,
    }


def probe_memory() -> dict:
    info: dict[str, int] = {}
    raw = read_text("/proc/meminfo", max_bytes=8192)
    for line in raw.splitlines():
        parts = line.split()
        if len(parts) >= 2:
            key = parts[0].rstrip(":")
            try:
                info[key] = int(parts[1])
            except ValueError:
                pass

    total_kib = max(0, info.get("MemTotal", 0))
    avail_kib = max(0, info.get("MemAvailable", info.get("MemFree", 0)))
    used_kib = max(0, total_kib - avail_kib)
    percent = (used_kib / total_kib * 100.0) if total_kib > 0 else 0.0

    swap_total_kib = max(0, info.get("SwapTotal", 0))
    swap_free_kib = max(0, info.get("SwapFree", 0))
    swap_used_kib = max(0, swap_total_kib - swap_free_kib)

    gib = 1024.0 * 1024.0
    return {
        "totalGib": round(total_kib / gib, 2),
        "usedGib": round(used_kib / gib, 2),
        "percent": round(min(100.0, max(0.0, percent)), 1),
        "swapTotalGib": round(swap_total_kib / gib, 2),
        "swapUsedGib": round(swap_used_kib / gib, 2),
    }


def probe_disk() -> dict:
    total_gb = 0.0
    used_gb = 0.0
    percent = 0.0
    try:
        st = os.statvfs("/")
        total_b = st.f_blocks * st.f_frsize
        free_b = st.f_bavail * st.f_frsize
        used_b = max(0, total_b - free_b)
        gb = 1000.0 ** 3
        total_gb = total_b / gb
        used_gb = used_b / gb
        percent = (used_b / total_b * 100.0) if total_b > 0 else 0.0
    except OSError:
        pass

    read_sectors = 0
    write_sectors = 0
    raw = read_text("/proc/diskstats", max_bytes=32768)
    for line in raw.splitlines():
        parts = line.split()
        if len(parts) >= 10 and DISK_DEV_RE.match(parts[2]):
            try:
                read_sectors += int(parts[5])
                write_sectors += int(parts[9])
            except ValueError:
                pass

    return {
        "totalGb": round(total_gb, 1),
        "usedGb": round(used_gb, 1),
        "percent": round(min(100.0, max(0.0, percent)), 1),
        "readSectors": read_sectors,
        "writeSectors": write_sectors,
    }


def probe_thermals() -> dict:
    cpu_temp = -1.0
    cpu_peak = -1.0
    disk_temp = -1.0
    gpu_temp = -1.0

    for hwmon in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        name = read_text(os.path.join(hwmon, "name"), max_bytes=64).lower()
        temp_files = sorted(glob.glob(os.path.join(hwmon, "temp*_input")))
        if not temp_files:
            continue

        if name in ("coretemp", "k10temp", "zenpower", "cpu_thermal", "acpitz"):
            vals = []
            pkg_val = -1.0
            for tf in temp_files:
                milli = read_int(tf, default=-999999)
                if -20000 < milli < 150000:
                    c = milli / 1000.0
                    vals.append(c)
                    lbl = read_text(tf.replace("_input", "_label"), max_bytes=64).lower()
                    if any(k in lbl for k in ("package", "tctl", "tdie")):
                        pkg_val = c
            if vals:
                if pkg_val >= 0 and (cpu_temp < 0 or name in ("coretemp", "k10temp", "zenpower")):
                    cpu_temp = pkg_val
                elif cpu_temp < 0:
                    cpu_temp = max(vals)
                cpu_peak = max(cpu_peak, max(vals))

        elif name in ("nvme", "drivetemp"):
            for tf in temp_files:
                milli = read_int(tf, default=-999999)
                if -20000 < milli < 130000:
                    c = milli / 1000.0
                    lbl = read_text(tf.replace("_input", "_label"), max_bytes=64).lower()
                    if "composite" in lbl or disk_temp < 0:
                        disk_temp = c
                        if "composite" in lbl:
                            break

        elif name in ("amdgpu", "nouveau", "i915", "xe"):
            for tf in temp_files:
                milli = read_int(tf, default=-999999)
                if -20000 < milli < 130000:
                    gpu_temp = max(gpu_temp, milli / 1000.0)

    if cpu_temp < 0:
        for tz in sorted(glob.glob("/sys/class/thermal/thermal_zone*")):
            ztype = read_text(os.path.join(tz, "type"), max_bytes=64).lower()
            if ztype in ("x86_pkg_temp", "tcpu", "cpu-thermal"):
                milli = read_int(os.path.join(tz, "temp"), default=-999999)
                if -20000 < milli < 150000:
                    cpu_temp = milli / 1000.0
                    break

    return {
        "cpuTempC": round(cpu_temp, 1) if cpu_temp >= 0 else -1,
        "cpuPeakC": round(cpu_peak, 1) if cpu_peak >= 0 else -1,
        "diskTempC": round(disk_temp, 1) if disk_temp >= 0 else -1,
        "gpuTempC": round(gpu_temp, 1) if gpu_temp >= 0 else -1,
    }


def probe_nvidia() -> dict | None:
    nvidia_smi = shutil.which("nvidia-smi")
    if not nvidia_smi:
        return None
    try:
        res = subprocess.run(
            [
                nvidia_smi,
                "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw",
                "--format=csv,noheader,nounits",
            ],
            capture_output=True,
            text=True,
            timeout=1.5,
            check=False,
        )
        if res.returncode != 0 or not res.stdout.strip():
            return None
        parts = [p.strip() for p in res.stdout.strip().splitlines()[0].split(",")]
        if len(parts) < 5:
            return None

        def fval(s: str, default: float = -1.0) -> float:
            try:
                return float(s)
            except ValueError:
                return default

        mem_used_mib = max(0.0, fval(parts[2], 0.0))
        mem_total_mib = max(0.0, fval(parts[3], 0.0))
        util = min(100.0, max(0.0, fval(parts[1], 0.0)))
        temp = fval(parts[4], -1.0)
        power = fval(parts[5], -1.0) if len(parts) > 5 else -1.0
        return {
            "available": True,
            "vendor": "nvidia",
            "name": clean_str(parts[0], 40) or "NVIDIA GPU",
            "mode": "direct",
            "percent": round(util, 1),
            "vramUsedGib": round(mem_used_mib / 1024.0, 2),
            "vramTotalGib": round(mem_total_mib / 1024.0, 2),
            "freqMhz": -1,
            "maxFreqMhz": -1,
            "rc6Ms": -1,
            "tempC": round(temp, 1) if temp >= 0 else -1,
            "powerW": round(power, 1) if power >= 0 else -1,
            "throttled": False,
        }
    except (OSError, subprocess.SubprocessError):
        return None


def probe_drm_gpu(hwmon_gpu_temp: float) -> dict:
    for card in sorted(glob.glob("/sys/class/drm/card[0-9]")):
        dev = os.path.join(card, "device")
        vendor = read_text(os.path.join(dev, "vendor"), max_bytes=32).lower()
        device_id = read_text(os.path.join(dev, "device"), max_bytes=32).lower()

        busy_path = os.path.join(dev, "gpu_busy_percent")
        if vendor == "0x1002" or os.path.exists(busy_path):
            busy = read_int(busy_path, default=-1)
            if busy >= 0:
                vram_used = max(0, read_int(os.path.join(dev, "mem_info_vram_used"), default=0))
                vram_total = max(0, read_int(os.path.join(dev, "mem_info_vram_total"), default=0))
                gib = 1024.0 ** 3
                return {
                    "available": True,
                    "vendor": "amd",
                    "name": "AMD Radeon GPU",
                    "mode": "direct",
                    "percent": round(min(100.0, max(0.0, float(busy))), 1),
                    "vramUsedGib": round(vram_used / gib, 2),
                    "vramTotalGib": round(vram_total / gib, 2),
                    "freqMhz": -1,
                    "maxFreqMhz": -1,
                    "rc6Ms": -1,
                    "tempC": round(hwmon_gpu_temp, 1) if hwmon_gpu_temp >= 0 else -1,
                    "powerW": -1,
                    "throttled": False,
                }

        if vendor == "0x8086":
            gt0 = os.path.join(card, "gt", "gt0")
            rc6 = read_int(os.path.join(gt0, "rc6_residency_ms"), default=-1)
            if rc6 < 0:
                rc6 = read_int(os.path.join(card, "power", "rc6_residency_ms"), default=-1)
            act_freq = read_int(os.path.join(gt0, "rps_act_freq_mhz"), default=-1)
            if act_freq < 0:
                act_freq = read_int(os.path.join(card, "gt_act_freq_mhz"), default=-1)
            max_freq = read_int(os.path.join(gt0, "rps_max_freq_mhz"), default=-1)
            if max_freq < 0:
                max_freq = read_int(os.path.join(card, "gt_max_freq_mhz"), default=-1)
            if max_freq <= 0:
                max_freq = read_int(os.path.join(gt0, "rps_RP0_freq_mhz"), default=0)

            t_therm = read_int(os.path.join(gt0, "throttle_reason_thermal"), default=0)
            t_prochot = read_int(os.path.join(gt0, "throttle_reason_prochot"), default=0)
            throttled = (t_therm > 0) or (t_prochot > 0)

            name = INTEL_PCI_NAMES.get(device_id, "Intel GPU")
            if rc6 >= 0 or max_freq > 0:
                return {
                    "available": True,
                    "vendor": "intel",
                    "name": name,
                    "mode": "rc6" if rc6 >= 0 else "freq",
                    "percent": -1,
                    "vramUsedGib": 0.0,
                    "vramTotalGib": 0.0,
                    "freqMhz": max(0, act_freq),
                    "maxFreqMhz": max(0, max_freq),
                    "rc6Ms": rc6,
                    "tempC": round(hwmon_gpu_temp, 1) if hwmon_gpu_temp >= 0 else -1,
                    "powerW": -1,
                    "throttled": throttled,
                }

    return {
        "available": False,
        "vendor": "none",
        "name": "",
        "mode": "none",
        "percent": -1,
        "vramUsedGib": 0.0,
        "vramTotalGib": 0.0,
        "freqMhz": -1,
        "maxFreqMhz": -1,
        "rc6Ms": -1,
        "tempC": -1,
        "powerW": -1,
        "throttled": False,
    }


def probe_local_models() -> list[str]:
    found: list[str] = []
    seen: set[str] = set()

    def add_model(label: str) -> None:
        cleaned = clean_str(label, 36)
        if cleaned and cleaned.lower() not in seen and len(found) < MAX_MODELS:
            seen.add(cleaned.lower())
            found.append(cleaned)

    # 1. Read Omarchy's local-models state file (read-only, refuse symlinks)
    status_path = Path.home() / ".local/state/omarchy/agent-local/status.json"
    if status_path.is_file() and not status_path.is_symlink():
        try:
            raw = read_text(status_path, max_bytes=MAX_READ_BYTES)
            if raw:
                data = json.loads(raw)
                models = data.get("models")
                if isinstance(models, dict):
                    for mid, info in models.items():
                        if isinstance(info, dict) and info.get("state") in ("active", "activating"):
                            add_model(info.get("name") or mid)
        except (OSError, ValueError, TypeError):
            pass

    # 2. Scan /proc/*/comm for common local inference runtimes
    try:
        with os.scandir("/proc") as entries:
            for entry in entries:
                if not entry.name.isdigit():
                    continue
                comm = read_text(os.path.join(entry.path, "comm"), max_bytes=64).lower()
                if not comm:
                    continue
                if comm in LOCAL_MODEL_NAMES:
                    add_model(LOCAL_MODEL_NAMES[comm])
                    continue
                for prefix in ("llama-", "ollama", "koboldcpp", "vllm"):
                    if comm.startswith(prefix):
                        add_model(comm)
                        break
    except OSError:
        pass

    return found


def main() -> None:
    now_ms = int(time.monotonic() * 1000)
    thermals = probe_thermals()
    gpu = probe_nvidia() or probe_drm_gpu(thermals["gpuTempC"])
    payload = {
        "schemaVersion": 1,
        "tsMs": now_ms,
        "cpu": probe_cpu(),
        "gpu": gpu,
        "memory": probe_memory(),
        "disk": probe_disk(),
        "thermals": thermals,
        "localModels": probe_local_models(),
    }
    print(json.dumps(payload, separators=(",", ":")))


if __name__ == "__main__":
    main()
