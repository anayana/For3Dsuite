/* envharmon: renders the charts and maps of profile and overview pages */
(function () {
  "use strict";
  if (window.Plotly) {
    Plotly.register({
      moduleType: "locale", name: "de",
      dictionary: {
        "Autoscale": "Automatische Skalierung", "Box Select": "Rechteckauswahl", "Download plot as a png": "Als PNG herunterladen",
        "Pan": "Verschieben", "Reset axes": "Achsen zurücksetzen", "Zoom": "Zoom", "Zoom in": "Vergrößern", "Zoom out": "Verkleinern"
      },
      format: {
        days: ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"],
        shortDays: ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"],
        months: ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"],
        shortMonths: ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"],
        date: "%d.%m.%Y", decimal: ",", thousands: "."
      }
    });
  }
  var config = { displaylogo: false, responsive: true, locale: "de",
    modeBarButtonsToRemove: ["lasso2d", "select2d", "autoScale2d", "toggleSpikelines", "hoverCompareCartesian", "hoverClosestCartesian"] };
  var axis = { gridcolor: "#ececec", linecolor: "#b5b5b5", zerolinecolor: "#d0d0d0", tickcolor: "#b5b5b5", ticks: "outside",
    tickfont: { color: "#5f6368" }, titlefont: { color: "#5f6368" }, automargin: true };
  function merge(a, b) { var o = {}, k; for (k in a) o[k] = a[k]; for (k in b) o[k] = b[k]; return o; }
  function layout(l) {
    var base = { font: { family: "system-ui,-apple-system,'Segoe UI',Roboto,Arial,sans-serif", size: 12, color: "#191919" },
      paper_bgcolor: "#ffffff", plot_bgcolor: "#ffffff", separators: ",.", margin: { l: 56, r: 16, t: 24, b: 40 },
      hoverlabel: { bgcolor: "#ffffff", bordercolor: "#b5b5b5", font: { color: "#191919" } },
      legend: { orientation: "h", x: 0, y: 1.02, yanchor: "bottom", font: { size: 12 } }, bargap: 0.08 };
    l = l || {};
    var out = merge(base, l);
    out.margin = merge(base.margin, l.margin || {});
    out.legend = merge(base.legend, l.legend || {});
    ["xaxis", "yaxis", "xaxis2", "yaxis2"].forEach(function (k) { if (out[k] || k === "xaxis" || k === "yaxis") out[k] = merge(axis, out[k] || {}); });
    return out;
  }
  function spec(el) { return JSON.parse(document.getElementById(el.getAttribute("data-spec")).textContent); }
  function drawChart(el) {
    var s = spec(el);
    Plotly.newPlot(el, s.data, layout(s.layout), config);
  }
  function drawMap(el) {
    if (!window.L) { el.textContent = "Karte nicht verfügbar."; return; }
    var s = spec(el);
    var map = L.map(el, { scrollWheelZoom: false });
    if (s.tiles && s.tiles.url) L.tileLayer(s.tiles.url, { attribution: s.tiles.attribution || "", maxZoom: 18 }).addTo(map);
    var group = L.featureGroup().addTo(map);
    var style = { color: "#257de0", weight: 2, fillColor: "#257de0", fillOpacity: 0.12 };
    (s.points || []).forEach(function (p) {
      var m = L.circleMarker([p.lat, p.lon], { radius: 4, color: "#ffffff", weight: 1, fillColor: "#257de0", fillOpacity: 0.9 });
      if (p.label) m.bindTooltip(p.label);
      m.addTo(group);
    });
    (s.rects || []).forEach(function (r) {
      var b = [[r.s, r.w], [r.n, r.e]];
      var shape = (r.s === r.n && r.w === r.e) ? L.circleMarker([r.s, r.w], { radius: 6, color: "#ffffff", weight: 1, fillColor: "#257de0", fillOpacity: 0.9 }) : L.rectangle(b, style);
      if (r.label) shape.bindTooltip(r.label);
      if (r.href) shape.on("click", function () { window.location.href = r.href; });
      shape.addTo(group);
    });
    if (s.geojson) L.geoJSON(s.geojson, { style: style, pointToLayer: function (f, ll) {
      return L.circleMarker(ll, { radius: 4, color: "#ffffff", weight: 1, fillColor: "#257de0", fillOpacity: 0.9 }); } }).addTo(group);
    var b = group.getBounds();
    if (b.isValid()) map.fitBounds(b.pad(0.15), { maxZoom: 14 }); else map.setView([51.08, 10.43], 11);
  }
  function renderVisible() {
    document.querySelectorAll("[data-spec]").forEach(function (el) {
      if (el.getAttribute("data-done") || el.offsetParent === null) return;
      el.setAttribute("data-done", "1");
      try { if (el.classList.contains("map")) drawMap(el); else drawChart(el); }
      catch (e) { el.textContent = "Grafik konnte nicht gezeichnet werden: " + e.message; }
    });
  }
  function tabs() {
    document.querySelectorAll("[role=tablist]").forEach(function (list) {
      var buttons = list.querySelectorAll("[role=tab]");
      buttons.forEach(function (b) {
        b.addEventListener("click", function () {
          buttons.forEach(function (o) {
            var on = o === b;
            o.setAttribute("aria-selected", on ? "true" : "false");
            document.getElementById(o.getAttribute("aria-controls")).hidden = !on;
          });
          renderVisible();
        });
      });
    });
  }
  function filter() {
    var q = document.getElementById("suche"), t = document.getElementById("thema");
    if (!q) return;
    function apply() {
      var s = q.value.toLowerCase(), th = t ? t.value : "", n = 0;
      document.querySelectorAll("#katalog tbody tr").forEach(function (tr) {
        var ok = tr.textContent.toLowerCase().indexOf(s) >= 0 && (!th || tr.getAttribute("data-thema") === th);
        tr.hidden = !ok; if (ok) n++;
      });
      var c = document.getElementById("treffer"); if (c) c.textContent = n;
    }
    q.addEventListener("input", apply); if (t) t.addEventListener("change", apply); apply();
  }
  document.addEventListener("DOMContentLoaded", function () { tabs(); filter(); renderVisible(); });
  document.addEventListener("toggle", renderVisible, true);
})();
