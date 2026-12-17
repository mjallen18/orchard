-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- The Apple cursor, only with appearance.enable (modules/home.nix):
-- otherwise the user's own cursor applies.
if settings.cursor then
    hl.env("XCURSOR_THEME", settings.cursor.name)
    hl.env("XCURSOR_SIZE", tostring(settings.cursor.size))
    hl.env("HYPRCURSOR_SIZE", tostring(settings.cursor.size))
end

-----------------------
---- LOOK AND FEEL ----
-----------------------

hl.config({
    general = {
        gaps_in          = 0,
        gaps_out         = 0,
        border_size      = 0,
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
        -- A dragged window sticks to the screen's and other windows'
        -- edges when it comes within a few pixels of them.
        snap = { enabled = true, window_gap = 12, monitor_gap = 12 },
    },

    decoration = {
        rounding         = 12,
        rounding_power   = 3,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        -- Inactive windows dim slightly, like macOS.
        dim_inactive     = true,
        dim_strength     = 0.06,

        -- Soft, large, offset-down shadow; inactive windows get a lighter one.
        shadow = {
            enabled        = true,
            range          = 40,
            render_power   = 3,
            offset         = "0 14",
            color          = "rgba(00000066)",
            color_inactive = "rgba(00000033)",
        },

        -- Tuned against macOS 27's clearer Liquid Glass: a lighter blur
        -- that keeps the wallpaper readable, without Hyprland's default
        -- contrast cut that greys it out.
        blur = {
            enabled    = true,
            size       = 8,
            passes     = 3,
            contrast   = 1.05,
            brightness = 1.08,
            vibrancy   = 0.3,
            noise      = 0.01,
        },
    },

    animations = {
        enabled = true,
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        -- A crashed lock program leaves the session locked; a restarted one
        -- can take the lock over instead of the screen staying black.
        allow_session_lock_restore = true,
    },

    input = {
        -- NixOS's services.xserver.xkb.* (lib/render.nix); the greeter
        -- uses the same, so the password typed there matches.
        kb_layout    = settings.xkb.layout,
        kb_variant   = settings.xkb.variant,
        kb_options   = settings.xkb.options,
        follow_mouse = 1,
        -- programs.orchard.{keyboard,pointer,trackpad,mouse}.* (lib/render.nix).
        -- System Settings' changes are applied over these by the shell
        -- (orchard.set_input below), again after every config reload.
        repeat_rate    = settings.input.repeat_rate,
        repeat_delay   = settings.input.repeat_delay,
        sensitivity    = settings.input.sensitivity,
        natural_scroll = settings.input.natural_scroll,
        touchpad = {
            natural_scroll = settings.input.touchpad_natural_scroll,
            tap_to_click = settings.input.tap_to_click,
            -- Two-finger click = right-click, as on macOS. Off, Hyprland picks
            -- libinput's corner button areas, so a two-finger click is a left click.
            clickfinger_behavior = true,
        },
    },

    gestures = {
        workspace_swipe_distance = 300,
    },
})

-- Core Animation's default timing function (kCAMediaTimingFunctionDefault).
-- Keep in step with Tokens.easing in the shell. The previous (0.32, 0.72,
-- 0, 1) moved most of the distance in the first few frames and read as a
-- low frame rate.
hl.curve("macos", { type = "bezier", points = { {0.25, 0.1}, {0.25, 1} } })

