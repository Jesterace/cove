// The middle island shows notifications, the microphone and the camera, so the system tray should not.
(function () {
  var done = 0;
  panels().forEach(function (p) {
    p.widgets("org.kde.plasma.systemtray").forEach(function (t) {
      var inner = desktopById(t.readConfig("SystrayContainmentId"));
      if (!inner) inner = t; // newer Plasma keeps the settings on the tray itself
      inner.currentConfigGroup = ["General"];
      var list = function (key) { return String(inner.readConfig(key, "")).split(",").filter(function (x) { return x; }); };
      var ours = ["org.kde.plasma.notifications", "org.kde.plasma.cameraindicator"];
      var known = list("knownItems");
      ours.forEach(function (x) { if (known.indexOf(x) < 0) known.push(x); });
      inner.writeConfig("knownItems", known);
      inner.writeConfig("extraItems", list("extraItems").filter(function (x) { return ours.indexOf(x) < 0; }));
      var off = list("disabledStatusNotifiers");
      if (off.indexOf("microphone") < 0) off.push("microphone");
      inner.writeConfig("disabledStatusNotifiers", off);
      inner.reloadConfig();
      done++;
    });
  });
  print("COVE_TRAY " + done);
})();
