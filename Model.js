.pragma library

const MAX_HISTORY = 36
const MAX_TEXT_LEN = 64

// Neutralize untrusted text before it reaches any shared tooltip,
// notification, or UI sink. Strips control characters and markup delimiters.
function sanitizeText(value, maxLen) {
  const limit = (maxLen && maxLen > 0) ? maxLen : MAX_TEXT_LEN
  let s = String(value === undefined || value === null ? "" : value)
  s = s.replace(/[\x00-\x1f\x7f]/g, " ")
  s = s.replace(/[<>]/g, "")
  s = s.replace(/\s+/g, " ").trim()
  if (s.length > limit) s = s.slice(0, limit)
  return s
}

function clamp(value, lo, hi, fallback) {
  const n = Number(value)
  if (!isFinite(n)) return fallback
  if (n < lo) return lo
  if (n > hi) return hi
  return n
}

function pushHistory(list, value, maxLen) {
  const cap = maxLen || MAX_HISTORY
  let next = Array.isArray(list) ? list.slice() : []
  next.push(Math.round(clamp(value, 0, 100, 0)))
  if (next.length > cap) next = next.slice(next.length - cap)
  return next
}

function initialCounters() {
  return {
    hasPrev: false,
    tsMs: 0,
    cpuTotal: 0,
    cpuIdle: 0,
    cpuThrottleCount: 0,
    gpuRc6Ms: -1,
    diskReadSectors: 0,
    diskWriteSectors: 0
  }
}

