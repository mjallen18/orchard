import QtQuick
import QtTest
import "../lib/btagent.js" as B

TestCase {
    name: "btagent"

    readonly property string dev: "/org/bluez/hci0/dev_02_00_00_00_00_01"

    function req(kind, extra) {
        var o = { type: "request", id: 1, kind: kind, device: dev, address: "02:00:00:00:00:01" };
        for (var k in extra)
            o[k] = extra[k];
        return B.parse(JSON.stringify(o));
    }

    function test_parse() {
        compare(B.parse('{"type":"ready"}'), { type: "ready" });
        compare(B.parse('{"type":"error","message":"org.bluez.Error.Failed"}').message, "org.bluez.Error.Failed");
        compare(B.parse('{"type":"cancel","ids":[1,"x",2]}').ids, [1, 2]);
        compare(B.parse("nope"), null);
        compare(B.parse("[1]"), null);
        compare(B.parse('{"type":"other"}'), null);

        var r = req("confirm", { passkey: "012345" });
        compare(r.kind, "confirm");
        compare(r.passkey, "012345");
        compare(r.address, "02:00:00:00:00:01");
        compare(req("confirm", {}), null);
        compare(req("confirm", { passkey: "12345" }), null);
        compare(req("display-passkey", { passkey: "000042", entered: 9 }).entered, 6);
        compare(req("display-pin", {}), null);
        compare(req("display-pin", { pin: "0000" }).pin, "0000");
        compare(req("pin", {}).kind, "pin");
        compare(req("authorize", {}).kind, "authorize");
        compare(req("bogus", {}), null);
        compare(B.parse('{"type":"request","id":"1","kind":"pin","device":"/x"}'), null);
        compare(B.parse('{"type":"request","id":1.5,"kind":"pin","device":"/x"}'), null);
    }

    function test_answer() {
        compare(B.answerLine(3, true, "1234"), '{"id":3,"ok":true,"value":"1234"}\n');
        compare(B.answerLine(3, true, ""), '{"id":3,"ok":true}\n');
        // A refusal never carries what was typed.
        compare(B.answerLine(3, false, "1234"), '{"id":3,"ok":false}\n');
        verify(B.needsAnswer("confirm"));
        verify(!B.needsAnswer("display-pin"));
        verify(B.isDisplay("display-passkey"));
    }

    function test_validate() {
        verify(B.validPin("0000"));
        verify(B.validPin("abcdefghijklmnop"));
        verify(!B.validPin(""));
        verify(!B.validPin("abcdefghijklmnopq"));
        verify(!B.validPin("12\n4"));
        verify(B.validPasskey("012345"));
        verify(B.validPasskey("7"));
        verify(!B.validPasskey("1234567"));
        verify(!B.validPasskey("12a"));
        verify(!B.validPasskey(""));
    }

    function test_queue() {
        var a = req("confirm", { passkey: "111111" });
        var d1 = req("display-passkey", { passkey: "222222", entered: 0 });
        d1.id = 2;
        var d2 = req("display-passkey", { passkey: "222222", entered: 3 });
        d2.id = 3;
        var q = B.enqueue([], a);
        q = B.enqueue(q, d1);
        compare(q.length, 2);
        q = B.enqueue(q, d2);
        compare(q.length, 2);
        compare(q[1].entered, 3);
        compare(B.dropIds(q, [1]).length, 1);
        compare(B.dropIds(q, [3, 9])[0].id, 1);
        compare(B.dropFirst(q)[0].id, 3);
        compare(B.dropFinished(q, () => true).map(r => r.id), [1]);
        compare(B.dropFinished(q, () => false).length, 2);
        compare(B.dropFirst([]), []);
    }

    function test_sheet() {
        var s = B.sheet(req("confirm", { passkey: "012345" }), "Keyboard");
        compare(s.title, "Pair with “Keyboard”?");
        compare(s.code, "012 345");
        compare(s.confirm, "Pair");
        compare(s.field, "");
        compare(B.sheet(req("pin", {}), "Mouse").field, "pin");
        compare(B.sheet(req("passkey", {}), "").field, "passkey");
        verify(B.sheet(req("passkey", {}), "").title.indexOf("02:00:00:00:00:01") >= 0);
        compare(B.sheet(req("authorize", {}), "Phone").cancel, "Decline");
        var dp = B.sheet(req("display-passkey", { passkey: "000042", entered: 2 }), "Kb");
        compare(dp.code, "000 042");
        compare(dp.confirm, "");
        verify(dp.message.indexOf("2 of 6") >= 0);
        compare(B.sheet(req("display-pin", { pin: "4821" }), "Kb").code, "4821");
        compare(B.sheet(null, "").title, "");
        compare(B.spaced("123456"), "123 456");
    }

    function test_respawn() {
        compare(B.respawnDelay(0), 2000);
        compare(B.respawnDelay(1), 2000);
        compare(B.respawnDelay(3), 8000);
        compare(B.respawnDelay(20), 300000);
    }
}
