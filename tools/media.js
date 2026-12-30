// Puts the media island (2.8) in the bottom right corner of the screen with the dock, once.
(function () {
  var MEDIA = "io.github.jesterace.cove.media", DOCK = "io.github.jesterace.cove.dock", all = panels(), dock = null;
  if (knownWidgetTypes.indexOf(MEDIA) < 0) { print("COVE_MEDIA missing"); return; }
  if ("@ADD@" !== "yes" || all.some(function (p) { return p.widgets(MEDIA).length > 0; })) { print("COVE_MEDIA 0"); return; }
  all.forEach(function (p) { if (!dock && p.location === "bottom" && p.widgets(DOCK).length > 0) dock = p; });
  if (!dock) { print("COVE_MEDIA no dock"); return; }

  var p = new Panel("org.kde.panel");
  p.screen = dock.screen;
  p.location = "bottom";
  p.alignment = "right";
  p.lengthMode = "fit";
  p.floating = false;
  p.opacity = "translucent";
  p.hiding = dock.hiding;
  function spacer(length) {
    var s = p.addWidget("org.kde.plasma.panelspacer");
    s.currentConfigGroup = ["General"];
    s.writeConfig("expanding", false);
    s.writeConfig("length", length);
  }
  spacer(24); // keeps clear of the curve
  p.addWidget(MEDIA);
  spacer(4);
  p.height = 60;
  print("COVE_MEDIA 1");
})();
