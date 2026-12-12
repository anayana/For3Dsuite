# Demonstration: kuenstliche Klimastation mit bekannten Fehlern reparieren
# und das Ergebnis mit der Wahrheit vergleichen.
#
# Aufruf:  Rscript demo.R [Ausgabeordner]
# Ergebnis: demo_vorher_nachher.png, demo_genauigkeit.csv, demo_protokoll.csv

library(envharmon)
args <- commandArgs(trailingOnly = TRUE)
out <- if (length(args)) args[1] else "."
dir.create(out, showWarnings = FALSE, recursive = TRUE)

d <- make_demo_station(years = 3)
n <- nrow(d$truth); t <- d$truth$time; truth <- d$truth$value
dr <- round(0.55 * n)
# Kalibrierprotokoll: bei jeder Wartung Vergleich mit Referenzthermometer (Sensor minus Referenz)
cal <- data.frame(time = t[c(1, round(0.15 * n), round(0.35 * n), dr, dr + 1, n)],
                  offset = c(-1, -1, -0.4, 0.2, 0, 0))

mit_kal <- harmonize_table(d$raw, "klimastation", refs = list(lufttemperatur = d$neighbour),
                           cal = list(lufttemperatur = cal))
ohne_kal <- harmonize_table(d$raw, "klimastation", refs = list(lufttemperatur = d$neighbour))

raw <- parse_number(d$raw$Lufttemp)
rmse <- function(a, b, i = seq_along(a)) sqrt(mean((a[i] - b[i])^2, na.rm = TRUE))
bias <- function(a, b, i) mean(a[i] - b[i], na.rm = TRUE)
drift_i <- round(0.15 * n):dr
gap_i <- which(is.na(raw))
acc <- data.frame(
  Kennzahl = c("RMSE gesamt (K)", "mittlerer Fehler Driftphase (K)", "RMSE gef\u00fcllte L\u00fccken (K)",
               "Anteil Werte vorhanden (%)", "Rohwerte verworfen und ersetzt"),
  Rohdaten = c(rmse(raw, truth), bias(raw, truth, drift_i), NA, 100 * mean(!is.na(raw)), NA),
  mit_Kalibrierung = c(rmse(mit_kal$lufttemperatur, truth), bias(mit_kal$lufttemperatur, truth, drift_i),
                       rmse(mit_kal$lufttemperatur, truth, gap_i), 100 * mean(!is.na(mit_kal$lufttemperatur)),
                       sum(!is.na(raw) & mit_kal$lufttemperatur_flag %in% 4:5)),
  nur_Nachbarstation = c(rmse(ohne_kal$lufttemperatur, truth), bias(ohne_kal$lufttemperatur, truth, drift_i),
                         rmse(ohne_kal$lufttemperatur, truth, gap_i), 100 * mean(!is.na(ohne_kal$lufttemperatur)),
                         sum(!is.na(raw) & ohne_kal$lufttemperatur_flag %in% 4:5)))
acc[-1] <- lapply(acc[-1], round, 2)
print(acc, row.names = FALSE)
utils::write.csv(acc, file.path(out, "demo_genauigkeit.csv"), row.names = FALSE, fileEncoding = "UTF-8")
utils::write.csv(attr(mit_kal, "log"), file.path(out, "demo_protokoll.csv"), row.names = FALSE, fileEncoding = "UTF-8")

# Grafik: drei Ausschnitte untereinander, je eine Achse
grey <- "#9a9a9a"; blue <- "#257de0"; orange <- "#f47230"; ink <- "#191919"; ink2 <- "#666666"
day <- as.Date(format(t, "%Y-%m-%d"))
dm <- function(x) tapply(x, day, mean, na.rm = TRUE)
days <- as.Date(names(dm(truth)))
grDevices::png(file.path(out, "demo_vorher_nachher.png"), width = 2000, height = 2100, res = 200)
graphics::par(mfrow = c(3, 1), mar = c(3.2, 4.4, 3.2, 1), mgp = c(2.4, 0.6, 0), col.axis = ink2, col.lab = ink2,
              fg = ink2, las = 1, family = "sans", cex.main = 1.1, font.main = 1)
panel <- function(title) graphics::title(title, adj = 0, col.main = ink, line = 1.2)
grid_h <- function() graphics::abline(h = graphics::axTicks(2), col = "#e6e6e6", lwd = 1)
day_axis <- function(tt, by) {
  at <- seq(as.POSIXct(format(min(tt), "%Y-%m-%d"), tz = "UTC") + 86400, max(tt), by = by)
  graphics::axis(1, at = at, labels = format(at, "%d.%m."), col = ink2)
}

