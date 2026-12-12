#' Write an interactive profile page for a dataset
#'
#' One HTML page per dataset that makes the data quick to understand:
#' key facts and a quality light, a table of all variables with summary
#' statistics, what was changed (from the processing log), events such as
#' calibrations, breaks and expert decisions, the version history, a map
#' and interactive charts. The charts depend on the kind of data:
#' \describe{
#'   \item{time series}{course with zoom (raw and corrected), data
#'     availability per year and month, seasonal cycle, annual values with
#'     linear trend, origin of the values per year}
#'   \item{tables (inventory, field data)}{distributions, categories,
#'     scatter plot and group comparison as set in the schema
#'     (`steckbrief: {streudiagramm: [x, y], gruppe: column}`), map}
#'   \item{vector data (`sf`)}{map of the geometries and attribute statistics}
#'   \item{raster data (`SpatRaster`)}{footprint, histogram, preview}
#' }
#' The page needs no server. Charts (plotly.js) and maps (Leaflet) are
#' copied once into `lib/` next to the page. The map background is loaded
#' from the internet (OpenStreetMap by default; set
#' `options(envharmon.tiles = list(url = ..., attribution = ...))` for
#' another tile service, `url = ""` for none). Only aggregated values are
#' written into the page, never the full data.
#'
#' @param data harmonised data frame, `sf` object or `SpatRaster`
#' @param file path of the HTML file
#' @param schema schema list or name (optional)
#' @param entry catalogue entry (optional; title, period, licence ...)
#' @param log processing log
#' @param report validation report
#' @param events data frame with `variable`, `time`, `label`
#' @param versions version history (data frame with `version`, `date`, `changes`)
#' @param links named character vector of relative links (data, metadata ...)
#' @return path, invisibly
#' @export
write_profile <- function(data, file, schema = NULL, entry = NULL, log = NULL, report = NULL, events = NULL,
                          versions = NULL, links = character()) {
  if (!is.null(schema) && !is.list(schema)) schema <- read_schema(schema)
  dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  copy_lib(file.path(dirname(file), "lib"))
  pb <- page_builder()
  kind <- if (inherits(data, "SpatRaster")) "raster" else if (inherits(data, "sf")) "vector" else {
    tc <- names(data)[vapply(data, inherits, logical(1), "POSIXct")]
    if (length(tc) && length(grep("_flag$", names(data)))) "timeseries" else "table"
  }
  title <- if (!is.null(entry$title) && nzchar(entry$title)) entry$title else if (!is.null(schema$title)) schema$title else basename(file)
  body <- switch(kind,
    timeseries = profile_timeseries(pb, data, schema, entry, log, events),
    table = profile_table(pb, data, schema, report),
    vector = profile_vector(pb, data, schema, report),
    raster = profile_raster(pb, data))
  names(links) <- sub("^Pruefbericht$", "Pr\u00fcfbericht", names(links))
  head <- profile_head(title, entry, kind, data, report, links)
  tail <- c(changes_section(log), events_section(events), versions_section(versions), flags_note(kind))
  writeLines(enc2utf8(page_html(title, c(head, body, tail), pb, "lib")), file, useBytes = TRUE)
  invisible(file)
}

# ---- page infrastructure -------------------------------------------------

page_builder <- function() {
  e <- new.env()
  e$n <- 0L
  e$scripts <- character()
  e$add <- function(spec, class = "chart", height = 320) {
    e$n <- e$n + 1L
    id <- paste0("s", e$n)
    e$scripts <- c(e$scripts, sprintf("<script type=\"application/json\" id=\"%s\">%s</script>", id,
                                      gsub("</", "<\\/", as_json(spec), fixed = TRUE)))
    sprintf("<div class=\"%s\" data-spec=\"%s\" style=\"height:%dpx\"></div>", class, id, height)
  }
  e
}

as_json <- function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE, na = "null", null = "null", digits = NA))

copy_lib <- function(dest) {
  src <- system.file("lib", package = "envharmon")
  files <- list.files(src, recursive = TRUE)
  for (f in files) {
    to <- file.path(dest, f)
    if (!file.exists(to) || file.info(to)$size != file.info(file.path(src, f))$size) {
      dir.create(dirname(to), recursive = TRUE, showWarnings = FALSE)
      file.copy(file.path(src, f), to, overwrite = TRUE)
    }
  }
}

h <- function(x) {
  x <- gsub("&", "&amp;", as.character(x), fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE); x <- gsub(">", "&gt;", x, fixed = TRUE)
  gsub("\"", "&quot;", x, fixed = TRUE)
}

fmt <- function(x, digits = 3) {
  out <- rep("\u2013", length(x))
  ok <- is.finite(x)
  out[ok] <- formatC(signif(x[ok], digits), format = "fg", digits = digits, big.mark = ".", decimal.mark = ",")
  trimws(out)
}
pct <- function(x) ifelse(is.finite(x), paste0(formatC(x, format = "f", digits = 1, decimal.mark = ","), " %"), "\u2013")

unit_label <- function(u) {
  map <- c(degC = "\u00b0C", degF = "\u00b0F", "W/m2" = "W/m\u00b2", "kW/m2" = "kW/m\u00b2", pct = "%", fraction = "Anteil")
  ifelse(u %in% names(map), map[u], u)
}

rename <- function(df, map) {
  i <- match(names(map), names(df))
  names(df)[i[!is.na(i)]] <- unname(map)[!is.na(i)]
  df
}

html_table <- function(df, num = character(), class = "") {
  head <- paste0("<th", ifelse(names(df) %in% num, " class=\"num\"", ""), ">", h(names(df)), "</th>", collapse = "")
  rows <- vapply(seq_len(nrow(df)), function(i) paste0("<tr>", paste0("<td", ifelse(names(df) %in% num, " class=\"num\"", ""), ">",
                                                                       vapply(df[i, ], function(v) as.character(v), ""), "</td>", collapse = ""), "</tr>"), "")
  sprintf("<div class=\"tablewrap\"><table class=\"%s\"><thead><tr>%s</tr></thead><tbody>%s</tbody></table></div>", class, head, paste(rows, collapse = ""))
}

