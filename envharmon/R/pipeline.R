#' Harmonise one variable of a time series according to its schema settings
#'
#' Order of steps: regular time grid, physical limits, spike, step and
#' persistence tests, climatology, neighbour check, drift correction,
#' break detection and adjustment, gap filling. Every step is logged.
#'
#' @param time POSIXct (UTC)
#' @param value numeric
#' @param name variable name
#' @param col column settings from the schema (`min`, `max`, `qc`, `fill`)
#' @param ref optional reference values (neighbour) aligned with `time`
#' @param cal optional data frame with `time` and `offset` of calibration checks
#' @param step time step (seconds or string); `NULL` uses the median step
#' @param decisions expert decisions for this variable, see [read_decisions()];
#'   applied after the automatic checks and before drift correction
#' @return `eh_series`; detected breaks, calibration checks and decisions
#'   are kept as events in `attr(, "eh")$events`
#' @export
harmonize_series <- function(time, value, name = "value", col = list(), ref = NULL, cal = NULL, step = NULL, decisions = NULL) {
  s <- eh_series(time, value, name, if (is.null(col$unit)) NA_character_ else col$unit)
  s <- s[order(s$time), ]
  class(s) <- c("eh_series", "data.frame")
  s <- regularize(s, step)
  if (!is.null(ref)) ref <- align_ref(ref, time, s$time)
  q <- if (is.null(col$qc)) list() else col$qc
  if (!is.null(col$min) || !is.null(col$max)) s <- qc_range(s, if (is.null(col$min)) -Inf else col$min, if (is.null(col$max)) Inf else col$max)
  if (!isFALSE(q$spike)) s <- qc_spike(s, width = if (is.null(q$spike_width)) 7 else q$spike_width, nmad = if (is.numeric(q$spike)) q$spike else 6,
                                       ref = ref)
  if (!is.null(q$step)) s <- qc_step(s, q$step)
  if (!isFALSE(q$persistence)) s <- qc_persistence(s, n = if (is.numeric(q$persistence)) q$persistence else 6, ignore = q$persistence_ignore)
  if (isTRUE(q$climatology)) s <- qc_climatology(s)
  if (!is.null(ref) && !isFALSE(q$neighbors)) s <- qc_neighbors(s, ref)
  if (!is.null(decisions) && nrow(decisions)) s <- apply_decisions(s, decisions)
  if (!is.null(cal) && nrow(cal)) s <- add_event(s, cal$time, sprintf("Kalibrierung (Versatz %+.2f)", cal$offset))
  if (!is.null(cal) && nrow(cal)) s <- correct_drift(s, cal$time, cal$offset)
  else if (!is.null(ref) && isTRUE(q$drift)) s <- estimate_drift(s, ref)
  if (!is.null(ref) && !isFALSE(q$breaks)) {
    b <- detect_breaks(s, ref)
    s <- add_log(s, "homogenisation", "detect_snht", nrow(b), if (nrow(b)) paste(format(b$time, "%Y-%m"), collapse = ", ") else "no break")
    if (nrow(b)) {
      s <- add_event(s, b$time, sprintf("Bruch erkannt und angepasst (Versatz %+.2f)", b$shift))
      s <- adjust_breaks(s, b$time, ref)
    }
  }
  f <- if (is.null(col$fill)) list() else col$fill
  if (!isFALSE(f$enabled)) {
    dt <- time_step(s$time)
    s <- fill_gaps(s, "auto", ref = ref,
                   max_interp = if (is.null(f$max_interp)) max(1, round(3 * 3600 / dt)) else f$max_interp,
                   max_diurnal = if (is.null(f$max_diurnal)) round(86400 / dt) else f$max_diurnal,
                   max_regression = if (is.null(f$max_regression)) round(30 * 86400 / dt) else f$max_regression)
  }
  s
}

align_ref <- function(ref, t_ref, t_new) {
  if (length(ref) == length(t_new)) return(ref)
  stats::approx(as.numeric(t_ref), ref, xout = as.numeric(t_new), rule = 1)$y
}

