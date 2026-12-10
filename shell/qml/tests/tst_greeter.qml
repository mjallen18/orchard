import QtQuick
import QtTest
import "../lib/greeter.js" as G

TestCase {
    name: "Greeter"

    function run(state, events) {
        var acts = [];
        for (var i = 0; i < events.length; i++) {
            var r = G.step(state, events[i]);
            state = r.state;
            acts = acts.concat(r.actions);
        }
        return {state: state, actions: acts};
    }
    function types(acts) {
        return acts.map(function (a) { return a.type; });
    }
    readonly property var prompt: ({type: "authMessage", message: "Password:", error: false, responseRequired: true})

    function test_startCreatesSession() {
        compare(types(run(G.initial(), [{type: "start"}]).actions), ["create"]);
    }
    function test_earlySubmitQueuedThenSentOnPrompt() {
        var r = run(G.initial(), [{type: "start"}, {type: "submit", text: "pw"}]);
        verify(r.state.busy);
        compare(r.state.pending, "pw");
        compare(types(r.actions), ["create"]);
        r = run(r.state, [prompt]);
        compare(r.actions[0].type, "respond");
        compare(r.actions[0].text, "pw");
        compare(r.state.pending, "");
        verify(r.state.busy);
    }
    function test_submitAfterPromptRespondsAtOnce() {
        var r = run(G.initial(), [{type: "start"}, prompt, {type: "submit", text: "pw"}]);
        compare(r.actions[r.actions.length - 1].text, "pw");
        verify(r.state.busy);
    }
    function test_wrongPasswordSchedulesRetryNotCreate() {
        var r = run(G.initial(), [{type: "start"}, prompt, {type: "submit", text: "x"}, {type: "authFailure"}]);
        compare(r.state.message, "Incorrect password");
        verify(r.state.isError);
        verify(!r.state.busy);
        compare(types(r.actions).slice(-2), ["shake", "scheduleRetry"]);
        compare(types(r.actions).filter(function (t) { return t === "create"; }).length, 1);
        r = run(r.state, [{type: "retry"}]);
        compare(types(r.actions), ["create"]);
    }
    function test_errorWhileRetryPendingKeepsFailureMessage() {
        var r = run(G.initial(), [{type: "start"}, prompt, {type: "authFailure"}, {type: "error", message: "socket"}]);
        compare(r.state.message, "Incorrect password");
        compare(types(r.actions).filter(function (t) { return t === "scheduleRetry"; }).length, 1);
    }
    function test_errorAloneShowsItAndRetries() {
        var r = run(G.initial(), [{type: "error", message: "socket"}]);
        compare(r.state.message, "socket");
        compare(types(r.actions), ["scheduleRetry"]);
    }
    function test_secondQuestionClearsBusy() {
        var r = run(G.initial(), [{type: "start"}, prompt, {type: "submit", text: "pw"}]);
        verify(r.state.busy);
        r = run(r.state, [prompt]);
        verify(!r.state.busy);
        verify(r.state.awaiting);
    }
    function test_infoAndErrorTextShown() {
        var r = run(G.initial(), [{type: "authMessage", message: "Locked out", error: true, responseRequired: false}]);
        compare(r.state.message, "Locked out");
        verify(r.state.isError);
    }
    function test_promptTextNeverShown() {
        compare(run(G.initial(), [prompt]).state.message, "");
    }
    function test_readyLaunchesSession() {
        var a = run(G.initial(), [{type: "ready"}]).actions;
        compare(a[0].type, "launch");
        compare(a[0].command, ["uwsm", "start", "hyprland-uwsm.desktop"]);
    }
    function test_localWallpaperSkipsBing() {
        var w = G.wallpaperSource("/nix/store/abc-wall.jpg");
        compare(w.url, "file:///nix/store/abc-wall.jpg");
        verify(!w.fetch);
    }
    function test_noWallpaperFetchesBing() {
        var w = G.wallpaperSource("");
        compare(w.url, "");
        verify(w.fetch);
    }
}
