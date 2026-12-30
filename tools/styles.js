// Puts the style picker (1.7) in the right island, once. Also repairs islands that Plasma made higher than their shape.
(function () {
  var P = "io.github.jesterace.cove.", done = 0;
  if (knownWidgetTypes.indexOf(P + "styles") < 0) { print("COVE_STYLES missing"); return; }
  panels().forEach(function (p) {
    var ws = p.widgets().sort(function (a, b) { return a.index - b.index; });
    var types = ws.map(function (w) { return w.type; });
    if (p.location === "top" && p.height !== 40 && ["center", "spaces", "quick"].some(function (n) { return types.indexOf(P + n) >= 0; })) p.height = 40;
    var at = types.indexOf(P + "quick");
    if (at < 0 || "@ADD@" !== "yes" || types.indexOf(P + "styles") >= 0) return;
    p.addWidget(P + "styles").index = ws[at].index;
    done++;
  });
  print("COVE_STYLES " + done);
})();