function parseSample(rawText, prevCounters) {
  const prev = prevCounters || initialCounters()
  let data = null
  try {
    data = JSON.parse(String(rawText || ""))
  } catch (e) {
    return null
  }
  if (!data || typeof data !== "object") return null

  let tsMs = Number(data.tsMs)
  if (!isFinite(tsMs) || tsMs < 0) tsMs = 0
  const dtMs = (prev.hasPrev && tsMs > prev.tsMs) ? (tsMs - prev.tsMs) : 0

  // CPU
  const cpu = data.cpu || {}
  const cpuTotal = Number(cpu.total) || 0
  const cpuIdle = Number(cpu.idle) || 0
  let cpuPercent = 0
  if (prev.hasPrev && cpuTotal > prev.cpuTotal) {
    const dTotal = cpuTotal - prev.cpuTotal
    const dIdle = Math.max(0, cpuIdle - prev.cpuIdle)
    cpuPercent = clamp((dTotal - dIdle) / dTotal * 100, 0, 100, 0)
  } else if (cpu.cores > 0 && cpu.load1 >= 0) {
    cpuPercent = clamp((Number(cpu.load1) / Number(cpu.cores)) * 100, 0, 100, 0)
  }

  const throttleCount = Math.max(0, Math.floor(Number(cpu.throttleCount) || 0))
  const dThrottle = (prev.hasPrev && throttleCount > prev.cpuThrottleCount) ? (throttleCount - prev.cpuThrottleCount) : 0

  // GPU
  const gpu = data.gpu || {}
  const gpuAvailable = gpu.available === true
  const gpuVendor = sanitizeText(gpu.vendor, 16).toLowerCase()
  const gpuName = sanitizeText(gpu.name, 40)
  const gpuMode = sanitizeText(gpu.mode, 16).toLowerCase()
  let gpuRc6Ms = Number(gpu.rc6Ms)
  if (!isFinite(gpuRc6Ms)) gpuRc6Ms = -1
  const gpuFreqMhz = Math.max(0, Math.round(Number(gpu.freqMhz) || 0))
  const gpuMaxFreqMhz = Math.max(0, Math.round(Number(gpu.maxFreqMhz) || 0))
  let gpuPercent = -1

  if (gpuAvailable) {
    if (gpuMode === "direct") {
      gpuPercent = clamp(gpu.percent, 0, 100, 0)
    } else if (gpuMode === "rc6" && gpuRc6Ms >= 0) {
      if (prev.hasPrev && prev.gpuRc6Ms >= 0 && dtMs > 50 && gpuRc6Ms >= prev.gpuRc6Ms) {
        const dRc6 = gpuRc6Ms - prev.gpuRc6Ms
        const idleRatio = clamp(dRc6 / dtMs, 0, 1, 1)
        gpuPercent = clamp((1 - idleRatio) * 100, 0, 100, 0)
      } else if (gpuMaxFreqMhz > 0 && gpuFreqMhz >= 0) {
        gpuPercent = clamp((gpuFreqMhz / gpuMaxFreqMhz) * 100, 0, 100, 0)
      } else {
        gpuPercent = 0
      }
    } else if (gpuMaxFreqMhz > 0) {
      gpuPercent = clamp((gpuFreqMhz / gpuMaxFreqMhz) * 100, 0, 100, 0)
    }
  }

  const gpuThrottled = gpu.throttled === true

  // Memory
  const mem = data.memory || {}
  const memPercent = clamp(mem.percent, 0, 100, 0)
  const memUsedGib = clamp(mem.usedGib, 0, 4096, 0)
  const memTotalGib = clamp(mem.totalGib, 0, 4096, 0)
  const swapUsedGib = clamp(mem.swapUsedGib, 0, 4096, 0)
  const swapTotalGib = clamp(mem.swapTotalGib, 0, 4096, 0)

  // Disk
  const disk = data.disk || {}
  const diskPercent = clamp(disk.percent, 0, 100, 0)
  const diskUsedGb = clamp(disk.usedGb, 0, 1000000, 0)
  const diskTotalGb = clamp(disk.totalGb, 0, 1000000, 0)
  const readSectors = Math.max(0, Number(disk.readSectors) || 0)
  const writeSectors = Math.max(0, Number(disk.writeSectors) || 0)
  let diskIoMbPerSec = 0
  if (prev.hasPrev && dtMs > 50 && readSectors >= prev.diskReadSectors && writeSectors >= prev.diskWriteSectors) {
    const dSectors = (readSectors - prev.diskReadSectors) + (writeSectors - prev.diskWriteSectors)
    diskIoMbPerSec = clamp((dSectors * 512) / (1024 * 1024) / (dtMs / 1000), 0, 20000, 0)
  }

  // Thermals
  const thermals = data.thermals || {}
  let cpuTempC = Number(thermals.cpuTempC)
  cpuTempC = (isFinite(cpuTempC) && cpuTempC >= -20 && cpuTempC <= 150) ? Math.round(cpuTempC * 10) / 10 : -1
  let cpuPeakC = Number(thermals.cpuPeakC)
  cpuPeakC = (isFinite(cpuPeakC) && cpuPeakC >= -20 && cpuPeakC <= 150) ? Math.round(cpuPeakC * 10) / 10 : -1
  let diskTempC = Number(thermals.diskTempC)
  diskTempC = (isFinite(diskTempC) && diskTempC >= -20 && diskTempC <= 130) ? Math.round(diskTempC * 10) / 10 : -1
  let gpuTempC = Number(gpu.tempC)
  if (!isFinite(gpuTempC) || gpuTempC < -20 || gpuTempC > 140) gpuTempC = Number(thermals.gpuTempC)
  gpuTempC = (isFinite(gpuTempC) && gpuTempC >= -20 && gpuTempC <= 140) ? Math.round(gpuTempC * 10) / 10 : -1

  // Local models (bounded, sanitized)
  const rawModels = Array.isArray(data.localModels) ? data.localModels : []
  const models = []
  for (let i = 0; i < rawModels.length && models.length < 8; i++) {
    const m = sanitizeText(rawModels[i], 36)
    if (m) models.push(m)
  }

  return {
    counters: {
      hasPrev: true,
      tsMs: tsMs,
      cpuTotal: cpuTotal,
      cpuIdle: cpuIdle,
      cpuThrottleCount: throttleCount,
      gpuRc6Ms: gpuRc6Ms,
      diskReadSectors: readSectors,
      diskWriteSectors: writeSectors
    },
    metrics: {
      cpuPercent: Math.round(cpuPercent * 10) / 10,
      cpuCores: Math.max(1, Math.round(Number(cpu.cores) || 1)),
      load1: clamp(cpu.load1, 0, 1000, 0),
      gpuAvailable: gpuAvailable,
      gpuVendor: gpuVendor,
      gpuName: gpuName,
      gpuPercent: gpuPercent >= 0 ? Math.round(gpuPercent * 10) / 10 : -1,
      gpuVramUsedGib: clamp(gpu.vramUsedGib, 0, 1024, 0),
      gpuVramTotalGib: clamp(gpu.vramTotalGib, 0, 1024, 0),
      gpuFreqMhz: gpuFreqMhz,
      gpuMaxFreqMhz: gpuMaxFreqMhz,
      gpuTempC: gpuTempC,
      memPercent: Math.round(memPercent * 10) / 10,
      memUsedGib: memUsedGib,
      memTotalGib: memTotalGib,
      swapUsedGib: swapUsedGib,
      swapTotalGib: swapTotalGib,
      diskPercent: Math.round(diskPercent * 10) / 10,
      diskUsedGb: diskUsedGb,
      diskTotalGb: diskTotalGb,
      diskIoMbPerSec: Math.round(diskIoMbPerSec * 10) / 10,
      cpuTempC: cpuTempC,
      cpuPeakC: cpuPeakC,
      diskTempC: diskTempC,
      thermalThrottled: gpuThrottled || (dThrottle >= 3) || (dThrottle > 0 && cpuTempC >= 75),
      localModels: models
    }
  }
}