-- Windows open with a 0.3 s scale-from-0.9 + fade (speed is in 100 ms units).
hl.animation({ leaf = "windows",       enabled = true, speed = 3, bezier = "macos" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 3, bezier = "macos", style = "popin 90%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 3, bezier = "macos", style = "popin 90%" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3, bezier = "macos" })
-- Workspaces slide horizontally in 0.35 s.
hl.animation({ leaf = "workspaces",    enabled = true, speed = 3.5, bezier = "macos", style = "slide" })
-- Shell surfaces fade rather than pop.
hl.animation({ leaf = "layers",        enabled = true, speed = 3, bezier = "macos", style = "fade" })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Every window floats. Centring and the 60% x 70% default size apply only to
-- ordinary top-level windows: modal dialogs (file pickers, auth prompts) keep
-- the size they ask for. Rules apply in order, so this one wins for floating.
hl.window_rule({
    name  = "orchard-float-everything",
    match = { class = ".*" },
    float = true,
})
hl.window_rule({
    name   = "orchard-center-and-size-toplevels",
    match  = { class = ".*", modal = false },
    center = true,
    size   = "(monitor_w*0.6) (monitor_h*0.7)",
})
-- The shell's System Settings window keeps macOS's fixed width.
hl.window_rule({
    name  = "orchard-settings-size",
    match = { class = "^org\\.quickshell$", title = "^System Settings$" },
    size  = "715 620",
})

-- Shell surfaces: blur the backdrop and let fully transparent pixels through.
-- The shell must use exactly these layer namespaces.
for _, ns in ipairs({ "orchard-bar", "orchard-controlcentre", "orchard-menu", "orchard-dock", "orchard-spotlight", "orchard-switcher", "orchard-banners", "orchard-notifcentre", "orchard-osd", "orchard-forcequit", "orchard-pinentry", "orchard-screenshot" }) do
    hl.layer_rule({
        name         = ns .. "-blur",
        match        = { namespace = "^" .. ns .. "$" },
        blur         = true,
        ignore_alpha = 0.0,
    })
end

-- Mission Control animates its own thumbnails from the windows' real places;
-- a compositor fade on top would hide that.
hl.layer_rule({
    name    = "orchard-missioncontrol-noanim",
    match   = { namespace = "^orchard-missioncontrol$" },
    no_anim = true,
})

-----------------------
---- WINDOW ACTIONS ----
-----------------------

-- Named actions shared by the binds and the shell. The shell calls them
-- with Quickshell's Hyprland.dispatch (shell/qml/HyprActions.qml): a
-- dispatch request runs `hl.dispatch(<code>)` in this config's Lua state,
-- which sees its globals but not its locals, hence a global table.
-- Windows are selectors ("address:0x...") or window objects.
orchard = {}

-- Park a window on special:minimized (Cmd+M) or special:hidden (Cmd+H).
function orchard.park(window, where)
    if not window then return end
    hl.dispatch(hl.dsp.window.move({ workspace = "special:" .. where, follow = false, window = window }))
end

-- Move a window to a workspace without following it.
function orchard.move(window, workspace)
    hl.dispatch(hl.dsp.window.move({ workspace = workspace, follow = false, window = window }))
end

-- Focus and raise: every window floats, and focus alone leaves the stacking
-- order as it is, so the window would take the keyboard while staying behind.
function orchard.focus(window)
    hl.dispatch(hl.dsp.focus({ window = window }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = window }))
end

-- Bring a parked window to a workspace and focus it.
function orchard.restore(window, workspace)
    orchard.move(window, workspace)
    orchard.focus(window)
end

-- Every window of `class` (others = false), or of every other class.
local function each_of(class, others, fn)
    for _, w in ipairs(hl.get_windows({})) do
        if (w.class == class) ~= others then fn(w) end
    end
end
function orchard.hide(class)
    each_of(class, false, function(w) orchard.park(w, "hidden") end)
end
function orchard.hide_others(class)
    each_of(class, true, function(w) orchard.park(w, "hidden") end)
end
function orchard.quit(class)
    each_of(class, false, function(w) hl.dispatch(hl.dsp.window.close({ window = w })) end)
end

-- Force Quit: SIGTERM (terminate) or SIGKILL (kill) to the client process of
-- every window of `class`. The shell's own windows (System Settings) are
-- never signalled: that would kill the shell, and the lock screen with it.
local function signal_all(class, dsp)
    if class == "org.quickshell" then return end
    each_of(class, false, function(w) hl.dispatch(dsp(w)) end)
end
function orchard.terminate(class)
    signal_all(class, function(w) return hl.dsp.window.signal({ signal = 15, window = w }) end)
end
function orchard.kill(class)
    signal_all(class, function(w) return hl.dsp.window.kill({ window = w }) end)
end

-- Switch the focused monitor to a workspace (Hyprland creates a new id).
function orchard.workspace(id)
    hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
end

-- One input option from System Settings (shell/qml/services/
-- CompositorSettings.qml). Only these names: lib/hypr.js's INPUT_OPTIONS.
local input_options = {
    repeat_rate = true, repeat_delay = true, sensitivity = true, natural_scroll = true,
    ["touchpad.natural_scroll"] = true, ["touchpad.tap_to_click"] = true,
}
function orchard.set_input(name, value)
    if not input_options[name] then
        return
    end
    local section, option = name:match("^(%w+)%.(.+)$")
    if section then
        hl.config({ input = { [section] = { [option] = value } } })
    else
        hl.config({ input = { [name] = value } })
    end
end

-- Spaces, as Mission Control's Spaces bar shows them: the normal workspaces
-- on the focused monitor, by id ("Desktop n" is the nth). The current one
-- counts even before it has a window.
local function spaces()
    local mon = hl.get_active_monitor()
    local cur = hl.get_active_workspace()
    local ids, seen = {}, {}
    local function add(ws)
        if ws and ws.id and ws.id > 0 and not ws.special and not seen[ws.id]
            and ws.monitor and mon and ws.monitor.id == mon.id then
            seen[ws.id] = true
            table.insert(ids, ws.id)
        end
    end
    for _, ws in ipairs(hl.get_workspaces()) do add(ws) end
    add(cur)
    table.sort(ids)
    return ids, cur and cur.id
end

-- The workspace id of a Space: a number n is Desktop n, "next" / "prev" the
-- neighbour of the current one. nil if there is none: like macOS, the
-- first and last Spaces don't wrap around.
local function space_id(target)
    local ids, cur = spaces()
    if type(target) == "number" then return ids[target] end
    for i, id in ipairs(ids) do
        if id == cur then return ids[i + (target == "next" and 1 or -1)] end
    end
end

-- Switch to a Space (Ctrl+Left/Right, Ctrl+1-9).
function orchard.space(target)
    local id = space_id(target)
    if id then orchard.workspace(id) end
end

-- Take a window to a Space and follow it there (Ctrl+Option+Left/Right,
-- Ctrl+Option+1-9).
function orchard.move_to_space(window, target)
    local id = space_id(target)
    if window and id then
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = true, window = window }))
    end
