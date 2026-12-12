#' Parse mixed date and time formats into UTC
#'
#' Accepts POSIXct, Date, Excel serial numbers (also as text) and the
#' usual German and ISO formats. Local clock times are interpreted in `tz`.
#' Data loggers mostly run on fixed winter time, use `tz = "Etc/GMT-1"`
#' (note the inverted sign: this is UTC+1). With `tz = "Europe/Berlin"`,
#' the repeated hour at the end of daylight saving time is resolved from
#' the record order.
#'
#' @param x vector of times
#' @param tz time zone of the clock times
#' @param formats candidate formats, tried in order
#' @return POSIXct in UTC; unparseable entries are `NA`
#' @examples
#' parse_time(c("31.12.2020 23:50", "2021-01-01T00:00", "44197.5"))
#' @export
parse_time <- function(x, tz = "Etc/GMT-1", formats = default_time_formats()) {
  if (inherits(x, "POSIXct")) return(as.POSIXct(format(x, tz = "UTC", usetz = FALSE), tz = "UTC"))
  if (inherits(x, "Date")) return(as.POSIXct(format(x), tz = tz))
  if (is.numeric(x)) return(from_excel_serial(x, tz))
  x <- trimws(as.character(x))
  x[x %in% c("", "NA", "NaN", "null", "NULL")] <- NA
  out <- rep(NA_real_, length(x))
  # Excel serials delivered as text
  num <- !is.na(x) & grepl("^[0-9]{5}([.,][0-9]+)?$", x)
  if (any(num)) out[num] <- as.numeric(from_excel_serial(as.numeric(sub(",", ".", x[num])), tz))
  # explicit offsets: Z or +hh:mm
  off <- !num & !is.na(x) & grepl("(Z|[+-][0-9]{2}:?[0-9]{2})$", x)
  if (any(off)) out[off] <- parse_with_offset(x[off])
  todo <- which(!num & !off & !is.na(x))
  for (f in formats) {
    if (!length(todo)) break
    p <- as.POSIXct(x[todo], format = f, tz = tz)
    ok <- !is.na(p)
    out[todo[ok]] <- as.numeric(p[ok])
    todo <- todo[!ok]
  }
  res <- as.POSIXct(out, origin = "1970-01-01", tz = "UTC")
  if (identical(tz, "Europe/Berlin")) res <- fix_dst_fallback(res)
  res
}

#' @rdname parse_time
#' @export
default_time_formats <- function() {
  c("%Y-%m-%d %H:%M:%OS", "%Y-%m-%d %H:%M", "%Y-%m-%dT%H:%M:%OS", "%Y-%m-%dT%H:%M",
    "%d.%m.%Y %H:%M:%OS", "%d.%m.%Y %H:%M", "%d.%m.%y %H:%M", "%d/%m/%Y %H:%M:%OS",
    "%d/%m/%Y %H:%M", "%Y/%m/%d %H:%M", "%Y%m%d%H%M", "%Y-%m-%d", "%d.%m.%Y", "%d.%m.%y",
    "%d/%m/%Y", "%Y/%m/%d", "%Y%m%d")
}

from_excel_serial <- function(x, tz) {
  clock <- format(as.POSIXct(round(x * 86400), origin = "1899-12-30", tz = "UTC"), "%Y-%m-%d %H:%M:%S")
  clock[is.na(x)] <- NA
  p <- as.POSIXct(clock, tz = tz)
  as.POSIXct(as.numeric(p), origin = "1970-01-01", tz = "UTC")
}

