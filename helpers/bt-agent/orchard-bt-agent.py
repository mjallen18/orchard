"""Orchard's BlueZ pairing agent (org.bluez.Agent1).

When a device pairs, BlueZ asks the default agent to confirm a passkey, to
enter a PIN or passkey, or to show one. Quickshell registers no agent, so
this helper registers one for the session user (bluetoothd lets any local
user register an agent; no root) and hands each request to the Orchard
shell, which runs it as a child process and shows the request as a sheet in
System Settings > Bluetooth.

Protocol: one JSON object per line.
  helper -> shell
    {"type": "ready"}
    {"type": "request", "id": 1, "kind": KIND,
     "device": "/org/bluez/hci0/dev_...", "address": "AA:BB:...", ...}
        KIND "confirm" (+ "passkey"), "authorize", "pin" and "passkey" wait
        for an answer; "display-pin" (+ "pin") and "display-passkey"
        (+ "passkey", "entered") do not.
    {"type": "cancel", "ids": [1, 2]}
    {"type": "error", "message": "..."}
  shell -> helper
    {"id": 1, "ok": true, "value": "1234"}   (value only for pin/passkey)

PINs and passkeys only ever go to stdout, never to stderr or a log. Only
bluetoothd may call the agent: a call from any other bus peer is refused
before it reaches the shell, so nothing else can pop up a PIN sheet.
"""

import asyncio
import json
import sys

from dbus_fast import BusType, Message, MessageType
from dbus_fast.aio import MessageBus
from dbus_fast.errors import DBusError
from dbus_fast.service import ServiceInterface, method

AGENT_PATH = "/org/orchard/BluetoothAgent"
CAPABILITY = "KeyboardDisplay"
REJECTED = "org.bluez.Error.Rejected"
CANCELED = "org.bluez.Error.Canceled"


def log(text):
    print("orchard-bt-agent: " + text, file=sys.stderr, flush=True)


def address_from_path(path):
    """/org/bluez/hci0/dev_AA_BB_CC_DD_EE_FF -> "AA:BB:CC:DD:EE:FF"."""
    last = str(path).rsplit("/", 1)[-1]
    if not last.startswith("dev_"):
        return ""
    parts = last[4:].split("_")
    if len(parts) != 6 or not all(len(p) == 2 for p in parts):
        return ""
    return ":".join(parts).upper()


def passkey_text(n):
    """A passkey as BlueZ shows it: six digits, zero-padded."""
    return "%06d" % (int(n) % 1000000)


def valid_pin(value):
    """A legacy PIN: 1 to 16 printable characters."""
    return (isinstance(value, str) and 1 <= len(value) <= 16
            and value.isprintable())


def parse_passkey(value):
    """Decimal text 0..999999 -> int, else None."""
    if not isinstance(value, str) or not value.isdigit() or len(value) > 6:
        return None
    return int(value)


def from_bluez(msg, owner):
    """Whether an Agent1 method call came from bluetoothd (`owner`, its
    unique bus name). Calls for anything else are not ours to judge."""
    if (msg.message_type != MessageType.METHOD_CALL
            or msg.path != AGENT_PATH
            or msg.interface not in (None, "org.bluez.Agent1")):
        return True
    return bool(owner) and msg.sender == owner


def parse_answer(line):
    """A line from the shell -> (id, ok, value), or None."""
    try:
        data = json.loads(line)
    except ValueError:
        return None
    if not isinstance(data, dict):
        return None
    rid = data.get("id")
    if not isinstance(rid, int) or isinstance(rid, bool):
        return None
    value = data.get("value", "")
    return rid, data.get("ok") is True, value if isinstance(value, str) else ""