// Evaluate overall machine health & blowup state against thresholds.
function evaluateHealth(m, thresholds) {
  const t = thresholds || {}
  const cpuAlert = clamp(t.cpuAlert, 50, 100, 90)
  const gpuAlert = clamp(t.gpuAlert, 50, 100, 92)
  const memAlert = clamp(t.memAlert, 50, 99, 88)
  const diskAlert = clamp(t.diskAlert, 60, 99, 90)
  const tempAlert = clamp(t.tempAlert, 65, 105, 85)

  const cpuWarn = Math.max(40, cpuAlert - 15)
  const gpuWarn = Math.max(40, gpuAlert - 15)
  const memWarn = Math.max(40, memAlert - 12)
  const diskWarn = Math.max(50, diskAlert - 10)
  const tempWarn = Math.max(55, tempAlert - 10)

  const cpuP = clamp(m.cpuPercent, 0, 100, 0)
  const gpuP = (m.gpuPercent !== undefined && m.gpuPercent >= 0) ? clamp(m.gpuPercent, 0, 100, 0) : -1
  const memP = clamp(m.memPercent, 0, 100, 0)
  const diskP = clamp(m.diskPercent, 0, 100, 0)

  let maxTemp = -1
  if (m.cpuTempC >= 0) maxTemp = Math.max(maxTemp, m.cpuTempC)
  if (m.gpuTempC >= 0) maxTemp = Math.max(maxTemp, m.gpuTempC)
  const diskHot = (m.diskTempC >= 75)
  const diskWarm = (m.diskTempC >= 65)

  const alerts = []
  let elevated = false

  if (cpuP >= cpuAlert) alerts.push({ kind: "cpu", value: Math.round(cpuP) })
  else if (cpuP >= cpuWarn) elevated = true

  if (gpuP >= gpuAlert) alerts.push({ kind: "gpu", value: Math.round(gpuP) })
  else if (gpuP >= gpuWarn) elevated = true

  if (memP >= memAlert) alerts.push({ kind: "mem", value: Math.round(memP) })
  else if (memP >= memWarn) elevated = true

  if (diskP >= diskAlert) alerts.push({ kind: "disk", value: Math.round(diskP) })
  else if (diskP >= diskWarn) elevated = true

  if (maxTemp >= tempAlert) alerts.push({ kind: "temp", value: Math.round(maxTemp) })
  else if (diskHot) alerts.push({ kind: "temp", value: Math.round(m.diskTempC) })
  else if (maxTemp >= tempWarn || diskWarm) elevated = true

  if (m.thermalThrottled) alerts.push({ kind: "throttle", value: 1 })

  const severity = alerts.length > 0 ? "critical" : (elevated ? "elevated" : "healthy")
  return {
    severity: severity,
    alerts: alerts,
    maxTempC: maxTemp
  }
}
