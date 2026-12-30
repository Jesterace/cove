// Brings a dock from an older version up to date, also one with extra widgets in it:
// joined to the bottom edge with room for the curves (1.3), and with animations (1.4).
(function () {
  var SPACER = "org.kde.plasma.panelspacer", TASKS = "org.kde.plasma.icontasks";
  var DOCK = "io.github.jesterace.cove.dock", done = 0;
  if (knownWidgetTypes.indexOf(DOCK) < 0) { print("COVE_DOCK missing"); return; }
  function length(w) {
    if (w.type !== SPACER) return 0;
    w.currentConfigGroup = ["General"];
    return Number(w.readConfig("length"));
  }
  function setLength(w) {
    w.currentConfigGroup = ["General"];
    w.writeConfig("expanding", false);
    w.writeConfig("length", 20);
    w.reloadConfig();
  }
  panels().forEach(function (p) {
    if (p.location !== "bottom") return;
    var ws = p.widgets().sort(function (a, b) { return a.index - b.index; });
    var types = ws.map(function (w) { return w.type; });
    if (types.indexOf(TASKS) < 0 || types.indexOf("org.kde.plasma.systemtray") >= 0) return; // not a dock

    if (p.floating) p.floating = false;
    if (ws[0].type !== SPACER) {
      var first = p.addWidget(SPACER);
      setLength(first);
      first.index = 0;
    } else if (length(ws[0]) === 4) {
      setLength(ws[0]);
      p.height = 60;
    }
    if (types.indexOf(DOCK) < 0) {
      var last = ws[ws.length - 1];
      if (ws.length > 1 && [4, 20].indexOf(length(last)) >= 0) last.remove();
      p.addWidget(DOCK);
    }
    done++;
  });
  print("COVE_DOCK " + done);
})();
