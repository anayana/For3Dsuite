# Pruefung an echten Daten: DWD-Stationen um den Nationalpark Hainich
#
# Teil A  Stundenwerte 2021-2023 von 10 Stationen. In die echten, vom DWD
#         geprueften Reihen werden bekannte Fehler eingebaut (inject_errors):
#         Ausreisser, 85-Grad-Wert, haengender Sensor, Drift, Sensorwechsel,
#         Luecken. Gemessen wird, was envharmon findet und wie genau es
#         korrigiert und fuellt, und wie oft es echte Werte faelschlich
#         beanstandet (Fehlalarme). Je Station 3 Zufallsdurchgaenge.
# Teil B  Monatsmittel der Lufttemperatur 1951-2025 von 20 Stationen.
#         Netz-Homogenisierung (envharmon und climatol); gefundene Brueche
#         werden mit der dokumentierten Stationsgeschichte verglichen
#         (Verlegungen, Geraetewechsel), Trends roh und homogenisiert.
#
# Daten: Deutscher Wetterdienst, Climate Data Center (opendata.dwd.de),
#        Datenlizenz Deutschland - Namensnennung - Version 2.0.
#
# Aufruf:
#   Rscript echtdaten_dwd.R <Datenordner> <Ausgabeordner> [laden]
#   Mit "laden" werden fehlende Dateien vom DWD-Server geholt.

Sys.setlocale("LC_CTYPE", "C.UTF-8")
library(envharmon)
a <- commandArgs(TRUE)
if (length(a) < 2) stop("Aufruf: Rscript echtdaten_dwd.R <Datenordner> <Ausgabeordner> [laden]")
dat <- a[1]; out <- a[2]
dir.create(out, showWarnings = FALSE, recursive = TRUE)

monthly_ids <- c("05335", "02618", "00896", "01297", "02925", "04763", "01270", "04748", "04501", "02171",
                 "03231", "01691", "00379", "02174", "05424", "00198", "01411", "04605", "04878", "00656")
hourly_ids <- c("05335", "00896", "01297", "02925", "04763", "01270", "05424", "02171", "03231", "01691")

if (length(a) >= 3 && a[3] == "laden") {
  base <- "https://opendata.dwd.de/climate_environment/CDC/observations_germany/climate/"
  get <- function(sub, ids, folder) {
    dir.create(folder, showWarnings = FALSE, recursive = TRUE)
    idx <- readLines(paste0(base, sub))
    zips <- regmatches(idx, regexpr("[a-z]+_[A-Z]+_[0-9]{5}_[0-9]{8}_[0-9]{8}_hist\\.zip", idx))
    for (id in ids) {
      z <- grep(paste0("_", id, "_"), zips, value = TRUE)[1]
      if (!is.na(z) && !file.exists(file.path(folder, z))) utils::download.file(paste0(base, sub, z), file.path(folder, z), mode = "wb", quiet = TRUE)
    }
  }
  get("monthly/kl/historical/", monthly_ids, file.path(dat, "monthly"))
  get("hourly/air_temperature/historical/", hourly_ids, file.path(dat, "hourly"))
}
zipfor <- function(folder, id) list.files(file.path(dat, folder), pattern = paste0("_", id, "_.*\\.zip$"), full.names = TRUE)[1]

