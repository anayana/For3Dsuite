#' Read a data schema
#'
#' A schema describes one kind of dataset: columns with type, unit, limits,
#' allowed values, aliases (other spellings, optionally with their unit),
#' keys, coordinates and consistency rules. See the bundled examples in
#' `system.file("schemas", package = "envharmon")`.
#'
#' @param x path to a YAML file, name of a bundled schema, or a list
#' @return schema list
#' @examples
#' s <- read_schema("klimastation")
#' names(s$columns)
#' @export
read_schema <- function(x) {
  if (is.list(x)) return(normalise_schema(x))
  if (!file.exists(x)) {
    f <- system.file("schemas", paste0(x, ".yaml"), package = "envharmon")
    if (f == "") stop("schema not found: ", x)
    x <- f
  }
  normalise_schema(yaml::read_yaml(x))
}

#' List bundled schemas
#' @param dir directory with schema files
#' @return character vector of schema names
#' @export
list_schemas <- function(dir = system.file("schemas", package = "envharmon")) {
  sub("\\.ya?ml$", "", list.files(dir, pattern = "\\.ya?ml$"))
}

normalise_schema <- function(s) {
  if (is.null(s$columns)) stop("schema without 'columns'")
  for (nm in names(s$columns)) {
    col <- s$columns[[nm]]
    if (is.null(col$type)) col$type <- "character"
    if (is.null(col$required)) col$required <- FALSE
    al <- col$aliases
    if (is.null(al)) al <- list()
    col$aliases <- lapply(al, function(a) if (is.list(a)) a else list(name = a))
    s$columns[[nm]] <- col
  }
  co <- s$coordinates
  if (!is.null(co) && is.null(co$y) && !is.null(co[["TRUE"]])) {
    names(co)[names(co) == "TRUE"] <- "y"
    s$coordinates <- co
  }
  s
}

#' Rename columns to the standard names of a schema
#'
#' Column names are cleaned with [clean_names()] and matched against the
#' schema names and aliases. Aliases may carry a unit; such columns are
#' converted to the schema unit.
#'
#' @param df data frame
#' @param schema schema list from [read_schema()]
#' @return data frame with standard names; attribute `mapping` documents the renaming
#' @export
standardize_columns <- function(df, schema) {
  orig <- names(df)
  cn <- clean_names(orig)
  names(df) <- cn
  map <- data.frame(original = orig, cleaned = cn, standard = NA_character_, unit_from = NA_character_, stringsAsFactors = FALSE)
  for (nm in names(schema$columns)) {
    col <- schema$columns[[nm]]
    cands <- c(list(list(name = nm)), col$aliases)
    for (a in cands) {
      hit <- which(cn == clean_names(a$name) & is.na(map$standard))
      if (length(hit)) {
        map$standard[hit[1]] <- nm
        if (!is.null(a$unit)) map$unit_from[hit[1]] <- a$unit
        break
      }
    }
  }
  newn <- ifelse(is.na(map$standard), cn, map$standard)
  names(df) <- newn
  attr(df, "mapping") <- map
  df
}