parse_with_offset <- function(x) {
  m <- regmatches(x, regexec("^(.*?)(Z|([+-])([0-9]{2}):?([0-9]{2}))$", x))
  vapply(m, function(g) {
    if (!length(g)) return(NA_real_)
    base <- sub("T", " ", g[2])
    p <- as.POSIXct(base, tz = "UTC", tryFormats = c("%Y-%m-%d %H:%M:%OS", "%Y-%m-%d %H:%M"), optional = TRUE)
    if (is.na(p)) return(NA_real_)
    if (g[3] == "Z") return(as.numeric(p))
    sgn <- if (g[4] == "+") 1 else -1
    as.numeric(p) - sgn * (as.numeric(g[5]) * 3600 + as.numeric(g[6]) * 60)
  }, numeric(1))
}

# end of daylight saving time: the hour 02:00-03:00 occurs twice. Records
# after a backward jump of up to one hour belong to the second occurrence.
fix_dst_fallback <- function(t) {
  v <- as.numeric(t)
  d <- diff(v)
  jumps <- which(!is.na(d) & d < 0 & d >= -3600)
  for (i in jumps) {
    j <- i + 1
    while (j <= length(v) && !is.na(v[j]) && v[j] <= v[i]) { v[j] <- v[j] + 3600; j <- j + 1 }
  }
  as.POSIXct(v, origin = "1970-01-01", tz = "UTC")
}

#' Correct logger clock drift
#'
#' @param time POSIXct logger times
#' @param sync data frame with columns `logger` and `true` (POSIXct) from
#'   synchronisation checks; the offset is interpolated linearly and held
#'   constant outside the checks
#' @return corrected POSIXct
#' @export
correct_clock_drift <- function(time, sync) {
  off <- as.numeric(sync$true) - as.numeric(sync$logger)
  o <- stats::approx(as.numeric(sync$logger), off, xout = as.numeric(time), rule = 2)$y
  as.POSIXct(as.numeric(time) + o, origin = "1970-01-01", tz = "UTC")
}

#' Parse numbers in German or international notation
#'
#' Handles decimal commas, thousands separators, units in the cell
#' ("12,5 cm"), common missing-value codes and `-999`-style fill values.
#'
#' @param x vector
#' @param na_codes numeric codes that mean "missing"
#' @return numeric vector
#' @examples
#' parse_number(c("12,5", "1.234,5", "3.5 cm", "k.A.", "-999"))
#' @export
parse_number <- function(x, na_codes = c(-999, -9999, -99999)) {
  if (is.numeric(x)) { x[x %in% na_codes] <- NA; return(as.numeric(x)) }
  x <- trimws(as.character(x))
  na_tok <- c("", "na", "n.a.", "n/a", "nan", "k.a.", "k. a.", "-", "--", "?", "#nv", "#n/a", "null", "none", "fehlt")
  x[tolower(x) %in% na_tok] <- NA
  m <- regmatches(x, regexpr("[-+]?[0-9][0-9., ]*([eE][-+]?[0-9]+)?", x))
  out <- rep(NA_real_, length(x))
  has <- !is.na(x) & grepl("[0-9]", x)
  out[has] <- vapply(m, normalise_number, numeric(1))
  out[out %in% na_codes] <- NA
  out
}

normalise_number <- function(s) {
  s <- gsub(" ", "", s)
  exp <- ""
  if (grepl("[eE]", s)) { exp <- sub("^[^eE]*", "", s); s <- sub("[eE].*$", "", s) }
  nd <- lengths(regmatches(s, gregexpr("\\.", s))); nc <- lengths(regmatches(s, gregexpr(",", s)))
  if (nd > 0 && nc > 0) {
    if (regexpr(",[^,]*$", s) > regexpr("\\.[^.]*$", s)) s <- gsub(",", ".", gsub("\\.", "", s))
    else s <- gsub(",", "", s)
  } else if (nc > 1) s <- gsub(",", "", s)
  else if (nc == 1) s <- sub(",", ".", s)
  else if (nd > 1) s <- gsub("\\.", "", s)
  suppressWarnings(as.numeric(paste0(s, exp)))
}

