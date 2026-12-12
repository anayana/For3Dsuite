library(shiny)
library(envharmon)

schema_dir <- getOption("envharmon.schema_dir", system.file("schemas", package = "envharmon"))
schemas <- sub("\\.ya?ml$", "", list.files(schema_dir, pattern = "\\.ya?ml$"))
titles <- vapply(schemas, function(s) { x <- read_schema(file.path(schema_dir, paste0(s, ".yaml"))); if (is.null(x$title)) s else x$title }, "")

ui <- fluidPage(
  tags$head(tags$style(HTML("body{font-family:Arial,sans-serif;color:#1f2933} .ok{color:#2f6b4f;font-weight:bold} .bad{color:#b42318;font-weight:bold} h2{margin-top:8px}"))),
  titlePanel("Daten pr\u00fcfen und abgeben"),
  sidebarLayout(
    sidebarPanel(
      selectInput("schema", "Art der Daten", choices = stats::setNames(schemas, titles)),
      fileInput("file", "Datei (CSV oder Excel)", accept = c(".csv", ".txt", ".xlsx", ".xls"), buttonLabel = "Ausw\u00e4hlen", placeholder = "keine Datei"),
      downloadButton("template", "Leere Excel-Vorlage"),
      tags$hr(),
      downloadButton("report", "Pr\u00fcfbericht (HTML)"),
      downloadButton("clean", "Bereinigte Daten (CSV)")
    ),
    mainPanel(
      uiOutput("status"),
      h3("Meldungen"),
      tableOutput("findings"),
      h3("Vorschau der gelesenen Daten"),
      tableOutput("preview")
    )
  )
)

server <- function(input, output, session) {
  schema <- reactive(read_schema(file.path(schema_dir, paste0(input$schema, ".yaml"))))
  report <- reactive({
    req(input$file)
    rep <- validate_table(read_any(input$file$datapath), schema())
    attr(rep, "file") <- input$file$name
    rep
  })
  output$status <- renderUI({
    req(report())
    n <- table(factor(report()$severity, levels = c("error", "warning", "info")))
    if (n[["error"]] == 0) p(class = "ok", sprintf("Keine Fehler (%d Warnungen). Die Datei kann abgegeben werden.", n[["warning"]]))
    else p(class = "bad", sprintf("%d Fehler, %d Warnungen. Bitte korrigieren und erneut pr\u00fcfen.", n[["error"]], n[["warning"]]))
  })
  output$findings <- renderTable({
    r <- as.data.frame(report())
    if (!nrow(r)) return(data.frame(Meldung = "keine"))
    r$severity <- c(error = "Fehler", warning = "Warnung", info = "Hinweis")[r$severity]
    names(r) <- c("Zeile", "Spalte", "Pr\u00fcfung", "Art", "Meldung", "Wert")
    utils::head(r, 300)
  })
  output$preview <- renderTable({
    d <- attr(report(), "data")
    tc <- vapply(d, inherits, logical(1), "POSIXct")
    d[tc] <- lapply(d[tc], format, "%d.%m.%Y %H:%M", tz = "UTC")
    utils::head(d, 15)
  })
  output$template <- downloadHandler(
    filename = function() paste0("vorlage_", input$schema, ".xlsx"),
    content = function(file) write_template(schema(), file))
  output$report <- downloadHandler(
    filename = function() paste0(tools::file_path_sans_ext(input$file$name), "_bericht.html"),
    content = function(file) { p <- write_report(report(), tempfile()); file.copy(p[["html"]], file) })
  output$clean <- downloadHandler(
    filename = function() paste0(tools::file_path_sans_ext(input$file$name), "_bereinigt.csv"),
    content = function(file) {
      d <- attr(report(), "data")
      tc <- vapply(d, inherits, logical(1), "POSIXct")
      d[tc] <- lapply(d[tc], format, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
      utils::write.csv(d, file, row.names = FALSE, fileEncoding = "UTF-8", na = "")
    })
}

shinyApp(ui, server)
