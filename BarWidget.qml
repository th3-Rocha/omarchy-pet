import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The smiley. Click: the pet comes out or goes home. Right click: settings.
BarWidget {
  id: root
  moduleName: "rocha.pet"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var pet: bar && bar.shell ? bar.shell.firstPartyServiceFor("rocha.pet") : null
  readonly property bool out: !!pet && pet.out
  property bool popupOpen: false
  function close() { popupOpen = false }

  readonly property bool locked: !!bar && bar.sessionLocked === true
  onLockedChanged: if (pet) pet.locked = locked

  QtObject { id: strings; function t(key) { return root.pet ? root.pet.t(key) : "" } }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰱱"
    labelVisible: false
    fixedWidth: root.vertical ? -1 : Style.bar.iconSlot
    fixedHeight: root.vertical ? Style.bar.iconSlot : -1
    tooltipText: root.pet ? strings.t(root.out ? "tooltip.leave" : "tooltip.call").arg(root.pet.petName) : ""
    onPressed: function(mouseButton) {
      if (!root.pet) return
      if (mouseButton === Qt.RightButton) {
        root.pet.refreshAgents()
        root.popupOpen = !root.popupOpen
        return
      }
      var window = root.QsWindow.window, at = root.mapToItem(null, root.width / 2, root.height / 2)
      var screen = window.screen, side = root.bar.position
      root.pet.toggle(screen, Qt.point(side === "right" ? screen.width - window.width + at.x : at.x,
                                       side === "bottom" ? screen.height - window.height + at.y : at.y))
    }

    Image {
      anchors.centerIn: parent
      readonly property real side: Math.round(Style.font.icon * 1.12)
      width: side
      height: side
      sourceSize: Qt.size(side * 3, side * 3)
      source: Qt.resolvedUrl("art/face.svg")
      smooth: true
      mipmap: true
      scale: button.pressScale
      // The face went out with the pet; its place on the bar waits, faded.
      opacity: root.out ? 0.4 : 1
      Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(330))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      component Label: Text {
        textFormat: Text.PlainText
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      Label { text: root.pet ? root.pet.petName : ""; font.pixelSize: Style.font.subtitle; font.bold: true }

      Label { text: strings.t("menu.animation"); opacity: 0.7 }
      ButtonGroup {
        options: [{ value: "fluid", label: strings.t("menu.fluid") }, { value: "frames", label: strings.t("menu.frames") }]
        value: root.pet ? root.pet.animation : ""
        onChanged: function(value) { root.pet.set("animation", value) }
      }

      Label { text: strings.t("menu.language"); opacity: 0.7 }
      Flow {
        width: parent.width
        spacing: Style.space(6)
        Repeater {
          model: root.pet ? [{ id: "auto", name: strings.t("menu.system") }].concat(root.pet.languages) : []
          Button {
            required property var modelData
            text: modelData.name
            bordered: true
            selected: root.pet.languageChoice === modelData.id
            onClicked: root.pet.set("language", modelData.id)
          }
        }
      }

      Label { text: strings.t("menu.assistant"); opacity: 0.7 }
      Label { visible: !root.pet || root.pet.agents.length === 0; text: strings.t("menu.none") }
      Flow {
        width: parent.width
        spacing: Style.space(6)
        visible: !!root.pet && root.pet.agents.length > 0
        Repeater {
          model: root.pet ? [{ id: "auto", name: strings.t("menu.auto") }].concat(root.pet.agents) : []
          Button {
            required property var modelData
            text: modelData.name
            bordered: true
            selected: root.pet.agent === modelData.id
            onClicked: root.pet.set("agent", modelData.id)
          }
        }
      }

      Toggle {
        width: parent.width
        label: strings.t("menu.roam")
        checked: !!root.pet && root.pet.roam
        onClicked: root.pet.set("roam", !root.pet.roam)
      }
      Toggle {
        width: parent.width
        label: strings.t("menu.look")
        description: strings.t("menu.look.about")
        checked: !!root.pet && root.pet.look
        onClicked: root.pet.set("look", !root.pet.look)
      }
      Toggle {
        width: parent.width
        label: strings.t("menu.remarks")
        description: strings.t("menu.remarks.about")
        checked: !!root.pet && root.pet.remarks
        onClicked: root.pet.set("remarks", !root.pet.remarks)
      }
      Button {
        text: strings.t("menu.forget")
        bordered: true
        onClicked: { root.pet.forget(); root.close() }
      }
    }
  }
}
