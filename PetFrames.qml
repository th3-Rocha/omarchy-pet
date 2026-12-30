import QtQuick

// The frame-by-frame version: flips through drawings made ahead by tools/frames.mjs.
Item {
  id: root

  required property var flip

  clip: true

  // Every sheet stays decoded, so a change of mood never flashes empty.
  Repeater {
    model: Object.keys(root.flip.counts)
    Image {
      required property string modelData
      visible: root.flip.sheet === modelData
      width: root.width * root.flip.counts[modelData]
      height: root.height
      x: -root.width * (root.flip.frame % root.flip.counts[modelData])
      source: Qt.resolvedUrl("art/frames/" + modelData + ".png")
      smooth: true
      mipmap: true
    }
  }
}
