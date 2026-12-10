.pragma library

// The login screen's greetd conversation as a pure reducer, so it is
// unit-tested. step(state, event) returns {state, actions}; greeter.qml keeps
// the state, performs the actions and feeds greetd's signals back as events.
//
// state:  {busy, awaiting, pending, message, isError, retrying}
// events: {type: "start" | "retry" | "ready"}
//         {type: "submit", text}
//         {type: "authMessage", message, error, responseRequired}
//         {type: "authFailure"}   (greetd's text is raw PAM output: not shown)
//         {type: "error", message}
// actions: {type: "create"} | {type: "respond", text} | {type: "launch",
//         command} | {type: "scheduleRetry"} | {type: "shake"}
//
// A new session is never created from inside the signal that reports the old
// one's failure (Quickshell cancels the old session right after emitting it,
// and the new one would be dropped): "scheduleRetry" plus a later "retry".

var LAUNCH = ["uwsm", "start", "hyprland-uwsm.desktop"];

function initial() {
    return {busy: false, awaiting: false, pending: "", message: "", isError: false, retrying: false};
}

function copy(s) {
    return {busy: s.busy, awaiting: s.awaiting, pending: s.pending,
            message: s.message, isError: s.isError, retrying: s.retrying};
}

function step(state, ev) {
    var s = copy(state);
    var actions = [];
    switch (ev.type) {
    case "start":
    case "retry":
        s.retrying = false;
        s.awaiting = false;
        actions.push({type: "create"});
        break;
    case "submit":
        s.message = "";
        s.isError = false;
        s.busy = true;
        if (s.awaiting) {
            s.awaiting = false;
            actions.push({type: "respond", text: ev.text});
        } else {
            s.pending = ev.text;
        }
        break;
    case "authMessage":
        if (ev.responseRequired) {
            // A further question (expired password, second factor) needs
            // the user again; text typed early answers the first one.
            if (s.pending !== "") {
                actions.push({type: "respond", text: s.pending});
                s.pending = "";
            } else {
                s.busy = false;
                s.awaiting = true;
            }
        } else {
            s.message = ev.message;
            s.isError = !!ev.error;
        }
        break;
    case "authFailure":
        s.busy = false;
        s.pending = "";
        s.awaiting = false;
        s.message = "Incorrect password";
        s.isError = true;
        s.retrying = true;
        actions.push({type: "shake"}, {type: "scheduleRetry"});
        break;
    case "error":
        s.busy = false;
        s.pending = "";
        s.awaiting = false;
        if (!s.retrying) {
            s.message = ev.message;
            s.isError = true;
            s.retrying = true;
            actions.push({type: "scheduleRetry"});
        }
        break;
    case "ready":
        actions.push({type: "launch", command: LAUNCH.slice()});
        break;
    }
    return {state: s, actions: actions};
}

// Where the login screen's picture comes from. A configured local file
// (Settings.wallpaper) is used as is and nothing is fetched; otherwise
// greeter.qml downloads Bing's picture of the day.
function wallpaperSource(file) {
    if (file)
        return {url: "file://" + file, fetch: false};
    return {url: "", fetch: true};
}
