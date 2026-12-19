pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../services"
import "../engine/Metrics.js" as Metrics

DraftFrame {
    id: plate
    required property SystemMonitor monitor
    width: 280
    height: 198
    MouseArea { anchors.fill: parent }
    Ink { x: 14; y: 11; text: "SYSTEM TELEMETRY"; font.letterSpacing: 1.4 }
    Ink { x: 209; y: 11; text: "1 HZ"; color: "#a6a6a6" }
    Rectangle { x: 14; y: 34; width: 252; height: 1; color: "#454545" }
    Repeater {
        model: 2
        delegate: Item {
            id: metric
            required property int index
            readonly property var values: index ? plate.monitor.ram : plate.monitor.cpu
            x: 14
            y: 45 + index * 76
            width: 252
            Ink { text: metric.index ? "RAM" : "CPU"; font.pixelSize: 13 }
            Ink {
                anchors.right: parent.right
                text: Metrics.formatPercent(metric.values[metric.values.length-1])
                font.pixelSize: 13
            }
            Repeater {
                model: 13
                Rectangle {
                    required property int index
                    x: index * 21
                    y: 25
                    width: 1
                    height: 34
                    color: "#222"
                }
            }
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    y: 25 + 17*index
                    width: 252
                    height: 1
                    color: index === 2 ? "#454545" : "#252525"
                }
            }
            Canvas {
                y: 25
                width: 252
                height: 35
                property var samples: metric.values
                onSamplesChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0,0,width,height);
                    ctx.strokeStyle = "#dedede";
                    ctx.fillStyle = "#d8d8d8";
                    ctx.lineWidth = 1.4;
                    ctx.beginPath();
                    let connected = false;
                    for (let i=0; i<samples.length; ++i) {
                        if (samples[i] === null) {
                            connected = false;
                            continue;
                        }
                        const x = width-2-(samples.length-1-i)*(width-4)/59;
                        const y = 1+(height-2)*(1-samples[i]/100);
                        if (connected) ctx.lineTo(x,y);
                        else ctx.moveTo(x,y);
                        if (i === samples.length-1) ctx.fillRect(x-1.5,y-1.5,3,3);
                        connected = true;
                    }
                    ctx.stroke();
                }
            }
        }
    }
}
