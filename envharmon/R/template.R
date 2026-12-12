#' Write an Excel entry template for a schema
#'
#' The template has the standard column names, cell checks for limits and
#' allowed values (as drop-down lists), notes with unit and limits, and a
#' sheet with explanations. Data entered this way already passes most
#' checks of [validate_table()]. Needs the package openxlsx.
#'
#' @param schema schema list or name
#' @param file path of the `.xlsx` file
#' @param rows number of rows prepared with cell checks
#' @return path, invisibly
#' @export
write_template <- function(schema, file, rows = 2000) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) stop("package openxlsx is needed for templates")
  if (!is.list(schema)) schema <- read_schema(schema)
  cols <- schema$columns
  wb <- openxlsx::createWorkbook()
  openxlsx::addWorksheet(wb, "Daten")
  openxlsx::addWorksheet(wb, "Hinweise")
  openxlsx::addWorksheet(wb, "Listen")
  openxlsx::writeData(wb, "Daten", as.data.frame(matrix(nrow = 0, ncol = length(cols), dimnames = list(NULL, names(cols)))))
  hs <- openxlsx::createStyle(textDecoration = "bold", fgFill = "#E6F0EA", border = "bottom")
  openxlsx::addStyle(wb, "Daten", hs, rows = 1, cols = seq_along(cols))
  openxlsx::freezePane(wb, "Daten", firstRow = TRUE)
  openxlsx::setColWidths(wb, "Daten", cols = seq_along(cols), widths = pmax(12, nchar(names(cols)) + 4))
  lc <- 0
  for (j in seq_along(cols)) {
    col <- cols[[j]]
    note <- paste(c(if (!is.null(col$description)) col$description,
                    if (!is.null(col$unit)) paste("Einheit:", col$unit),
                    if (!is.null(col$min) || !is.null(col$max)) paste("Bereich:", ifelse(is.null(col$min), "", col$min), "bis", ifelse(is.null(col$max), "", col$max)),
                    if (isTRUE(col$required)) "Pflichtfeld"), collapse = "\n")
    if (nzchar(note)) openxlsx::writeComment(wb, "Daten", col = j, row = 1, comment = openxlsx::createComment(note, author = "envharmon", visible = FALSE))
    r <- 2:(rows + 1)
    if (col$type %in% c("numeric", "integer") && (!is.null(col$min) || !is.null(col$max))) {
      openxlsx::dataValidation(wb, "Daten", col = j, rows = r, type = if (col$type == "integer") "whole" else "decimal",
                               operator = "between", value = c(if (is.null(col$min)) -1e12 else col$min, if (is.null(col$max)) 1e12 else col$max))
    }
    vals <- if (!is.null(col$allowed)) unlist(col$allowed) else if (identical(col$map, "tree_species")) sort(unique(tree_species_map())) else NULL
    if (length(vals)) {
      lc <- lc + 1
      openxlsx::writeData(wb, "Listen", data.frame(v = vals, stringsAsFactors = FALSE), startCol = lc, colNames = FALSE)
      ref <- sprintf("'Listen'!$%s$1:$%s$%d", openxlsx::int2col(lc), openxlsx::int2col(lc), length(vals))
      # openxlsx 4.2.x warns about an unused sprintf argument for list validations
      suppressWarnings(openxlsx::dataValidation(wb, "Daten", col = j, rows = r, type = "list", value = ref))
    }
    if (col$type %in% c("date", "datetime")) {
      ds <- openxlsx::createStyle(numFmt = if (col$type == "date") "DD.MM.YYYY" else "DD.MM.YYYY HH:MM")
      openxlsx::addStyle(wb, "Daten", ds, rows = r, cols = j)
    }
  }
  info <- data.frame(
    Spalte = names(cols),
    Typ = vapply(cols, function(c) c$type, ""),
    Einheit = vapply(cols, function(c) if (is.null(c$unit)) "" else c$unit, ""),
    Minimum = vapply(cols, function(c) if (is.null(c$min)) "" else as.character(c$min), ""),
    Maximum = vapply(cols, function(c) if (is.null(c$max)) "" else as.character(c$max), ""),
    Pflicht = ifelse(vapply(cols, function(c) isTRUE(c$required), TRUE), "ja", "nein"),
    Beschreibung = vapply(cols, function(c) if (is.null(c$description)) "" else c$description, ""),
    stringsAsFactors = FALSE)
  openxlsx::writeData(wb, "Hinweise", data.frame(Hinweis = c(
    paste("Vorlage f\u00fcr:", if (is.null(schema$title)) schema$name else schema$title),
    "Bitte nur das Blatt 'Daten' ausf\u00fcllen, Spaltennamen nicht \u00e4ndern.",
    "Dezimalzahlen mit Komma oder Punkt, Datum als TT.MM.JJJJ.")), colNames = FALSE)
  openxlsx::writeData(wb, "Hinweise", info, startRow = 5)
  openxlsx::addStyle(wb, "Hinweise", hs, rows = 5, cols = seq_len(ncol(info)))
  openxlsx::setColWidths(wb, "Hinweise", cols = seq_len(ncol(info)), widths = "auto")
  openxlsx::sheetVisibility(wb)[3] <- "hidden"
  openxlsx::saveWorkbook(wb, file, overwrite = TRUE)
  invisible(file)
}
