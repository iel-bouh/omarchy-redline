pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui as Ui
import "Model.js" as Model

Ui.BarWidget {
  id: root
  moduleName: "io.github.iel-bouh.model-monitor"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations {
    id: tr
    directory: Qt.resolvedUrl("i18n")
  }

  // ---------------------------------------------------------------- settings

  function boundedInt(name, fallback, lo, hi) {
    const n = Math.floor(Number(root.setting(name, fallback)))
    return isFinite(n) ? Math.max(lo, Math.min(hi, n)) : fallback
  }

  function flagSetting(name, fallback) {
    const v = root.setting(name, fallback)
    if (typeof v === "string") return !/^(false|0|no|off)$/i.test(v.trim())
    return !!v
  }

  readonly property int pollIntervalSec: root.boundedInt("pollIntervalSec", 2, 1, 30)
  readonly property bool showBarSparkline: root.flagSetting("showBarSparkline", true)
  readonly property int cpuAlertPercent: root.boundedInt("cpuAlertPercent", 90, 50, 100)
  readonly property int gpuAlertPercent: root.boundedInt("gpuAlertPercent", 92, 50, 100)
  readonly property int memAlertPercent: root.boundedInt("memAlertPercent", 88, 50, 99)
  readonly property int diskAlertPercent: root.boundedInt("diskAlertPercent", 90, 60, 99)
  readonly property int tempAlertC: root.boundedInt("tempAlertC", 85, 65, 105)

  // Overrideable preview state for `omarchy agent look plugin --set ...`:
  // "", "healthy", "elevated", "critical", or "model"
  property string previewState: ""
  property bool popupOpen: false

  function close() {
    root.popupOpen = false
  }

  // ---------------------------------------------------------------- telemetry

  readonly property string probePath: decodeURIComponent(
    Qt.resolvedUrl("bin/probe.py").toString().replace(/^file:\/\//, "")
  )

  property var counters: Model.initialCounters()
  property bool sampled: false
  property real cpuPercent: 0
  property int cpuCores: 1
  property real load1: 0
  property bool gpuAvailable: false
  property string gpuVendor: "none"
  property string gpuName: ""
  property real gpuPercent: -1
  property real gpuVramUsedGib: 0
  property real gpuVramTotalGib: 0
  property int gpuFreqMhz: 0
  property int gpuMaxFreqMhz: 0
  property real gpuTempC: -1
  property real memPercent: 0
  property real memUsedGib: 0
  property real memTotalGib: 0
  property real swapUsedGib: 0
  property real swapTotalGib: 0
  property real diskPercent: 0
  property real diskUsedGb: 0
  property real diskTotalGb: 0
  property real diskIoMbPerSec: 0
  property real cpuTempC: -1
  property real cpuPeakC: -1
  property real diskTempC: -1
  property bool thermalThrottled: false
  property var activeModels: []
  property var cpuHistory: []
  property var gpuHistory: []

  function applyPreviewPreset(mode) {
    if (mode === "healthy") {
      root.sampled = true
      root.cpuPercent = 18
      root.cpuCores = 18
      root.load1 = 0.85
      root.gpuAvailable = true
      root.gpuVendor = "intel"
      root.gpuName = "Intel Arc Graphics"
      root.gpuPercent = 14
      root.gpuVramUsedGib = 0
      root.gpuVramTotalGib = 0
      root.gpuFreqMhz = 800
      root.gpuMaxFreqMhz = 2200
      root.gpuTempC = -1
      root.memPercent = 48
      root.memUsedGib = 7.2
      root.memTotalGib = 15.1
      root.swapUsedGib = 0.4
      root.swapTotalGib = 16.0
      root.diskPercent = 24
      root.diskUsedGb = 245
      root.diskTotalGb = 1022
      root.diskIoMbPerSec = 1.2
      root.cpuTempC = 52
      root.cpuPeakC = 56
      root.diskTempC = 33
      root.thermalThrottled = false
      root.activeModels = []
      root.cpuHistory = [12, 14, 15, 13, 18, 22, 19, 16, 15, 17, 20, 18, 15, 16, 19, 21, 18, 17, 16, 18]
      root.gpuHistory = [8, 10, 12, 9, 14, 15, 11, 10, 13, 12, 16, 14, 12, 11, 13, 15, 14, 13, 12, 14]
    } else if (mode === "model" || mode === "elevated") {
      root.sampled = true
      root.cpuPercent = 78
      root.cpuCores = 18
      root.load1 = 8.42
      root.gpuAvailable = true
      root.gpuVendor = "intel"
      root.gpuName = "Intel Arc Graphics"
      root.gpuPercent = 82
      root.gpuVramUsedGib = 0
      root.gpuVramTotalGib = 0
      root.gpuFreqMhz = 1950
      root.gpuMaxFreqMhz = 2200
      root.gpuTempC = -1
      root.memPercent = 79
      root.memUsedGib = 11.9
      root.memTotalGib = 15.1
      root.swapUsedGib = 1.8
      root.swapTotalGib = 16.0
      root.diskPercent = 41
      root.diskUsedGb = 419
      root.diskTotalGb = 1022
      root.diskIoMbPerSec = 42.5
      root.cpuTempC = 79
      root.cpuPeakC = 82
      root.diskTempC = 44
      root.thermalThrottled = false
      root.activeModels = ["ollama"]
      root.cpuHistory = [22, 34, 48, 62, 70, 74, 71, 76, 80, 79, 77, 81, 78, 75, 79, 82, 77, 76, 79, 78]
      root.gpuHistory = [15, 38, 65, 78, 84, 81, 79, 83, 85, 80, 78, 84, 82, 81, 83, 85, 80, 79, 82, 82]
    } else if (mode === "critical") {
      root.sampled = true
      root.cpuPercent = 96
      root.cpuCores = 18
      root.load1 = 16.8
      root.gpuAvailable = true
      root.gpuVendor = "intel"
      root.gpuName = "Intel Arc Graphics"
      root.gpuPercent = 97
      root.gpuVramUsedGib = 0
      root.gpuVramTotalGib = 0
      root.gpuFreqMhz = 2200
      root.gpuMaxFreqMhz = 2200
      root.gpuTempC = -1
      root.memPercent = 93
      root.memUsedGib = 14.0
      root.memTotalGib = 15.1
      root.swapUsedGib = 6.2
      root.swapTotalGib = 16.0
      root.diskPercent = 64
      root.diskUsedGb = 654
      root.diskTotalGb = 1022
      root.diskIoMbPerSec = 310.4
      root.cpuTempC = 92
      root.cpuPeakC = 96
      root.diskTempC = 58
      root.thermalThrottled = true
      root.activeModels = ["llama-server"]
      root.cpuHistory = [45, 58, 72, 84, 91, 94, 93, 96, 98, 95, 97, 99, 96, 94, 97, 98, 95, 96, 97, 96]
      root.gpuHistory = [32, 61, 82, 91, 95, 96, 94, 97, 98, 96, 95, 98, 97, 96, 97, 98, 96, 95, 97, 97]
    }
  }

  onPreviewStateChanged: {
    if (root.previewState !== "") root.applyPreviewPreset(root.previewState)
  }

  readonly property var healthInfo: Model.evaluateHealth({
    cpuPercent: root.cpuPercent,
    gpuPercent: root.gpuPercent,
    memPercent: root.memPercent,
    diskPercent: root.diskPercent,
    cpuTempC: root.cpuTempC,
    gpuTempC: root.gpuTempC,
    diskTempC: root.diskTempC,
    thermalThrottled: root.thermalThrottled
  }, {
    cpuAlert: root.cpuAlertPercent,
    gpuAlert: root.gpuAlertPercent,
    memAlert: root.memAlertPercent,
    diskAlert: root.diskAlertPercent,
    tempAlert: root.tempAlertC
  })

  readonly property string severity: root.healthInfo.severity
  readonly property bool isCritical: root.severity === "critical"
  readonly property bool isElevated: root.severity === "elevated"
  readonly property bool hasLocalModel: Array.isArray(root.activeModels) && root.activeModels.length > 0
  readonly property bool showInlineGraph: root.showBarSparkline && !root.vertical

  readonly property color barNormalColor: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property color themeUrgent: root.bar ? root.bar.urgent : Commons.Color.urgent
  // Use the theme's urgent/warning roles when they are genuinely red/amber;
  // if a monochrome theme remaps `red` to green/cyan, keep blowups visibly red.
  readonly property color urgentColor: (root.themeUrgent.r > root.themeUrgent.g + 0.12 && root.themeUrgent.r > root.themeUrgent.b + 0.08)
    ? root.themeUrgent : "#ff4d5e"
  readonly property color warningColor: (Commons.Color.warning.r > 0.55 && Commons.Color.warning.g > 0.45 && Commons.Color.warning.r >= Commons.Color.warning.b + 0.12)
    ? Commons.Color.warning : "#f5b950"
  readonly property color statusColor: root.isCritical
    ? root.urgentColor
    : (root.isElevated ? root.warningColor : root.barNormalColor)
  readonly property color popupStatusColor: root.isCritical
    ? root.urgentColor
    : (root.isElevated ? root.warningColor : Commons.Color.accent)

  // Material Design Nerd Font glyphs:
  // md-fire (critical blowup), md-brain (local model running), md-chip (idle/normal)
  readonly property string barIcon: root.isCritical ? "󰈸" : (root.hasLocalModel ? "󰧑" : "󰘚")

  readonly property string severityLabel: {
    if (root.thermalThrottled && root.isCritical) return tr.t("status.throttled")
    if (root.isCritical) return tr.t("status.critical")
    if (root.isElevated) return tr.t("status.elevated")
    return tr.t("status.healthy")
  }

  function metricColor(percent, alertThreshold, warnMargin) {
    const p = Number(percent)
    if (!isFinite(p) || p < 0) return Commons.Color.muted
    if (p >= alertThreshold) return root.urgentColor
    if (p >= Math.max(40, alertThreshold - (warnMargin || 15))) return root.warningColor
    return Commons.Color.accent
  }

  function tempColor(tempC, alertC, warnDelta) {
    const t = Number(tempC)
    if (!isFinite(t) || t < 0) return Commons.Color.muted
    if (t >= alertC) return root.urgentColor
    if (t >= alertC - (warnDelta || 10)) return root.warningColor
    return Commons.Color.popups.text
  }

  function formatTemp(tempC) {
    if (tempC < 0) return tr.t("metric.tempUnknown")
    return tr.t("metric.tempC").arg(Commons.I18n.formatNumber(Math.round(tempC)))
  }

  readonly property string formattedAlerts: {
    const list = root.healthInfo.alerts || []
    const out = []
    for (let i = 0; i < list.length; i++) {
      const item = list[i]
      if (item.kind === "cpu") out.push(tr.t("alert.cpu").arg(Commons.I18n.formatNumber(item.value)))
      else if (item.kind === "gpu") out.push(tr.t("alert.gpu").arg(Commons.I18n.formatNumber(item.value)))
      else if (item.kind === "mem") out.push(tr.t("alert.mem").arg(Commons.I18n.formatNumber(item.value)))
      else if (item.kind === "disk") out.push(tr.t("alert.disk").arg(Commons.I18n.formatNumber(item.value)))
      else if (item.kind === "temp") out.push(tr.t("alert.temp").arg(Commons.I18n.formatNumber(item.value)))
      else if (item.kind === "throttle") out.push(tr.t("alert.throttle"))
    }
    return Model.sanitizeText(out.join(" · "), 140)
  }

  readonly property string modelsLine: {
    if (!root.hasLocalModel) return tr.t("models.idle")
    const names = root.activeModels.slice(0, 3).join(", ")
    return Model.sanitizeText(tr.t("models.active").arg(names), 80)
  }

  readonly property int cpuPeakRecent: {
    let peak = 0
    for (let i = 0; i < root.cpuHistory.length; i++) {
      if (root.cpuHistory[i] > peak) peak = root.cpuHistory[i]
    }
    return Math.round(peak)
  }

  // Neutralized plain-text tooltip for the shared Omarchy bar tooltip sink.
  readonly property string tooltipSummary: {
    const lines = []
    lines.push(Model.sanitizeText(tr.t("tooltip.header").arg(root.severityLabel), 80))
    const gpuText = root.gpuAvailable && root.gpuPercent >= 0
      ? Commons.I18n.formatNumber(Math.round(root.gpuPercent))
      : "--"
    lines.push(Model.sanitizeText(
      tr.t("tooltip.metrics")
        .arg(Commons.I18n.formatNumber(Math.round(root.cpuPercent)))
        .arg(gpuText)
        .arg(Commons.I18n.formatNumber(Math.round(root.memPercent)))
        .arg(Commons.I18n.formatNumber(Math.round(root.diskPercent))),
      96
    ))
    if (root.cpuTempC >= 0 || root.diskTempC >= 0) {
      const ct = root.cpuTempC >= 0 ? Commons.I18n.formatNumber(Math.round(root.cpuTempC)) : "--"
      const dt = root.diskTempC >= 0 ? Commons.I18n.formatNumber(Math.round(root.diskTempC)) : "--"
      lines.push(Model.sanitizeText(tr.t("tooltip.heat").arg(ct).arg(dt), 80))
    }
    if (root.hasLocalModel) {
      lines.push(Model.sanitizeText(tr.t("tooltip.models").arg(root.activeModels.join(", ")), 80))
    }
    if (root.formattedAlerts !== "") {
      lines.push(Model.sanitizeText(tr.t("tooltip.alerts").arg(root.formattedAlerts), 120))
    }
    return lines.join("\n")
  }

  // ---------------------------------------------------------------- polling

  readonly property bool sessionLocked: !!root.bar && root.bar.sessionLocked === true
  readonly property bool shouldPoll: root.previewState === ""
    && root.visible
    && !root.underFullscreen
    && !root.sessionLocked
    && (!root.bar || !root.bar.barHidden || root.popupOpen)

  onSessionLockedChanged: {
    if (root.sessionLocked) root.popupOpen = false
  }

  function pollNow() {
    if (root.previewState !== "") return
    if (probeProcess.running) return
    probeWatchdog.restart()
    probeProcess.running = true
  }

  function applyProbeOutput(raw) {
    if (root.previewState !== "") return
    if (!raw || raw.length > 65536) return
    const parsed = Model.parseSample(raw, root.counters)
    if (!parsed) return
    root.counters = parsed.counters
    const m = parsed.metrics
    root.sampled = true
    root.cpuPercent = m.cpuPercent
    root.cpuCores = m.cpuCores
    root.load1 = m.load1
    root.gpuAvailable = m.gpuAvailable
    root.gpuVendor = m.gpuVendor
    root.gpuName = m.gpuName
    root.gpuPercent = m.gpuPercent
    root.gpuVramUsedGib = m.gpuVramUsedGib
    root.gpuVramTotalGib = m.gpuVramTotalGib
    root.gpuFreqMhz = m.gpuFreqMhz
    root.gpuMaxFreqMhz = m.gpuMaxFreqMhz
    root.gpuTempC = m.gpuTempC
    root.memPercent = m.memPercent
    root.memUsedGib = m.memUsedGib
    root.memTotalGib = m.memTotalGib
    root.swapUsedGib = m.swapUsedGib
    root.swapTotalGib = m.swapTotalGib
    root.diskPercent = m.diskPercent
    root.diskUsedGb = m.diskUsedGb
    root.diskTotalGb = m.diskTotalGb
    root.diskIoMbPerSec = m.diskIoMbPerSec
    root.cpuTempC = m.cpuTempC
    root.cpuPeakC = m.cpuPeakC
    root.diskTempC = m.diskTempC
    root.thermalThrottled = m.thermalThrottled
    root.activeModels = m.localModels
    root.cpuHistory = Model.pushHistory(root.cpuHistory, m.cpuPercent, Model.MAX_HISTORY)
    if (m.gpuAvailable && m.gpuPercent >= 0) {
      root.gpuHistory = Model.pushHistory(root.gpuHistory, m.gpuPercent, Model.MAX_HISTORY)
    }
  }

  Process {
    id: probeProcess
    command: ["python3", root.probePath]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyProbeOutput(text)
    }
    onExited: probeWatchdog.stop()
  }

  // Prevents a hung child process from sticking or leaking across polls.
  Timer {
    id: probeWatchdog
    interval: 8000
    running: false
    repeat: false
    onTriggered: {
      if (probeProcess.running) probeProcess.running = false
    }
  }

  Timer {
    id: pollTimer
    interval: (root.popupOpen || root.isCritical || root.hasLocalModel)
      ? root.pollIntervalSec * 1000
      : Math.min(10000, root.pollIntervalSec * 2000)
    running: root.shouldPoll
    repeat: true
    onTriggered: root.pollNow()
  }

  Component.onCompleted: {
    if (root.previewState !== "") root.applyPreviewPreset(root.previewState)
    else root.pollNow()
  }

  Component.onDestruction: {
    pollTimer.stop()
    probeWatchdog.stop()
    if (probeProcess.running) probeProcess.running = false
  }

  // ---------------------------------------------------------------- bar item

  Ui.WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.barIcon
    labelVisible: !root.showInlineGraph
    hasVisualContent: true
    active: root.isCritical || root.isElevated
    activeColor: root.statusColor
    fixedWidth: root.showInlineGraph ? Math.round(inlineRow.implicitWidth + Commons.Style.space(12)) : -1
    tooltipText: root.tooltipSummary

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.pollNow()
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen) root.pollNow()
      }
    }

    Row {
      id: inlineRow
      visible: root.showInlineGraph
      anchors.verticalCenter: parent.verticalCenter
      x: root.fixedEdge === "start" ? Commons.Style.space(6)
        : (root.fixedEdge === "end" ? Math.max(0, parent.width - inlineRow.width - Commons.Style.space(6))
        : Math.round((parent.width - inlineRow.width) / 2))
      spacing: Commons.Style.space(5)
      scale: button.pressScale

      Ui.OpticalGlyph {
        width: Commons.Style.bar.iconCanvas
        height: Commons.Style.bar.iconCanvas
        anchors.verticalCenter: parent.verticalCenter
        text: root.barIcon
        fontFamily: root.bar ? root.bar.fontFamily : Commons.Style.font.family
        fontSize: Commons.Style.font.body
        paintedSize: Commons.Style.bar.iconSize
        color: root.statusColor

        Behavior on color {
          enabled: root.previewState === "" && (!root.bar || root.bar.foregroundAnimationEnabled)
          ColorAnimation { duration: Commons.Style.duration(160) }
        }
      }

      SparklineCanvas {
        id: barSparkline
        width: Commons.Style.space(26)
        height: Commons.Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        paintActive: root.shouldPoll || root.previewState !== ""
        values: root.cpuHistory.length > 0 ? root.cpuHistory : [root.cpuPercent]
        maxPoints: 18
        compact: true
        showGrid: false
        showLatestDot: false
        lineWidth: 1.4
        fillAlpha: root.isCritical ? 0.34 : 0.22
        strokeColor: root.isCritical
          ? root.urgentColor
          : (root.isElevated ? root.warningColor : Commons.Util.alpha(root.barNormalColor, 0.88))
      }
    }
  }

  // ---------------------------------------------------------------- popup card

  Ui.PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Commons.Style.space(344))
    contentHeight: popup.fittedContentHeight(popupLoader.implicitHeight)

    // Lazily mount PopupContent only while the card is visible so idle bars
    // allocate zero offscreen Canvas textures or popup bindings.
    Loader {
      id: popupLoader
      width: parent.width
      active: popup.visible
      asynchronous: false
      sourceComponent: Component {
        PopupContent {
          width: popupLoader.width
          widget: root
          strings: tr
        }
      }
    }
  }
}
