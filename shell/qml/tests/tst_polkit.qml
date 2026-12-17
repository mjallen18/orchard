import QtQuick
import QtTest
import "../lib/polkit.js" as A

TestCase {
    name: "polkit"

    function test_heading() {
        compare(A.heading("Authentication is required to install software"), "Authentication is required to install software");
        compare(A.heading("  "), "An app wants to make changes.");
        compare(A.heading(undefined), "An app wants to make changes.");
    }

    function test_placeholder() {
        compare(A.placeholder("Password: "), "Password");
        compare(A.placeholder("Password for alice:"), "Password");
        compare(A.placeholder(""), "Password");
        compare(A.placeholder("Verification code: "), "Verification code");
    }

    // pam_u2f's cue, pam_fprintd's prompt, anything else.
    function test_info() {
        compare(A.infoKind("Please touch the device."), "touch");
        compare(A.infoKind("Insert your U2F device, then press ENTER."), "touch");
        compare(A.infoKind("Place your finger on the fingerprint reader"), "finger");
        compare(A.infoKind("Swipe your right index finger across the fingerprint reader"), "finger");
        compare(A.infoKind("Welcome"), "");
        compare(A.waitingText("Please touch the device."), "Use Touch ID or touch your security key.");
        compare(A.waitingText("Place your finger on the reader"), "Place your finger on the fingerprint reader.");
        compare(A.waitingText("Hello"), "Hello");
        compare(A.waitingText(""), "");
    }

    function test_error() {
        compare(A.errorText("", false, 0), "");
        compare(A.errorText("", false, 1), "Incorrect password. Try again.");
        compare(A.errorText("Account locked", true, 2), "Account locked");
        // An info message is not an error.
        compare(A.errorText("Please touch the device.", false, 0), "");
    }

    function test_identity() {
        compare(A.identityLabel({ string: "matt", displayName: "Matt,,,", isGroup: false }), "Matt (matt)");
        compare(A.identityLabel({ string: "root", displayName: "root", isGroup: false }), "root");
        compare(A.identityLabel({ string: "bob", displayName: "", isGroup: false }), "bob");
        compare(A.identityLabel({ string: "wheel", displayName: "wheel", isGroup: true }), "Group wheel");
        compare(A.identityLabel(null), "");
        var a = { n: 1 }, b = { n: 2 };
        compare(A.nextIdentity([a, b], a), b);
        compare(A.nextIdentity([a, b], b), a);
        compare(A.nextIdentity([a], a), a);
        compare(A.nextIdentity([], a), null);
    }
}