page_css <- function() {
  ":root{color-scheme:light;--ink:#191919;--ink2:#5f6368;--line:#e3e3e3;--panel:#f6f6f4;--accent:#257de0;--good:#1e7b34;--warn:#8a5a00;--bad:#b3261e}
*{box-sizing:border-box}
body{margin:0;background:#fff;color:var(--ink);font:15px/1.5 system-ui,-apple-system,'Segoe UI',Roboto,Arial,sans-serif}
main{max-width:1100px;margin:0 auto;padding:24px 16px 56px}
a{color:#1b64be}
h1{font-size:24px;line-height:1.25;margin:0 0 4px}
h2{font-size:18px;margin:36px 0 10px;padding-bottom:6px;border-bottom:1px solid var(--line)}
h3{font-size:15px;margin:22px 0 2px}
.sub{color:var(--ink2);margin:0 0 16px}
.note{color:var(--ink2);font-size:13px;margin:4px 0 8px}
.facts{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,230px),1fr));gap:10px 28px;margin:16px 0;padding:14px 16px;background:var(--panel);border-radius:6px}
.facts dt{color:var(--ink2);font-size:13px}.facts dd{margin:0;overflow-wrap:anywhere}
.ampel{display:inline-flex;gap:8px;align-items:center;font-weight:600;padding:3px 10px;border:1px solid currentColor;border-radius:4px}
.ampel.good{color:var(--good)}.ampel.warn{color:var(--warn)}.ampel.bad{color:var(--bad)}
.tablewrap{overflow-x:auto}
table{border-collapse:collapse;width:100%;font-size:14px}
th,td{text-align:left;padding:6px 8px;border-bottom:1px solid var(--line);vertical-align:top}
th{font-weight:600;color:var(--ink2);font-size:13px;white-space:nowrap}
.num{text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap}
.bar{height:10px;background:var(--accent);border-radius:0 2px 2px 0;min-width:1px}
.links a{margin-right:16px;white-space:nowrap}
[role=tablist]{display:flex;flex-wrap:wrap;gap:2px;border-bottom:1px solid var(--line);margin:8px 0 4px}
[role=tab]{border:0;background:none;padding:8px 12px;font:inherit;color:var(--ink2);border-bottom:2px solid transparent;cursor:pointer}
[role=tab][aria-selected=true]{color:var(--ink);border-bottom-color:var(--accent);font-weight:600}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,460px),1fr));gap:8px 24px}
.chart{width:100%}.map{width:100%;border:1px solid var(--line);border-radius:4px}
.preview{max-width:100%;border:1px solid var(--line)}
.filters{display:flex;flex-wrap:wrap;gap:12px;align-items:center;margin:8px 0}
.filters input,.filters select{font:inherit;padding:6px 8px;border:1px solid #c8c8c8;border-radius:4px;min-width:min(100%,260px)}
footer{margin-top:40px;color:var(--ink2);font-size:13px}"
}

page_html <- function(title, body, pb, lib) {
  paste0("<!doctype html>\n<html lang=\"de\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">",
         "<title>", h(title), "</title><link rel=\"stylesheet\" href=\"", lib, "/leaflet/leaflet.css\"><style>", page_css(), "</style></head><body><main>\n",
         paste(body, collapse = "\n"),
         "\n<footer>Erstellt ", format(Sys.time(), "%d.%m.%Y %H:%M", tz = "Europe/Berlin"), " mit ", h(software_version()),
         ". Diagramme: plotly.js (MIT), Karten: Leaflet (BSD), Kartengrund siehe Karte.</footer></main>\n",
         paste(pb$scripts, collapse = "\n"),
         "\n<script charset=\"utf-8\" src=\"", lib, "/plotly-cartesian.min.js\"></script><script charset=\"utf-8\" src=\"", lib,
         "/leaflet/leaflet.js\"></script><script charset=\"utf-8\" src=\"", lib, "/envharmon.js\"></script>\n</body></html>\n")
}

