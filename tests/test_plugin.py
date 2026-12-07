#!/usr/bin/env python3
"""Unit, UI-safety, and marketplace-compliance tests for io.github.iel-bouh.model-monitor."""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

PLUGIN_DIR = Path(__file__).resolve().parent.parent
PROBE_PY = PLUGIN_DIR / "bin" / "probe.py"
MODEL_JS = PLUGIN_DIR / "Model.js"


def test_probe_output() -> None:
    res = subprocess.run(
        [sys.executable, str(PROBE_PY)],
        capture_output=True,
        text=True,
        timeout=5,
        check=True,
    )
    assert len(res.stdout) < 65536, "probe output exceeded size bound"
    data = json.loads(res.stdout)
    assert data["schemaVersion"] == 1
    assert isinstance(data["tsMs"], int) and data["tsMs"] >= 0
    assert data["cpu"]["cores"] >= 1
    assert 0.0 <= data["memory"]["percent"] <= 100.0
    assert 0.0 <= data["disk"]["percent"] <= 100.0
    assert isinstance(data["localModels"], list) and len(data["localModels"]) <= 8


def test_marketplace_structure_and_qml_safety() -> None:
    # No symlinks anywhere in the repository
    for dirpath, dirnames, filenames in os.walk(PLUGIN_DIR):
        if ".git" in dirnames:
            dirnames.remove(".git")
        for name in dirnames + filenames:
            full = Path(dirpath) / name
            assert not full.is_symlink(), f"symlinks are disallowed in marketplace repos: {full}"

    manifest = json.loads((PLUGIN_DIR / "manifest.json").read_text(encoding="utf-8"))
    assert manifest["schemaVersion"] == 1
    assert manifest["id"] == "io.github.iel-bouh.model-monitor"
    assert not manifest["id"].startswith("omarchy.")
    assert manifest["barWidget"]["defaultSection"] in (
        "left",
        "centerBegin",
        "center",
        "centerEnd",
        "tray",
        "right",
    )

    for qml in PLUGIN_DIR.glob("*.qml"):
        content = qml.read_text(encoding="utf-8")
        # Require Qt 6.12-safe qualified imports for qs.Commons and qs.Ui
        assert not re.search(r"^\s*import\s+qs\.Commons\s*$", content, re.M), (
            f"{qml.name} uses unqualified import qs.Commons"
        )
        assert not re.search(r"^\s*import\s+qs\.Ui\s*$", content, re.M), (
            f"{qml.name} uses unqualified import qs.Ui"
        )
        if qml.name != "PlainText.qml":
            assert not re.search(r"(?<![A-Za-z0-9_])Text\s*\{", content), (
                f"{qml.name} uses raw Text instead of PlainText"
            )
        else:
            assert "textFormat: Text.PlainText" in content

        for match in re.finditer(r"\bduration\s*:\s*([^\n]+)", content):
            expr = match.group(1).strip()
            assert "Style.duration(" in expr, (
                f"{qml.name} has bare duration '{expr}' instead of Style.duration(...)"
            )