end

-- An app's own minimise button parks the window as Cmd+M does, also with
-- the shell down. Stock Hyprland raises this event only for
-- foreign-toplevel requests; hyprlandMinimizePatch adds the app's own.
hl.on("window.minimize", function(w, minimized)
    if minimized then orchard.park(w, "minimized") end
end)

-- Drag / resize with Option + mouse (physical Ctrl reaches Hyprland as SUPER
-- in GUI windows under Toshy, and Ctrl-click must stay a right click).
hl.bind("ALT + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("ALT + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Window snapping, after macOS 15's tiling (magnetic edges are
-- general.snap above).
-- snap_to(window, monitor?, zone) fills a zone of the monitor's usable area
-- (below the bar, inside any other reserved edges): "left", "right",
-- "fill", "top_left", "top_right", "bottom_left" or "bottom_right".
-- Monitor x/y are logical; width/height are physical pixels, hence the
-- division by scale.
local BAR_H = 37 -- fallback if the reserved area is not readable (see Tokens.barHeight)
local function usable_area(m)
    local r = m.reserved
    if type(r) ~= "table" then r = {} end
    local f = math.floor
    local left, top     = f(r.left or 0), f(r.top or 0)
    local right, bottom = f(r.right or 0), f(r.bottom or 0)
    if top == 0 then top = BAR_H end
    local lw = math.floor(m.width / m.scale)
    local lh = math.floor(m.height / m.scale)
    return { x = m.x + left, y = m.y + top, w = lw - left - right, h = lh - top - bottom }
end

local function zone_box(a, zone)
    if zone == "fill" then return a.x, a.y, a.w, a.h end
    local hw, hh = math.floor(a.w / 2), math.floor(a.h / 2)
    local right  = zone:find("right") ~= nil
    local x, w   = right and a.x + hw or a.x, right and a.w - hw or hw
    if zone == "left" or zone == "right" then return x, a.y, w, a.h end
    local bottom = zone:find("bottom") ~= nil
    return x, bottom and a.y + hh or a.y, w, bottom and a.h - hh or hh
end