#' Harmonise a station table (several variables) according to a schema
#'
#' @param df data frame as read by [read_any()]
#' @param schema schema list or name; needs `time$column`
#' @param refs named list of reference series (same names as variables),
#'   each a data frame with `time` and `value`
#' @param cal named list of calibration tables (`time`, `offset`)
#' @param decisions expert decisions, see [read_decisions()]
#' @return data frame with `time` and, per variable, the columns
#'   `<var>`, `<var>_raw`, `<var>_flag`, `<var>_unc`; the processing log
#'   is in `attr(, "log")`, the validation report in `attr(, "report")`,
#'   events (breaks, calibrations, decisions) in `attr(, "events")`
#' @export
harmonize_table <- function(df, schema, refs = list(), cal = list(), decisions = NULL) {
  if (!is.list(schema)) schema <- read_schema(schema)
  rep <- validate_table(df, schema)
  d <- attr(rep, "data")
  tcol <- schema$time$column
  if (is.null(tcol) || !(tcol %in% names(d))) stop("schema needs time$column for time series")
  vars <- names(schema$columns)[vapply(schema$columns, function(c) c$type %in% c("numeric", "integer"), TRUE)]
  vars <- intersect(vars, names(d))
  out <- NULL; events <- NULL
  log <- validation_log(rep, schema)
  for (v in vars) {
    r <- refs[[v]]
    rv <- if (is.null(r)) NULL else align_ref(r$value, r$time, d[[tcol]])
    dv <- if (is.null(decisions)) NULL else decisions[decisions$variable == v, , drop = FALSE]
    s <- harmonize_series(d[[tcol]], d[[v]], v, schema$columns[[v]], ref = rv, cal = cal[[v]], step = schema$time$interval, decisions = dv)
    events <- rbind(events, attr(s, "eh")$events)
    part <- data.frame(time = s$time, s$value, s$raw, s$flag, s$unc)
    names(part) <- c("time", v, paste0(v, c("_raw", "_flag", "_unc")))
    out <- if (is.null(out)) part else merge(out, part, by = "time", all = TRUE)
    log <- rbind(log, eh_log(s))
  }
  if (!is.null(schema$rules)) {
    rules <- vapply(schema$rules, function(r) if (is.list(r)) r$rule else r, "")
    v <- qc_consistency(out, rules)
    for (i in unique(v$row)) for (nm in intersect(all.vars(parse(text = v$rule[v$row == i][1])), vars)) {
      fc <- paste0(nm, "_flag"); if (out[[fc]][i] %in% c(0L, 3L)) out[[fc]][i] <- 1L
    }
    log <- rbind(log, log_row("*", "qc", "consistency", nrow(v), paste(rules, collapse = " | ")))
  }
  attr(out, "log") <- log
  attr(out, "report") <- rep
  attr(out, "events") <- events
  out
}

#' Check new files in an inbox and move them on
#'
#' Meant to run regularly (cron, systemd timer) on the server that holds
#' the central storage, e.g. on the Nextcloud folder `Eingang`. For each
#' file the schema is chosen by `file_pattern`. Valid files are harmonised
#' and stored with [document_dataset()] (data, processing log, metadata,
#' profile page, catalogue entry, overview page); the original is archived
#' in `original/`. Invalid files go to `rejected` together with an HTML
#' report.
#'
#' @param inbox folder with new files
#' @param accepted folder for harmonised data (central storage)
#' @param rejected folder for files with errors
#' @param schema_dir folder with schema files
#' @return data frame with one row per processed file
#' @export
process_inbox <- function(inbox, accepted, rejected, schema_dir = system.file("schemas", package = "envharmon")) {
  for (d in c(accepted, rejected, file.path(accepted, "original"))) dir.create(d, recursive = TRUE, showWarnings = FALSE)
  schemas <- lapply(list.files(schema_dir, pattern = "\\.ya?ml$", full.names = TRUE), read_schema)
  files <- list.files(inbox, pattern = "\\.(csv|txt|xlsx|xls)$", full.names = TRUE, ignore.case = TRUE)
  res <- lapply(files, function(f) {
    sc <- Filter(function(s) !is.null(s$file_pattern) && grepl(s$file_pattern, basename(f), ignore.case = TRUE), schemas)
    stem <- tools::file_path_sans_ext(basename(f))
    if (!length(sc)) {
      file.rename(f, file.path(rejected, basename(f)))
      writeLines("Kein passendes Schema gefunden. Bitte den Dateinamen nach Vorgabe w\u00e4hlen.", file.path(rejected, paste0(stem, "_bericht.txt")))
      return(data.frame(file = basename(f), schema = NA, status = "kein Schema", errors = NA, warnings = NA))
    }
    s <- sc[[1]]
    rep <- tryCatch(validate_file(f, s), error = function(e) e)
    if (inherits(rep, "error")) {
      file.rename(f, file.path(rejected, basename(f)))
      writeLines(paste("Datei nicht lesbar:", conditionMessage(rep)), file.path(rejected, paste0(stem, "_bericht.txt")))
      return(data.frame(file = basename(f), schema = s$name, status = "nicht lesbar", errors = NA, warnings = NA))
    }
    ne <- sum(rep$severity == "error"); nw <- sum(rep$severity == "warning")
    if (ne > 0) {
      write_report(rep, file.path(rejected, paste0(stem, "_bericht")))
      file.rename(f, file.path(rejected, basename(f)))
      return(data.frame(file = basename(f), schema = s$name, status = "abgelehnt", errors = ne, warnings = nw))
    }
    started <- Sys.time()
    data <- if (!is.null(s$time$column)) harmonize_table(read_any(f), s) else harmonize_records(read_any(f), s)
    arch <- file.path(accepted, "original", basename(f))
    file.rename(f, arch)
    document_dataset(data, stem, s, accepted, inputs = c(rohdaten = arch), meta = list(source = basename(f)), started = started)
    data.frame(file = basename(f), schema = s$name, status = "\u00fcbernommen", errors = 0, warnings = nw)
  })
  if (!length(res)) return(data.frame(file = character(), schema = character(), status = character(), errors = integer(), warnings = integer()))
  do.call(rbind, res)
}
