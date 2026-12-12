test_that("times in mixed formats are parsed to UTC", {
  t <- parse_time(c("31.12.2020 23:50", "2021-01-01T00:00", "2021-01-01 01:00:00Z", "44197.5"), tz = "Etc/GMT-1")
  expect_equal(format(t, "%Y-%m-%d %H:%M", tz = "UTC"),
               c("2020-12-31 22:50", "2020-12-31 23:00", "2021-01-01 01:00", "2021-01-01 11:00"))
  expect_true(is.na(parse_time("kein Datum")))
})

test_that("the repeated hour at the end of summer time is resolved", {
  x <- c("2021-10-31 01:30", "2021-10-31 02:00", "2021-10-31 02:30", "2021-10-31 02:00", "2021-10-31 02:30", "2021-10-31 03:00")
  t <- parse_time(x, tz = "Europe/Berlin")
  expect_true(all(diff(as.numeric(t)) == 1800))
})

test_that("numbers in German notation and missing codes are parsed", {
  expect_equal(parse_number(c("12,5", "1.234,5", "1,234.5", "3.5 cm", "k.A.", "-999", "1e3")),
               c(12.5, 1234.5, 1234.5, 3.5, NA, NA, 1000))
})

test_that("names are cleaned and codes harmonised", {
  expect_equal(clean_names(c("BHD [cm]", "H\u00f6he m", "Datum/Zeit")), c("bhd_cm", "hoehe_m", "datum_zeit"))
  h <- harmonize_codes(c("Bu", "rotbuche", "Fagus sylvatica", "Es", "Xyz"))
  expect_equal(h$value[1:4], c("Fagus sylvatica", "Fagus sylvatica", "Fagus sylvatica", "Fraxinus excelsior"))
  expect_equal(h$unknown, "Xyz")
})

test_that("units are converted", {
  expect_equal(convert_units(c(32, 212), "degF", "degC"), c(0, 100))
  expect_equal(convert_units(1013, "hPa", "kPa"), 101.3)
  expect_equal(convert_units(450, "mm", "cm"), 45)
  expect_error(convert_units(1, "mm", "hPa"))
})

test_that("coordinates are recognised and swapped values detected", {
  expect_equal(parse_dms("51\u00b004'30\"N"), 51 + 4 / 60 + 30 / 3600)
  g <- envharmon:::guess_crs(c(10.43, 51.05, 600500, 4400000), c(51.05, 10.43, 5657000, 5660000))
  expect_equal(g, c(4326, -4326, 25832, 31468))
  skip_if_not_installed("sf")
  d <- fix_coordinates(data.frame(x = c("10.4325", "51.0556"), y = c("51.0556", "10.4325")), "x", "y")
  expect_equal(d$x_25832[1], d$x_25832[2], tolerance = 1e-6)
  expect_true(d$x_25832[1] > 590000 && d$x_25832[1] < 612000)
  expect_match(d$coord_note[2], "vertauscht")
})