-- New windows cascade, as on macOS: one that opens exactly over another
-- window of its workspace (every top-level is centred at the same default
-- size, so a second Files or terminal window used to hide the first) moves
-- CASCADE px right and down until its corner is free. One that would leave
-- the usable area starts again from its top-left corner.
local CASCADE = 28
local function cascade(w)
    if not w or not w.floating or (w.fullscreen and w.fullscreen ~= 0) then return end
    local m = w.monitor
    local wid = w.workspace and w.workspace.id
    if not m or not wid then return end
    local corners = {}
    for _, o in ipairs(hl.get_windows({})) do
        if o.address ~= w.address and o.mapped and not o.hidden and o.floating
            and o.workspace and o.workspace.id == wid then
            corners[#corners + 1] = o.at
        end
    end
    local function taken(x, y)
        for _, c in ipairs(corners) do
            if math.abs(c.x - x) <= 4 and math.abs(c.y - y) <= 4 then return true end
        end
        return false
    end
    local a = usable_area(m)
    local x0, y0 = w.at.x, w.at.y
    local x, y = x0, y0
    -- Bounded: a full screen of windows ends wherever the steps run out.
    for _ = 1, 40 do
        if not taken(x, y) then break end
        x, y = x + CASCADE, y + CASCADE
        if x + w.size.x > a.x + a.w or y + w.size.y > a.y + a.h then
            x, y = a.x, a.y
        end
    end
    if x ~= x0 or y ~= y0 then
        hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = w }))
    end
end

-- On the next tick, so the centring and size rules have settled.
hl.on("window.open", function(w)
    pcall(function()
        local addr = w and w.address
        if not addr then return end
        hl.timer(function()
            pcall(cascade, hl.get_window("address:" .. addr))
        end, { timeout = 30, type = "oneshot" })
    end)
end)

-- Size each window had before it was first snapped, by address: dragging
-- it off a snapped place gives it back, as on macOS.
local presnap = {}

-- Shared with the keyboard snaps in binds-shared.lua (same chunk).
local function snap_to(w, m, zone)
    if not w or not w.floating or (w.fullscreen and w.fullscreen ~= 0) then return end
    m = m or w.monitor
    if not m then return end
    local x, y, width, height = zone_box(usable_area(m), zone)
    if not presnap[w.address] then
        local s = w.size
        presnap[w.address] = { w = s.x, h = s.y }
    end
    hl.dispatch(hl.dsp.window.resize({ x = width, y = height, relative = false, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = w }))
end

-- Maximize (the green button, a double-click on the bar, Super+Up,
-- Ctrl+Cmd+Z, an app's own maximize button) fills the usable area as an
-- ordinary floating window. Hyprland's own maximized state is drawn below
-- every floating window whatever the stacking order, so clicking a maximized
-- window left it behind a floating one it was meant to cover. Both states go
-- back to none, and a second maximize gives the window its old box back.
-- The app isn't told it is maximized: Hyprland reads every maximize or
-- restore request from a Wayland app as a toggle of its own state, so an app
-- told it was maximized asked to restore, Hyprland saw "maximize" again and
-- nothing happened (Files' green button never restored the window).
local zoomed = {}  -- address -> {x, y, w, h}, the box before it was filled

local function zoom(w)
    if not w or not w.floating then return end
    local m = w.monitor
    if not m then return end
    local addr = w.address
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = w }))
    -- The window takes its old box back as the state clears; read it, then
    -- fill, on the next tick so the layout has settled.
    hl.timer(function()
        local w2 = hl.get_window("address:" .. addr)
        if not w2 or not w2.floating then return end
        local at, size = w2.at, w2.size
        zoomed[addr] = { x = at.x, y = at.y, w = size.x, h = size.y }
        local x, y, width, height = zone_box(usable_area(m), "fill")
        hl.dispatch(hl.dsp.window.resize({ x = width, y = height, relative = false, window = w2 }))
        hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = w2 }))
    end, { timeout = 30, type = "oneshot" })
end

local function unzoom(w)
    local box = zoomed[w.address]
    zoomed[w.address] = nil
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = w }))
    if box then
        hl.dispatch(hl.dsp.window.resize({ x = box.w, y = box.h, relative = false, window = w }))
        hl.dispatch(hl.dsp.window.move({ x = box.x, y = box.y, window = w }))
    end
end

-- Hyprland raises this for the dispatchers above and for an app's own
-- request. pcall: an error in an event handler must never reach the screen.
hl.on("window.fullscreen", function(w)
    pcall(function()
        if not w then return end
        if w.fullscreen == 1 then
            if zoomed[w.address] then unzoom(w) else zoom(w) end
        elseif w.fullscreen == 0 and zoomed[w.address] then
            unzoom(w) -- the state was cleared some other way
        end
    end)
end)

