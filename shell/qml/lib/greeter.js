.pragma library

// The login screen's greetd conversation as a pure reducer, so it is
// unit-tested. step(state, event) returns {state, actions}; greeter.qml keeps
// the state, performs the actions and feeds greetd's signals back as events.
//
// state:  {user, busy, awaiting, pending, message, isError, retrying}
// events: {type: "start", user} | {type: "retry" | "ready" | "cancel"}
//         {type: "submit", text}
//         {type: "authMessage", message, error, responseRequired}
//         {type: "authFailure"}   (greetd's text is raw PAM output: not shown)
//         {type: "error", message}
// actions: {type: "create", user} | {type: "respond", text} | {type: "launch",
//         command} | {type: "scheduleRetry"} | {type: "shake"} | {type: "cancel"}
//
// "start" names the account; "retry" reuses it. "cancel" (back to the user
// list) drops the session and forgets the account.
//
// A new session is never created from inside the signal that reports the old
// one's failure (Quickshell cancels the old session right after emitting it,
// and the new one would be dropped): "scheduleRetry" plus a later "retry".

var LAUNCH = ["uwsm", "start", "hyprland-uwsm.desktop"];

function initial() {
    return {user: "", busy: false, awaiting: false, pending: "", message: "", isError: false, retrying: false};
}

function copy(s) {
    return {user: s.user, busy: s.busy, awaiting: s.awaiting, pending: s.pending,
            message: s.message, isError: s.isError, retrying: s.retrying};
}

function step(state, ev) {
    var s = copy(state);
    var actions = [];
    switch (ev.type) {
    case "start":
        s.user = ev.user || "";
        s.retrying = false;
        s.awaiting = false;
        actions.push({type: "create", user: s.user});
        break;
    case "retry":
        // A retry still due after "cancel" has no account to log in.
        if (s.user === "")
            break;
        s.retrying = false;
        s.awaiting = false;
        actions.push({type: "create", user: s.user});
        break;
    case "cancel":
        s = initial();
        actions.push({type: "cancel"});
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
// (Machine.wallpaper) is used as is and nothing is fetched; otherwise
// greeter.qml downloads Bing's picture of the day.
function wallpaperSource(file) {
    if (file)
        return {url: "file://" + file, fetch: false};
    return {url: "", fetch: true};
}

// The accounts the login screen offers: Machine.users ([{name, displayName}])
// or, when that is empty, the single configured loginUser.
function loginUsers(users, loginUser, displayName) {
    var list = (users || []).filter(function (u) { return u && u.name; });
    if (list.length > 0)
        return list;
    return loginUser ? [{name: loginUser, displayName: displayName || ""}] : [];
}

// The account's picture: AccountsService's copy of its ~/.face (home folders
// are private to the greeter). A missing file leaves the monogram.
function faceUrl(name) {
    return name ? "file:///var/lib/AccountsService/icons/" + name : "";
}

// Name shown under an account's avatar.
function shownName(u) {
    return u.displayName ? u.displayName : u.name;
}
