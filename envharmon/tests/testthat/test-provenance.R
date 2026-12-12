demo_run <- function(years = 2, decisions = NULL) {
  d <- make_demo_station(years = years)
  n <- nrow(d$truth); dr <- round(0.55 * n)
  cal <- data.frame(time = d$truth$time[c(1, round(0.15 * n), round(0.35 * n), dr, dr + 1, n)], offset = c(-1, -1, -0.4, 0.2, 0, 0))
  list(d = d, res = harmonize_table(d$raw, "klimastation", refs = list(lufttemperatur = d$neighbour),
                                    cal = list(lufttemperatur = cal), decisions = decisions))
}

test_that("the log records what, how, who, when and the software", {
  r <- demo_run()$res
  log <- attr(r, "log")
  expect_true(all(c("variable", "method", "description", "n", "details", "actor", "at", "software") %in% names(log)))
  expect_true(all(nzchar(log$description)))
  expect_true(any(log$method == "calibration_linear" & log$n > 0))
  expect_true(all(log$actor == "automatisch"))
  ev <- attr(r, "events")
  expect_true(any(grepl("Kalibrierung", ev$label)))
})

test_that("expert decisions are applied, logged and need a reason", {
  base <- demo_run()
  sp <- which(base$res$lufttemperatur_flag %in% 4:5 & !is.na(base$res$lufttemperatur_raw))[1]
  t0 <- base$res$time[sp]
  dec <- read_decisions(data.frame(variable = "lufttemperatur", von = format(t0, "%Y-%m-%d %H:%M", tz = "UTC"), bis = "",
                                   aktion = "bestätigen", person = "A. Muster", begruendung = "Gewitter, Wert plausibel"))
  r <- demo_run(decisions = dec)$res
  expect_equal(r$lufttemperatur_flag[sp] %in% c(0L, 3L), TRUE)
  log <- attr(r, "log")
  expect_true(any(log$actor == "A. Muster" & log$method == "confirm" & log$n == 1))
  expect_error(read_decisions(data.frame(variable = "x", von = "2020-01-01", aktion = "verwerfen", person = "A", begruendung = "")), "begruendung")
  expect_error(read_decisions(data.frame(variable = "x", von = "2020-01-01", aktion = "löschen", person = "A", begruendung = "b")), "unknown")
})

test_that("documenting a dataset writes data, metadata, profile, versions and catalogue", {
  out <- tempfile()
  run <- demo_run(years = 2)
  raw <- tempfile(fileext = ".csv"); utils::write.csv(run$d$raw, raw, row.names = FALSE)
  e <- document_dataset(run$res, "Demo Station", "klimastation", out, inputs = c(rohdaten = raw),
                        meta = list(title = "Demo", creator = "Test", lon = 10.45, lat = 51.08))
  expect_equal(e$id, "HAI-demo_station")
  f <- function(...) file.path(out, ...)
  for (p in c(f("daten", "demo_station_harmonisiert.csv"), f("daten", "demo_station_protokoll.csv"), f("berichte", "demo_station_bericht.html"),
              f("metadaten", "demo_station_iso19139.xml"), f("metadaten", "demo_station_prov.json"), f("metadaten", "demo_station_versionen.csv"),
              f("steckbriefe", "demo_station.html"), f("steckbriefe", "lib", "plotly-cartesian.min.js"), f("katalog.csv"), f("index.html")))
    expect_true(file.exists(p), info = p)
  html <- paste(readLines(f("steckbriefe", "demo_station.html"), encoding = "UTF-8"), collapse = "\n")
  expect_match(html, "Was wurde geändert")
  expect_match(html, "Sensordrift korrigiert")
  expect_false(grepl("NaN|Inf", gsub("Info", "", html)))
  prov <- jsonlite::fromJSON(f("metadaten", "demo_station_prov.json"), simplifyVector = FALSE)
  expect_true(all(c("entity", "activity", "agent", "used", "wasGeneratedBy") %in% names(prov)))
  skip_if_not_installed("xml2")
  x <- xml2::read_xml(f("metadaten", "demo_station_iso19139.xml"))
  ns <- c(gmd = "http://www.isotc211.org/2005/gmd", gco = "http://www.isotc211.org/2005/gco")
  expect_gt(length(xml2::xml_find_all(x, "//gmd:LI_ProcessStep", ns)), 5)
  expect_equal(xml2::xml_text(xml2::xml_find_first(x, "//gmd:fileIdentifier/gco:CharacterString", ns)), "HAI-demo_station")
  expect_length(xml2::xml_find_all(x, "//gmd:EX_GeographicBoundingBox", ns), 1)
  # same data again: no new version; changed data: version 2 with change summary
  document_dataset(run$res, "Demo Station", "klimastation", out, inputs = c(rohdaten = raw), meta = list(title = "Demo"))
  expect_equal(nrow(utils::read.csv(f("metadaten", "demo_station_versionen.csv"))), 1)
  r2 <- run$res; r2$lufttemperatur[1:10] <- r2$lufttemperatur[1:10] + 1
  e2 <- document_dataset(r2, "Demo Station", "klimastation", out, inputs = c(rohdaten = raw), meta = list(title = "Demo"))
  v <- utils::read.csv(f("metadaten", "demo_station_versionen.csv"))
  expect_equal(nrow(v), 2); expect_equal(e2$version, 2L)
  expect_match(v$changes[2], "lufttemperatur 10")
  expect_true(file.exists(f("versionen", "demo_station_v1.csv")))
  expect_equal(nrow(utils::read.csv(f("katalog.csv"))), 1)
})

