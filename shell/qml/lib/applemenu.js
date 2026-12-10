.pragma library

function cmd(label, argv, confirm) {
    return { label: label, separator: false, action: { cmd: argv, confirm: confirm || null } };
}

var SEP = { label: "", separator: true, action: null };

// Apple menu, in macOS order. Commands are argv arrays (never a shell string).
// `confirm` items open the Cancel / action sheet instead of running at once.
function appleMenuModel(user) {
    return [
        { label: "About This Computer", separator: false, action: { about: true } },
        SEP,
        {
            label: "System Settings", separator: false, action: null,
            children: [
                cmd("Wi-Fi…", ["qs", "ipc", "call", "settings", "open", "wifi"]),
                cmd("Bluetooth…", ["qs", "ipc", "call", "settings", "open", "bluetooth"]),
                cmd("Sound…", ["pavucontrol"]),
                cmd("Network…", ["nm-connection-editor"])
            ]
        },
        SEP,
        cmd("Sleep", ["systemctl", "suspend"]),
        cmd("Restart…", ["systemctl", "reboot"],
            { title: "Are you sure you want to restart your computer now?", button: "Restart" }),
        cmd("Shut Down…", ["systemctl", "poweroff"],
            { title: "Are you sure you want to shut down your computer now?", button: "Shut Down" }),
        SEP,
        cmd("Lock Screen", ["loginctl", "lock-session"]),
        cmd("Log Out " + user + "…", ["uwsm", "stop"],
            { title: "Are you sure you want to quit all applications and log out " + user + "?", button: "Log Out" })
    ];
}
