import QtQuick
import Quickshell
import qs.Commons as Commons
import qs.Ui as Ui

// Mini Pet's bar widget. On a live bar he takes zero width in the bar layout
// and mounts directly inside the bar's own PanelWindow (on top of the other
// widgets at high z) so he is truly part of the top bar: strictly within the
// bar's bounds, moving across every widget without stealing their clicks, and
// hiding automatically under fullscreen windows, bar hide, and session lock.
// When he speaks, a click-through PopupWindow shows his speech bubble cleanly
// just below (or above) the bar. When loaded standalone (e.g. `omarchy agent
// look plugin`), he draws inline so every pose can be inspected.
Ui.BarWidget {
  id: root
  moduleName: "amad.minipet"

  // Opt in to receiving underFullscreen updates from Bar.qml.
  property bool acceptsUnderFullscreen: true

  // Preview-only knobs for `omarchy agent look plugin --set pose=...`.
  property string pose: ""
  property string sayText: ""

  readonly property bool liveBar: root.bar !== null
  readonly property var hostWindow: root.QsWindow.window
  readonly property var hostContent: hostWindow ? hostWindow.contentItem : null
  readonly property string barPos: root.bar ? String(root.bar.position || "top") : "top"
  readonly property bool barOnBottom: barPos === "bottom"
  readonly property bool barVisible: liveBar && hostContent !== null
    && root.visible
    && !root.underFullscreen
    && !root.bar.barHidden
    && !root.bar.sessionLocked

  readonly property color ink: root.bar
    ? (root.bar.barForeground !== undefined && String(root.bar.barForeground) !== "#00000000"
      ? root.bar.barForeground : root.bar.foreground)
    : Commons.Color.foreground

  implicitWidth: liveBar ? (root.vertical ? root.barSize : 0) : Commons.Style.space(180)
  implicitHeight: root.barSize

  // Inline preview (used by `omarchy agent look plugin`).
  Loader {
    anchors.fill: parent
    active: !root.liveBar
    sourceComponent: Component {
      MiniPet {
        anchors.fill: parent
        groundY: height - 1
        catHeight: Math.max(16, height - 1)
        bubbleBelow: false
        showInlineBubble: true
        interactive: false
        inkColor: Commons.Color.foreground
        previewPose: root.pose !== "" ? root.pose : "walk"
        previewBubble: root.sayText
      }
    }
  }

  // Live cat: on horizontal bars he lives directly inside the bar's own window
  // so he roams freely across all widgets and drops behind fullscreen apps.
  // On vertical bars he stays nestled inside his bar slot.
  MiniPet {
    id: livePet
    parent: root.liveBar && !root.vertical && root.hostContent ? root.hostContent : root
    z: 999
    anchors.fill: parent
    visible: root.barVisible
    active: visible
    groundY: Math.max(1, height - 1)
    catHeight: Math.max(16, (root.vertical ? Math.min(width, height) : height) - 1)
    bubbleBelow: !root.barOnBottom
    showInlineBubble: false
    interactive: visible
    inkColor: root.ink

    onBubbleShownChanged: if (bubbleShown && bubbleLoader.item) bubbleLoader.item.anchor.updateAnchor()
    onBubbleTextChanged: if (bubbleShown && bubbleLoader.item) bubbleLoader.item.anchor.updateAnchor()
  }

  // Click-through speech bubble anchored to the bar window, only mapped while
  // Mini Pet is actively speaking.
  Loader {
    id: bubbleLoader
    active: root.liveBar && root.hostWindow !== null
    sourceComponent: Component {
      PopupWindow {
        id: bubblePopup

        visible: root.barVisible && livePet.bubbleShown
        color: "transparent"
        mask: Region {}
        implicitWidth: Math.ceil(bubbleBox.implicitWidth)
        implicitHeight: Math.ceil(bubbleBox.implicitHeight + pointerSize)

        readonly property int pointerSize: Commons.Style.space(6)
        readonly property bool scaleReady: visible && root.hostWindow
          && Math.round(devicePixelRatio * 120) === Math.round(root.hostWindow.devicePixelRatio * 120)
        property bool revealed: false

        onVisibleChanged: {
          if (!visible) revealed = false
          else anchor.updateAnchor()
        }
        onScaleReadyChanged: if (scaleReady) Qt.callLater(function() {
          if (bubblePopup.scaleReady) bubblePopup.revealed = true
        })

        anchor {
          window: root.hostWindow
          adjustment: PopupAdjustment.Slide
          edges: Edges.Top | Edges.Left
          gravity: Edges.Bottom | Edges.Right
          rect.width: 1
          rect.height: 1

          onAnchoring: {
            if (!root.hostWindow) return
            if (root.vertical) {
              let p = root.hostWindow.contentItem.mapFromItem(root, 0, root.height / 2)
              bubblePopup.anchor.rect.x = root.barPos === "right"
                ? -bubblePopup.implicitWidth - Commons.Style.space(4)
                : root.hostWindow.width + Commons.Style.space(4)
              bubblePopup.anchor.rect.y = Math.round(p.y - bubblePopup.implicitHeight / 2)
              return
            }
            let px = Math.round(livePet.posX - bubblePopup.implicitWidth / 2)
            let py = root.barOnBottom
              ? -bubblePopup.implicitHeight - Commons.Style.space(4)
              : root.hostWindow.height + Commons.Style.space(4)
            bubblePopup.anchor.rect.x = px
            bubblePopup.anchor.rect.y = py
          }
        }

        Item {
          anchors.fill: parent
          opacity: bubblePopup.revealed ? 1 : 0
          scale: bubblePopup.revealed ? 1 : 0.96
          transformOrigin: root.barOnBottom ? Item.Bottom : Item.Top
          Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.OutCubic } }
          Behavior on scale { NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.Bezier; easing.bezierCurve: Commons.Style.easeOut } }

          // Little diamond pointer toward Mini Pet.
          Rectangle {
            width: Commons.Style.space(8)
            height: width
            rotation: 45
            color: bubbleBox.color
            border.color: bubbleBox.border.color
            border.width: bubbleBox.border.width
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.barOnBottom ? (bubbleBox.height - height / 2 - 1) : (bubblePopup.pointerSize - height / 2 + 1)
          }

          Rectangle {
            id: bubbleBox
            width: implicitWidth
            height: implicitHeight
            implicitWidth: bubbleLabel.implicitWidth + Commons.Style.space(16)
            implicitHeight: bubbleLabel.implicitHeight + Commons.Style.space(10)
            y: root.barOnBottom ? 0 : bubblePopup.pointerSize
            radius: Math.min(height / 2, Commons.Style.space(10))
            color: Commons.Color.popups.background
            border.color: Commons.Color.popups.border
            border.width: 1

            Text {
              id: bubbleLabel
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: livePet.bubbleText
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.body
            }
          }

          // Seam cover so pointer and pill merge cleanly.
          Rectangle {
            width: Commons.Style.space(8)
            height: Commons.Style.space(4)
            color: bubbleBox.color
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.barOnBottom ? (bubbleBox.height - height - 1) : (bubblePopup.pointerSize + 1)
          }
        }
      }
    }
  }
}
