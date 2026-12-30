pragma Singleton
import QtQuick

// The colors that all Cove widgets share. The dock sets them: the accent color from its settings, and the
// rest from the Plasma style while that is one made from a Blackbox style.
QtObject {
    property color chosen: "#3D8BFD"
    property bool styled: false
    property bool clockLabel: false    // whether the style has a label, which goes behind the clock and in the other islands and the dock
    property bool dockLines: false     // whether the one in the dock has dark lines
    property color styleAccent: chosen
    property color ink: "#F2F5FA"      // text and icons on panels and in popups
    property color pillInk: "#F2F5FA"  // the same in the islands and the dock, which can have a label
    property color stylePillAccent: chosen

    readonly property color white: "#FFFFFF"
    readonly property color color: styled ? styleAccent : chosen
    readonly property color pillColor: styled ? stylePillAccent : chosen
    readonly property color soft: styled ? shade(ink, 0.86) : "#D5DAE3"
    readonly property color dim: styled ? shade(ink, 0.8) : "#CBD2DD"
    readonly property color faded: styled ? shade(ink, 0.7) : "#B4BCC9"
    readonly property color pillSoft: styled ? shade(pillInk, 0.9) : "#D5DAE3"
    readonly property color hover: Qt.lighter(color, 1.15)
    readonly property color text: readable(color)
    readonly property color pillText: readable(pillColor)

    function linear(c) { return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4) }
    function readable(back) { return 0.2126 * linear(back.r) + 0.7152 * linear(back.g) + 0.0722 * linear(back.b) > 0.4 ? "#10131A" : "#FFFFFF" }
    function shade(c, opacity) { return Qt.rgba(c.r, c.g, c.b, opacity) }
    function faint(opacity) { return shade(color, opacity) }
    function pillFaint(opacity) { return shade(pillColor, opacity) }
    function veil(opacity) { return shade(styled ? ink : white, opacity) } // a layer on panels and popups
    function pillVeil(opacity) { return shade(styled ? pillInk : white, opacity) }
}
