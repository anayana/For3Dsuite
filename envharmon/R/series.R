#' Quality and processing flags
#'
#' Every value carries one flag. Raw values are always kept in a separate
#' column; the flag describes the state of the corrected value.
#'
#' \describe{
#'   \item{0 ok}{passed all checks, unchanged}
#'   \item{1 suspect}{failed a soft check, value kept}
#'   \item{2 bad}{failed a hard check, value removed}
#'   \item{3 corrected}{changed by a deterministic correction (units, drift, break adjustment)}
#'   \item{4 filled_interp}{short gap filled by interpolation}
#'   \item{5 filled_model}{gap filled by a model (diurnal cycle, regression on neighbours)}
#'   \item{9 missing}{no value}
#' }
#' @export
eh_flags <- c(ok = 0L, suspect = 1L, bad = 2L, corrected = 3L,
              filled_interp = 4L, filled_model = 5L, missing = 9L)

#' Translate flag codes into labels
#' @param f integer flag codes
#' @return character labels
#' @export
flag_label <- function(f) names(eh_flags)[match(f, eh_flags)]

#' Create a harmonisation series
#'
#' A series is a data frame with the columns `time` (POSIXct, UTC),
#' `value` (corrected), `raw` (as delivered), `flag` and `unc`
#' (uncertainty of filled values) plus a processing log.
#'
#' @param time POSIXct vector (use [parse_time()] first)
#' @param value numeric vector
#' @param name variable name
#' @param unit unit string
#' @return object of class `eh_series`
#' @export
eh_series <- function(time, value, name = "value", unit = NA_character_) {
  stopifnot(length(time) == length(value))
  value <- as.numeric(value)
  s <- data.frame(time = as.POSIXct(time, tz = "UTC"), value = value, raw = value,
                  flag = ifelse(is.na(value), 9L, 0L), unc = ifelse(is.na(value), NA_real_, 0))
  attr(s, "eh") <- list(name = name, unit = unit, log = empty_log())
  class(s) <- c("eh_series", "data.frame")
  s
}

empty_log <- function() {
  data.frame(variable = character(), step = character(), method = character(),
             n = integer(), details = character(), at = character(),
             actor = character(), description = character(), software = character(),
             stringsAsFactors = FALSE)
}

log_row <- function(variable, step, method, n, details = "", actor = "automatisch") {
  data.frame(variable = variable, step = step, method = method, n = as.integer(n), details = details,
             at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), actor = actor,
             description = method_text(method), software = software_version(), stringsAsFactors = FALSE)
}

software_version <- function() paste0("envharmon ", utils::packageVersion("envharmon"))

#' Append an entry to the processing log
#'
#' Every entry records what was done (`step`, `method`, a German
#' description), how (`details` with the parameters), how many values were
#' affected, who did it (`actor`: "automatisch" or the name of a person),
#' when, and with which software version.
#'
#' @param s an `eh_series`
#' @param step processing step
#' @param method method name
#' @param n number of affected values
#' @param details free text with parameters or reasons
#' @param actor "automatisch" or the person who decided
#' @return the series with updated log
#' @export
add_log <- function(s, step, method, n, details = "", actor = "automatisch") {
  a <- attr(s, "eh")
  a$log <- rbind(a$log, log_row(a$name, step, method, n, details, actor))
  attr(s, "eh") <- a
  s
}

add_event <- function(s, time, label) {
  if (!length(time)) return(s)
  a <- attr(s, "eh")
  a$events <- rbind(a$events, data.frame(variable = a$name, time = as.POSIXct(time, tz = "UTC"), label = label,
                                         stringsAsFactors = FALSE))
  attr(s, "eh") <- a
  s
}

#' Processing log of a series
#' @param s an `eh_series`
#' @return data frame
#' @export
eh_log <- function(s) attr(s, "eh")$log

#' @export
print.eh_series <- function(x, ...) {
  a <- attr(x, "eh")
  cat("<eh_series> ", a$name, if (!is.na(a$unit)) paste0(" [", a$unit, "]"), "\n", sep = "")
  cat(nrow(x), "values from", format(min(x$time, na.rm = TRUE)), "to", format(max(x$time, na.rm = TRUE)), "UTC\n")
  tab <- table(factor(flag_label(x$flag), levels = names(eh_flags)))
  print(tab[tab > 0])
  cat(nrow(a$log), "processing steps (see eh_log())\n")
  invisible(x)
}

#' Flag summary of a series
#' @param s an `eh_series`
#' @return named integer vector (counts per flag label)
#' @export
flag_summary <- function(s) {
  tab <- table(factor(flag_label(s$flag), levels = names(eh_flags)))
  stats::setNames(as.integer(tab), names(tab))
}

# keep the more severe quality result; missing stays missing
merge_qc_flag <- function(old, new) {
  out <- old
  up <- new > 0L & old %in% c(0L, 1L, 3L) & new > old
  up[is.na(up)] <- FALSE
  out[up] <- new[up]
  out
}

set_bad <- function(s, idx, step, method, details = "") {
  idx <- which(idx & !is.na(s$value))
  if (length(idx)) {
    s$value[idx] <- NA
    s$flag[idx] <- 2L
  }
  add_log(s, step, method, length(idx), details)
}

set_suspect <- function(s, idx, step, method, details = "") {
  idx <- which(idx & !is.na(s$value) & s$flag %in% c(0L, 3L))
  if (length(idx)) s$flag[idx] <- 1L
  add_log(s, step, method, length(idx), details)
}

time_step <- function(time) {
  d <- diff(as.numeric(time))
  d <- d[is.finite(d) & d > 0]
  if (!length(d)) return(NA_real_)
  stats::median(d)
}
