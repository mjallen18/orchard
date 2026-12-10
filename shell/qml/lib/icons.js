.pragma library

// Pure state -> icon-name mapping; names match files in ../icons/<name>.svg.

function wifiIcon(enabled, connected, strength) {
    if (!enabled)
        return "wifi-off";
    if (!connected)
        return "wifi-disconnected";
    if (strength < 0.34)
        return "wifi-1";
    if (strength < 0.67)
        return "wifi-2";
    return "wifi-3";
}

// percent 0..1, or null when unknown (no battery) -> null hides the item.
function batteryIcon(percent, charging) {
    if (percent === null || percent === undefined)
        return null;
    if (charging)
        return "battery-charging";
    if (percent < 0.2)
        return "battery-low";
    if (percent < 0.8)
        return "battery-half";
    return "battery-full";
}

function volumeIcon(volume, muted) {
    if (muted)
        return "speaker-muted";
    if (volume <= 0)
        return "speaker-0";
    if (volume < 0.34)
        return "speaker-1";
    if (volume < 0.67)
        return "speaker-2";
    return "speaker-3";
}

function bluetoothIcon(available, enabled, anyConnected) {
    if (!available)
        return "bluetooth-unavailable";
    if (!enabled)
        return "bluetooth-off";
    return anyConnected ? "bluetooth-connected" : "bluetooth-on";
}
