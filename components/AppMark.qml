import QtQuick

// Rasterise once per icon change. The track moves the item, not the pixels
// inside it. This also keeps software-rendered review frames monochrome.
Item {
    id: mark
    required property url source
    required property string fallback
    readonly property bool ready: art.drawn
    Ink {
        anchors.centerIn: parent
        visible: !art.drawn
        text: mark.fallback.slice(0,1).toUpperCase()
        font.pixelSize: Math.round(mark.height*.72)
        font.bold: true
        color: "#eee"
    }
    Canvas {
        id: art
        width: 32
        height: 32
        transformOrigin: Item.TopLeft
        scale: mark.width / width
        smooth: true
        property url current
        property bool drawn: false
        function refresh() {
            if (current.toString()) unloadImage(current);
            current = mark.source;
            drawn = false;
            if (current.toString()) loadImage(current,Qt.size(48,48));
            requestPaint();
        }
        Component.onCompleted: refresh()
        Connections {
            target: mark
            function onSourceChanged() { art.refresh(); }
        }
        onImageLoaded: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0,0,width,height);
            if (!current.toString() || !isImageLoaded(current)) return;
            ctx.drawImage(current,0,0,width,height);
            const pixels = ctx.getImageData(0,0,width,height);
            const data = pixels.data;
            let opaque = false;
            for (let i=0; i<data.length; i+=4) {
                if (!data[i+3]) continue;
                opaque = true;
                const gray = 25 + .27*data[i] + .53*data[i+1] + .10*data[i+2];
                data[i] = data[i+1] = data[i+2] = Math.round(gray);
            }
            // Qt Canvas needs the dirty rectangle to write pixels back.
            ctx.clearRect(0,0,width,height);
            ctx.putImageData(pixels,0,0,0,0,width,height);
            drawn = opaque;
        }
    }
}