## ---- Teil A: Stundenwerte mit eingebauten Fehlern ------------------------------
period <- seq(as.POSIXct("2021-01-01 00:00", tz = "UTC"), as.POSIXct("2023-12-31 23:00", tz = "UTC"), by = 3600)
H <- sapply(hourly_ids, function(id) {
  d <- read_dwd(zipfor("hourly", id))
  d$tt_tu[match(period, d$time)]
})
nm_h <- sapply(hourly_ids, function(id) attr(read_dwd(zipfor("monthly", id)), "position")$name)
R <- stats::cor(H, use = "pairwise.complete.obs"); diag(R) <- NA
R[crossprod(is.finite(H)) < 0.9 * nrow(H)] <- NA   # Nachbar nur mit ausreichend gemeinsamen Werten
runs <- list()
for (i in seq_along(hourly_ids)) {
  truth <- H[, i]
  j <- which.max(R[i, ])
  nb <- data.frame(time = period, value = H[, j])
  for (seed in 1:3) {
    e <- inject_errors(period, truth, seed = 100 * i + seed)
    ix <- e$index
    raw <- e$value
    for (variant in c("Kalibrierprotokoll", "nur Nachbar")) {
      res <- harmonize_table(e$raw, "klimastation", refs = list(lufttemperatur = nb),
                             cal = if (variant == "Kalibrierprotokoll") list(lufttemperatur = e$cal) else list())
      v <- res$lufttemperatur; f <- res$lufttemperatur_flag
      both <- which(is.finite(raw) & is.finite(truth))
      rmse <- function(x, k = seq_along(x)) sqrt(mean((x[k] - truth[k])^2, na.rm = TRUE))
      clean <- setdiff(seq(max(ix$drift) + 1, length(truth)), c(ix$spikes, ix$hot, ix$stuck, ix$gap_3h, ix$gap_18h, ix$gap_9d))
      clean <- clean[is.finite(truth[clean]) & is.finite(raw[clean])]
      runs[[length(runs) + 1]] <- data.frame(
        station = hourly_ids[i], name = nm_h[i], nachbar = hourly_ids[j], r_nachbar = R[i, j], durchgang = seed, variante = variant,
        rmse_roh = rmse(raw, both), rmse_neu = rmse(v, both),
        fehler_drift_roh = mean(raw[ix$drift] - truth[ix$drift], na.rm = TRUE),
        fehler_drift_neu = mean(v[ix$drift] - truth[ix$drift], na.rm = TRUE),
        ausreisser_entfernt = mean(f[ix$spikes] %in% c(2L, 4L, 5L)),
        wert85_entfernt = f[ix$hot] %in% c(2L, 4L, 5L),
        haenger_erkannt = mean(f[ix$stuck[-1]] %in% c(1L, 2L, 4L, 5L)),
        fehlalarm_markiert = mean(f[clean] %in% c(1L, 2L, 4L, 5L)),
        fehlalarm_ersetzt = mean(f[clean] %in% c(2L, 4L, 5L)),
        stringsAsFactors = FALSE)
    }
  }
  message("Teil A: ", nm_h[i], " fertig")
}
A <- do.call(rbind, runs)
utils::write.csv(A, file.path(out, "echtdaten_stunden.csv"), row.names = FALSE, fileEncoding = "UTF-8")
num <- setdiff(names(A), c("station", "name", "nachbar", "durchgang", "variante"))
As <- aggregate(A[num], list(variante = A$variante), mean, na.rm = TRUE)
utils::write.csv(As, file.path(out, "echtdaten_stunden_mittel.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(format(As, digits = 3))

## ---- Teil A2: Lueckenfuellung an vielen zufaelligen Stellen --------------------
# Je Station und Durchgang 60 Luecken (je 20 mit 3 h, 18 h, 9 Tagen) in
# sonst unveraenderten echten Daten; Fehler der gefuellten Werte und Anteil
# der wahren Werte innerhalb der angegebenen 95-%-Unsicherheit.
gl <- c(`3 h` = 3, `18 h` = 18, `9 Tage` = 216)
gaps <- list()
for (i in seq_along(hourly_ids)) {
  truth <- H[, i]; j <- which.max(R[i, ])
  nb <- data.frame(time = period, value = H[, j])
  for (seed in 1:3) {
    set.seed(1000 * i + seed)
    nblock <- 60; bl <- floor(length(truth) / nblock)
    typ <- sample(rep(names(gl), each = nblock / 3))
    idx <- lapply(seq_len(nblock), function(b) {
      L <- gl[typ[b]]; st <- (b - 1) * bl + sample(seq(24, bl - L - 24), 1)
      st + seq_len(L) - 1
    })
    x <- truth; x[unlist(idx)] <- NA
    rw <- data.frame(Datum_Zeit = format(period, "%d.%m.%Y %H:%M", tz = "Etc/GMT-1"),
                     Lufttemp = format(round(x, 2), decimal.mark = ","), stringsAsFactors = FALSE)
    rw$Lufttemp[is.na(x)] <- "-999"
    res <- harmonize_table(rw, "klimastation", refs = list(lufttemperatur = nb))
    for (g in names(gl)) {
      k <- unlist(idx[typ == g]); k <- k[is.finite(truth[k])]
      v <- res$lufttemperatur[k]; u <- res$lufttemperatur_unc[k]
      gaps[[length(gaps) + 1]] <- data.frame(station = hourly_ids[i], name = nm_h[i], durchgang = seed, luecke = g,
                                             gefuellt = mean(is.finite(v)), rmse = sqrt(mean((v - truth[k])^2, na.rm = TRUE)),
                                             bias = mean(v - truth[k], na.rm = TRUE),
                                             abdeckung_95 = mean(abs(v - truth[k]) <= 1.96 * u, na.rm = TRUE),
                                             stringsAsFactors = FALSE)
    }
  }
}
G <- do.call(rbind, gaps)
utils::write.csv(G, file.path(out, "echtdaten_luecken.csv"), row.names = FALSE, fileEncoding = "UTF-8")
Gs <- aggregate(G[c("gefuellt", "rmse", "bias", "abdeckung_95")], list(luecke = G$luecke), mean, na.rm = TRUE)
Gs <- Gs[match(names(gl), Gs$luecke), ]
utils::write.csv(Gs, file.path(out, "echtdaten_luecken_mittel.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(format(Gs, digits = 3))

## ---- Teil B: Monatswerte, Brueche gegen Stationsgeschichte -----------------------
months <- seq(as.POSIXct("1951-01-01", tz = "UTC"), as.POSIXct("2025-12-01", tz = "UTC"), by = "month")
md <- lapply(monthly_ids, function(id) read_dwd(zipfor("monthly", id)))
M <- sapply(md, function(d) d$mo_tt[match(months, d$time)])
pos <- do.call(rbind, lapply(md, function(d) as.data.frame(attr(d, "position"))))
colnames(M) <- monthly_ids
keep <- colMeans(is.finite(M)) >= 0.5
M <- M[, keep]; pos <- pos[keep, ]
ev <- do.call(rbind, lapply(colnames(M), function(id) dwd_station_events(zipfor("monthly", id))))
ev <- ev[ev$time >= months[1] & ev$time <= months[length(months)], ]
utils::write.csv(ev, file.path(out, "echtdaten_stationsgeschichte.csv"), row.names = FALSE, fileEncoding = "UTF-8")

h_env <- homogenize_network(M, months)
h_cl <- homogenize_network(M, months, method = "climatol", coords = pos[, c("lon", "lat", "alt")])
cmp <- rbind(cbind(verfahren = "envharmon", breaks_vs_events(h_env$breaks, ev, months)),
             cbind(verfahren = "climatol", breaks_vs_events(h_cl$breaks, ev, months)))
yr <- as.integer(format(months, "%Y")); fy <- factor(yr)
trend <- function(X) apply(X, 2, function(v) {
  y <- tapply(v, fy, function(z) if (sum(is.finite(z)) >= 10) mean(z, na.rm = TRUE) else NA)
  x <- as.numeric(names(y)); ok <- is.finite(y)
  if (sum(ok) < 40) NA else 10 * stats::coef(stats::lm(y[ok] ~ x[ok]))[2]
})
tr <- data.frame(station = colnames(M), name = pos$name, roh = trend(M), envharmon = trend(h_env$values), climatol = trend(h_cl$values))
utils::write.csv(tr, file.path(out, "echtdaten_trends.csv"), row.names = FALSE, fileEncoding = "UTF-8")
cmp$trend_mittel <- c(mean(tr$envharmon, na.rm = TRUE), mean(tr$climatol, na.rm = TRUE))
cmp$trend_streuung <- c(stats::sd(tr$envharmon, na.rm = TRUE), stats::sd(tr$climatol, na.rm = TRUE))
cmp <- rbind(data.frame(verfahren = "roh", breaks = NA, with_event = NA, share = NA, chance = NA, events = nrow(ev), events_found = NA,
                        trend_mittel = mean(tr$roh, na.rm = TRUE), trend_streuung = stats::sd(tr$roh, na.rm = TRUE)), cmp)
utils::write.csv(cmp, file.path(out, "echtdaten_monat.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(format(cmp, digits = 3))
bk <- rbind(cbind(verfahren = "envharmon", h_env$breaks[, c("station", "time", "shift")]),
            cbind(verfahren = "climatol", h_cl$breaks[, c("station", "time", "shift")]))
bk$ereignis <- vapply(seq_len(nrow(bk)), function(i) {
  e <- ev[ev$station == bk$station[i], ]
  if (!nrow(e)) return("")
  d <- abs(as.numeric(difftime(e$time, bk$time[i], units = "days"))) / 30.44
  if (min(d) > 12) "" else paste(format(e$time[which.min(d)], "%Y-%m"), e$type[which.min(d)], e$details[which.min(d)])
}, "")
utils::write.csv(bk, file.path(out, "echtdaten_brueche.csv"), row.names = FALSE, fileEncoding = "UTF-8")

## ---- Grafik: Brueche und Stationsgeschichte --------------------------------------
ink <- "#191919"; ink2 <- "#666666"; blue <- "#257de0"; green <- "#00b894"; grey <- "#9a9a9a"
ord <- order(pos$lat)
grDevices::png(file.path(out, "echtdaten_brueche.png"), width = 2000, height = 1500, res = 190)
graphics::par(mar = c(3, 13, 4, 1), las = 1, family = "sans", col.axis = ink2, fg = ink2)
graphics::plot(NA, xlim = c(1951, 2026), ylim = c(0.5, ncol(M) + 0.5), yaxt = "n", xlab = "", ylab = "", bty = "n")
graphics::abline(v = seq(1960, 2020, 10), col = "#ececec")
graphics::axis(2, at = seq_along(ord), labels = pos$name[ord], tick = FALSE, cex.axis = 0.85)
yy <- function(st) match(match(st, colnames(M)), ord)
dec <- function(t) as.numeric(format(t, "%Y")) + (as.numeric(format(t, "%m")) - 0.5) / 12
for (k in seq_len(nrow(ev))) graphics::segments(dec(ev$time[k]), yy(ev$station[k]) - 0.35, dec(ev$time[k]), yy(ev$station[k]) + 0.35,
                                               col = grey, lwd = 2.5, lty = if (ev$type[k] == "Verlegung") 1 else 3)
graphics::points(dec(h_env$breaks$time), yy(h_env$breaks$station) + 0.15, pch = 19, col = blue, cex = 1.1)
graphics::points(dec(h_cl$breaks$time), yy(h_cl$breaks$station) - 0.15, pch = 17, col = green, cex = 1.1)
graphics::title(sprintf("Gefundene Br\u00fcche und Stationsgeschichte, %d DWD-Stationen um den Hainich", ncol(M)),
                adj = 0, font.main = 1, col.main = ink, line = 2.2, cex.main = 1.05)
graphics::legend("top", inset = c(0, -0.07), xpd = TRUE, horiz = TRUE, bty = "n", text.col = ink, cex = 0.85,
                 legend = c("envharmon", "climatol", "Verlegung", "Ger\u00e4tewechsel/-h\u00f6he"),
                 pch = c(19, 17, NA, NA), lty = c(NA, NA, 1, 3), lwd = c(NA, NA, 2.5, 2.5), col = c(blue, green, grey, grey))
grDevices::dev.off()
message("Geschrieben nach: ", normalizePath(out))