#' Clean column names
#'
#' Lower case ASCII with underscores; umlauts become ae, oe, ue, ss.
#' @param x character
#' @return character
#' @export
clean_names <- function(x) {
  x <- as.character(x)
  lat <- !is.na(x) & Encoding(x) == "latin1"
  x[lat] <- iconv(x[lat], "latin1", "UTF-8")
  from <- c("\u00e4", "\u00f6", "\u00fc", "\u00c4", "\u00d6", "\u00dc", "\u00df", "\u00b0", "\u00b2", "\u00b3", "%")
  to <- c("ae", "oe", "ue", "Ae", "Oe", "Ue", "ss", "deg", "2", "3", "pct")
  for (i in seq_along(from)) x <- gsub(from[i], to[i], x, fixed = TRUE, useBytes = TRUE)
  x <- iconv(x, from = "UTF-8", to = "ASCII//TRANSLIT", sub = "")
  x <- tolower(trimws(x))
  x <- gsub("[^a-z0-9]+", "_", x)
  x <- gsub("^_+|_+$", "", x)
  x[x == ""] <- "spalte"
  make.unique(x, sep = "_")
}

#' Parse coordinates in degrees, minutes and seconds
#'
#' @param x character such as `51 04 30.5 N`, `51°04'30.5"`, `51,0754`
#' @return decimal degrees
#' @export
parse_dms <- function(x) {
  x <- trimws(as.character(x))
  vapply(x, function(s) {
    if (is.na(s) || s == "") return(NA_real_)
    neg <- grepl("[SWsw]$", s) || grepl("^-", s)
    nums <- regmatches(s, gregexpr("[0-9]+([.,][0-9]+)?", s))[[1]]
    nums <- as.numeric(sub(",", ".", nums))
    if (!length(nums)) return(NA_real_)
    v <- nums[1] + (if (length(nums) > 1) nums[2] / 60 else 0) + (if (length(nums) > 2) nums[3] / 3600 else 0)
    if (neg) -abs(v) else v
  }, numeric(1), USE.NAMES = FALSE)
}

#' Harmonise codes and names with a lookup table
#'
#' @param x character
#' @param map named character vector or list: names are accepted spellings,
#'   values the standard term; matching ignores case and spaces
#' @return list with `value` (standardised, `NA` if unknown) and `unknown`
#' @export
harmonize_codes <- function(x, map = tree_species_map()) {
  key <- function(z) gsub("[^a-z0-9]", "", tolower(iconv(z, to = "ASCII//TRANSLIT", sub = "")))
  m <- unlist(map)
  lut <- stats::setNames(unname(m), key(names(m)))
  lut <- c(lut, stats::setNames(unname(m), key(unname(m))))
  v <- unname(lut[key(x)])
  list(value = v, unknown = unique(x[!is.na(x) & is.na(v)]))
}

#' Default lookup for the main tree species of the Hainich
#' @return named character vector
#' @export
tree_species_map <- function() {
  c(Bu = "Fagus sylvatica", Rotbuche = "Fagus sylvatica", Buche = "Fagus sylvatica",
    Es = "Fraxinus excelsior", Esche = "Fraxinus excelsior",
    BAh = "Acer pseudoplatanus", Bergahorn = "Acer pseudoplatanus",
    SAh = "Acer platanoides", Spitzahorn = "Acer platanoides",
    FAh = "Acer campestre", Feldahorn = "Acer campestre",
    HBu = "Carpinus betulus", Hainbuche = "Carpinus betulus",
    SEi = "Quercus robur", Stieleiche = "Quercus robur",
    TEi = "Quercus petraea", Traubeneiche = "Quercus petraea",
    WLi = "Tilia cordata", Winterlinde = "Tilia cordata",
    SLi = "Tilia platyphyllos", Sommerlinde = "Tilia platyphyllos",
    BUl = "Ulmus glabra", Bergulme = "Ulmus glabra",
    Ki = "Prunus avium", Vogelkirsche = "Prunus avium",
    Els = "Sorbus torminalis", Elsbeere = "Sorbus torminalis")
}
