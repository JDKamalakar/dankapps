#!/usr/bin/env python3
import json
import os
import sys
import threading
from gi.repository import Gio, GLib

INTROSPECTION_XML = """
<node>
  <interface name="org.mpris.MediaPlayer2">
    <method name="Raise"/>
    <method name="Quit"/>
    <property name="CanQuit" type="b" access="read"/>
    <property name="CanRaise" type="b" access="read"/>
    <property name="HasTrackList" type="b" access="read"/>
    <property name="Identity" type="s" access="read"/>
    <property name="DesktopEntry" type="s" access="read"/>
    <property name="SupportedUriSchemes" type="as" access="read"/>
    <property name="SupportedMimeTypes" type="as" access="read"/>
  </interface>
  <interface name="org.mpris.MediaPlayer2.Player">
    <method name="Next"/>
    <method name="Previous"/>
    <method name="Pause"/>
    <method name="PlayPause"/>
    <method name="Stop"/>
    <method name="Play"/>
    <method name="Seek">
      <arg direction="in" name="Offset" type="x"/>
    </method>
    <method name="SetPosition">
      <arg direction="in" name="TrackId" type="o"/>
      <arg direction="in" name="Position" type="x"/>
    </method>
    <method name="OpenUri">
      <arg direction="in" name="Uri" type="s"/>
    </method>
    <signal name="Seeked">
      <arg name="Position" type="x"/>
    </signal>
    <property name="PlaybackStatus" type="s" access="read"/>
    <property name="LoopStatus" type="s" access="readwrite"/>
    <property name="Rate" type="d" access="readwrite"/>
    <property name="Shuffle" type="b" access="readwrite"/>
    <property name="Metadata" type="a{sv}" access="read"/>
    <property name="Volume" type="d" access="readwrite"/>
    <property name="Position" type="x" access="read"/>
    <property name="MinimumRate" type="d" access="read"/>
    <property name="MaximumRate" type="d" access="read"/>
    <property name="CanGoNext" type="b" access="read"/>
    <property name="CanGoPrevious" type="b" access="read"/>
    <property name="CanPlay" type="b" access="read"/>
    <property name="CanPause" type="b" access="read"/>
    <property name="CanSeek" type="b" access="read"/>
    <property name="CanControl" type="b" access="read"/>
  </interface>
</node>
"""


