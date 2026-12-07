import QtQuick
import qs.Commons as Commons
import qs.Ui as Ui
import "Model.js" as Model

// Full telemetry view rendered lazily inside BarWidget's PopupCard.
Column {
  id: root

  required property var widget
  required property var strings

  readonly property color subtleText: Commons.Util.alpha(Commons.Color.popups.text, 0.64)

  spacing: Commons.Style.space(10)

  // 1. Header
  Item {
    width: root.width
    height: Math.max(headerLeft.implicitHeight, headerRight.implicitHeight)

    Row {
      id: headerLeft
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      spacing: Commons.Style.space(7)

      PlainText {
        text: root.widget.barIcon
        font.pixelSize: Commons.Style.font.icon
        color: root.widget.popupStatusColor
        anchors.verticalCenter: parent.verticalCenter
      }

      PlainText {
        text: root.strings.t("title")
        font.pixelSize: Commons.Style.font.subtitle
        font.bold: true
        anchors.verticalCenter: parent.verticalCenter
      }

      Rectangle {
        radius: Commons.Style.space(4)
        color: Commons.Util.alpha(root.widget.popupStatusColor, 0.16)
        border.width: 1
        border.color: Commons.Util.alpha(root.widget.popupStatusColor, 0.45)
        implicitWidth: statusPillText.implicitWidth + Commons.Style.space(10)
        implicitHeight: statusPillText.implicitHeight + Commons.Style.space(4)
        anchors.verticalCenter: parent.verticalCenter

        PlainText {
          id: statusPillText
          anchors.centerIn: parent
          text: root.widget.severityLabel
          font.pixelSize: Commons.Style.font.caption
          font.bold: true
          color: root.widget.popupStatusColor
        }
      }
    }

    Row {
      id: headerRight
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Commons.Style.space(6)

      Rectangle {
        width: Commons.Style.space(24)
        height: Commons.Style.space(24)
        radius: Commons.Style.space(4)
        color: refreshArea.containsMouse
          ? Commons.Util.alpha(Commons.Color.popups.text, 0.12)
          : Commons.Util.alpha(Commons.Color.popups.text, 0.05)

        Behavior on color {
          ColorAnimation { duration: Commons.Style.duration(140) }
        }

        PlainText {
          anchors.centerIn: parent
          text: "󰑐"
          font.pixelSize: Commons.Style.font.body
          color: refreshArea.containsMouse ? Commons.Color.accent : root.subtleText
        }

        MouseArea {
          id: refreshArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.widget.pollNow()
        }
      }
    }
  }

  // 2. Blowup alert banner (only visible when critical)
  Rectangle {
    visible: root.widget.formattedAlerts !== ""
    width: root.width
    implicitHeight: alertRow.implicitHeight + Commons.Style.space(10)
    radius: Commons.Style.space(5)
    color: Commons.Util.alpha(root.widget.urgentColor, 0.14)
    border.width: 1
    border.color: Commons.Util.alpha(root.widget.urgentColor, 0.55)

    Row {
      id: alertRow
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: Commons.Style.space(8)
      anchors.rightMargin: Commons.Style.space(8)
      spacing: Commons.Style.space(6)

      PlainText {
        text: "󰀦"
        color: root.widget.urgentColor
        font.pixelSize: Commons.Style.font.body
        anchors.verticalCenter: parent.verticalCenter
      }

      PlainText {
        width: parent.width - Commons.Style.space(22)
        text: root.strings.t("alert.banner").arg(root.widget.formattedAlerts)
        color: root.widget.urgentColor
        font.pixelSize: Commons.Style.font.bodySmall
        font.bold: true
        wrapMode: Text.WordWrap
      }
    }
  }

  // 3. CPU Live Graph Card
  Ui.BorderSurface {
    width: root.width
    implicitHeight: cpuBox.implicitHeight + Commons.Style.space(16)
    radius: Math.max(Commons.Style.space(5), Commons.Style.cornerRadius > 0 ? Math.min(Commons.Style.cornerRadius, Commons.Style.space(8)) : Commons.Style.space(5))
    color: Commons.Util.alpha(Commons.Color.popups.text, 0.04)
    borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

    Column {
      id: cpuBox
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Commons.Style.space(8)
      spacing: Commons.Style.space(6)

      Item {
        width: parent.width
        height: Math.max(cpuLabelRow.implicitHeight, cpuValRow.implicitHeight)

        Row {
          id: cpuLabelRow
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          spacing: Commons.Style.space(6)

          PlainText {
            text: "󰻠"
            font.pixelSize: Commons.Style.font.body
            color: root.widget.metricColor(root.widget.cpuPercent, root.widget.cpuAlertPercent, 15)
            anchors.verticalCenter: parent.verticalCenter
          }

          PlainText {
            text: root.strings.t("section.cpu")
            font.pixelSize: Commons.Style.font.body
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
          }

          PlainText {
            text: root.strings.tn("metric.cores", root.widget.cpuCores).arg(Commons.I18n.formatNumber(root.widget.cpuCores))
            font.pixelSize: Commons.Style.font.caption
            color: root.subtleText
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        Row {
          id: cpuValRow
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Commons.Style.space(8)

          PlainText {
            text: root.strings.t("metric.load").arg(Commons.I18n.formatNumber(root.widget.load1, 2))
            font.pixelSize: Commons.Style.font.caption
            color: root.subtleText
            anchors.verticalCenter: parent.verticalCenter
          }

          PlainText {
            text: root.strings.t("metric.percent").arg(Commons.I18n.formatNumber(Math.round(root.widget.cpuPercent)))
            font.pixelSize: Commons.Style.font.subtitle
            font.bold: true
            color: root.widget.metricColor(root.widget.cpuPercent, root.widget.cpuAlertPercent, 15)
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }

      SparklineCanvas {
        width: parent.width
        height: Commons.Style.space(58)
        values: root.widget.cpuHistory.length > 0 ? root.widget.cpuHistory : [root.widget.cpuPercent]
        maxPoints: Model.MAX_HISTORY
        strokeColor: root.widget.metricColor(root.widget.cpuPercent, root.widget.cpuAlertPercent, 15)
        fillAlpha: 0.24
        lineWidth: 1.8
        showGrid: true
        showLatestDot: true
      }

      Item {
        width: parent.width
        height: cpuFooterLeft.implicitHeight

        PlainText {
          id: cpuFooterLeft
          anchors.left: parent.left
          text: root.strings.t("metric.peak").arg(Commons.I18n.formatNumber(root.widget.cpuPeakRecent))
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
        }

        PlainText {
          anchors.right: parent.right
          visible: root.widget.cpuPeakC >= 0
          text: root.strings.t("metric.tempC").arg(Commons.I18n.formatNumber(Math.round(root.widget.cpuPeakC)))
          font.pixelSize: Commons.Style.font.caption
          color: root.widget.tempColor(root.widget.cpuPeakC, root.widget.tempAlertC, 10)
        }
      }
    }
  }

  // 4. GPU Section
  Ui.BorderSurface {
    width: root.width
    implicitHeight: gpuBox.implicitHeight + Commons.Style.space(16)
    radius: Math.max(Commons.Style.space(5), Commons.Style.cornerRadius > 0 ? Math.min(Commons.Style.cornerRadius, Commons.Style.space(8)) : Commons.Style.space(5))
    color: Commons.Util.alpha(Commons.Color.popups.text, 0.04)
    borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

    Column {
      id: gpuBox
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Commons.Style.space(8)
      spacing: Commons.Style.space(6)

      Item {
        width: parent.width
        height: Math.max(gpuLeftRow.implicitHeight, gpuPctText.implicitHeight)

        Row {
          id: gpuLeftRow
          anchors.left: parent.left
          anchors.right: gpuPctText.left
          anchors.rightMargin: Commons.Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Commons.Style.space(6)

          PlainText {
            text: "󰢮"
            font.pixelSize: Commons.Style.font.body
            color: root.widget.gpuAvailable
              ? root.widget.metricColor(root.widget.gpuPercent, root.widget.gpuAlertPercent, 15)
              : root.subtleText
            anchors.verticalCenter: parent.verticalCenter
          }

          PlainText {
            text: root.strings.t("section.gpu")
            font.pixelSize: Commons.Style.font.body
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
          }

          PlainText {
            text: root.widget.gpuAvailable ? root.widget.gpuName : root.strings.t("metric.gpuUnavailable")
            font.pixelSize: Commons.Style.font.caption
            color: root.subtleText
            elide: Text.ElideRight
            width: Math.max(0, parent.width - Commons.Style.space(54))
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        PlainText {
          id: gpuPctText
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: root.widget.gpuAvailable && root.widget.gpuPercent >= 0
            ? root.strings.t("metric.percent").arg(Commons.I18n.formatNumber(Math.round(root.widget.gpuPercent)))
            : "--"
          font.pixelSize: Commons.Style.font.subtitle
          font.bold: true
          color: root.widget.gpuAvailable
            ? root.widget.metricColor(root.widget.gpuPercent, root.widget.gpuAlertPercent, 15)
            : root.subtleText
        }
      }

      SparklineCanvas {
        visible: root.widget.gpuAvailable && root.widget.gpuPercent >= 0
        width: parent.width
        height: Commons.Style.space(28)
        values: root.widget.gpuHistory.length > 0 ? root.widget.gpuHistory : [Math.max(0, root.widget.gpuPercent)]
        maxPoints: Model.MAX_HISTORY
        strokeColor: root.widget.metricColor(root.widget.gpuPercent, root.widget.gpuAlertPercent, 15)
        fillAlpha: 0.20
        lineWidth: 1.5
        showGrid: false
        showLatestDot: true
      }

      Item {
        visible: root.widget.gpuAvailable
        width: parent.width
        height: gpuDetailLeft.implicitHeight

        PlainText {
          id: gpuDetailLeft
          anchors.left: parent.left
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          text: {
            if (root.widget.gpuVramTotalGib > 0) {
              return root.strings.t("metric.gpuVram")
                .arg(Commons.I18n.formatNumber(root.widget.gpuVramUsedGib, 1))
                .arg(Commons.I18n.formatNumber(root.widget.gpuVramTotalGib, 1))
            }
            if (root.widget.gpuMaxFreqMhz > 0) {
              return root.strings.t("metric.gpuUnified")
                .arg(Commons.I18n.formatNumber(root.widget.gpuFreqMhz) + "/" + Commons.I18n.formatNumber(root.widget.gpuMaxFreqMhz))
            }
            return ""
          }
        }

        PlainText {
          anchors.right: parent.right
          visible: root.widget.gpuTempC >= 0
          font.pixelSize: Commons.Style.font.caption
          color: root.widget.tempColor(root.widget.gpuTempC, root.widget.tempAlertC, 10)
          text: root.widget.formatTemp(root.widget.gpuTempC)
        }
      }

      MetricBar {
        visible: root.widget.gpuAvailable && root.widget.gpuVramTotalGib > 0
        width: parent.width
        value: root.widget.gpuVramTotalGib > 0 ? (root.widget.gpuVramUsedGib / root.widget.gpuVramTotalGib * 100) : 0
        fillColor: root.widget.metricColor(
          root.widget.gpuVramTotalGib > 0 ? (root.widget.gpuVramUsedGib / root.widget.gpuVramTotalGib * 100) : 0,
          root.widget.memAlertPercent,
          12
        )
      }
    }
  }

  // 5. Memory Row
  Column {
    width: root.width
    spacing: Commons.Style.space(4)

    Item {
      width: parent.width
      height: Math.max(memLeft.implicitHeight, memRight.implicitHeight)

      Row {
        id: memLeft
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Commons.Style.space(6)

        PlainText {
          text: "󰍛"
          font.pixelSize: Commons.Style.font.body
          color: root.widget.metricColor(root.widget.memPercent, root.widget.memAlertPercent, 12)
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          text: root.strings.t("section.memory")
          font.pixelSize: Commons.Style.font.body
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          visible: root.widget.swapUsedGib >= 0.1
          text: root.strings.t("metric.swapUsed").arg(Commons.I18n.formatNumber(root.widget.swapUsedGib, 1))
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Row {
        id: memRight
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Commons.Style.space(6)

        PlainText {
          text: root.strings.t("metric.gibOf")
            .arg(Commons.I18n.formatNumber(root.widget.memUsedGib, 1))
            .arg(Commons.I18n.formatNumber(root.widget.memTotalGib, 1))
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          text: root.strings.t("metric.percent").arg(Commons.I18n.formatNumber(Math.round(root.widget.memPercent)))
          font.pixelSize: Commons.Style.font.body
          font.bold: true
          color: root.widget.metricColor(root.widget.memPercent, root.widget.memAlertPercent, 12)
          anchors.verticalCenter: parent.verticalCenter
        }
      }
    }

    MetricBar {
      width: parent.width
      value: root.widget.memPercent
      fillColor: root.widget.metricColor(root.widget.memPercent, root.widget.memAlertPercent, 12)
    }
  }

  // 6. Disk Row
  Column {
    width: root.width
    spacing: Commons.Style.space(4)

    Item {
      width: parent.width
      height: Math.max(diskLeft.implicitHeight, diskRight.implicitHeight)

      Row {
        id: diskLeft
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Commons.Style.space(6)

        PlainText {
          text: "󰋊"
          font.pixelSize: Commons.Style.font.body
          color: root.widget.metricColor(root.widget.diskPercent, root.widget.diskAlertPercent, 10)
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          text: root.strings.t("section.disk")
          font.pixelSize: Commons.Style.font.body
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          visible: root.widget.diskIoMbPerSec >= 0.5
          text: root.strings.t("metric.diskIo").arg(Commons.I18n.formatNumber(root.widget.diskIoMbPerSec, root.widget.diskIoMbPerSec >= 10 ? 0 : 1))
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Row {
        id: diskRight
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Commons.Style.space(6)

        PlainText {
          text: root.strings.t("metric.gbOf")
            .arg(Commons.I18n.formatNumber(Math.round(root.widget.diskUsedGb)))
            .arg(Commons.I18n.formatNumber(Math.round(root.widget.diskTotalGb)))
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          text: root.strings.t("metric.percent").arg(Commons.I18n.formatNumber(Math.round(root.widget.diskPercent)))
          font.pixelSize: Commons.Style.font.body
          font.bold: true
          color: root.widget.metricColor(root.widget.diskPercent, root.widget.diskAlertPercent, 10)
          anchors.verticalCenter: parent.verticalCenter
        }
      }
    }

    MetricBar {
      width: parent.width
      value: root.widget.diskPercent
      fillColor: root.widget.metricColor(root.widget.diskPercent, root.widget.diskAlertPercent, 10)
    }
  }

  // 7. Thermals & Health Strip (3 equal tiles)
  Row {
    id: thermalRow
    width: root.width
    spacing: Commons.Style.space(6)

    readonly property real tileWidth: Math.floor((thermalRow.width - thermalRow.spacing * 2) / 3)

    Rectangle {
      width: thermalRow.tileWidth
      implicitHeight: cpuTileCol.implicitHeight + Commons.Style.space(10)
      radius: Commons.Style.space(5)
      color: Commons.Util.alpha(Commons.Color.popups.text, 0.04)
      border.width: 1
      border.color: Commons.Util.alpha(Commons.Color.popups.text, 0.10)

      Column {
        id: cpuTileCol
        anchors.centerIn: parent
        width: parent.width - Commons.Style.space(10)
        spacing: Commons.Style.space(2)

        PlainText {
          text: "󰔏 " + root.strings.t("heat.cpu")
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          elide: Text.ElideRight
          width: parent.width
        }

        PlainText {
          text: root.widget.formatTemp(root.widget.cpuTempC)
          font.pixelSize: Commons.Style.font.subtitle
          font.bold: true
          color: root.widget.tempColor(root.widget.cpuTempC, root.widget.tempAlertC, 10)
        }
      }
    }

    Rectangle {
      width: thermalRow.tileWidth
      implicitHeight: diskTileCol.implicitHeight + Commons.Style.space(10)
      radius: Commons.Style.space(5)
      color: Commons.Util.alpha(Commons.Color.popups.text, 0.04)
      border.width: 1
      border.color: Commons.Util.alpha(Commons.Color.popups.text, 0.10)

      Column {
        id: diskTileCol
        anchors.centerIn: parent
        width: parent.width - Commons.Style.space(10)
        spacing: Commons.Style.space(2)

        PlainText {
          text: "󰋊 " + root.strings.t("heat.disk")
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          elide: Text.ElideRight
          width: parent.width
        }

        PlainText {
          text: root.widget.formatTemp(root.widget.diskTempC)
          font.pixelSize: Commons.Style.font.subtitle
          font.bold: true
          color: root.widget.tempColor(root.widget.diskTempC, 75, 10)
        }
      }
    }

    Rectangle {
      width: thermalRow.width - thermalRow.tileWidth * 2 - thermalRow.spacing * 2
      implicitHeight: healthTileCol.implicitHeight + Commons.Style.space(10)
      radius: Commons.Style.space(5)
      color: root.widget.isCritical
        ? Commons.Util.alpha(root.widget.urgentColor, 0.12)
        : (root.widget.isElevated ? Commons.Util.alpha(root.widget.warningColor, 0.10) : Commons.Util.alpha(Commons.Color.popups.text, 0.04))
      border.width: 1
      border.color: root.widget.isCritical
        ? Commons.Util.alpha(root.widget.urgentColor, 0.45)
        : (root.widget.isElevated ? Commons.Util.alpha(root.widget.warningColor, 0.35) : Commons.Util.alpha(Commons.Color.popups.text, 0.10))

      Column {
        id: healthTileCol
        anchors.centerIn: parent
        width: parent.width - Commons.Style.space(10)
        spacing: Commons.Style.space(2)

        PlainText {
          text: "󰗶 " + root.strings.t("heat.health")
          font.pixelSize: Commons.Style.font.caption
          color: root.subtleText
          elide: Text.ElideRight
          width: parent.width
        }

        PlainText {
          text: root.widget.severityLabel
          font.pixelSize: Commons.Style.font.subtitle
          font.bold: true
          color: root.widget.popupStatusColor
          elide: Text.ElideRight
          width: parent.width
        }
      }
    }
  }

  Ui.PanelSeparator {
    width: root.width
  }

  // 8. Footer: local models status
  Item {
    width: root.width
    height: Math.max(modelsRow.implicitHeight, hintText.implicitHeight)

    Row {
      id: modelsRow
      anchors.left: parent.left
      anchors.right: hintText.left
      anchors.rightMargin: Commons.Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Commons.Style.space(5)

      PlainText {
        text: root.widget.hasLocalModel ? "󰧑" : "󰗡"
        font.pixelSize: Commons.Style.font.bodySmall
        color: root.widget.hasLocalModel ? Commons.Color.accent : root.subtleText
        anchors.verticalCenter: parent.verticalCenter
      }

      PlainText {
        text: root.widget.modelsLine
        font.pixelSize: Commons.Style.font.caption
        color: root.widget.hasLocalModel ? Commons.Color.popups.text : root.subtleText
        elide: Text.ElideRight
        width: Math.max(0, parent.width - Commons.Style.space(18))
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    PlainText {
      id: hintText
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: root.strings.t("hint.rightClickRefresh")
      font.pixelSize: Commons.Style.font.caption
      color: root.subtleText
    }
  }
}