class Agent(ServiceInterface):
    def __init__(self, send):
        super().__init__("org.bluez.Agent1")
        self._send = send
        self._next = 0
        self._pending = {}  # id -> Future of (ok, value)
        self._shown = []  # display requests still on screen
        self.bus = None
        self.bluez_owner = ""  # bluetoothd's unique bus name

    def _request(self, kind, device, **extra):
        self._next += 1
        msg = {"type": "request", "id": self._next, "kind": kind,
               "device": device, "address": address_from_path(device)}
        msg.update(extra)
        log("request: " + kind)
        self._send(msg)
        return self._next

    async def _ask(self, kind, device, **extra):
        rid = self._request(kind, device, **extra)
        fut = asyncio.get_running_loop().create_future()
        self._pending[rid] = fut
        try:
            ok, value = await fut
        finally:
            self._pending.pop(rid, None)
        if not ok:
            raise DBusError(REJECTED, "Rejected by the user")
        return value

    def answer(self, rid, ok, value):
        fut = self._pending.get(rid)
        if fut is not None and not fut.done():
            fut.set_result((ok, value))

    def cancel_all(self):
        ids = list(self._pending) + self._shown
        for fut in self._pending.values():
            if not fut.done():
                fut.set_exception(DBusError(CANCELED, "Canceled"))
        self._shown = []
        if ids:
            self._send({"type": "cancel", "ids": ids})

    async def _paired(self, device):
        reply = await self.bus.call(Message(
            destination="org.bluez", path=device,
            interface="org.freedesktop.DBus.Properties", member="Get",
            signature="ss", body=["org.bluez.Device1", "Paired"]))
        return (reply.message_type == MessageType.METHOD_RETURN
                and bool(reply.body[0].value))

    @method()
    def Release(self):
        log("released by bluetoothd")
        self.cancel_all()

    @method()
    async def RequestPinCode(self, device: "o") -> "s":
        value = await self._ask("pin", device)
        if not valid_pin(value):
            raise DBusError(REJECTED, "Invalid PIN")
        return value

    @method()
    def DisplayPinCode(self, device: "o", pincode: "s"):
        self._shown.append(self._request("display-pin", device, pin=pincode))

    @method()
    async def RequestPasskey(self, device: "o") -> "u":
        n = parse_passkey(await self._ask("passkey", device))
        if n is None:
            raise DBusError(REJECTED, "Invalid passkey")
        return n

    @method()
    def DisplayPasskey(self, device: "o", passkey: "u", entered: "q"):
        self._shown.append(self._request(
            "display-passkey", device, passkey=passkey_text(passkey),
            entered=int(entered)))

    @method()
    async def RequestConfirmation(self, device: "o", passkey: "u"):
        await self._ask("confirm", device, passkey=passkey_text(passkey))

    @method()
    async def RequestAuthorization(self, device: "o"):
        await self._ask("authorize", device)

    # A paired device connecting a service (audio, input) is allowed, as on
    # macOS; anything else is refused.
    @method()
    async def AuthorizeService(self, device: "o", uuid: "s"):
        if not await self._paired(device):
            raise DBusError(REJECTED, "Device is not paired")

    @method()
    def Cancel(self):
        log("request canceled by bluetoothd")
        self.cancel_all()


async def manager_call(bus, member, signature, body):
    reply = await bus.call(Message(
        destination="org.bluez", path="/org/bluez",
        interface="org.bluez.AgentManager1", member=member,
        signature=signature, body=body))
    if reply.message_type == MessageType.ERROR:
        text = str(reply.body[0]) if reply.body else ""
        raise DBusError(reply.error_name, text)


async def bluez_owner(bus):
    reply = await bus.call(Message(
        destination="org.freedesktop.DBus", path="/org/freedesktop/DBus",
        interface="org.freedesktop.DBus", member="GetNameOwner",
        signature="s", body=["org.bluez"]))
    return reply.body[0] if reply.message_type == MessageType.METHOD_RETURN else ""


async def register(bus, agent, send):
    agent.bluez_owner = await bluez_owner(bus)
    try:
        await manager_call(bus, "RegisterAgent", "os",
                           [AGENT_PATH, CAPABILITY])
        await manager_call(bus, "RequestDefaultAgent", "o", [AGENT_PATH])
    except DBusError as e:
        log("could not register: " + str(e.type))
        send({"type": "error", "message": str(e.type)})
        return
    log("registered as the default agent")
    send({"type": "ready"})


