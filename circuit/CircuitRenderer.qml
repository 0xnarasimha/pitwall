import QtQuick
import "../config"

// This item's local zero is the infield pivot, not the centre of the SVG.
Item {
    id: root
    property Theme theme: Theme {}
    readonly property bool ready: site.status === Image.Ready
    readonly property bool failed: site.status === Image.Error
    transformOrigin: Item.TopLeft

    Image {
        id: site
        objectName: "siteTexture"
        x: -400
        y: -470
        width: 1320
        height: 970
        source: Qt.resolvedUrl("../assets/circuits/interlagos/site.png")
        asynchronous: true
        smooth: true
        mipmap: true
    }
}
