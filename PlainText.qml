import QtQuick
import qs.Commons as Commons

// Safe text element that always renders as PlainText so untrusted input can
// never be parsed as Qt rich text or load remote resources.
Text {
  textFormat: Text.PlainText
  color: Commons.Color.popups.text
  font.family: Commons.Style.font.family
  font.pixelSize: Commons.Style.font.body
  renderType: Text.NativeRendering
}
