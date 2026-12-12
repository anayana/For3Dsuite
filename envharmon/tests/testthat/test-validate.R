test_that("tree data are validated with aliases, codes, units and keys", {
  df <- data.frame(PK = c("101", "101", "101", "102", "x7"),
                   Baum = c("1", "2", "2", "1", "1"),
                   Jahr = "2020",
                   BA = c("Bu", "Esche", "Esche", "Xyz", "BAh"),
                   BHD_mm = c("452", "3.100", "310", "80", "500"),
                   Hoehe = c("31,5", "28", "28", "70", "30"),
                   Rechtswert = c("600500", "600510", "600510", "5657200", "600600"),
                   Hochwert = c("5657100", "5657110", "5657110", "600520", "5657300"),
                   check.names = FALSE, stringsAsFactors = FALSE)
  r <- validate_table(df, "baumdaten")
  d <- attr(r, "data")
  expect_equal(d$bhd_cm[1], 45.2)
  expect_equal(d$baumart[1], "Fagus sylvatica")
  expect_true(any(r$check == "key" & r$severity == "error"))
  expect_true(any(r$check == "code" & r$value == "Xyz"))
  expect_true(any(r$check == "range" & r$column == "hoehe_m"))
  expect_true(any(r$check == "pattern" & r$value == "x7"))
  expect_true(any(r$check == "coordinates" & grepl("vertauscht", r$message)))
  expect_false(is_valid(r))
})

test_that("a correct file passes and files are read with German conventions", {
  f <- tempfile(fileext = ".csv")
  writeLines(c("Datum_Zeit;Lufttemp;RH", "01.06.2021 12:00;21,4;55", "01.06.2021 13:00;22,1;52"), f, useBytes = TRUE)
  r <- validate_file(f, "klimastation")
  expect_true(is_valid(r))
  d <- attr(r, "data")
  expect_equal(d$lufttemperatur, c(21.4, 22.1))
  expect_equal(format(d$zeit[1], "%H:%M", tz = "UTC"), "11:00")
})

test_that("report, template and catalogue are written", {
  r <- validate_table(data.frame(probekreis = "1", baum_nr = "1", aufnahmejahr = "2020", baumart = "Bu"), "baumdaten")
  p <- write_report(r, tempfile())
  expect_true(all(file.exists(p)))
  skip_if_not_installed("openxlsx")
  f <- tempfile(fileext = ".xlsx")
  write_template("baumdaten", f)
  expect_true(file.exists(f))
  skip_if_not_installed("readxl")
  expect_equal(names(readxl::read_excel(f, sheet = "Daten")), names(read_schema("baumdaten")$columns))
  e <- catalog_entry(attr(r, "data"), "baumdaten", meta = list(title = "Test"))
  cf <- file.path(tempdir(), "katalog.csv")
  catalog_add(e, cf); catalog_add(e, cf)
  expect_equal(nrow(utils::read.csv(cf)), 1)
})

test_that("the inbox routine accepts good files and rejects bad ones", {
  root <- tempfile(); dir.create(file.path(root, "in"), recursive = TRUE)
  writeLines(c("Datum_Zeit;Lufttemp", "01.06.2021 12:00;21,4", "01.06.2021 13:00;22,1", "01.06.2021 14:00;22,6"),
             file.path(root, "in", "klima_test.csv"))
  writeLines(c("Datum_Zeit;Lufttemp", "01.06.2021 12:00;99"), file.path(root, "in", "klima_fehler.csv"))
  res <- process_inbox(file.path(root, "in"), file.path(root, "ok"), file.path(root, "nein"))
  expect_equal(sort(res$status), sort(c("\u00fcbernommen", "abgelehnt")))
  expect_true(file.exists(file.path(root, "ok", "daten", "klima_test_harmonisiert.csv")))
  expect_true(file.exists(file.path(root, "ok", "original", "klima_test.csv")))
  expect_true(file.exists(file.path(root, "ok", "steckbriefe", "klima_test.html")))
  expect_true(file.exists(file.path(root, "ok", "metadaten", "klima_test_iso19139.xml")))
  expect_true(file.exists(file.path(root, "nein", "klima_fehler_bericht.html")))
  expect_true(file.exists(file.path(root, "ok", "katalog.csv")))
  expect_true(file.exists(file.path(root, "ok", "index.html")))
})

test_that("the demo station is repaired", {
  d <- make_demo_station(years = 2)
  n <- nrow(d$truth); dr <- round(0.55 * n)
  cal <- data.frame(time = d$truth$time[c(1, round(0.15 * n), round(0.35 * n), dr, dr + 1, n)], offset = c(-1, -1, -0.4, 0.2, 0, 0))
  res <- harmonize_table(d$raw, "klimastation", refs = list(lufttemperatur = d$neighbour), cal = list(lufttemperatur = cal))
  rmse_raw <- sqrt(mean((parse_number(d$raw$Lufttemp) - d$truth$value)^2, na.rm = TRUE))
  rmse_new <- sqrt(mean((res$lufttemperatur - d$truth$value)^2, na.rm = TRUE))
  expect_lt(rmse_new, 0.25)
  expect_lt(rmse_new, rmse_raw / 4)
  expect_gt(mean(!is.na(res$lufttemperatur)), 0.995)
})