class MprisBridge:
    def __init__(self):
        self.node_info = Gio.DBusNodeInfo.new_for_xml(INTROSPECTION_XML)
        self.conn = None
        self.reg_ids = []
        self.state = {
            "playbackStatus": "Stopped",
            "loopStatus": "None",
            "rate": 1.0,
            "shuffle": False,
            "title": "",
            "url": "",
            "artUrl": "",
            "lengthUs": 0,
            "positionUs": 0,
            "volume": 1.0,
            "canGoNext": False,
            "canGoPrevious": False,
            "canPlay": False,
            "canPause": False,
            "canSeek": False,
        }

    def send_cmd(self, cmd, **kwargs):
        msg = {"cmd": cmd}
        msg.update(kwargs)
        sys.stdout.write(json.dumps(msg) + "\n")
        sys.stdout.flush()

    def build_metadata(self):
        meta = {}
        if self.state["url"]:
            meta["mpris:trackid"] = GLib.Variant("o", "/org/mpris/MediaPlayer2/Track/1")
            meta["xesam:url"] = GLib.Variant("s", self.state["url"])
        if self.state["title"]:
            meta["xesam:title"] = GLib.Variant("s", self.state["title"])
        if self.state["lengthUs"] > 0:
            meta["mpris:length"] = GLib.Variant("x", int(self.state["lengthUs"]))
        if self.state["artUrl"]:
            meta["mpris:artUrl"] = GLib.Variant("s", self.state["artUrl"])
        return GLib.Variant("a{sv}", meta)

    def get_property(self, conn, sender, path, iface, prop):
        if iface == "org.mpris.MediaPlayer2":
            if prop == "CanQuit":
                return GLib.Variant("b", False)
            if prop == "CanRaise":
                return GLib.Variant("b", False)
            if prop == "HasTrackList":
                return GLib.Variant("b", False)
            if prop == "Identity":
                return GLib.Variant("s", "DankVideo")
            if prop == "DesktopEntry":
                return GLib.Variant("s", "dankvideo")
            if prop == "SupportedUriSchemes":
                return GLib.Variant("as", ["file"])
            if prop == "SupportedMimeTypes":
                return GLib.Variant("as", ["video/*"])
        elif iface == "org.mpris.MediaPlayer2.Player":
            if prop == "PlaybackStatus":
                return GLib.Variant("s", self.state["playbackStatus"])
            if prop == "LoopStatus":
                return GLib.Variant("s", self.state["loopStatus"])
            if prop == "Rate":
                return GLib.Variant("d", float(self.state["rate"]))
            if prop == "Shuffle":
                return GLib.Variant("b", bool(self.state["shuffle"]))
            if prop == "Metadata":
                return self.build_metadata()
            if prop == "Volume":
                return GLib.Variant("d", float(self.state["volume"]))
            if prop == "Position":
                return GLib.Variant("x", int(self.state["positionUs"]))
            if prop == "MinimumRate":
                return GLib.Variant("d", 0.25)
            if prop == "MaximumRate":
                return GLib.Variant("d", 4.0)
            if prop == "CanGoNext":
                return GLib.Variant("b", bool(self.state["canGoNext"]))
            if prop == "CanGoPrevious":
                return GLib.Variant("b", bool(self.state["canGoPrevious"]))
            if prop == "CanPlay":
                return GLib.Variant("b", bool(self.state["canPlay"]))
            if prop == "CanPause":
                return GLib.Variant("b", bool(self.state["canPause"]))
            if prop == "CanSeek":
                return GLib.Variant("b", bool(self.state["canSeek"]))
            if prop == "CanControl":
                return GLib.Variant("b", True)
        return None

    def set_property(self, conn, sender, path, iface, prop, value):
        if iface != "org.mpris.MediaPlayer2.Player":
            return False
        if prop == "Volume":
            self.send_cmd("setVolume", value=value.get_double())
            return True
        if prop == "Rate":
            self.send_cmd("setRate", value=value.get_double())
            return True
        if prop == "LoopStatus":
            self.send_cmd("setLoopStatus", value=value.get_string())
            return True
        if prop == "Shuffle":
            self.send_cmd("setShuffle", value=value.get_boolean())
            return True
        return False

    def method_call(self, conn, sender, path, iface, method, params, invocation):
        if iface == "org.mpris.MediaPlayer2.Player":
            if method in ("Play", "Pause", "PlayPause", "Stop", "Next", "Previous"):
                self.send_cmd(method[0].lower() + method[1:])
            elif method == "Seek":
                offset_us = params.unpack()[0]
                self.send_cmd("seek", offsetUs=int(offset_us))
            elif method == "SetPosition":
                _, pos_us = params.unpack()
                self.send_cmd("setPosition", positionUs=int(pos_us))
        invocation.return_value(None)

    def on_bus_acquired(self, conn, name):
        self.conn = conn
        for iface in self.node_info.interfaces:
            reg_id = conn.register_object(
                "/org/mpris/MediaPlayer2",
                iface,
                self.method_call,
                self.get_property,
                self.set_property,
            )
            self.reg_ids.append(reg_id)

    def update_state(self, new_state):
        changed = {}
        meta_keys = {"title", "url", "artUrl", "lengthUs"}
        meta_changed = False
        for k, v in new_state.items():
            if k in self.state and self.state[k] != v:
                self.state[k] = v
                if k in meta_keys:
                    meta_changed = True
                elif k == "playbackStatus":
                    changed["PlaybackStatus"] = GLib.Variant("s", v)
                elif k == "loopStatus":
                    changed["LoopStatus"] = GLib.Variant("s", v)
                elif k == "rate":
                    changed["Rate"] = GLib.Variant("d", float(v))
                elif k == "shuffle":
                    changed["Shuffle"] = GLib.Variant("b", bool(v))
                elif k == "volume":
                    changed["Volume"] = GLib.Variant("d", float(v))
                elif k == "canGoNext":
                    changed["CanGoNext"] = GLib.Variant("b", bool(v))
                elif k == "canGoPrevious":
                    changed["CanGoPrevious"] = GLib.Variant("b", bool(v))
                elif k == "canPlay":
                    changed["CanPlay"] = GLib.Variant("b", bool(v))
                elif k == "canPause":
                    changed["CanPause"] = GLib.Variant("b", bool(v))
                elif k == "canSeek":
                    changed["CanSeek"] = GLib.Variant("b", bool(v))
        if meta_changed:
            changed["Metadata"] = self.build_metadata()
        if changed and self.conn:
            self.conn.emit_signal(
                None,
                "/org/mpris/MediaPlayer2",
                "org.freedesktop.DBus.Properties",
                "PropertiesChanged",
                GLib.Variant(
                    "(sa{sv}as)",
                    ("org.mpris.MediaPlayer2.Player", changed, []),
                ),
            )


def stdin_reader(bridge, loop):
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            data = json.loads(line)
            GLib.idle_add(bridge.update_state, data)
        except Exception:
            pass
    GLib.idle_add(loop.quit)


def main():
    bridge = MprisBridge()
    bus_name = f"org.mpris.MediaPlayer2.dankvideo.instance{os.getpid()}"
    Gio.bus_own_name(
        Gio.BusType.SESSION,
        bus_name,
        Gio.BusNameOwnerFlags.NONE,
        bridge.on_bus_acquired,
        None,
        None,
    )
    loop = GLib.MainLoop()
    t = threading.Thread(target=stdin_reader, args=(bridge, loop), daemon=True)
    t.start()
    loop.run()


if __name__ == "__main__":
    main()
