// Undertow Graphite default desktop: a glossy bottom taskbar with the Ω orb launcher,
// pinned everyday apps, tray and clock; desktop icons down the left and
// clock / weather / photo-frame widgets down the right. Wallpaper: Undertow slate streaks.

var panel = new Panel;
panel.location = "bottom";
panel.height = Math.round(gridUnit * 2.8);
panel.floating = false;

// Undertow Start: the glass start menu behind the Ω orb (falls back to KDE's Kickoff)
var launcher = panel.addWidget("org.veil.launcher");
if (!launcher) {
    launcher = panel.addWidget("org.kde.plasma.kickoff");
    launcher.currentConfigGroup = ["General"];
    launcher.writeConfig("icon", "veil-orb");
}

var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.veil.browser.desktop",
    "applications:org.kde.dolphin.desktop",
    "applications:org.veil.lagoon.desktop",
    "applications:org.veil.shoreline.desktop",
    "applications:org.kde.konsole.desktop"
]);

panel.addWidget("org.kde.plasma.marginsseparator");
panel.addWidget("org.veil.privacy");      // the privacy shield
panel.addWidget("org.kde.plasma.systemtray");

var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", false);

panel.addWidget("org.kde.plasma.showdesktop");

var all = desktops();
for (var i = 0; i < all.length; i++) {
    var d = all[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/VeilSlate/");

    d.currentConfigGroup = ["General"];
    d.writeConfig("arrangement", 1);   // 1 = columns: icons run down the left side

    // Right-hand widgets. Wrapped so one missing widget can't stop the rest.
    var W = 1280;
    try { var g = screenGeometry(d.screen); if (g && g.width) { W = g.width; } }
    catch (e) { print("veil: screenGeometry failed: " + e); }
    var x = W - 340;

    function place(name, y, h) {
        var w = null;
        try { w = d.addWidget(name, x, y, 300, h); }
        catch (e) {
            print("veil: placed add failed for " + name + ": " + e);
            try { w = d.addWidget(name); } catch (e2) { print("veil: add failed for " + name + ": " + e2); }
        }
        return w;
    }

    var deskClock = place("org.kde.plasma.digitalclock", 30, 150);
    if (deskClock) {
        deskClock.currentConfigGroup = ["Appearance"];
        deskClock.writeConfig("showDate", true);
    }
    place("org.veil.mesocyclone.widget", 200, 170);   // Mesocyclone: weather over Tor
    var frame = place("org.kde.plasma.mediaframe", 370, 220);
    if (frame) {
        frame.currentConfigGroup = ["General"];
        frame.writeConfig("pathList", ["file:///usr/share/wallpapers/VeilSlate/contents/images/"]);
    }
    place("org.veil.sonar.widget", 610, 190);        // Sonar: processor, memory and network gauges
}
