import QtQuick
import org.kde.plasma.private.mpris as Mpris

// The media player Plasma considers current.
Item {
    id: player
    readonly property var source: model.currentPlayer
    readonly property string track: source?.track ?? ""
    readonly property string artist: source?.artist ?? ""
    readonly property string art: source?.artUrl?.toString() ?? ""
    readonly property bool present: track.length > 0
    readonly property bool playing: present && source.playbackStatus === Mpris.PlaybackStatus.Playing
    Mpris.Mpris2Model { id: model }
}
