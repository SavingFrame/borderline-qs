import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import QtQuick
import qs.Settings

Scope {
    id: root

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    property ShellScreen osdScreen: null
    property string osdIcon: ""
    property int osdPercent: 0
    property string osdMode: "progress"
    property MprisPlayer player
    Connections {
        target: {
            const sink = Pipewire.defaultAudioSink;
            return sink?.ready ? sink.audio : null;
        }

        function onVolumeChanged() {
            if (target.muted) {
                root.showProgressOverlay("\uE04F", target.volume);
            } else if (target.volume >= 0.5) {
                root.showProgressOverlay("\uE050", target.volume);
            } else if (target.volume < 0.5 && target.volume > 0) {
                root.showProgressOverlay("\uE04D", target.volume);
            } else if (target.volume == 0) {
                root.showProgressOverlay("\uE04E", target.volume);
            }
        }

        function onMutedChanged() {
            if (target.muted) {
                root.showProgressOverlay("\uE04F", target.volume);
            } else if (target.volume >= 0.5) {
                root.showProgressOverlay("\uE050", target.volume);
            } else if (target.volume < 0.5 && target.volume > 0) {
                root.showProgressOverlay("\uE04D", target.volume);
            } else if (target.volume == 0) {
                root.showProgressOverlay("\uE04E", target.volume);
            }
        }
    }

    Variants {
        model: Mpris.players.values

        Scope {
            id: mediaSession
            required property MprisPlayer modelData

            Connections {
                target: Settings.mediaOsdIgnoredPlayers.includes(mediaSession.modelData?.dbusName)
                    ? null : mediaSession.modelData

                function onPostTrackChanged() {
                    if (!acceptMediaPlayer(target)) {
                        return;
                    }
                    if (target?.isPlaying)
                        root.showMediaOverlay(target);
                }

                function onPlaybackStateChanged() {
                    if (!acceptMediaPlayer(target)) {
                        return;
                    }
                    if (target && target.playbackState !== MprisPlaybackState.Stopped)
                        root.showMediaOverlay(target);
                }

                function acceptMediaPlayer(player: MprisPlayer): bool {
                    const players = Mpris.players.values;
                    if (player.dbusName.startsWith("org.mpris.MediaPlayer2.chromium.instance")) {
                        const realSpotify = players.find(p => p.dbusName === "org.mpris.MediaPlayer2.spotify");
                        if (realSpotify && realSpotify.metadata["mpris::length"] === player.metadata["mpris::length"] && (player.trackTitle.startsWith(realSpotify.trackTitle) || player.trackTitle.startsWith("Spotify - Web Player:"))) {
                            return false;
                        }
                    }
                    return true;
                }
            }
        }
    }

    function showProgressOverlay(icon: string, level: real): void {
        showProgressOverlayOnScreen(icon, level, focusedScreen());
    }

    function showProgressOverlayOnScreen(icon: string, level: real, screen: ShellScreen): void {
        root.osdIcon = icon;
        root.osdPercent = Math.round(level * 100);
        root.osdMode = "progress";
        showOnScreen(screen);
    }

    function showMediaOverlay(player: MprisPlayer) {
        root.player = player;
        root.osdMode = "media";
        showOnScreen(focusedScreen());
    }

    function focusedScreen(): ShellScreen {
        const screenName = Hyprland.focusedMonitor?.name;
        const screens = Quickshell.screens;
        return screens.find(screen => screen.name === screenName) ?? screens[0] ?? null;
    }

    function showOnScreen(screen: ShellScreen): void {
        root.osdScreen = screen;
        osdTimer.restart();
    }

    Timer {
        id: osdTimer
        interval: Settings.osdTimeoutMs
        repeat: false
        onTriggered: root.osdScreen = null
    }
}