hl.on("window.close", function(w)
    pcall(function() if w then zoomed[w.address] = nil end end)
end)

-- Drag-to-edge: dropping a window with the pointer at the left or right
-- screen edge fills that half, at the top edge fills the screen, and near
-- a corner (on the side edges) fills that quarter. A drop anywhere else
-- gives a snapped window its old size back under the pointer.
--
-- Hyprland has no drag-end event, so a non-consuming press bind notes the
-- window under the pointer (follow_mouse focuses it) and a release bind
-- checks that it moved without changing size: a window drag, whether from
-- a title bar or Option+drag, not a resize or a text selection. Neither
-- bind consumes the click; the release runs after Hyprland ends the drag.
--
-- While the button is down, a short poll shows where the window would
-- snap: the shell's snap preview (snap/SnapPreview.qml) gets the zone's
-- box over IPC, only when it changes. Each message carries a rising
-- number so a late one cannot undo a newer one.
local EDGE   = 3    -- px from the screen edge that count as "at the edge"
local CORNER = 0.15 -- share of the screen height that counts as a corner
local POLL_MS = 30
local pressed
local preview_key = ""  -- what the shell shows now ("" = nothing)
local preview_seq = 0

-- The zone under the pointer on monitor m (cursor c, global), or nil.
local function drop_zone(c, m)
    local mw, mh = m.width / m.scale, m.height / m.scale
    local cx, cy = c.x - m.x, c.y - m.y
    if cx <= EDGE or cx >= mw - 1 - EDGE then
        local side = cx <= EDGE and "left" or "right"
        if cy <= mh * CORNER then return "top_" .. side end
        if cy >= mh * (1 - CORNER) then return "bottom_" .. side end
        return side
    end
    if cy <= EDGE then return "fill" end
    return nil
end

-- The pressed window if it is being dragged (moved, same size), else nil.
local function dragged(p)
    local w = hl.get_window("address:" .. p.addr)
    if not w or not w.floating then return nil end
    local at, size = w.at, w.size
    if size.x ~= p.size.x or size.y ~= p.size.y then return nil end -- resized
    if at.x == p.at.x and at.y == p.at.y then return nil end         -- not moved
    return w, at, size
end

local function set_preview(m, zone)
    local key, args = "", nil
    if m and zone then
        local x, y, w, h = zone_box(usable_area(m), zone)
        args = string.format("%s %d %d %d %d", m.name, x, y, w, h)
        key = args
    end
    if key == preview_key then return end
    preview_key = key
    preview_seq = preview_seq + 1
    if args then
        hl.exec_cmd(string.format("qs ipc call snap preview %d %s", preview_seq, args))
    else
        hl.exec_cmd(string.format("qs ipc call snap clear %d", preview_seq))
    end
end

local function poll_drag(p)
    return function()
        if pressed ~= p then return end -- released (or a newer press)
        local m, zone
        local w = dragged(p)
        local c = w and hl.get_cursor_pos()
        if c then
            m = hl.get_monitor_at_cursor()
            zone = m and drop_zone(c, m)
            if w.fullscreen and w.fullscreen ~= 0 then zone = nil end
        end
        set_preview(m, zone)
        hl.timer(poll_drag(p), { timeout = POLL_MS, type = "oneshot" })
    end
end

-- Whether point c is inside window w's box.
local function inside(w, c)
    local at, size = w.at, w.size
    return c.x >= at.x and c.x < at.x + size.x and c.y >= at.y and c.y < at.y + size.y
end

-- Workspace ids on screen right now: every monitor's active workspace, plus
-- the focused special one. The pointer's own monitor is not enough: a
-- floating window can span monitors (a remote-desktop client across two
-- screens belongs to one workspace), and clicking its other half must not
-- raise a window of that monitor's workspace hiding behind it.
local function shown_workspaces()
    local shown = {}
    for _, m in ipairs(hl.get_monitors()) do
        local aw = m.active_workspace
        if aw then shown[aw.id] = true end
    end
    local special = hl.get_active_special_workspace()
    if special then shown[special.id] = true end
    return shown
end

