import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons

BarWidget {
  id: root
  moduleName: "michael-steshenko.yabloko-bar"

  readonly property string baseUrl: "http://127.0.0.1:8787"
  property bool connected: false
  property var track: null

  readonly property bool hasMedia: connected && track !== null && !!(track.title || track.artist)
  readonly property bool isPlaying: hasMedia && !!track.playing
  readonly property bool isFavorited: hasMedia && !!track.favorited
  readonly property bool isSuggestLess: hasMedia && !!track.suggestLess
  readonly property string title: hasMedia ? (track.title || "") : ""
  readonly property string artist: hasMedia ? (track.artist || "") : ""
  readonly property string artworkUrl: hasMedia && track.artworkUrl ? track.artworkUrl : ""
  readonly property string playIcon: isPlaying ? "󰏤" : "󰐊"

  // Detect whether Omarchy's built-in media bar widget is currently mounted on
  // this bar so we never duplicate the track title:
  // - omarchy.media on the bar -> compact companion (★ 👎) while Yabloko is active
  // - omarchy.media disabled   -> full standalone now-playing widget
  property var builtInMediaWidget: null
  readonly property bool companionMode: builtInMediaWidget !== null
  readonly property var activeMpris: builtInMediaWidget && builtInMediaWidget.activePlayer !== undefined
    ? builtInMediaWidget.activePlayer
    : null
  readonly property string builtInTitle: builtInMediaWidget && typeof builtInMediaWidget.title === "string"
    ? builtInMediaWidget.title
    : ""
  readonly property bool mprisIsYabloko: {
    if (!builtInMediaWidget || !hasMedia) return false
    if (activeMpris) {
      var id = (String(activeMpris.identity || "") + " " + String(activeMpris.desktopEntry || "")).toLowerCase()
      if (id.indexOf("yabloko") !== -1) return true
      if (activeMpris.trackTitle && activeMpris.trackTitle === root.title) return true
    }
    return builtInTitle !== "" && builtInTitle === root.title
  }

  function detectBuiltInMediaWidget() {
    var top = root.parent
    while (top && top.parent) top = top.parent
    var fallback = null
    if (top) {
      var stack = [top]
      while (stack.length > 0) {
        var item = stack.pop()
        if (!item) continue
        if (item !== root && item.moduleName === "omarchy.media") {
          if (item.activePlayer !== undefined || typeof item.title === "string") {
            root.builtInMediaWidget = item
            return
          }
          fallback = item
        }
        var kids = item.children
        if (kids) {
          for (var i = 0; i < kids.length; i++) stack.push(kids[i])
        }
      }
    }
    root.builtInMediaWidget = fallback
  }

  readonly property color barFg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property color fg: root.bar ? root.bar.foreground : Commons.Color.foreground
  readonly property string barFont: root.bar ? root.bar.fontFamily : ""
  readonly property bool isVertical: !!root.bar && !!root.bar.vertical

  property bool popupOpen: false
  readonly property bool acceptsUnderFullscreen: true
  readonly property bool scrolling: scrollAnim.running
  property real maxLabelWidth: 180

  function close() { popupOpen = false }

  function fetchState() {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", root.baseUrl + "/state")
    xhr.onreadystatechange = function() {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      if (xhr.status === 200) {
        try {
          var data = JSON.parse(xhr.responseText)
          root.connected = true
          root.track = data && data.state ? data.state : null
        } catch (e) {
          root.connected = false
          root.track = null
        }
      } else {
        root.connected = false
        root.track = null
      }
    }
    xhr.send()
  }

  function sendAction(endpoint) {
    var xhr = new XMLHttpRequest()
    xhr.open("POST", root.baseUrl + "/" + endpoint)
    xhr.onreadystatechange = function() {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      refreshSoon.restart()
    }
    xhr.send()
  }

  Timer {
    id: pollTimer
    interval: root.connected ? 1500 : 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.detectBuiltInMediaWidget()
      root.fetchState()
    }
  }

  Timer {
    id: refreshSoon
    interval: 180
    onTriggered: root.fetchState()
  }

  visible: hasMedia && (!companionMode || mprisIsYabloko || isPlaying)
  implicitWidth: row.implicitWidth + Style.space(companionMode ? 8 : 14)
  implicitHeight: barSize

  // Background wheel/right-click/middle-click handler
  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.RightButton | Qt.MiddleButton
    onClicked: function(mouse) {
      if (!root.hasMedia) return
      if (mouse.button === Qt.MiddleButton) root.sendAction("next")
      else if (mouse.button === Qt.RightButton) root.popupOpen = !root.popupOpen
    }
    onWheel: function(wheel) {
      if (!root.hasMedia) return
      if (wheel.angleDelta.y > 0) root.sendAction("previous")
      else if (wheel.angleDelta.y < 0) root.sendAction("next")
    }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(6)

    // Play / pause glyph (standalone mode only)
    Item {
      width: glyph.implicitWidth + Style.space(4)
      height: root.barSize
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.companionMode

      Text {
        id: glyph
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: root.playIcon
        property real dim: root.isPlaying ? 1 : 1.5
        color: Qt.darker(root.barFg, dim)
        font.family: root.barFont
        font.pixelSize: Style.font.body
        Behavior on dim {
          enabled: !root.bar || root.bar.foregroundAnimationEnabled
          NumberAnimation { duration: Style.duration(160) }
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) root.popupOpen = !root.popupOpen
          else if (mouse.button === Qt.MiddleButton) root.sendAction("next")
          else root.sendAction("play-pause")
        }
      }
    }

    // Track title + artist (standalone mode only; click opens popup card)
    Item {
      id: scrollClip
      width: Math.min(root.maxLabelWidth, labelText.implicitWidth)
      height: root.barSize
      clip: true
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.companionMode && !root.isVertical && root.title !== ""

      Text {
        id: labelText
        textFormat: Text.PlainText
        text: root.title + (root.artist ? "  ·  " + root.artist : "")
        color: root.barFg
        font.family: root.barFont
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter

        property bool needsScroll: implicitWidth > scrollClip.width

        NumberAnimation on x {
          id: scrollAnim
          running: labelText.needsScroll && !root.companionMode && root.isPlaying && root.visible && !!root.bar && !root.bar.barHidden && !root.underFullscreen && !root.bar.sessionLocked && !root.popupOpen && !root.bar.vertical && !Style.reduceMotion
          onRunningChanged: if (!running) labelText.x = 0
          loops: Animation.Infinite
          duration: Style.duration(Math.max(6000, labelText.implicitWidth * 25))
          from: scrollClip.width
          to: -labelText.implicitWidth
          easing.type: Easing.Linear
        }
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function(mouse) {
          if (mouse.button === Qt.MiddleButton) root.sendAction("next")
          else root.popupOpen = !root.popupOpen
        }
        onWheel: function(wheel) {
          if (wheel.angleDelta.y > 0) root.sendAction("previous")
          else if (wheel.angleDelta.y < 0) root.sendAction("next")
        }
        onEntered: if (root.bar) root.bar.showTooltip(root, root.title + (root.artist ? " — " + root.artist : ""))
        onExited: if (root.bar) root.bar.hideTooltip(root)
      }
    }

    // Favorite button (always visible while Yabloko is active)
    Item {
      width: favGlyph.implicitWidth + Style.space(4)
      height: root.barSize
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.isVertical

      Text {
        id: favGlyph
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: root.isFavorited ? "󰓎" : "󰓒"
        color: (root.isFavorited || favArea.containsMouse)
          ? Commons.Color.accent
          : Qt.darker(root.barFg, 1.35)
        font.family: root.barFont
        font.pixelSize: Style.font.body
      }

      MouseArea {
        id: favArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) root.popupOpen = !root.popupOpen
          else if (mouse.button === Qt.MiddleButton) root.sendAction("next")
          else root.sendAction("toggle-favorite")
        }
        onEntered: if (root.bar) root.bar.showTooltip(root, root.isFavorited ? "Remove from favorites" : "Favorite")
        onExited: if (root.bar) root.bar.hideTooltip(root)
      }
    }

    // Suggest less button (always visible while Yabloko is active)
    Item {
      width: thumbGlyph.implicitWidth + Style.space(4)
      height: root.barSize
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.isVertical

      Text {
        id: thumbGlyph
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: root.isSuggestLess ? "󰔐" : "󰔑"
        color: (root.isSuggestLess || thumbArea.containsMouse)
          ? root.barFg
          : Qt.darker(root.barFg, 1.45)
        font.family: root.barFont
        font.pixelSize: Style.font.body
      }

      MouseArea {
        id: thumbArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) root.popupOpen = !root.popupOpen
          else if (mouse.button === Qt.MiddleButton) root.sendAction("next")
          else root.sendAction("suggest-less")
        }
        onEntered: if (root.bar) root.bar.showTooltip(root, "Suggest less")
        onExited: if (root.bar) root.bar.hideTooltip(root)
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      anchors.fill: parent
      spacing: Style.space(10)

      // Song header (click brings up Yabloko)
      Item {
        width: parent.width
        height: Style.space(64)

        Row {
          spacing: Style.space(10)
          width: parent.width

          BorderSurface {
            width: Style.space(64)
            height: Style.space(64)
            radius: Style.spacing.labelGap
            color: Style.normalFillFor(root.fg, Commons.Color.accent)
            borderSpec: Border.controlSpec("normal", root.fg, Commons.Color.accent)

            SizedImage {
              id: albumArt
              anchors.fill: parent
              anchors.margins: Style.space(2)
              crop: true
              cache: false
              url: popup.visible && root.artworkUrl ? root.artworkUrl : ""
              visible: String(url) !== ""
            }

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              visible: albumArt.status !== Image.Ready
              text: "󰝚"
              color: root.fg
              font.family: root.barFont
              font.pixelSize: Style.font.displayLarge
            }
          }

          Column {
            spacing: Style.space(4)
            width: parent.width - Style.space(74)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              textFormat: Text.PlainText
              text: root.title || "Nothing playing"
              color: root.fg
              font.family: root.barFont
              font.pixelSize: Style.font.subtitle
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              textFormat: Text.PlainText
              text: root.artist
              color: Qt.darker(root.fg, 1.3)
              font.family: root.barFont
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
              width: parent.width
              visible: text !== ""
            }
          }
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.sendAction("show")
            root.popupOpen = false
          }
        }
      }

      // Rating + transport controls
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(6)
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true

        Button {
          iconText: root.isFavorited ? "󰓎" : "󰓒"
          foreground: root.isFavorited ? Commons.Color.accent : root.fg
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          enabled: root.hasMedia
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.sendAction("toggle-favorite")
        }

        Button {
          iconText: root.isSuggestLess ? "󰔐" : "󰔑"
          foreground: root.fg
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          enabled: root.hasMedia
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.sendAction("suggest-less")
        }

        Button {
          iconText: "󰒮"
          foreground: root.fg
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          enabled: root.hasMedia
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.sendAction("previous")
        }

        Button {
          iconText: root.playIcon
          foreground: root.fg
          horizontalPadding: Style.spacing.panelGap
          verticalPadding: Style.spacing.controlPaddingY
          iconSize: Style.font.iconLarge
          enabled: root.hasMedia
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.sendAction("play-pause")
        }

        Button {
          iconText: "󰒭"
          foreground: root.fg
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          enabled: root.hasMedia
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.sendAction("next")
        }
      }
    }
  }
}
