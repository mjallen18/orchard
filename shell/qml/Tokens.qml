pragma Singleton
import QtQuick
import "lib/appearance.js" as A

// Every look value of the shell lives here and nowhere else.
// All numbers are logical px at the internal panel's scale 2 (1728x1117).
// Values marked "tune" are from memory of macOS 26, not yet compared against
// reference screenshots.
QtObject {
    // Light or dark mode and the accent (System Settings > Appearance; set
    // by shell.qml and lock.qml from Preferences, and by the NixOS module
    // for the login screen).
    property bool dark: true
    property string accentName: "blue"

    // Geometry of the top bar / notch strip.
    readonly property int barHeight: 37

    // Wallpaper
    readonly property color wallpaperFallback: "#1c1c1e" // tune
    readonly property int wallpaperRefreshMs: 3 * 60 * 60 * 1000
    // Width the wallpaper is sampled at for the bar and Dock strips. Fine
    // enough to see texture (lib/wallpaper.js edgeContrast is tuned to it).
    readonly property int wallpaperProbeWidth: 864

    // Typography.
    readonly property string fontFamily: "Inter"
    readonly property int barFontSize: 13 // tune
    readonly property int barFontWeightApp: Font.Bold
    readonly property int panelFontSize: 13 // tune

    // Radii.
    // Menus measured against the macOS 27 HIG menu renders (2x):
    // radius 11, text 17.5 pt in from the edge, 11 pt separators.
    readonly property int menuRadius: 11
    readonly property int tileRadius: 14 // tune

    // Colours.
    readonly property color textPrimary: dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.85) // tune
    readonly property color textSecondary: dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.50) // tune
    readonly property color accent: A.accent(accentName, dark)
    // Text and glyphs on an accent fill (selected rows, primary buttons).
    readonly property color textOnAccent: "white"

    // Motion. Long enough that no single frame at 120 Hz jumps far: the old
    // 150 / 250 ms with a front-loaded curve moved half the distance in the
    // first 3-5 frames, which reads as a low frame rate.
    readonly property int animFast: 200
    readonly property int animMed: 300
    // A panel closed by its focus grab this recently is not reopened by the
    // click that closed it (see lib/menu.js reopenAllowed).
    readonly property int reopenGuardMs: 300
    // Cubic-bezier control points (x1, y1, x2, y2) for Easing.BezierCurve:
    // Core Animation's default timing function (kCAMediaTimingFunctionDefault).
    // Keep in step with the "macos" curve in hypr/base.lua.
    readonly property var easing: [0.25, 0.1, 0.25, 1]

    // Display brightness is perceptual: brightnessctl's -e curve, as the
    // brightness keys in hypr/base.lua use (-e4), so sliders and keys agree.
    readonly property int displayExponent: 4
    // brightnessctl device glob for the keyboard backlight: `kbd_backlight`
    // on Apple laptops, with a vendor prefix elsewhere (tpacpi::, asus::).
    // The keyboard backlight keys in hypr/base.lua use the same glob.
    readonly property string keyboardBacklight: "*kbd_backlight*"

    // Spacing.
    // Bar item spacing and highlight capsule measured against the macOS 27
    // menu bar (Apple Mac User Guide, Control Center page).
    readonly property int itemSpacing: 18
    readonly property int barPaddingX: 10
    // The app name's highlight capsule sits right against the Apple logo's,
    // as menu titles do on macOS 27 (logo centre to name ~24-30 px).
    readonly property int barLogoGap: 0

    // Bar / menu metrics (all "tune").
    readonly property int iconSize: 16
    readonly property int barItemRadius: 11 // capsule at the 22 px item height
    readonly property int barItemPaddingX: 11
    readonly property int barItemHeight: 22
    // The clear bar's contents follow the wallpaper, not the mode: light
    // over a dark wallpaper, dark over a bright one, as on macOS.
    readonly property color barTextLightColor: Qt.rgba(1, 1, 1, 0.92)
    readonly property color barHoverLight: Qt.rgba(1, 1, 1, 0.22)
    readonly property color barTextDarkColor: Qt.rgba(0, 0, 0, 0.85)
    readonly property color barHoverDark: Qt.rgba(0, 0, 0, 0.12)
    // Over a busy wallpaper the bar gets a faint fill, which the compositor
    // blurs behind (the orchard-bar layer rule), tinted away from the text.
    readonly property color barBackdropLight: Qt.rgba(1, 1, 1, 0.28) // tune; under dark text
    readonly property color barBackdropDark: Qt.rgba(0, 0, 0, 0.18) // tune; under light text
    readonly property int menuMinWidth: 220
    // Tray menus grow with their longest label up to this width.
    readonly property int menuMaxWidth: 420
    // Left column for checkmarks when any item of the menu can be checked.
    readonly property int menuCheckGutter: 16
    readonly property int menuItemHeight: 24
    readonly property int menuItemRadius: 8
    readonly property int menuPaddingY: 6
    readonly property int menuPaddingX: 5
    readonly property int menuItemPaddingX: 12
    readonly property int menuSeparatorHeight: 11
    // Push buttons (confirm sheet): their own inset, not the menu text inset.
    readonly property int buttonPaddingX: 10
    readonly property int menuSlide: 4
    readonly property int menuTopGap: 2
    readonly property color hoverFill: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color separatorColor: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    // Menus have a fainter rim than Control Centre modules (ccRim).
    readonly property color menuRim: dark ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.70)
    readonly property color menuTint: dark ? Qt.rgba(40 / 255, 40 / 255, 40 / 255, 0.55) : Qt.rgba(246 / 255, 246 / 255, 246 / 255, 0.88) // tune

    // Apple menu submenu, confirm sheet and About panel (all "tune").
    readonly property int submenuIndent: 14 // tune
    // Confirm sheet: the macOS 27 alert (HIG Alerts render, ~1.41 px/pt):
    // left-aligned title, full-width capsule buttons stacked with the action
    // on top.
    readonly property int sheetWidth: 260
    readonly property int sheetRadius: 20
    readonly property int sheetPadding: 15
    // Text sits this much further in than the buttons.
    readonly property int sheetTextInset: 6
    readonly property int sheetPaddingTop: 18
    readonly property int sheetSpacing: 16
    readonly property int sheetTitleSize: 13
    readonly property int sheetButtonHeight: 26
    readonly property int sheetButtonGap: 6
    readonly property color sheetButtonFill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)
    // Force Quit (Cmd+Option+Esc): a wider sheet with the app list.
    readonly property int forceQuitWidth: 340 // tune
    readonly property int forceQuitListHeight: 210 // tune
    readonly property int forceQuitRowHeight: 26 // tune
    readonly property int forceQuitIconSize: 18 // tune
    readonly property color forceQuitListFill: dark ? Qt.rgba(0, 0, 0, 0.20) : Qt.rgba(1, 1, 1, 0.60) // tune
    // PIN / passphrase prompt (orchard-pinentry): a confirm sheet with a
    // field, a little wider for the agent's description.
    readonly property int pinentryWidth: 300 // tune
    readonly property int pinentryIconSize: 40 // tune
    readonly property int pinentryFieldHeight: 28 // tune
    readonly property color pinentryError: dark ? "#ff453a" : "#ff3b30"
    // Push buttons (About panel, notifications): macOS 27 About This Mac
    // "More Info..." is 24 pt tall with 6 pt corners.
    readonly property int buttonHeight: 24
    readonly property int buttonRadius: 6
    readonly property int buttonMinWidth: 84
    readonly property color buttonFill: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.08) // tune
    // About panel: macOS 27 About This Mac (Apple Support screenshot, 2x).
    readonly property int aboutWidth: 280
    readonly property int aboutPaddingY: 26
    readonly property int aboutTitleSize: 25
    readonly property int aboutDetailSize: 11
    readonly property int aboutFontSize: 11
    readonly property int aboutRowHeight: 16
    // Labels end this far from the panel's left edge; values start a gap on.
    readonly property int aboutLabelRight: 118
    readonly property int aboutColumnGap: 11
    readonly property int aboutDetailGap: 20
    readonly property int aboutButtonGap: 16

    // Control Centre, after the macOS 26 press shot: no outer panel; glass
    // modules on a grid of 64 px cells with 12 px gaps (4 cells = 292 wide).
    // Sizes compared against the macOS 27 Control Center (Apple Mac User Guide).
    readonly property int ccCell: 60
    readonly property int ccGap: 12
    readonly property int ccWidth: ccCell * 4 + ccGap * 3
    readonly property int ccPadding: 16 // inside a module
    readonly property int ccSpacing: ccGap
    readonly property int ccRightMargin: 10
    readonly property int ccTopGap: 6
    readonly property int ccSlide: 6
    // Volume / brightness overlay: how long it stays after the last key press.
    readonly property int osdTimeoutMs: 1500
    // Nebula VPN (services/Vpn.qml): status poll while a view lists the
    // networks; settle time after a tun link event; ip monitor restart delay.
    readonly property int vpnPollMs: 2000
    // Printers pane: queue and job refresh while it is shown.
    readonly property int printersPollMs: 3000
    readonly property int vpnLinkDebounceMs: 300
    readonly property int vpnMonitorRespawnMs: 5000
    // Keyboard backlight in low light: lit at or below kbdOnLux, off at or
    // above kbdOffLux, unchanged in between (hysteresis).
    readonly property real kbdOnLux: 15 // tune
    readonly property real kbdOffLux: 60 // tune
    // Bluetooth pairing sheet: the code to confirm or type on the device.
    readonly property int setPairCodeSize: 28 // tune
    // Network > Details: a sheet with its own sidebar (TCP/IP, DNS, …).
    readonly property int setDetailsSheetWidth: 620 // tune
    readonly property int setDetailsSidebarWidth: 132 // tune
    // Pop-up button menus in System Settings.
    readonly property color setPopUpFill: dark ? "#323234" : "#f6f6f6" // tune
    // System Settings > Network: nmcli re-read while the pane shows.
    readonly property int networkPollMs: 3000
    readonly property int ccTileHeight: ccCell
    readonly property int ccDiscSize: 34 // toggle disc inside a capsule
    readonly property int ccTileIconSize: 34
    readonly property int ccTileSubtitleSize: 13
    readonly property int ccRowHeight: 30
    readonly property int ccFieldHeight: 26
    readonly property int ccModuleRadius: 30 // non-capsule modules (sliders, Now Playing)
    // Liquid-glass module: faint white fill over the blur, a bright rim, and a
    // top sheen.
    readonly property color ccCardFill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.80)
    readonly property color ccRim: dark ? Qt.rgba(1, 1, 1, 0.40) : Qt.rgba(1, 1, 1, 0.75)
    readonly property color ccSheen: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.35)
    readonly property color ccIconOffFill: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.08)
    // An "on" toggle: a white disc with an accent glyph in dark mode, an
    // accent disc with a white glyph in light mode, as on macOS.
    readonly property color ccDiscOn: dark ? "white" : accent
    readonly property color ccGlyphOn: dark ? accent : "white"
    readonly property color ccFieldFill: dark ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color errorColor: dark ? "#ff6961" : "#ff3b30"
    // Menu-bar privacy dots (macOS's colours): microphone, camera, screen.
    readonly property color privacyMic: "#ff9f0a"
    readonly property color privacyCamera: "#30d158"
    readonly property color privacyScreen: "#bf5af2"
    readonly property int privacyDotSize: 6
    readonly property int privacyDotGap: 3

    // Sliders: a thin track between two glyphs, title above.
    readonly property int ccSliderTitleGap: 6
    // Slider modules are about one tile tall (macOS 27).
    readonly property int ccSliderPadY: 12
    readonly property int ccSliderTrackHeight: 5
    readonly property int ccSliderHitHeight: 16
    readonly property color ccSliderTrack: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.12)
    readonly property color ccSliderFill: dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(1, 1, 1, 0.98)
    readonly property color ccSliderGlyph: dark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.55)
    readonly property int ccSliderGlyphSize: 14
    readonly property int ccActionSize: 26 // Sound's output button
    readonly property int ccArtSize: 44
    readonly property int ccArtRadius: 10
    readonly property int ccTransportSize: 18

    // Dock.
    readonly property int dockIconSize: 48
    readonly property int dockPadding: 6
    readonly property int dockSpacing: 4
    readonly property int dockBottomGap: 6
    // Gap between the slab top and its right-click menu.
    readonly property int dockMenuGap: 8
    readonly property int dockRadius: 22
    readonly property int dockSeparatorWidth: 1
    readonly property int dockDotSize: 4
    readonly property real dockMagnifyScale: 1.6
    readonly property int dockMagnifyRange: 3
    readonly property int dockBounceHeight: 18
    readonly property int dockBounceMs: 400
    readonly property int dockLaunchTimeoutMs: 10000
    readonly property int dockLaunchPollMs: 2500
    readonly property int dockThumbWidth: 64
    readonly property int dockThumbRadius: 6
    readonly property int dockThumbBadgeSize: 20
    readonly property color dockThumbBorder: dark ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(0, 0, 0, 0.15)
    readonly property int dockTooltipGap: 10
    readonly property int dockTooltipDelayMs: 500
    readonly property int dockTooltipHeight: 28
    readonly property int dockTooltipPadX: 10
    readonly property int dockDotGap: 2
    readonly property color dockDotColor: Qt.rgba(1, 1, 1, 0.85)
    // Over a bright wallpaper strip (Wallpaper.dockInkDark), as macOS does.
    readonly property color dockDotColorDark: Qt.rgba(0, 0, 0, 0.55)
    readonly property color dockSeparatorColorDark: Qt.rgba(0, 0, 0, 0.22)
    // Rows under the Dock that the wallpaper probe averages (slab + gap).
    readonly property int dockProbeHeight: dockPadding * 2 + dockIconSize + dockDotGap + dockDotSize + dockBottomGap
    readonly property color dockSeparatorColor: Qt.rgba(1, 1, 1, 0.35)
    readonly property int dockSeparatorHeight: 36
    readonly property int dockAutohideMs: 250
    readonly property int dockTriggerHeight: 2
    // Pointer travel before a press becomes a drag.
    readonly property int dockDragThreshold: 6
    readonly property int dockPoofMs: 250

    // Spotlight
    readonly property int spotlightWidth: 680
    // Field top sits at this fraction of the screen height.
    readonly property real spotlightTopFraction: 0.22
    readonly property int spotlightFieldHeight: 52
    readonly property int spotlightFieldFont: 22
    readonly property int spotlightRowHeight: 36
    readonly property int spotlightIconSize: 24
    readonly property int spotlightTopHitIconSize: 40
    readonly property int spotlightSectionFont: 11
    readonly property int spotlightMaxApps: 5
    readonly property int spotlightMaxPanes: 3
    readonly property int spotlightMaxFiles: 6
    readonly property int spotlightRadius: 26
    readonly property int spotlightDebounceMs: 60
    readonly property int spotlightFileDebounceMs: 150
    readonly property int spotlightFileTimeoutMs: 1500
    readonly property int spotlightCalcTimeoutMs: 2000
    readonly property color spotlightSelectionColor: Qt.alpha(accent, 0.85)
    readonly property color spotlightSelectedText: "white"
    readonly property int spotlightPadding: 10
    readonly property int spotlightRowRadius: 10
    readonly property int spotlightRowPadding: 10
    readonly property int spotlightTopHitRowHeight: 56
    readonly property int spotlightLabelFont: 14
    readonly property int spotlightDetailFont: 12
    readonly property int spotlightSectionHeight: 22

    // Switcher
    readonly property int switcherIconSize: 96
    readonly property int switcherPadding: 18
    readonly property int switcherSpacing: 12
    readonly property int switcherRadius: 28
    readonly property int switcherSelectRadius: 18
    readonly property color switcherSelectColor: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10)
    readonly property int switcherShowDelayMs: 140
    // Backstop only: a missed release must never leave an exclusive-focus
    // surface eating keys. Restarted on every Tab; expiry commits.
    readonly property int switcherSafetyMs: 10000
    readonly property int switcherEdgeMargin: 48
    readonly property int switcherLabelFont: 13
    readonly property int switcherMinIconSize: 32
    readonly property int switcherLabelGap: 8
    readonly property color switcherLabelColor: dark ? "white" : Qt.rgba(0, 0, 0, 0.85)

    // Notifications
    readonly property int notifWidth: 344
    readonly property int notifRadius: 22 // macOS 27 banner (Apple Newsroom)
    readonly property color notifFill: ccCardFill
    readonly property int notifPadding: 12
    readonly property int notifIconSize: 32
    readonly property int notifThumbSize: 40
    readonly property int notifTitleFont: 13
    readonly property int notifBodyFont: 13
    readonly property int notifMetaFont: 11
    readonly property int notifGap: 8
    readonly property int notifTopGap: 6
    readonly property int notifRightMargin: 10
    readonly property int notifMaxBanners: 3
    readonly property int notifTimeoutMs: 5000
    readonly property int notifSlideMs: 300
    // Gap after the Notification Centre slides out before the next surface grabs focus.
    readonly property int ncHandoffMs: 50
    readonly property int notifStackPeek: 6
    readonly property int notifButtonHeight: 26
    readonly property int notifCloseSize: 18
    readonly property int notifStackInset: 8
    readonly property int notifStackLayers: 2
    readonly property int notifExpandedLines: 6
    // No sheet behind the cards (macOS 27): cards line up with the banners.
    readonly property int ncWidth: notifWidth
    readonly property int ncPadding: 0
    readonly property int ncGroupGap: 10
    readonly property int ncHeaderFont: 15
    // Notification Centre's Calendar widget (macOS's month widget).
    // macOS's system red.
    readonly property color calendarAccent: dark ? "#ff453a" : "#ff3b30"
    readonly property int calendarPadding: 14
    readonly property int calendarMonthFont: 13
    readonly property int calendarWeekdayFont: 10
    readonly property int calendarDayFont: 11
    readonly property int calendarRowHeight: 22
    readonly property int calendarTodaySize: 20
    readonly property int notifHistoryMax: 100
    readonly property int notifHistoryMaxAgeMs: 604800000
    readonly property int notifSaveDelayMs: 500

    // Lock and login
    readonly property int lockDateFont: 22
    readonly property int lockTimeFont: 112
    readonly property color lockClockTint: Qt.rgba(1, 1, 1, 0.85)
    readonly property int lockTopMargin: 70
    readonly property int lockAvatarSize: 64
    readonly property int lockNameFont: 15
    readonly property int lockFieldWidth: 220
    readonly property int lockFieldHeight: 32
    readonly property int lockBottomMargin: 90
    readonly property int lockShakePx: 12
    readonly property int lockShakeMs: 400
    readonly property int lockFadeMs: 250
    readonly property int lockRowWidth: 360
    readonly property int lockPowerButtonSize: 44
    readonly property int lockMessageFont: 13
    readonly property int lockMessageWidth: 280
    readonly property int lockMessageGap: 8
    readonly property int lockAvatarGap: 10
    readonly property real lockMonogramRatio: 0.45
    // Legibility over bright wallpapers: scrim behind the bottom controls and
    // a darker fill for the avatar disc and password field.
    readonly property color lockScrimColor: Qt.rgba(0, 0, 0, 0.35)
    readonly property int lockScrimHeight: 320
    readonly property color lockControlTint: Qt.rgba(0, 0, 0, 0.28)
    // What sits on the wallpaper (name, monogram, field text, messages) is
    // light in both modes, as on macOS; only the cards follow the mode.
    readonly property color lockInk: Qt.rgba(1, 1, 1, 0.92)
    readonly property color lockInkSecondary: Qt.rgba(1, 1, 1, 0.60)
    readonly property color lockSelection: Qt.rgba(1, 1, 1, 0.22)
    readonly property color lockError: "#ff6961"
    readonly property int lockRowHeight: 52
    readonly property int lockRowRadius: 18
    readonly property int lockRowIconSize: 28
    readonly property int lockRowPadding: 12
    readonly property int lockStackGap: 10
    readonly property int lockStackTopGap: 28
    readonly property int lockStatusMargin: 20
    readonly property int lockMediaHeight: 64
    readonly property int lockMediaArtSize: 44

    // Mission Control (all "tune" until measured against macOS 27).
    readonly property int mcSpacesTop: 16 // tune
    readonly property int mcSpaceWidth: 160 // tune
    readonly property int mcSpaceGap: 20 // tune
    readonly property int mcSpaceRadius: 6 // tune
    readonly property int mcSpaceLabelGap: 6 // tune
    readonly property int mcSpaceLabelSize: 12 // tune
    readonly property int mcPlusSize: 40 // tune
    readonly property int mcAreaTopGap: 28 // tune
    readonly property int mcSideMargin: 60 // tune
    readonly property int mcBottomMargin: 100 // tune
    readonly property int mcGap: 40 // tune
    // Windows are never shown larger than this fraction of their real size.
    readonly property real mcMaxScale: 0.85 // tune
    readonly property int mcHoverRing: 3 // tune
    readonly property int mcHoverRadius: 10 // tune
    readonly property int mcTitleGap: 8 // tune
    readonly property color mcScrim: Qt.rgba(0, 0, 0, 0.30) // tune

    // System Settings window (all "tune" until measured against macOS 27).
    readonly property int setWidth: 715 // tune
    readonly property int setHeight: 700 // tune
    readonly property color setWindowFill: dark ? "#1e1e1e" : "#f0f0f0" // tune
    readonly property int setSliderCaptionWidth: 48 // tune
    readonly property int setSidebarWidth: 215 // tune
    // The macOS 27 sidebar floats inside the window, inset and rounded.
    readonly property int setSidebarInset: 8 // tune
    readonly property int setSidebarRadius: 16 // tune
    readonly property color setSidebarFill: dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04) // tune
    readonly property int setSidebarRowHeight: 30 // tune
    readonly property int setSidebarTile: 22 // tune
    readonly property int setTrafficSize: 12 // tune
    readonly property int setTrafficGap: 8 // tune
    readonly property int setToolbarHeight: 52 // tune
    readonly property int setTitleSize: 15 // tune
    readonly property int setPadding: 20 // tune
    readonly property int setGroupRadius: 12 // tune
    readonly property color setGroupFill: dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.035) // tune
    readonly property color setSeparator: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08) // tune
    readonly property int setRowHeight: 40 // tune
    readonly property int setRowPadX: 12 // tune
    readonly property int setRowTile: 26 // tune
    readonly property int setSectionGap: 22 // tune
    readonly property int setSectionTitleGap: 8 // tune
    readonly property int setFontSize: 13 // tune
    readonly property int setCaptionSize: 11 // tune
    readonly property int setButtonHeight: 22 // tune
    readonly property int setButtonPadX: 10 // tune
    readonly property color setButtonFill: dark ? Qt.rgba(1, 1, 1, 0.12) : "#ffffff" // tune
    // Progress and level tracks (storage, battery, input level, sliders),
    // their tick marks, and a faint fill for hover and thumbnail frames.
    readonly property color trackFill: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color tickFill: dark ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.25)
    readonly property color subtleFill: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
    readonly property color setTrafficOff: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.15)
    readonly property color setSheetFill: dark ? "#2a2a2c" : "#fafafa" // tune
    readonly property color setTileBlue: "#0a84ff" // tune
    readonly property color setConnectedDot: "#32d74b" // tune
    readonly property int setSheetWidth: 420 // tune

    // Snap preview (snap/SnapPreview.qml): the outline of where a dragged
    // window will snap. Radius matches the windows' (hypr decoration.rounding).
    readonly property int snapPreviewRadius: 12
    readonly property int snapPreviewInset: 4 // tune
    readonly property color snapPreviewFill: Qt.rgba(1, 1, 1, 0.16) // tune
    readonly property color snapPreviewBorder: Qt.rgba(1, 1, 1, 0.45) // tune
    readonly property real snapPreviewStartScale: 0.96 // tune
}
