import QtQuick
import QtTest
import "../lib/pinentry.js" as P

TestCase {
    name: "pinentry"

    function req(extra) {
        var o = { kind: "pin" };
        for (var k in extra)
            o[k] = extra[k];
        return P.parse(JSON.stringify(o));
    }

    function test_parse() {
        compare(P.parse("nope"), null);
        compare(P.parse("[1]"), null);
        compare(P.parse('{"kind":"other"}'), null);
        var r = req({ desc: "Please unlock the card", prompt: "PIN", junk: 1, error: 5 });
        compare(r.kind, "pin");
        compare(r.desc, "Please unlock the card");
        compare(r.error, "");
        compare(r.repeat, "");
        verify(!("junk" in r));
        compare(P.parse('{"kind":"confirm"}').kind, "confirm");
        compare(req({ desc: "x".repeat(5000) }).desc.length, P.MAX_TEXT);
    }

    function test_answer() {
        compare(P.answerLine(true, "1234"), '{"ok":true,"value":"1234"}\n');
        compare(P.answerLine(true, ""), '{"ok":true}\n');
        // A refusal never carries what was typed.
        compare(P.answerLine(false, "1234"), '{"ok":false}\n');
        compare(P.answerLine(false, "1234", true), '{"ok":false,"notok":true}\n');
        compare(P.answerLine(true, "1", true), '{"ok":true,"value":"1"}\n');
    }

    function test_label() {
        compare(P.label("_OK", "x"), "OK");
        compare(P.label("a__b", "x"), "a_b");
        compare(P.label("", "Cancel"), "Cancel");
        compare(P.label(undefined, "OK"), "OK");
    }

    // gpg-agent's card PIN prompt: no title, the sentence first.
    function test_gpg_card() {
        var r = req({ desc: "Please unlock the card\n\nNumber: 0006 12345678\nHolder: Alice", prompt: "PIN" });
        verify(P.isSecurityKey(r));
        compare(P.heading(r), "Please unlock the card");
        compare(P.body(r), "Number: 0006 12345678\nHolder: Alice");
        compare(P.placeholder(r), "PIN");
    }

    // yubikey-agent: its program name as the title.
    function test_yubikey_agent() {
        var r = req({ title: "yubikey-agent PIN Prompt", desc: "YubiKey serial number: 1234 (YubiKey 5C)", prompt: "Please enter your PIN:" });
        verify(P.isSecurityKey(r));
        compare(P.heading(r), "Enter your YubiKey PIN");
        compare(P.body(r), "YubiKey serial number: 1234 (YubiKey 5C)");
        compare(P.placeholder(r), "PIN");
    }

    // A key passphrase, not a security key.
    function test_passphrase() {
        var r = req({ desc: "Please enter the passphrase to unlock the OpenPGP secret key:\n\"Alice <a@example.org>\"\n255-bit EDDSA key", prompt: "Passphrase:" });
        verify(!P.isSecurityKey(r));
        compare(P.heading(r), "Please enter the passphrase to unlock the OpenPGP secret key:");
        compare(P.body(r), "\"Alice <a@example.org>\"\n255-bit EDDSA key");
        compare(P.placeholder(r), "Passphrase");
        var t = req({ title: "Unlock key", desc: "Line one\nLine two" });
        compare(P.heading(t), "Unlock key");
        compare(P.body(t), "Line one\nLine two");
        compare(P.heading(req({})), "Enter passphrase");
    }

    function test_submit() {
        var r = req({ repeat: "Repeat:" });
        verify(!P.canSubmit(r, "1", "2"));
        verify(P.canSubmit(r, "1", "1"));
        verify(P.canSubmit(req({}), "1", ""));
        verify(P.canSubmit(P.parse('{"kind":"confirm"}'), "", ""));
        verify(P.canSubmit(null, "", ""));
    }

    function test_queue() {
        var q = P.enqueue([], { id: 1 });
        q = P.enqueue(q, { id: 2 });
        compare(q.map(r => r.id), [1, 2]);
        compare(P.drop(q, 1).map(r => r.id), [2]);
        compare(P.drop(q, 9).length, 2);
    }
}
