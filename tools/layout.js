(function () {
  var P = "io.github.jesterace.cove.";
  var need = ["center", "spaces", "quick", "dock"];
  for (var n = 0; n < need.length; n++) {
    if (knownWidgetTypes.indexOf(P + need[n]) < 0) { print("COVE_ABORT missing widget " + need[n]); return; }
  }

  // Use the primary screen, and keep the apps already pinned to the taskbar there.
  var all = panels(), screen = 0, launchers = "", dockHiding = "";
  for (var i = 0; i < all.length; i++) {
    var ws = all[i].widgets();
    for (var w = 0; w < ws.length; w++) {
      if (ws[w].type !== "org.kde.plasma.icontasks" && ws[w].type !== "org.kde.plasma.taskmanager") continue;
      ws[w].currentConfigGroup = ["General"];
      if (!launchers || all[i].screen === screen) {
        launchers = String(ws[w].readConfig("launchers", "")) || launchers;
        dockHiding = all[i].hiding;
      }
    }
  }
  for (var r = all.length - 1; r >= 0; r--) {
    if (all[r].screen === screen && (all[r].location === "top" || all[r].location === "bottom")) all[r].remove();
  }

  function panel(location, alignment, floating, height) {
    var p = new Panel("org.kde.panel");
    p.screen = screen;
    p.location = location;
    p.alignment = alignment;
    p.lengthMode = "fit";
    p.floating = floating;
    p.opacity = "translucent";
    if ("floatingApplets" in p) p.floatingApplets = true;
    p.hiding = "none";
    p.height = height;
    return p;
  }
  function spacer(p, length) {
    var s = p.addWidget("org.kde.plasma.panelspacer");
    s.currentConfigGroup = ["General"];
    s.writeConfig("expanding", false);
    s.writeConfig("length", length);
  }

  // Left island, joined to the corner of the screen. The end spacer keeps clear of the curve.
  var left = panel("top", "left", false, 40);
  spacer(left, 4);
  var menu = left.addWidget("org.kde.plasma.kickoff");
  menu.currentConfigGroup = ["General"];
  menu.writeConfig("icon", "@DATA@/plasma/plasmoids/" + P + "spaces/contents/icons/launcher.svg");
  left.addWidget(P + "spaces");
  spacer(left, 22);

  var center = panel("top", "center", true, 40);
  spacer(center, 20);
  center.addWidget(P + "center");
  spacer(center, 20);

  var right = panel("top", "right", false, 40);
  spacer(right, 26);
  var tray = right.addWidget("org.kde.plasma.systemtray");
  right.addWidget(P + "quick");
  spacer(right, 4);
  // Quick settings and the clock popup already show these.
  tray.currentConfigGroup = ["General"];
  tray.writeConfig("hiddenItems", "org.kde.plasma.volume,org.kde.plasma.battery,org.kde.plasma.brightness,org.kde.plasma.mediacontroller,org.kde.kscreen".split(","));

  // The dock, joined to the bottom edge. The end spacers keep clear of the curves.
  var dock = panel("bottom", "center", false, 60);
  dock.hiding = dockHiding && dockHiding !== "none" ? dockHiding : "dodgewindows";
  spacer(dock, 20);
  var icons = dock.addWidget("org.kde.plasma.icontasks");
  icons.currentConfigGroup = ["General"];
  if (launchers) icons.writeConfig("launchers", launchers.split(","));
  icons.writeConfig("iconSpacing", 1);
  icons.writeConfig("fill", false);
  dock.addWidget(P + "dock"); // animations; as wide as the spacer on the left
  // Adding widgets can change the height of a panel.
  [left, center, right].forEach(function (p) { p.height = 40; });
  dock.height = 60;
  print("COVE_OK");
})();