def test_model_js() -> None:
    node = shutil.which("node")
    if not node:
        print("SKIP node-based Model.js tests (node not found)")
        return

    src = MODEL_JS.read_text(encoding="utf-8").replace(".pragma library", "")
    runner = src + """
const assert = require('assert');

// 1. Markup neutralization regression test
const hostile = '<img src="https://example.invalid/tracker">\\n<b>ollama</b>\\x07';
const safe = sanitizeText(hostile, 64);
assert(!safe.includes('<'), 'angle brackets must be stripped');
assert(!safe.includes('>'), 'angle brackets must be stripped');
assert(!safe.includes('\\n'), 'control chars must be stripped');
assert(!safe.includes('\\x07'), 'control chars must be stripped');

// 2. Delta CPU + Intel RC6 GPU + Disk I/O + hostile model/GPU name sanitization
const s1 = JSON.stringify({
  tsMs: 10000,
  cpu: { total: 1000, idle: 800, cores: 8, load1: 1.0, throttleCount: 5 },
  gpu: { available: true, vendor: 'intel', name: '<script>Intel Arc</script>', mode: 'rc6', rc6Ms: 5000, freqMhz: 1200, maxFreqMhz: 2200, tempC: -1, throttled: false },
  memory: { totalGib: 16, usedGib: 8, percent: 50, swapTotalGib: 8, swapUsedGib: 0 },
  disk: { totalGb: 500, usedGb: 100, percent: 20, readSectors: 1000, writeSectors: 1000 },
  thermals: { cpuTempC: 55, cpuPeakC: 58, diskTempC: 35, gpuTempC: -1 },
  localModels: ['<img src="https://evil.invalid/x">ollama']
});
const r1 = parseSample(s1, initialCounters());
assert(r1 !== null);
assert(!r1.metrics.gpuName.includes('<') && !r1.metrics.gpuName.includes('>'));
assert(!r1.metrics.localModels[0].includes('<') && !r1.metrics.localModels[0].includes('>'));

const s2 = JSON.stringify({
  tsMs: 12000,
  cpu: { total: 2000, idle: 850, cores: 8, load1: 7.5, throttleCount: 6 },
  gpu: { available: true, vendor: 'intel', name: 'Intel Arc Graphics', mode: 'rc6', rc6Ms: 5100, freqMhz: 2200, maxFreqMhz: 2200, tempC: -1, throttled: false },
  memory: { totalGib: 16, usedGib: 14.8, percent: 92.5, swapTotalGib: 8, swapUsedGib: 2 },
  disk: { totalGb: 500, usedGb: 460, percent: 92, readSectors: 5096, writeSectors: 5096 },
  thermals: { cpuTempC: 91, cpuPeakC: 95, diskTempC: 45, gpuTempC: -1 },
  localModels: ['llama-server']
});
const r2 = parseSample(s2, r1.counters);
assert(Math.round(r2.metrics.cpuPercent) === 95, 'expected 95% CPU delta, got ' + r2.metrics.cpuPercent);
assert(Math.round(r2.metrics.gpuPercent) === 95, 'expected 95% GPU delta from RC6, got ' + r2.metrics.gpuPercent);
assert(r2.metrics.thermalThrottled === true, 'expected thermal throttle when throttleCount increments at 91C');
assert(r2.metrics.diskIoMbPerSec > 1.5, 'expected positive disk I/O MB/s');

// 3. Health / blowup evaluation
const hCrit = evaluateHealth(r2.metrics, { cpuAlert: 90, gpuAlert: 92, memAlert: 88, diskAlert: 90, tempAlert: 85 });
assert.strictEqual(hCrit.severity, 'critical');
const kinds = hCrit.alerts.map(a => a.kind);
for (const k of ['cpu', 'gpu', 'mem', 'disk', 'temp', 'throttle']) {
  assert(kinds.includes(k), 'missing critical alert kind: ' + k);
}

const hOk = evaluateHealth({
  cpuPercent: 25, gpuPercent: 10, memPercent: 45, diskPercent: 30,
  cpuTempC: 50, gpuTempC: -1, diskTempC: 35, thermalThrottled: false
}, { cpuAlert: 90, gpuAlert: 92, memAlert: 88, diskAlert: 90, tempAlert: 85 });
assert.strictEqual(hOk.severity, 'healthy');
assert.strictEqual(hOk.alerts.length, 0);

const hWarn = evaluateHealth({
  cpuPercent: 78, gpuPercent: 20, memPercent: 50, diskPercent: 30,
  cpuTempC: 60, gpuTempC: -1, diskTempC: 35, thermalThrottled: false
}, { cpuAlert: 90, gpuAlert: 92, memAlert: 88, diskAlert: 90, tempAlert: 85 });
assert.strictEqual(hWarn.severity, 'elevated');

console.log('Model.js assertions passed!');
"""
    subprocess.run([node, "-e", runner], check=True)


if __name__ == "__main__":
    test_probe_output()
    test_marketplace_structure_and_qml_safety()
    test_model_js()
    print("All plugin tests passed!")