test_that("tables, vector and raster data get a profile", {
  out <- tempfile()
  df <- data.frame(probekreis = rep(1:20, each = 5), baum_nr = rep(1:5, 20), aufnahmejahr = rep(c(2010, 2020), 50),
                   baumart = sample(c("Bu", "Es", "BAh", "TEi"), 100, TRUE), bhd_cm = round(runif(100, 10, 90), 1),
                   hoehe_m = round(runif(100, 10, 40), 1), rechtswert = round(runif(100, 595000, 605000)),
                   hochwert = round(runif(100, 5655000, 5665000)))
  d <- harmonize_records(df, "baumdaten")
  expect_true(any(attr(d, "log")$method == "coordinates"))
  document_dataset(d, "inventur", "baumdaten", out, meta = list(title = "Inventur Test"))
  html <- paste(readLines(file.path(out, "steckbriefe", "inventur.html"), encoding = "UTF-8"), collapse = "\n")
  expect_match(html, "Vergleich nach aufnahmejahr")
  expect_match(html, "class=\"map\"")
  skip_if_not_installed("sf")
  v <- sf::st_as_sf(data.frame(id = 1:3, Name = c("a", "b", "c"), x = c(600000, 601000, 602000), y = c(5660000, 5661000, 5662000)),
                    coords = c("x", "y"), crs = 31468)
  v <- suppressWarnings(sf::st_buffer(sf::st_transform(sf::st_as_sf(data.frame(id = 1:3, Name = c("a", "b", "c"), lon = c(10.4, 10.42, 10.44), lat = c(51.05, 51.07, 51.09)),
                                                                     coords = c("lon", "lat"), crs = 4326), 31468), 50))
  hv <- harmonize_vector(v)
  expect_true(any(attr(hv, "log")$method == "transform"))
  document_dataset(hv, "flaechen", NULL, out, meta = list(title = "Flächen"))
  expect_true(file.exists(file.path(out, "steckbriefe", "flaechen.html")))
  skip_if_not_installed("terra")
  r <- terra::rast(nrows = 50, ncols = 60, xmin = 600000, xmax = 606000, ymin = 5655000, ymax = 5660000, crs = "EPSG:25832")
  terra::values(r) <- seq_len(terra::ncell(r)) / 10
  document_dataset(r, "raster_test", NULL, out, meta = list(title = "Raster"), log = log_entry("*", "raster", "raster_project", terra::ncell(r)))
  html <- paste(readLines(file.path(out, "steckbriefe", "raster_test.html"), encoding = "UTF-8"), collapse = "\n")
  expect_match(html, "data:image/png;base64")
  k <- utils::read.csv(file.path(out, "katalog.csv"))
  expect_equal(nrow(k), 3)
  expect_true(all(nzchar(k$bbox_wgs84)))
})