async def main():
    def send(obj):
        sys.stdout.write(json.dumps(obj) + "\n")
        sys.stdout.flush()

    loop = asyncio.get_running_loop()
    bus = await MessageBus(bus_type=BusType.SYSTEM).connect()
    agent = Agent(send)
    agent.bus = bus
    bus.export(AGENT_PATH, agent)

    # A restarted bluetoothd has forgotten its agents: register again when
    # org.bluez gets a new owner.
    await bus.call(Message(
        destination="org.freedesktop.DBus", path="/org/freedesktop/DBus",
        interface="org.freedesktop.DBus", member="AddMatch", signature="s",
        body=["type='signal',sender='org.freedesktop.DBus',"
              "member='NameOwnerChanged',arg0='org.bluez'"]))

    def on_message(msg):
        if not from_bluez(msg, agent.bluez_owner):
            log("refused a call from another bus peer")
            return Message.new_error(msg, REJECTED, "Not bluetoothd")
        if (msg.message_type == MessageType.SIGNAL
                and msg.member == "NameOwnerChanged"
                and msg.body and msg.body[0] == "org.bluez"):
            agent.cancel_all()
            agent.bluez_owner = msg.body[2]
            if msg.body[2]:
                loop.create_task(register(bus, agent, send))
        return None

    bus.add_message_handler(on_message)
    await register(bus, agent, send)

    reader = asyncio.StreamReader()
    await loop.connect_read_pipe(
        lambda: asyncio.StreamReaderProtocol(reader), sys.stdin)
    while True:
        line = await reader.readline()
        if not line:
            break
        answer = parse_answer(line.decode("utf-8", "replace"))
        if answer is not None:
            agent.answer(*answer)

    # The shell went away: step down so BlueZ uses another agent, if any.
    agent.cancel_all()
    try:
        await manager_call(bus, "UnregisterAgent", "o", [AGENT_PATH])
    except DBusError:
        pass
    bus.disconnect()


def self_test():
    assert address_from_path("/org/bluez/hci0/dev_aa_BB_0c_DD_EE_FF") \
        == "AA:BB:0C:DD:EE:FF"
    assert address_from_path("/org/bluez/hci0") == ""
    assert address_from_path("/org/bluez/hci0/dev_AA_BB") == ""
    assert passkey_text(42) == "000042"
    assert passkey_text(123456) == "123456"
    assert valid_pin("0000") and valid_pin("x" * 16)
    assert not valid_pin("") and not valid_pin("x" * 17)
    assert not valid_pin("12\n4") and not valid_pin(1234)
    assert parse_passkey("012345") == 12345
    assert parse_passkey("999999") == 999999
    for bad in ("", "1234567", "12a", "-1", None):
        assert parse_passkey(bad) is None
    assert parse_answer('{"id": 3, "ok": true, "value": "1234"}') \
        == (3, True, "1234")
    assert parse_answer('{"id": 3, "ok": false}') == (3, False, "")
    assert parse_answer('{"id": true, "ok": true}') is None
    assert parse_answer('{"id": "3"}') is None
    assert parse_answer("nope") is None
    assert parse_answer("[1]") is None
    assert parse_answer('{"id": 1, "ok": 1, "value": 5}') == (1, False, "")
    call = Message(path=AGENT_PATH, interface="org.bluez.Agent1",
                   member="Cancel", sender=":1.5")
    assert from_bluez(call, ":1.5")
    assert not from_bluez(call, ":1.9")
    assert not from_bluez(call, "")
    other = Message(path="/elsewhere", member="Ping", sender=":1.9")
    assert from_bluez(other, ":1.5")
    print("self-test passed")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        self_test()
    else:
        try:
            asyncio.run(main())
        except KeyboardInterrupt:
            pass