-- The floating window the pointer is over, topmost first: what a click
-- lands on. hl.get_windows() is in stacking order (last is on top). The
-- active window is no use here: with follow_mouse = 1 the bind can run
-- before focus has moved to the window clicked, so it still names the
-- previous one. Only windows of a shown workspace count.
local function floating_under_pointer()
    local c = hl.get_cursor_pos()
    if not c then return nil end
    -- The menu bar is not a window: a click on it raises nothing.
    local m = hl.get_monitor_at_cursor()
    if m and c.y < m.y + BAR_H then return nil end
    local shown = shown_workspaces()
    local hit
    for _, w in ipairs(hl.get_windows()) do
        local wid = w.workspace and w.workspace.id
        if w.mapped and not w.hidden and wid and shown[wid] and inside(w, c) then
            -- A fullscreen app covers every floating window below it.
            if w.fullscreen == 2 then return nil end
            if w.floating then hit = w end
        end
    end
    return hit
end

hl.bind("mouse:272", function()
    local w = hl.get_active_window()
    -- Clicking a window raises it: follow_mouse focuses it but leaves a
    -- floating window behind the one covering it.
    local hit = floating_under_pointer()
    if hit then
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = hit }))
    end
    pressed = (w and w.floating) and { addr = w.address, at = w.at, size = w.size } or nil
    if pressed then hl.timer(poll_drag(pressed), { timeout = POLL_MS, type = "oneshot" }) end
end, { non_consuming = true, ignore_mods = true })

-- Every release (not only drags): it also ends the preview poll.
hl.bind("mouse:272", function()
    local p = pressed
    pressed = nil
    set_preview(nil, nil)
    if not p then return end
    local w, at, size = dragged(p)
    if not w then return end

    local c = hl.get_cursor_pos()
    local m = c and hl.get_monitor_at_cursor()
    if not m then return end
    local zone = drop_zone(c, m)

    if zone then
        snap_to(w, m, zone)
        return
    end

    local old = presnap[w.address]
    if not old then return end
    presnap[w.address] = nil
    -- Keep the pointer at the same relative place across the window.
    local fx = size.x > 0 and (c.x - at.x) / size.x or 0.5
    local x  = math.floor(c.x - fx * old.w)
    local y  = at.y
    hl.dispatch(hl.dsp.window.resize({ x = old.w, y = old.h, relative = false, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = w }))
end, { release = true, non_consuming = true, ignore_mods = true })

hl.on("window.destroy", function(w)
    local addr = w and w.address
    if addr then presnap[addr] = nil end
end)

-- Three-finger horizontal swipe switches workspace.
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- Three-finger swipe up toggles Mission Control and swipe down closes it,
-- as on macOS. `finish` runs once when the fingers lift (a plain function
-- would run every frame).
hl.gesture({
    fingers   = 3,
    direction = "up",
    action    = { finish = function() hl.exec_cmd("qs ipc call missioncontrol toggle") end },
})
hl.gesture({
    fingers   = 3,
    direction = "down",
    action    = { finish = function() hl.exec_cmd("qs ipc call missioncontrol close") end },
})

-- Media keys. Each changes the level itself (so it works with the shell
-- down), then shows the shell's volume / brightness overlay.
local function osd(cmd, kind)
    return hl.dsp.exec_cmd(cmd .. "; qs ipc call osd flash " .. kind)
end
hl.bind("XF86AudioRaiseVolume",  osd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", "volume"),  { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  osd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", "volume"),       { locked = true, repeating = true })
hl.bind("XF86AudioMute",         osd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", "volume"),      { locked = true })
hl.bind("XF86MonBrightnessUp",   osd("brightnessctl -e4 -n2 set 5%+", "display"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", osd("brightnessctl -e4 -n2 set 5%-", "display"),                  { locked = true, repeating = true })
-- The keyboard backlight is `kbd_backlight` on Apple laptops but carries a
-- vendor prefix elsewhere (tpacpi::, asus::); keep the glob in step with
-- Tokens.keyboardBacklight.
hl.bind("XF86KbdBrightnessUp",   osd("brightnessctl -d '*kbd_backlight*' set 10%+", "keyboard"),   { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessDown", osd("brightnessctl -d '*kbd_backlight*' set 10%-", "keyboard"),   { locked = true, repeating = true })

-- Mission Control: the F3 key on Apple keyboards (XF86LaunchA), and Ctrl+Up
-- (binds-toshy.lua adds the chord physical Ctrl becomes under Toshy).
hl.bind("XF86LaunchA", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))
hl.bind("CTRL + UP", hl.dsp.exec_cmd("qs ipc call missioncontrol toggle"))
