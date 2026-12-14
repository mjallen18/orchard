import QtQuick
import QtTest
import "../lib/privacy.js" as P

TestCase {
    name: "privacy"

    function link(source, name, targetIsStream) {
        return { source: source, sourceName: name, targetIsStream: targetIsStream };
    }

    function test_nothing() {
        compare(P.inUse([]), { mic: false, camera: false, screen: false });
        // Playback (a stream into a sink) and sink monitors are not capture.
        compare(P.inUse([link("other", "Firefox", false), link("other", "alsa_output.monitor", true)]),
            { mic: false, camera: false, screen: false });
    }

    function test_mic() {
        compare(P.inUse([link("audio-source", "alsa_input.pci", true)]).mic, true);
        // A source feeding another device (loopback into a sink) isn't an app.
        compare(P.inUse([link("audio-source", "alsa_input.pci", false)]).mic, false);
    }

    function test_cameraAndScreen() {
        var r = P.inUse([link("video-source", "v4l2_input.pci-0000_00_14.0-usb-0_1_1.0", true),
                         link("video-source", "xdph-streaming-0", true)]);
        compare(r, { mic: false, camera: true, screen: true });
        compare(P.inUse([link("video-source", "xdpw-stream-3", true)]).camera, false);
    }
}