# 1: Fehler gegen die Wahrheit, Tagesmittel
e_raw <- dm(raw - truth); e_new <- dm(mit_kal$lufttemperatur - truth)
graphics::plot(days, e_raw, type = "n", ylim = c(-1.5, 1), xlab = "", ylab = "Fehler (K)", bty = "n")
grid_h(); graphics::abline(h = 0, col = ink2)
graphics::lines(days, e_raw, col = grey, lwd = 2)
graphics::lines(days, e_new, col = blue, lwd = 2)
panel("1  Abweichung von der Wahrheit (Tagesmittel): Drift, Sensorwechsel, Ausreisser")
graphics::legend("bottomright", c("Rohdaten", "nach envharmon"), col = c(grey, blue), lwd = 2, bty = "n", text.col = ink)

# 2: eine Woche mit Ausreisser und kurzer Luecke, Stundenwerte
sp <- which(abs(raw - truth) > 6 & !is.na(raw))
w <- max(1, sp[3] - 72):min(n, sp[3] + 96)
rej <- !is.na(raw[w]) & mit_kal$lufttemperatur_flag[w] %in% 4:5
yl <- range(c(truth[w], mit_kal$lufttemperatur[w]), na.rm = TRUE) + c(-1, 1)
graphics::plot(t[w], truth[w], type = "n", ylim = yl, xlab = "", ylab = "Lufttemperatur (\u00b0C)", bty = "n", xaxt = "n")
day_axis(t[w], "day"); grid_h()
graphics::lines(t[w], pmin(pmax(raw[w], yl[1]), yl[2]), col = grey, lwd = 2)
graphics::lines(t[w], mit_kal$lufttemperatur[w], col = blue, lwd = 2)
graphics::lines(t[w], truth[w], col = ink, lwd = 1, lty = 3)
graphics::points(t[w][rej], pmin(pmax(raw[w][rej], yl[1]), yl[2]), pch = 4, col = orange, cex = 1.3, lwd = 2, xpd = TRUE)
panel("2  Stundenwerte einer Woche: Versatz korrigiert, Ausreisser entfernt und ersetzt")
graphics::legend("topleft", c("Rohdaten", "nach envharmon", "Wahrheit", "entfernter Rohwert (am Rand)"), col = c(grey, blue, ink, orange),
                 lty = c(1, 1, 3, NA), lwd = c(2, 2, 1, 2), pch = c(NA, NA, NA, 4), bty = "n", text.col = ink, horiz = TRUE, cex = 0.9)

# 3: die 9-Tage-Luecke, gefuellt aus der Nachbarstation
g <- (round(0.8 * n) - 48):(round(0.8 * n) + 24 * 9 + 48)
gi <- g[is.na(raw[g])]
u <- mit_kal$lufttemperatur_unc[gi]
graphics::plot(t[g], truth[g], type = "n", ylim = range(c(truth[g], mit_kal$lufttemperatur[gi] - 2 * u, mit_kal$lufttemperatur[gi] + 2 * u), na.rm = TRUE),
               xlab = "", ylab = "Lufttemperatur (\u00b0C)", bty = "n", xaxt = "n")
day_axis(t[g], "2 days"); grid_h()
graphics::polygon(c(t[gi], rev(t[gi])), c(mit_kal$lufttemperatur[gi] - 2 * u, rev(mit_kal$lufttemperatur[gi] + 2 * u)),
                  col = grDevices::adjustcolor(orange, 0.18), border = NA)
graphics::lines(t[g], raw[g], col = grey, lwd = 2)
graphics::lines(t[gi], mit_kal$lufttemperatur[gi], col = orange, lwd = 2)
graphics::lines(t[g], truth[g], col = ink, lwd = 1, lty = 3)
panel(sprintf("3  L\u00fccke von 9 Tagen, gef\u00fcllt aus Nachbarstation (RMSE %.2f K, Band = 95 %%-Unsicherheit)",
              rmse(mit_kal$lufttemperatur, truth, gi)))
graphics::legend("topleft", c("Rohdaten", "gef\u00fcllt", "Wahrheit"), col = c(grey, orange, ink), lty = c(1, 1, 3),
                 lwd = c(2, 2, 1), bty = "n", text.col = ink, horiz = TRUE)
grDevices::dev.off()
message("Geschrieben nach: ", normalizePath(out))

# Steckbrief, Aenderungs-Metadaten und Katalog fuer die Demo-Station
rawf <- file.path(out, "demo_rohdaten.csv")
utils::write.csv(d$raw, rawf, row.names = FALSE)
calf <- file.path(out, "demo_kalibrierung.csv")
utils::write.csv(data.frame(zeit = format(cal$time, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), versatz = cal$offset), calf, row.names = FALSE)
document_dataset(mit_kal, "demo_klimastation", "klimastation", file.path(out, "katalog"),
                 inputs = c(rohdaten = rawf, kalibrierung_lufttemperatur = calf),
                 meta = list(title = "Demo-Klimastation (künstliche Daten)", creator = "envharmon-Demo",
                             description = "Künstliche Stundenwerte mit eingebauten Fehlern", lon = 10.45, lat = 51.08))
message("Steckbrief: ", normalizePath(file.path(out, "katalog", "steckbriefe", "demo_klimastation.html")))
