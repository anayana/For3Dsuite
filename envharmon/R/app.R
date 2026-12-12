#' Start the upload and check app
#'
#' A small web app (Shiny): upload a CSV or Excel file, choose the kind of
#' data, see the check results, download the report, the cleaned data or
#' an empty Excel template. Needs the packages shiny, readxl and openxlsx.
#'
#' @param schema_dir folder with schema files
#' @param ... passed to [shiny::runApp()], e.g. `host`, `port`
#' @return runs the app
#' @export
run_app <- function(schema_dir = system.file("schemas", package = "envharmon"), ...) {
  if (!requireNamespace("shiny", quietly = TRUE)) stop("package shiny is needed")
  options(envharmon.schema_dir = schema_dir)
  shiny::runApp(system.file("app", package = "envharmon"), ...)
}
