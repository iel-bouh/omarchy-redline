import QtQuick
import qs.Commons as Commons

// Theme-aware rolling time-series sparkline / area graph.
// Only repaints when visible and active to avoid offscreen Canvas churn.
Canvas {
  id: root

  property var values: []
  property int maxPoints: 36
  property color strokeColor: Commons.Color.accent
  property color gridColor: Commons.Util.alpha(Commons.Color.popups.text, 0.14)
  property real fillAlpha: 0.22
  property real lineWidth: 1.6
  property bool showGrid: true
  property bool showLatestDot: true
  property bool compact: false
  property bool paintActive: true

  function schedulePaint() {
    if (root.visible && root.paintActive && root.width > 2 && root.height > 2) {
      root.requestPaint()
    }
  }

  onValuesChanged: root.schedulePaint()
  onStrokeColorChanged: root.schedulePaint()
  onGridColorChanged: root.schedulePaint()
  onWidthChanged: root.schedulePaint()
  onHeightChanged: root.schedulePaint()
  onVisibleChanged: root.schedulePaint()
  onPaintActiveChanged: root.schedulePaint()

  onPaint: {
    const ctx = getContext("2d")
    const w = root.width
    const h = root.height
    if (!ctx || w <= 2 || h <= 2) return
    ctx.clearRect(0, 0, w, h)

    const padTop = root.compact ? 1.5 : 4
    const padBottom = root.compact ? 1.5 : 3
    const padX = root.compact ? 1 : 2
    const plotW = Math.max(1, w - padX * 2)
    const plotH = Math.max(1, h - padTop - padBottom)
    const baseY = h - padBottom

    if (root.showGrid && !root.compact) {
      ctx.save()
      ctx.strokeStyle = root.gridColor
      ctx.lineWidth = 1
      const midY = Math.round(padTop + plotH * 0.5) + 0.5
      ctx.beginPath()
      ctx.moveTo(padX, midY)
      ctx.lineTo(w - padX, midY)
      ctx.stroke()

      ctx.beginPath()
      ctx.moveTo(padX, Math.round(baseY) + 0.5)
      ctx.lineTo(w - padX, Math.round(baseY) + 0.5)
      ctx.stroke()
      ctx.restore()
    }

    const rawPts = Array.isArray(root.values) ? root.values : []
    if (rawPts.length === 0) return

    const slots = Math.max(2, root.maxPoints)
    const pts = rawPts.length > slots ? rawPts.slice(rawPts.length - slots) : rawPts
    const count = pts.length
    const stepX = plotW / (slots - 1)
    const rtl = root.LayoutMirroring.enabled

    function pointX(idx) {
      const offsetIdx = (slots - count) + idx
      const x = padX + offsetIdx * stepX
      return rtl ? (w - x) : x
    }

    function pointY(val) {
      const clamped = Math.max(0, Math.min(100, Number(val) || 0))
      return baseY - (clamped / 100.0) * plotH
    }

    const firstX = count === 1 ? (rtl ? w - padX : padX) : pointX(0)
    const lastX = pointX(count - 1)
    const lastY = pointY(pts[count - 1])

    const grad = ctx.createLinearGradient(0, padTop, 0, baseY)
    grad.addColorStop(0, Qt.rgba(root.strokeColor.r, root.strokeColor.g, root.strokeColor.b, root.fillAlpha))
    grad.addColorStop(1, Qt.rgba(root.strokeColor.r, root.strokeColor.g, root.strokeColor.b, 0.02))

    ctx.beginPath()
    ctx.moveTo(firstX, baseY)
    if (count === 1) {
      ctx.lineTo(firstX, lastY)
      ctx.lineTo(lastX, lastY)
    } else {
      for (let i = 0; i < count; i++) {
        ctx.lineTo(pointX(i), pointY(pts[i]))
      }
    }
    ctx.lineTo(lastX, baseY)
    ctx.closePath()
    ctx.fillStyle = grad
    ctx.fill()

    ctx.beginPath()
    if (count === 1) {
      ctx.moveTo(firstX, lastY)
      ctx.lineTo(lastX, lastY)
    } else {
      for (let j = 0; j < count; j++) {
        const px = pointX(j)
        const py = pointY(pts[j])
        if (j === 0) ctx.moveTo(px, py)
        else ctx.lineTo(px, py)
      }
    }
    ctx.strokeStyle = root.strokeColor
    ctx.lineWidth = root.lineWidth
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    ctx.stroke()

    if (root.showLatestDot && !root.compact) {
      ctx.beginPath()
      ctx.arc(lastX, lastY, 2.5, 0, Math.PI * 2)
      ctx.fillStyle = root.strokeColor
      ctx.fill()
    }
  }
}
