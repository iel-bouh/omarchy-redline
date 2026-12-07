import QtQuick
import qs.Commons as Commons

Item {
  id: root

  property real value: 0
  property color fillColor: Commons.Color.accent
  property color trackColor: Commons.Util.alpha(Commons.Color.popups.text, 0.12)
  property real barRadius: Commons.Style.space(3)

  implicitHeight: Commons.Style.space(5)
  implicitWidth: Commons.Style.space(120)

  readonly property real ratio: Math.max(0, Math.min(1, Number(root.value) / 100))

  Rectangle {
    anchors.fill: parent
    radius: root.barRadius
    color: root.trackColor
    clip: true

    Rectangle {
      id: fill
      height: parent.height
      width: Math.max(root.ratio > 0 ? Commons.Style.space(3) : 0, Math.round(parent.width * root.ratio))
      radius: root.barRadius
      color: root.fillColor

      Behavior on width {
        NumberAnimation {
          duration: Commons.Style.duration(180)
          easing.type: Easing.OutCubic
        }
      }

      Behavior on color {
        ColorAnimation {
          duration: Commons.Style.duration(160)
          easing.type: Easing.OutCubic
        }
      }
    }
  }
}
