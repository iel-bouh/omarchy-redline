# Omarchy Model Monitor

An Omarchy shell bar widget (`io.github.iel-bouh.model-monitor`) that monitors machine load, thermals, and health while running local AI models.

![Model Monitor preview](preview.png)

## Features

- **Bar icon + live CPU sparkline**: Displays a status icon (`󰘚` idle, `󰧑` local model running, `󰈸` critical blowup) alongside a compact rolling CPU sparkline on horizontal bars, and automatically collapses to an icon-only button on vertical bars.
- **Blowup alerts**: Turns **amber** when metrics are elevated and **red** when CPU, GPU, RAM, disk, temperature, or thermal throttling crosses alert thresholds.
- **CPU live graph**: 36-sample rolling area graph with utilization %, 1-minute load average, core count, recent peak %, and peak core temperature.
- **GPU telemetry**: Automatically detects Intel Arc/integrated GPUs (`i915` RC6 residency busy %, live/max clock MHz, thermal throttle flags), NVIDIA GPUs (`nvidia-smi` utilization, VRAM, temperature), and AMD GPUs (`amdgpu` sysfs utilization and VRAM).
- **Memory & Disk**: RAM usage (`GiB`, `%`, active swap) and root disk usage (`GB`, `%`, live block I/O `MB/s`).
- **Heat & Health**: CPU package temperature, NVMe/drive temperature, and overall health status (`Healthy`, `Elevated`, `Critical`, `Throttled`).
- **Local model detection**: Detects active Omarchy local models (`~/.local/state/omarchy/agent-local/status.json`) and running local inference runtimes (`ollama`, `llama-server`, `llama-cli`, `vllm`, `lmstudio`, `koboldcpp`, `whisper`, `comfyui`, etc.).
- **Low-overhead lifecycle**: Runs inside `omarchy-shell` with zero extra Quickshell processes, mounts the popup lazily only while open, and pauses polling when hidden, fullscreen, or screen-locked.

## Installation

Install directly from GitHub with the Omarchy CLI:

```bash
omarchy plugin add https://github.com/iel-bouh/omarchy-model-monitor --enable
```

If you want to place it in a specific bar section:

```bash
omarchy bar put io.github.iel-bouh.model-monitor --section right
```

## Usage

- **Left-click**: Open or close the live telemetry popup card.
- **Right-click**: Force an immediate telemetry sample.
- **Hover**: View a plain-text summary tooltip of CPU, GPU, RAM, disk, heat, active models, and active alerts.

### Configuration

All thresholds and display options can be configured via `omarchy bar set` or the Omarchy bar settings UI:

```bash
omarchy bar set io.github.iel-bouh.model-monitor pollIntervalSec 2
omarchy bar set io.github.iel-bouh.model-monitor showBarSparkline true
omarchy bar set io.github.iel-bouh.model-monitor cpuAlertPercent 90
omarchy bar set io.github.iel-bouh.model-monitor gpuAlertPercent 92
omarchy bar set io.github.iel-bouh.model-monitor memAlertPercent 88
omarchy bar set io.github.iel-bouh.model-monitor diskAlertPercent 90
omarchy bar set io.github.iel-bouh.model-monitor tempAlertC 85
```

## Dependencies

- **Omarchy 4.5 / 4.6+** (`omarchy-shell`)
- **Python 3** (standard library only; included with Omarchy)
- **Optional**: `nvidia-smi` (provided by the NVIDIA driver when using an NVIDIA GPU)

No network access, background daemons, root privileges, or external Python packages are required. All readings come from local Linux `/proc` and `/sys` interfaces (plus `nvidia-smi` when present).

## Removal

Disable and remove the plugin with the Omarchy CLI:

```bash
omarchy plugin remove io.github.iel-bouh.model-monitor
```

## License

[MIT](LICENSE)