tiles <- function() {
  t <- getOption("envharmon.tiles")
  if (is.null(t)) t <- list(url = "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                            attribution = "&copy; OpenStreetMap-Mitwirkende")
  t
}

ampel <- function(level, text) {
  icon <- c(good = "\u2713", warn = "!", bad = "\u2715")[[level]]
  sprintf("<span class=\"ampel %s\"><span aria-hidden=\"true\">%s</span>%s</span>", level, icon, h(text))
}

# ---- common sections -----------------------------------------------------

profile_head <- function(title, entry, kind, data, report, links) {
  kinds <- c(timeseries = "Zeitreihe", table = "Tabelle", vector = "Vektordaten", raster = "Rasterdaten")
  q <- quality_level(kind, data, report)
  g <- function(k) if (is.null(entry[[k]]) || is.na(entry[[k]]) || !nzchar(entry[[k]])) NULL else entry[[k]]
  period <- if (!is.null(g("time_start"))) paste(format(as.POSIXct(entry$time_start, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), "%d.%m.%Y"), "bis",
                                                  format(as.POSIXct(entry$time_end, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), "%d.%m.%Y")) else NULL
  facts <- list(Inhalt = g("description"), Verantwortlich = g("creator"), Zeitraum = period, Station = g("station"),
                Variablen = g("variables"), Bezugssystem = g("crs"), Lizenz = g("license"), Rohdaten = g("source"),
                Kennung = g("id"), Version = g("version"))
  facts <- facts[!vapply(facts, is.null, logical(1))]
  dl <- paste0("<div><dt>", names(facts), "</dt><dd>", vapply(facts, h, ""), "</dd></div>", collapse = "")
  links <- links[nzchar(links)]
  lk <- if (length(links)) paste0("<p class=\"links\">", paste0("<a href=\"", h(links), "\">", h(names(links)), "</a>", collapse = " "), "</p>") else ""
  c(sprintf("<h1>%s</h1><p class=\"sub\">%s \u00b7 %s</p>", h(title), kinds[[kind]], ampel(q$level, q$text)),
    sprintf("<dl class=\"facts\">%s</dl>", dl), lk)
}

quality_level <- function(kind, data, report) {
  if (kind == "timeseries") {
    f <- unlist(data[grep("_flag$", names(data))])
    v <- 100 * mean(f %in% c(0L, 1L, 3L)); fl <- 100 * mean(f %in% c(4L, 5L))
    lvl <- if (v >= 95) "good" else if (v >= 80) "warn" else "bad"
    return(list(level = lvl, text = sprintf("%s Messwerte, %s gef\u00fcllt", pct(v), pct(fl))))
  }
  if (is.null(report)) return(list(level = "warn", text = "nicht gepr\u00fcft"))
  ne <- sum(report$severity == "error"); nw <- sum(report$severity == "warning")
  if (ne) list(level = "bad", text = sprintf("%d Fehler, %d Warnungen", ne, nw))
  else if (nw) list(level = "warn", text = sprintf("keine Fehler, %d Warnungen", nw))
  else list(level = "good", text = "gepr\u00fcft, ohne Befund")
}

changes_section <- function(log) {
  if (is.null(log) || !nrow(log)) return(character())
  l <- log[log$n > 0 | log$step %in% c("decision", "homogenisation", "validate"), , drop = FALSE]
  if (!nrow(l)) return(c("<h2>Was wurde ge\u00e4ndert</h2>", "<p>Keine \u00c4nderungen.</p>"))
  mx <- max(c(l$n[l$step != "validate"], 1))
  desc <- if (is.null(l$description)) method_text(l$method) else ifelse(is.na(l$description) | !nzchar(l$description), method_text(l$method), l$description)
  actor <- if (is.null(l$actor)) rep("automatisch", nrow(l)) else ifelse(is.na(l$actor), "automatisch", l$actor)
  tab <- data.frame(Variable = h(l$variable), Schritt = h(desc), Werte = fmt(l$n, 7),
                    ` ` = ifelse(l$step == "validate" | l$n == 0, "", sprintf("<div class=\"bar\" style=\"width:%.0fpx\"></div>", 1 + 99 * pmin(l$n, mx) / mx)),
                    Wer = h(actor), Einstellungen = h(l$details), check.names = FALSE)
  names(tab)[6] <- "Einstellungen / Begr\u00fcndung"
  c("<h2>Was wurde ge\u00e4ndert</h2>",
    "<p class=\"note\">Alle Schritte in Reihenfolge. Rohwerte bleiben erhalten; jeder ge\u00e4nderte Wert ist in der Datei gekennzeichnet.</p>",
    html_table(tab, num = "Werte"))
}

events_section <- function(events) {
  if (is.null(events) || !nrow(events)) return(character())
  e <- events[order(events$time), , drop = FALSE]
  c("<h2>Stationsgeschichte und Ereignisse</h2>",
    html_table(data.frame(Zeitpunkt = format(e$time, "%d.%m.%Y %H:%M", tz = "UTC"), Variable = h(e$variable), Ereignis = h(e$label))))
}

versions_section <- function(versions) {
  if (is.null(versions) || !nrow(versions)) return(character())
  v <- versions[rev(seq_len(nrow(versions))), , drop = FALSE]
  c("<h2>Versionen</h2>",
    html_table(stats::setNames(data.frame(h(v$version), h(substr(v$date, 1, 10)), h(v$changes), h(v$software)),
                               c("Version", "Datum", "\u00c4nderungen", "Software"))))
}

flags_note <- function(kind) {
  if (kind != "timeseries") return(character())
  c("<h2>Kennzeichen der Werte</h2>",
    html_table(data.frame(Flag = c(0, 1, 2, 3, 4, 5, 9),
                          Bedeutung = c("gepr\u00fcft, unver\u00e4ndert", "verd\u00e4chtig (Wert bleibt, bitte pr\u00fcfen)", "fehlerhaft, entfernt",
                                        "korrigiert (Drift, Bruch, Entscheidung)", "gef\u00fcllt durch Interpolation", "gef\u00fcllt durch Modell oder Nachbarstation",
                                        "fehlt"))))
}

# ---- time series ---------------------------------------------------------

flag_groups <- function(f, v) {
  g <- ifelse(f == 0L, "unver\u00e4ndert", ifelse(f == 3L, "korrigiert", ifelse(f %in% c(4L, 5L), "gef\u00fcllt",
         ifelse(f == 1L, "verd\u00e4chtig", "fehlt oder entfernt"))))
  g[is.na(v) & !(f %in% c(2L, 9L))] <- "fehlt oder entfernt"
  factor(g, levels = c("unver\u00e4ndert", "korrigiert", "gef\u00fcllt", "verd\u00e4chtig", "fehlt oder entfernt"))
}
group_cols <- c("#257de0", "#00b894", "#f2a600", "#6a4ce2", "#c4c4c4")

agg <- function(x, by, fun, min_share = 0.5) {
  n <- tapply(!is.na(x), by, length); k <- tapply(!is.na(x), by, sum)
  v <- tapply(x, by, function(z) if (all(is.na(z))) NA_real_ else fun(z[!is.na(z)]))
  v[k / n < min_share] <- NA
  v
}

profile_timeseries <- function(pb, d, schema, entry, log, events) {
  tcol <- names(d)[vapply(d, inherits, logical(1), "POSIXct")][1]
  t <- d[[tcol]]
  vars <- sub("_flag$", "", grep("_flag$", names(d), value = TRUE))
  colset <- function(v) if (is.null(schema$columns[[v]])) list() else schema$columns[[v]]
  unit <- function(v) { u <- colset(v)$unit; if (is.null(u)) "" else unit_label(u) }
  # variable table
  rows <- lapply(vars, function(v) {
    x <- d[[v]]; f <- d[[paste0(v, "_flag")]]; g <- table(flag_groups(f, x)) / length(f) * 100
    data.frame(Variable = h(v), Einheit = h(unit(v)), Werte = fmt(sum(!is.na(x)), 9),
               unveraendert = pct(g[["unver\u00e4ndert"]]), korrigiert = pct(g[["korrigiert"]]), gefuellt = pct(g[["gef\u00fcllt"]]),
               verdaechtig = pct(g[["verd\u00e4chtig"]]), fehlt = pct(g[["fehlt oder entfernt"]]),
               Min = fmt(min(x, na.rm = TRUE)), Median = fmt(stats::median(x, na.rm = TRUE)), Mittel = fmt(mean(x, na.rm = TRUE)),
               Max = fmt(max(x, na.rm = TRUE)), check.names = FALSE)
  })
  out <- c("<h2>Variablen</h2>", "<p class=\"note\">Anteile bezogen auf alle Zeitpunkte des Rasters; Statistik der korrigierten Werte.</p>",
           html_table(rename(do.call(rbind, rows), c(unveraendert = "unver\u00e4ndert", gefuellt = "gef\u00fcllt", verdaechtig = "verd\u00e4chtig")), num = c("Werte", "unver\u00e4ndert", "korrigiert", "gef\u00fcllt", "verd\u00e4chtig", "fehlt", "Min", "Median", "Mittel", "Max")))
  # tabs per variable
  ids <- paste0("tab-", seq_along(vars))
  tabs <- paste0("<button role=\"tab\" aria-controls=\"", ids, "\" aria-selected=\"", ifelse(seq_along(vars) == 1, "true", "false"), "\">", h(vars), "</button>", collapse = "")
  day <- format(t, "%Y-%m-%d", tz = "UTC"); mon <- format(t, "%Y-%m", tz = "UTC")
  yr <- as.integer(format(t, "%Y", tz = "UTC")); mo <- as.integer(format(t, "%m", tz = "UTC"))
  panels <- vapply(seq_along(vars), function(i) {
    v <- vars[i]; x <- d[[v]]; raw <- d[[paste0(v, "_raw")]]; f <- d[[paste0(v, "_flag")]]
    is_sum <- identical(colset(v)$aggregate, "sum")
    lab <- if (nzchar(unit(v))) sprintf("%s (%s)", v, unit(v)) else v
    ev <- if (is.null(events)) NULL else events[events$variable %in% c(v, "*"), , drop = FALSE]
    # 1 course
    if (!is_sum) {
      dm <- agg(x, day, mean); dr <- agg(raw, day, mean); dmin <- agg(x, day, min); dmax <- agg(x, day, max)
      dd <- names(dm)
      traces <- list(
        list(x = dd, y = signif(unname(dmax), 5), type = "scatter", mode = "lines", line = list(width = 0), hoverinfo = "skip", showlegend = FALSE),
        list(x = dd, y = signif(unname(dmin), 5), type = "scatter", mode = "lines", line = list(width = 0), fill = "tonexty",
             fillcolor = "rgba(37,125,224,0.15)", name = "Tagesminimum bis -maximum", hoverinfo = "skip"),
        list(x = dd, y = signif(unname(dr), 5), type = "scatter", mode = "lines", line = list(color = "#9a9a9a", width = 1.5), name = "Rohdaten (Tagesmittel)",
             hovertemplate = "%{x|%d.%m.%Y}: %{y}<extra>Rohdaten</extra>"),
        list(x = dd, y = signif(unname(dm), 5), type = "scatter", mode = "lines", line = list(color = "#257de0", width = 2), name = "korrigiert (Tagesmittel)",
             hovertemplate = "%{x|%d.%m.%Y}: %{y}<extra>korrigiert</extra>"))
      ytop <- max(dmax, na.rm = TRUE)
    } else {
      ms <- agg(x, mon, sum, 0.8); mr <- agg(raw, mon, sum, 0.8)
      dd <- paste0(names(ms), "-15")
      traces <- list(
        list(x = dd, y = signif(unname(ms), 5), type = "bar", marker = list(color = "#257de0", line = list(color = "#ffffff", width = 1)),
             name = "korrigiert (Monatssumme)", hovertemplate = "%{x|%m.%Y}: %{y}<extra>korrigiert</extra>"),
        list(x = dd, y = signif(unname(mr), 5), type = "scatter", mode = "markers", marker = list(color = "#9a9a9a", size = 5),
             name = "Rohdaten (Monatssumme)", hovertemplate = "%{x|%m.%Y}: %{y}<extra>Rohdaten</extra>"))
      ytop <- max(ms, na.rm = TRUE)
    }
    if (!is.null(ev) && nrow(ev)) traces[[length(traces) + 1]] <- list(
      x = format(ev$time, "%Y-%m-%d", tz = "UTC"), y = rep(signif(ytop, 5), nrow(ev)), type = "scatter", mode = "markers",
      marker = list(symbol = "triangle-down", size = 11, color = "#191919"), name = "Ereignis", text = ev$label,
      hovertemplate = "%{x|%d.%m.%Y}: %{text}<extra></extra>")
    c1 <- pb$add(list(data = traces, layout = list(
      xaxis = list(type = "date", rangeslider = list(visible = TRUE, thickness = 0.08), hoverformat = "%d.%m.%Y",
                   rangeselector = list(buttons = list(list(count = 1, label = "1 Jahr", step = "year", stepmode = "backward"),
                                                       list(count = 5, label = "5 Jahre", step = "year", stepmode = "backward"),
                                                       list(label = "alles", step = "all")), y = 1.02, yanchor = "bottom", x = 1, xanchor = "right")),
      yaxis = list(title = lab))), height = 440)
    # 2 availability
    meas <- f %in% c(0L, 1L, 3L)
    av <- tapply(meas, list(yr, mo), mean) * 100
    years <- as.integer(rownames(av))
    full <- matrix(NA_real_, length(years), 12, dimnames = list(years, 1:12)); full[, colnames(av)] <- av
    c2 <- pb$add(list(data = list(list(type = "heatmap", x = c("Jan", "Feb", "M\u00e4r", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"),
                                       y = as.character(years), z = round(unname(full), 1), zmin = 0, zmax = 100, xgap = 2, ygap = 2,
                                       colorscale = list(list(0, "#f1f6fd"), list(0.5, "#6aabf1"), list(1, "#0e3d7e")),
                                       colorbar = list(title = list(text = "%"), thickness = 10),
                                       hovertemplate = "%{x} %{y}: %{z} % gemessen<extra></extra>")),
                      layout = list(yaxis = list(type = "category", autorange = "reversed", dtick = if (length(years) > 15) 2 else 1), margin = list(l = 48))),
                 height = max(240, 18 * length(years) + 80))
    # monthly values
    mv <- if (is_sum) agg(x, mon, sum, 0.8) else agg(x, mon, mean, 0.8)
    mm <- as.integer(substr(names(mv), 6, 7))
    clim <- vapply(1:12, function(k) { z <- mv[mm == k]; z <- z[!is.na(z)]; if (length(z)) stats::quantile(z, c(0.1, 0.5, 0.9), names = FALSE) else rep(NA_real_, 3) }, numeric(3))
    mlab <- c("Jan", "Feb", "M\u00e4r", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez")
    c3 <- pb$add(list(data = list(
      list(x = mlab, y = signif(clim[3, ], 5), type = "scatter", mode = "lines", line = list(width = 0), hoverinfo = "skip", showlegend = FALSE),
      list(x = mlab, y = signif(clim[1, ], 5), type = "scatter", mode = "lines", line = list(width = 0), fill = "tonexty",
           fillcolor = "rgba(37,125,224,0.15)", name = "10\u201390 % der Jahre", hoverinfo = "skip"),
      list(x = mlab, y = signif(clim[2, ], 5), type = "scatter", mode = "lines+markers", line = list(color = "#257de0", width = 2),
           marker = list(size = 8, color = "#257de0", line = list(color = "#ffffff", width = 2)), name = "Median",
           hovertemplate = "%{x}: %{y}<extra>Median</extra>")),
      layout = list(yaxis = list(title = if (is_sum) paste(lab, "je Monat") else lab), xaxis = list(type = "category"))))
    # annual values and trend
    ycov <- tapply(!is.na(x), yr, mean)
    yv <- if (is_sum) tapply(x, yr, sum, na.rm = TRUE) else tapply(x, yr, mean, na.rm = TRUE)
    okv <- ycov >= 0.8 & is.finite(yv)
    yy <- as.integer(names(yv))
    tr <- list(list(x = yy[okv], y = signif(unname(yv[okv]), 5), type = "scatter", mode = "lines+markers", name = if (is_sum) "Jahressumme" else "Jahresmittel",
                    line = list(color = "#257de0", width = 2), marker = list(size = 8, color = "#257de0", line = list(color = "#ffffff", width = 2)),
                    hovertemplate = "%{x}: %{y}<extra></extra>"))
    trend_txt <- "zu wenige vollst\u00e4ndige Jahre f\u00fcr einen Trend"
    if (sum(okv) >= 5) {
      fit <- stats::lm(yv[okv] ~ yy[okv])
      sl <- stats::coef(fit)[[2]]; p <- summary(fit)$coefficients[2, 4]
      tr[[2]] <- list(x = range(yy[okv]), y = signif(stats::coef(fit)[[1]] + sl * range(yy[okv]), 5), type = "scatter", mode = "lines",
                      line = list(color = "#191919", width = 1.5, dash = "dash"), name = "linearer Trend", hoverinfo = "skip")
      tu <- if (unit(v) %in% c("\u00b0C", "\u00b0F")) "K" else unit(v)
      trend_txt <- sprintf("Trend %s%s %s je Jahrzehnt (linear, %d Jahre, p = %s)", if (sl > 0) "+" else "", fmt(10 * sl, 2), tu, sum(okv), fmt(p, 2))
    }
    nskip <- sum(!okv & is.finite(yv))
    c4 <- pb$add(list(data = tr, layout = list(xaxis = list(dtick = if (length(yy) > 15) 2 else 1), yaxis = list(title = lab))))
    # origin of values per year
    fg <- flag_groups(f, x)
    share <- prop.table(table(yr, fg), 1) * 100
    c5 <- pb$add(list(data = lapply(seq_along(levels(fg)), function(k) list(
      x = as.integer(rownames(share)), y = round(unname(share[, k]), 1), type = "bar", name = levels(fg)[k],
      marker = list(color = group_cols[k], line = list(color = "#ffffff", width = 1)),
      hovertemplate = paste0("%{x}: %{y} % ", levels(fg)[k], "<extra></extra>"))),
      layout = list(barmode = "stack", yaxis = list(title = "Anteil (%)", range = c(0, 100)), xaxis = list(dtick = if (nrow(share) > 15) 2 else 1))))
    sprintf("<div role=\"tabpanel\" id=\"%s\"%s>
<h3>Verlauf</h3><p class=\"note\">%s. Bereich mit der Maus oder dem Schieber unten w\u00e4hlen; Legende anklicken blendet Linien aus. Dreiecke: Ereignisse.</p>%s
<div class=\"grid\"><div><h3>Datenverf\u00fcgbarkeit</h3><p class=\"note\">Anteil gemessener Werte je Monat (ohne gef\u00fcllte und entfernte Werte).</p>%s</div>
<div><h3>Jahresgang</h3><p class=\"note\">%s je Monat \u00fcber alle Jahre (nur Monate mit mindestens 80 %% Daten).</p>%s</div>
<div><h3>Jahreswerte</h3><p class=\"note\">%s.%s</p>%s</div>
<div><h3>Herkunft der Werte je Jahr</h3><p class=\"note\">Unver\u00e4ndert, korrigiert, gef\u00fcllt, verd\u00e4chtig oder fehlend; Zahlen in der Tabelle oben.</p>%s</div></div></div>",
            ids[i], if (i == 1) "" else " hidden",
            if (is_sum) "Monatssummen" else "Tagesmittel mit Spanne von Minimum bis Maximum",
            c1, c2, if (is_sum) "Summe" else "Mittelwert", c3, trend_txt,
            if (nskip) sprintf(" %d Jahr(e) mit weniger als 80 %% Daten ausgelassen.", nskip) else "", c4, c5)
  }, "")
  c(out, "<h2>Grafiken</h2>", sprintf("<div role=\"tablist\">%s</div>", tabs), panels)
}

# ---- tables ----------------------------------------------------------------

profile_table <- function(pb, d, schema, report) {
  d <- as.data.frame(d)
  steck <- schema$steckbrief
  co <- schema$coordinates
  special <- unique(c(unlist(schema$key), co$x, co$y, "x_25832", "y_25832", "coord_note"))
  nd <- vapply(d, function(z) length(unique(z[!is.na(z)])), integer(1))
  num <- names(d)[vapply(d, is.numeric, logical(1))]
  cat <- names(d)[vapply(d, function(z) is.character(z) || is.factor(z) || is.logical(z), logical(1))]
  # few distinct numbers (years, classes) are shown as categories; keys and coordinates get no chart
  hist_cols <- setdiff(num[nd[num] > 12], special)
  bar_cols <- setdiff(c(cat, num[nd[num] <= 12]), special)
  bar_cols <- bar_cols[nd[bar_cols] >= 2 & nd[bar_cols] <= 30]
  unit <- function(v) { u <- schema$columns[[v]]$unit; if (is.null(u)) "" else unit_label(u) }
  rows <- lapply(names(d), function(v) {
    z <- d[[v]]
    if (is.numeric(z)) data.frame(Spalte = h(v), Typ = "Zahl", Einheit = h(unit(v)), Werte = fmt(sum(!is.na(z)), 9), fehlend = pct(100 * mean(is.na(z))),
                                  `Min / Median / Max` = paste(fmt(min(z, na.rm = TRUE)), fmt(stats::median(z, na.rm = TRUE)), fmt(max(z, na.rm = TRUE)), sep = " / "),
                                  check.names = FALSE)
    else if (inherits(z, "POSIXct") || inherits(z, "Date")) data.frame(Spalte = h(v), Typ = "Datum", Einheit = "", Werte = fmt(sum(!is.na(z)), 9),
                                  fehlend = pct(100 * mean(is.na(z))),
                                  `Min / Median / Max` = paste(format(min(z, na.rm = TRUE), "%d.%m.%Y"), "bis", format(max(z, na.rm = TRUE), "%d.%m.%Y")), check.names = FALSE)
    else {
      z[!is.na(z) & !nzchar(trimws(z))] <- "(leer)"
      tb <- sort(table(z), decreasing = TRUE)
      data.frame(Spalte = h(v), Typ = "Text", Einheit = "", Werte = fmt(sum(!is.na(z)), 9), fehlend = pct(100 * mean(is.na(z))),
                 `Min / Median / Max` = h(sprintf("%d verschiedene; h\u00e4ufigste: %s", length(tb), paste(utils::head(names(tb), 3), collapse = ", "))), check.names = FALSE)
    }
  })
  out <- c("<h2>Spalten</h2>", html_table(do.call(rbind, rows), num = c("Werte", "fehlend")))
  if (!is.null(report) && nrow(report)) {
    r <- as.data.frame(report)
    key <- paste(r$column, r$check, r$severity, sep = "\r")
    first <- !duplicated(key)
    chk <- c(code = "Codeliste", column = "Spalten", missing = "Pflichtwert fehlt", pattern = "Format", range = "Wertebereich",
             rule = "Regel", time = "Zeit", type = "Zahl/Datum lesbar", unit = "Einheit umgerechnet", key = "Schl\u00fcssel doppelt",
             coordinates = "Koordinaten")
    lab <- ifelse(r$check[first] %in% names(chk), chk[r$check[first]], r$check[first])
    tb <- data.frame(Spalte = h(r$column[first]), Pruefung = h(lab),
                     Art = unname(c(error = "Fehler", warning = "Warnung", info = "Hinweis")[r$severity[first]]),
                     Anzahl = as.integer(table(key)[key[first]]), stringsAsFactors = FALSE)
    out <- c(out, "<h2>Pr\u00fcfmeldungen</h2>", html_table(rename(tb[order(tb$Art, -tb$Anzahl), ], c(Pruefung = "Pr\u00fcfung")), num = "Anzahl"))
  }
  charts <- character()
  for (v in hist_cols) {
    z <- d[[v]]; z <- z[is.finite(z)]
    if (length(z) < 3) next
    br <- pretty(range(z), n = min(40, max(8, ceiling(sqrt(length(z))))))
    hc <- graphics::hist(z, breaks = br, plot = FALSE)
    lab <- if (nzchar(unit(v))) sprintf("%s (%s)", v, unit(v)) else v
    charts <- c(charts, sprintf("<div><h3>%s</h3>%s</div>", h(lab), pb$add(list(data = list(list(
      type = "bar", x = hc$mids, y = hc$counts, width = diff(hc$breaks), marker = list(color = "#257de0", line = list(color = "#ffffff", width = 1)),
      customdata = cbind(hc$breaks[-length(hc$breaks)], hc$breaks[-1]),
      hovertemplate = "%{customdata[0]} bis %{customdata[1]}: %{y}<extra></extra>")),
      layout = list(xaxis = list(title = lab), yaxis = list(title = "Anzahl"))), height = 280)))
  }
  for (v in bar_cols) {
    tb <- if (is.numeric(d[[v]])) table(d[[v]]) else sort(table(d[[v]]), decreasing = TRUE)
    top <- utils::head(tb, 15); if (length(tb) > 15) top <- c(top, stats::setNames(sum(tb[-(1:15)]), "\u00fcbrige"))
    charts <- c(charts, sprintf("<div><h3>%s</h3>%s</div>", h(v), pb$add(list(data = list(list(
      type = "bar", orientation = "h", y = rev(names(top)), x = rev(as.integer(top)), marker = list(color = "#257de0"),
      hovertemplate = "%{y}: %{x}<extra></extra>")),
      layout = list(xaxis = list(title = "Anzahl"), yaxis = list(type = "category"), margin = list(l = 140))), height = 60 + 22 * length(top))))
  }
  sc <- unlist(steck$streudiagramm)
  if (length(sc) == 2 && all(sc %in% num)) {
    i <- which(is.finite(d[[sc[1]]]) & is.finite(d[[sc[2]]]))
    if (length(i) > 5000) i <- sort(sample(i, 5000))
    charts <- c(charts, sprintf("<div><h3>%s gegen %s</h3>%s</div>", h(sc[2]), h(sc[1]), pb$add(list(data = list(list(
      type = "scatter", mode = "markers", x = signif(d[[sc[1]]][i], 5), y = signif(d[[sc[2]]][i], 5),
      marker = list(color = "rgba(37,125,224,0.45)", size = 6), hovertemplate = paste0(sc[1], " %{x}, ", sc[2], " %{y}<extra></extra>"))),
      layout = list(xaxis = list(title = sc[1]), yaxis = list(title = sc[2]))), height = 320)))
  }
  out <- c(out, "<h2>Verteilungen</h2>", "<p class=\"note\">Mit der Maus auf Balken zeigen f\u00fcr Werte; Bereich ziehen zum Vergr\u00f6\u00dfern, Doppelklick setzt zur\u00fcck.</p>",
           sprintf("<div class=\"grid\">%s</div>", paste(charts, collapse = "")))
  grp <- steck$gruppe
  if (!is.null(grp) && grp %in% names(d)) {
    g <- d[[grp]]
    tb <- table(g)
    mv <- setdiff(hist_cols, grp)
    med <- sapply(mv, function(v) tapply(d[[v]], g, stats::median, na.rm = TRUE))
    med <- as.data.frame(matrix(fmt(as.numeric(med)), nrow = length(tb), dimnames = list(NULL, mv)), check.names = FALSE)
    out <- c(out, sprintf("<h2>Vergleich nach %s</h2><p class=\"note\">Anzahl und Median je Gruppe.</p>", h(grp)),
             html_table(cbind(stats::setNames(data.frame(h(names(tb))), grp), Anzahl = fmt(as.integer(tb), 9), med), num = c("Anzahl", mv)))
  }
  if (!is.null(co) && all(c(co$x, co$y) %in% names(d)) && requireNamespace("sf", quietly = TRUE)) {
    x <- suppressWarnings(as.numeric(d[[co$x]])); y <- suppressWarnings(as.numeric(d[[co$y]]))
    k <- which(is.finite(x) & is.finite(y))
    key <- if (is.null(schema$key)) NULL else intersect(unlist(schema$key), names(d))
    lab <- if (length(key)) do.call(paste, c(d[k, key, drop = FALSE], sep = " / ")) else as.character(k)
    u <- !duplicated(cbind(x[k], y[k])); k <- k[u]; lab <- lab[u]
    if (length(k) > 5000) { s <- sort(sample(seq_along(k), 5000)); k <- k[s]; lab <- lab[s] }
    if (length(k)) {
      p <- sf::st_coordinates(sf::st_transform(sf::st_as_sf(data.frame(x = x[k], y = y[k]), coords = c("x", "y"),
                                                              crs = if (is.null(co$crs)) 25832 else co$crs), 4326))
      out <- c(out, "<h2>Lage</h2>", pb$add(list(tiles = tiles(), points = lapply(seq_along(k), function(i)
        list(lat = round(p[i, 2], 6), lon = round(p[i, 1], 6), label = lab[i]))), class = "map", height = 380))
    }
  }
  out
}

profile_vector <- function(pb, v, schema, report) {
  geom <- sf::st_geometry(v)
  info <- data.frame(Objekte = fmt(length(geom), 9), Geometrietyp = h(paste(unique(as.character(sf::st_geometry_type(geom))), collapse = ", ")),
                     ungueltig = fmt(sum(!sf::st_is_valid(geom), na.rm = TRUE), 9), leer = fmt(sum(sf::st_is_empty(geom)), 9),
                     Bezugssystem = h(if (is.na(sf::st_crs(v))) "unbekannt" else sf::st_crs(v)$input), check.names = FALSE)
  w <- sf::st_transform(v[, 0], 4326)
  ext <- sf::st_bbox(w)
  tol <- 0
  repeat {
    g <- if (tol > 0) sf::st_simplify(sf::st_geometry(w), dTolerance = tol) else sf::st_geometry(w)
    f <- tempfile(fileext = ".geojson")
    sf::st_write(sf::st_sf(geometry = g), f, quiet = TRUE, layer_options = "COORDINATE_PRECISION=6")
    gj <- paste(readLines(f, warn = FALSE), collapse = ""); unlink(f)
    if (nchar(gj) < 4e6 || tol > 1000) break
    tol <- if (tol == 0) 1 else tol * 4
  }
  map <- pb$add(list(tiles = tiles(), geojson = jsonlite::fromJSON(gj, simplifyVector = FALSE)), class = "map", height = 420)
  c("<h2>Geometrien</h2>", html_table(rename(info, c(ungueltig = "ung\u00fcltig")), num = c("Objekte", "ung\u00fcltig", "leer")),
    if (tol > 0) sprintf("<p class=\"note\">F\u00fcr die Karte vereinfacht (Toleranz %s m); die Daten selbst sind unver\u00e4ndert.</p>", fmt(tol)) else "",
    map, profile_table(pb, sf::st_drop_geometry(v), schema, report))
}

profile_raster <- function(pb, r) {
  e <- terra::ext(r)
  info <- data.frame(Ebenen = h(paste(names(r), collapse = ", ")), Zeilen = fmt(terra::nrow(r), 9), Spalten = fmt(terra::ncol(r), 9),
                     Aufloesung = h(paste(fmt(terra::res(r)), collapse = " \u00d7 ")),
                     Bezugssystem = h(paste0("EPSG:", terra::crs(r, describe = TRUE)$code)),
                     Ausdehnung = h(paste(fmt(as.vector(e), 8), collapse = ", ")), check.names = FALSE)
  set.seed(1)
  smp <- terra::spatSample(r, min(1e5, terra::ncell(r)), method = "random", na.rm = FALSE)
  na <- vapply(smp, function(z) 100 * mean(is.na(z)), numeric(1))
  stat <- data.frame(Ebene = h(names(smp)), fehlend = pct(na),
                     Min = fmt(vapply(smp, min, numeric(1), na.rm = TRUE)), Median = fmt(vapply(smp, stats::median, numeric(1), na.rm = TRUE)),
                     Max = fmt(vapply(smp, max, numeric(1), na.rm = TRUE)), check.names = FALSE)
  charts <- vapply(utils::head(names(smp), 6), function(v) {
    z <- smp[[v]]; z <- z[is.finite(z)]
    if (length(z) < 3) return("")
    hc <- graphics::hist(z, breaks = pretty(range(z), 40), plot = FALSE)
    sprintf("<div><h3>%s</h3>%s</div>", h(v), pb$add(list(data = list(list(type = "bar", x = hc$mids, y = hc$counts, width = diff(hc$breaks),
      marker = list(color = "#257de0"), hovertemplate = "%{x}: %{y}<extra></extra>")), layout = list(yaxis = list(title = "Zellen (Stichprobe)"))), height = 260))
  }, "")
  png <- tempfile(fileext = ".png")
  grDevices::png(png, width = 900, height = round(900 * terra::nrow(r) / terra::ncol(r)), bg = "white")
  terra::plot(r[[1]], col = grDevices::hcl.colors(64, "Blues 3", rev = TRUE), axes = FALSE, legend = TRUE, mar = c(1, 1, 1, 4))
  grDevices::dev.off()
  img <- paste0("data:image/png;base64,", jsonlite::base64_enc(readBin(png, "raw", file.info(png)$size))); unlink(png)
  w <- terra::ext(terra::project(terra::as.polygons(e, crs = terra::crs(r)), "EPSG:4326"))
  c("<h2>Raster</h2>", html_table(rename(info, c(Aufloesung = "Aufl\u00f6sung")), num = c("Zeilen", "Spalten")),
    "<h2>Werte</h2><p class=\"note\">Statistik aus einer Zufallsstichprobe von h\u00f6chstens 100.000 Zellen.</p>",
    html_table(stat, num = c("fehlend", "Min", "Median", "Max")), sprintf("<div class=\"grid\">%s</div>", paste(charts, collapse = "")),
    sprintf("<h2>Vorschau</h2><img class=\"preview\" alt=\"Vorschau der ersten Ebene\" src=\"%s\">", img),
    "<h2>Lage</h2>", pb$add(list(tiles = tiles(), rects = list(list(s = w$ymin, w = w$xmin, n = w$ymax, e = w$xmax, label = "Ausdehnung"))), class = "map", height = 360))
}

# ---- overview --------------------------------------------------------------

#' Write the overview page of the catalogue
#'
#' One page for all datasets: search and filter by theme, a table with
#' links to the profile pages, a timeline showing which data exist when,
#' and a map showing where.
#'
#' @param catalog path of the catalogue CSV
#' @param file path of the HTML page (normally `index.html` next to the catalogue)
#' @param title page title
#' @return path, invisibly
#' @export
write_overview <- function(catalog, file = file.path(dirname(catalog), "index.html"), title = "Datenkatalog Nationalpark Hainich") {
  k <- utils::read.csv(catalog, colClasses = "character", fileEncoding = "UTF-8")
  for (cn in c("theme", "profile", "version", "bbox_wgs84", "measured_pct")) if (is.null(k[[cn]])) k[[cn]] <- ""
  k[is.na(k)] <- ""
  copy_lib(file.path(dirname(file), "steckbriefe", "lib"))
  pb <- page_builder()
  ts <- as.POSIXct(k$time_start, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"); te <- as.POSIXct(k$time_end, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  ord <- order(k$theme, ts, k$title, na.last = TRUE); k <- k[ord, ]; ts <- ts[ord]; te <- te[ord]
  share <- suppressWarnings(as.numeric(k$measured_pct))
  ttl <- ifelse(nzchar(k$title), k$title, k$id)
  link <- ifelse(nzchar(k$profile), sprintf("<a href=\"%s\">%s</a>", h(k$profile), h(ttl)), h(ttl))
  per <- ifelse(is.na(ts), "\u2013", paste(format(ts, "%Y"), "\u2013", format(te, "%Y")))
  tr <- paste0("<tr data-thema=\"", h(k$theme), "\"><td>", link, "</td><td>", h(k$theme), "</td><td class=\"num\">", per, "</td><td>",
               h(k$variables), "</td><td class=\"num\">", ifelse(is.na(share), "\u2013", pct(share)), "</td><td class=\"num\">", h(k$version),
               "</td><td class=\"num\">", h(format(as.Date(substr(k$created, 1, 10)), "%d.%m.%Y")), "</td></tr>", collapse = "")
  themes <- sort(unique(k$theme[nzchar(k$theme)]))
  head <- c(sprintf("<h1>%s</h1><p class=\"sub\">%d Datens\u00e4tze%s</p>", h(title), nrow(k),
                    if (any(!is.na(ts))) sprintf(" \u00b7 %s bis %s", format(min(ts, na.rm = TRUE), "%Y"), format(max(te, na.rm = TRUE), "%Y")) else ""),
            sprintf("<div class=\"filters\"><input id=\"suche\" type=\"search\" placeholder=\"Suchen: Titel, Variable, Station \u2026\" aria-label=\"Suchen\"><select id=\"thema\" aria-label=\"Thema\"><option value=\"\">alle Themen</option>%s</select><span class=\"note\"><span id=\"treffer\"></span> Treffer</span></div>",
                    paste0("<option>", h(themes), "</option>", collapse = "")),
            sprintf("<div class=\"tablewrap\"><table id=\"katalog\"><thead><tr><th>Datensatz</th><th>Thema</th><th class=\"num\">Zeitraum</th><th>Variablen</th><th class=\"num\">Messwerte</th><th class=\"num\">Version</th><th class=\"num\">Stand</th></tr></thead><tbody>%s</tbody></table></div>", tr))
  body <- head
  okt <- which(!is.na(ts))
  if (length(okt)) {
    xs <- unlist(lapply(okt, function(i) c(format(ts[i], "%Y-%m-%d"), format(te[i], "%Y-%m-%d"), NA)))
    ys <- unlist(lapply(okt, function(i) c(ttl[i], ttl[i], NA)))
    body <- c(body, "<h2>Zeitliche Abdeckung</h2>", pb$add(list(data = list(list(type = "scatter", mode = "lines", x = xs, y = ys,
      line = list(color = "#257de0", width = 8), hovertemplate = "%{y}: %{x|%Y}<extra></extra>", connectgaps = FALSE)),
      layout = list(showlegend = FALSE, xaxis = list(type = "date"), yaxis = list(type = "category", autorange = "reversed"), margin = list(l = 220))),
      height = min(2400, 80 + 26 * length(okt))))
  }
  bb <- lapply(strsplit(k$bbox_wgs84, ","), function(z) suppressWarnings(as.numeric(z)))
  okb <- which(vapply(bb, function(z) length(z) == 4 && all(is.finite(z)), logical(1)))
  if (length(okb)) body <- c(body, "<h2>R\u00e4umliche Abdeckung</h2>", pb$add(list(tiles = tiles(), rects = lapply(okb, function(i)
    list(w = bb[[i]][1], s = bb[[i]][2], e = bb[[i]][3], n = bb[[i]][4], label = ttl[i], href = k$profile[i]))), class = "map", height = 420))
  writeLines(enc2utf8(page_html(title, body, pb, "steckbriefe/lib")), file, useBytes = TRUE)
  invisible(file)
}
