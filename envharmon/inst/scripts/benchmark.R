# Benchmark der Homogenisierung mit bekannten, eingebauten Bruechen
#
# Daten: MULTITEST TEMP12 (Domonkos, Guijarro, Brunet, Venema, Sigro),
#   Zenodo-Datensatz 4421765, Lizenz CC-BY-4.0, Format wie COST HOME
#   (Venema et al. 2012). 12 Datensaetze (6 synthetisch Y1-Y6,
#   6 Surrogat U1-U6) mit wahren Reihen, Reihen mit eingebauten Bruechen
#   und den Ergebnissen von 9 Verfahren (ACMANT, Climatol, MASH, PHA, RHtests).
#   Herunterladen und entpacken:
#   Base_MULTITEST_TEMP12.zip von https://zenodo.org/records/4421765
#
# Aufruf:
#   Rscript benchmark.R <MULTITEST-Ordner> <Ausgabeordner> [Netze] [Kerne] [Verfahren]
#   z. B. Rscript benchmark.R Base_MULTITEST_TEMP12 ergebnis 11:30 4 envharmon,climatol
#
# Ausgabe: benchmark_netze.csv (je Netz und Verfahren),
#   benchmark_verfahren.csv (Mittel je Verfahren), benchmark_datensaetze.csv,
#   benchmark.png (Grafik)

Sys.setlocale("LC_CTYPE", "C.UTF-8")
library(envharmon)
a <- commandArgs(TRUE)
if (length(a) < 2) stop("Aufruf: Rscript benchmark.R <MULTITEST-Ordner> <Ausgabeordner> [Netze] [Kerne] [Verfahren]")
dir <- a[1]; out <- a[2]
nets <- if (length(a) >= 3) eval(parse(text = a[3])) else NULL
cores <- if (length(a) >= 4) as.integer(a[4]) else 1L
methods <- if (length(a) >= 5) strsplit(a[5], ",")[[1]] else c("envharmon", "climatol")
dir.create(out, showWarnings = FALSE, recursive = TRUE)

t0 <- Sys.time()
r <- run_benchmark(dir, networks = nets, methods = methods, cores = cores)
cat("Laufzeit:", format(Sys.time() - t0), "\n")
err <- r[r$method == "error", ]
if (nrow(err)) { cat("Fehler in", nrow(err), "Netzen:\n"); print(utils::head(err[, c("dataset", "network", "error")])) }
r <- r[r$method != "error", ]
r$abs_trend_error_net <- abs(r$trend_error_net)
utils::write.csv(r, file.path(out, "benchmark_netze.csv"), row.names = FALSE)

# Nur Netze, die alle Verfahren bearbeitet haben
key <- paste(r$dataset, r$network)
full <- names(which(tapply(r$method, key, function(m) all(c("raw", methods) %in% m))))
r <- r[key %in% full, ]
vars <- c("crmse_month", "crmse_year", "trend_error", "crmse_net", "abs_trend_error_net", "pod", "far")
s <- aggregate(r[vars], list(verfahren = r$method), mean, na.rm = TRUE)
s$netze <- as.vector(table(r$method)[s$verfahren])
s <- s[order(s$crmse_month), ]
utils::write.csv(s, file.path(out, "benchmark_verfahren.csv"), row.names = FALSE)
d <- aggregate(r[vars[1:5]], list(datensatz = r$dataset, verfahren = r$method), mean, na.rm = TRUE)
utils::write.csv(d, file.path(out, "benchmark_datensaetze.csv"), row.names = FALSE)
print(format(s, digits = 3))

lab <- c(raw = "unbearbeitet", envharmon = "envharmon (Netz-ANOVA)", climatol = "climatol 4 (via envharmon)",
         AC3 = "ACMANT v3", AC4 = "ACMANT v4", Cl1 = "Climatol-1", Cl2 = "Climatol-2", MSm = "MASH monatlich",
         MSy = "MASH jährlich", PHA = "PHA", RHQ = "RHtests QM", RHT = "RHtests")
col <- ifelse(s$verfahren == "envharmon", "#257de0", ifelse(s$verfahren == "climatol", "#00b894",
              ifelse(s$verfahren == "raw", "#c4c4c4", "#6b6b6b")))
panels <- list(crmse_month = "CRMSE Monatswerte (K)", crmse_year = "CRMSE Jahreswerte (K)",
               trend_error = "Trendfehler Station (K/100 a)", abs_trend_error_net = "Trendfehler Netzmittel (K/100 a)")
grDevices::png(file.path(out, "benchmark.png"), width = 1800, height = 1050, res = 170)
op <- graphics::par(mfrow = c(1, 4), mar = c(4, 1, 3, 1), oma = c(0, 11, 2, 0), family = "sans")
ord <- rev(seq_len(nrow(s)))
for (i in seq_along(panels)) {
  v <- s[[names(panels)[i]]][ord]
  graphics::plot(v, seq_along(v), xlim = c(0, max(v) * 1.08), yaxt = "n", pch = 19, col = col[ord], cex = 1.5,
                 xlab = "", ylab = "", bty = "n", panel.first = graphics::abline(h = seq_along(v), col = "#ececec"))
  graphics::title(panels[[i]], cex.main = 0.95, font.main = 1)
  if (i == 1) graphics::axis(2, at = seq_along(v), labels = lab[s$verfahren[ord]], las = 1, tick = FALSE, cex.axis = 0.95)
}
graphics::mtext(sprintf("Benchmark MULTITEST (CC-BY-4.0): %d Netze, 12 Datensätze, kleiner ist besser", length(full)),
                outer = TRUE, cex = 0.9, line = 0.3)
graphics::par(op)
grDevices::dev.off()
