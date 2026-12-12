#' Plain-language description of a processing method
#'
#' Used in the processing log, the dataset profile and the lineage of the
#' ISO metadata, so that every change can be read without knowing the code.
#'
#' @param method method name as written in the log
#' @return character (German)
#' @export
method_text <- function(method) {
  tab <- c(
    regularize = "Zeitraster vereinheitlicht: doppelte Zeitstempel gemittelt, fehlende Zeitpunkte eingef\u00fcgt",
    range = "Grenzwertpr\u00fcfung: physikalisch unm\u00f6gliche Werte entfernt",
    spike = "Ausrei\u00dfertest (Hampel-Filter)",
    spike_bad = "Ausrei\u00dfertest (Hampel-Filter): starke Ausrei\u00dfer entfernt",
    spike_suspect = "Ausrei\u00dfertest (Hampel-Filter): auff\u00e4llige Werte markiert",
    step = "Sprungtest: unplausibel gro\u00dfe \u00c4nderung zwischen zwei Zeitpunkten markiert",
    persistence = "H\u00e4ngertest: gleichbleibende Werte markiert",
    persistence_bad = "H\u00e4ngertest: lange gleichbleibende Werte (h\u00e4ngender Sensor) entfernt",
    climatology = "Klimatologie: f\u00fcr den Monat extreme Werte markiert",
    neighbors = "Nachbarstation: starke Abweichung von der robusten Regression markiert",
    consistency = "Logikpr\u00fcfung: Regel verletzt, Werte markiert",
    calibration_linear = "Sensordrift korrigiert: Versatz aus Kalibrierprotokoll, linear zwischen den Terminen",
    calibration_spline = "Sensordrift korrigiert: Versatz aus Kalibrierprotokoll, Spline zwischen den Terminen",
    reference_loess = "Sensordrift korrigiert: gegl\u00e4ttete Differenz zur Nachbarstation (LOESS)",
    detect_snht = "Bruchsuche gegen Nachbarstation (SNHT, Pettitt)",
    adjust = "Bruchanpassung",
    adjust_mean = "Bruch angepasst: Mittelwert an das j\u00fcngste Segment angeglichen",
    adjust_quantile = "Bruch angepasst: Verteilung (Quantile) an das j\u00fcngste Segment angeglichen",
    network_anova = "Netz-Homogenisierung: Br\u00fcche gegen Referenz aus Nachbarstationen (SNHT), Anpassung mit gemeinsamem ANOVA-Modell des Netzes (Caussinus und Mestre 2004)",
    network_anova_fill = "Netz-Homogenisierung: einzelne Ausrei\u00dfer gegen die Referenz ersetzt",
    climatol = "Netz-Homogenisierung mit climatol (Guijarro): Br\u00fcche (SNHT) gesucht und angepasst",
    climatol_fill = "Netz-Homogenisierung mit climatol: fehlende Werte und Ausrei\u00dfer gesch\u00e4tzt",
    linear = "L\u00fccke gef\u00fcllt: lineare Interpolation",
    spline = "L\u00fccke gef\u00fcllt: Spline-Interpolation",
    diurnal = "L\u00fccke gef\u00fcllt: mittlerer Tagesgang der Umgebung",
    regression = "L\u00fccke gef\u00fcllt: Regression auf Nachbarstation (gleitendes Fenster)",
    auto = "L\u00fcckenf\u00fcllung",
    confirm = "Fachliche Entscheidung: Wert best\u00e4tigt (Rohwert gilt)",
    reject = "Fachliche Entscheidung: Wert verworfen",
    replace = "Fachliche Entscheidung: Wert ersetzt",
    validate = "Formale Pr\u00fcfung nach Schema: Spaltennamen, Einheiten, Zahlen, Datum, Codes",
    coordinates = "Koordinaten vereinheitlicht: Bezugssystem erkannt, nach ETRS89/UTM 32 umgerechnet",
    unit_conversion = "Einheit umgerechnet",
    geometry_repair = "Ung\u00fcltige Geometrien repariert",
    crs_missing = "Bezugssystem fehlt (bitte pr\u00fcfen)",
    transform = "In ETRS89/UTM 32 umgerechnet",
    clean_names = "Spaltennamen vereinheitlicht",
    raster_project = "Auf gemeinsames Raster umgerechnet (Bezugssystem, Aufl\u00f6sung)")
  out <- unname(tab[method])
  out[is.na(out)] <- method[is.na(out)]
  out
}

#' Read expert decisions on flagged values
#'
#' A decision file is kept by the person responsible for a dataset. Each
#' row covers one variable and a time span (or a single time) and says what
#' to do with the values in it: `bestaetigen` (the raw value is right, keep
#' it), `verwerfen` (remove it) or `ersetzen` (use `wert`). Name and reason
#' are required and end up in the processing log and the metadata.
#'
#' Columns: `variable`, `von`, `bis` (optional), `aktion`, `wert`
#' (for `ersetzen`), `person`, `begruendung`, `datum`.
#'
#' @param file CSV or Excel file, or a data frame
#' @return data frame with parsed times
#' @export
read_decisions <- function(file) {
  d <- if (is.data.frame(file)) file else read_any(file)
  names(d) <- clean_names(names(d))
  need <- c("variable", "von", "aktion", "person", "begruendung")
  miss <- setdiff(need, names(d))
  if (length(miss)) stop("decision file lacks column(s): ", paste(miss, collapse = ", "))
  if (is.null(d$bis)) d$bis <- d$von
  d$bis[is.na(d$bis) | d$bis == ""] <- d$von[is.na(d$bis) | d$bis == ""]
  if (is.null(d$wert)) d$wert <- NA
  d$von <- parse_time(d$von, tz = "UTC"); d$bis <- parse_time(d$bis, tz = "UTC")
  d$wert <- parse_number(d$wert)
  d$aktion <- tolower(trimws(d$aktion))
  bad <- !d$aktion %in% c("bestaetigen", "best\u00e4tigen", "verwerfen", "ersetzen")
  if (any(bad)) stop("unknown action(s): ", paste(unique(d$aktion[bad]), collapse = ", "))
  d$aktion[d$aktion == "best\u00e4tigen"] <- "bestaetigen"
  if (any(is.na(d$von))) stop("decision with unreadable time in column 'von'")
  if (any(d$aktion == "ersetzen" & is.na(d$wert))) stop("'ersetzen' needs a value in column 'wert'")
  if (any(!nzchar(trimws(d$person))) || any(!nzchar(trimws(d$begruendung)))) stop("every decision needs 'person' and 'begruendung'")
  d
}

#' Apply expert decisions to a series
#'
#' Applied after the automatic checks and before drift correction, break
#' adjustment and gap filling, so confirmed values are corrected like all
#' others and rejected values are filled like other gaps.
#'
#' @param s an `eh_series`
#' @param decisions result of [read_decisions()], already limited to this variable
#' @return the series
#' @export
apply_decisions <- function(s, decisions) {
  if (is.null(decisions) || !nrow(decisions)) return(s)
  for (i in seq_len(nrow(decisions))) {
    d <- decisions[i, ]
    idx <- which(s$time >= d$von & s$time <= d$bis)
    why <- sprintf("%s bis %s: %s", format(d$von, "%Y-%m-%d %H:%M", tz = "UTC"),
                   format(d$bis, "%Y-%m-%d %H:%M", tz = "UTC"), d$begruendung)
    if (d$aktion == "bestaetigen") {
      idx <- idx[!is.na(s$raw[idx])]
      s$value[idx] <- s$raw[idx]; s$flag[idx] <- 0L; s$unc[idx] <- 0
      s <- add_log(s, "decision", "confirm", length(idx), why, actor = d$person)
    } else if (d$aktion == "verwerfen") {
      s$value[idx] <- NA; s$flag[idx] <- 2L; s$unc[idx] <- NA
      s <- add_log(s, "decision", "reject", length(idx), why, actor = d$person)
    } else {
      s$value[idx] <- d$wert; s$flag[idx] <- 3L; s$unc[idx] <- NA
      s <- add_log(s, "decision", "replace", length(idx), paste0(why, " (Wert ", d$wert, ")"), actor = d$person)
    }
    s <- add_event(s, d$von, paste0("Entscheidung (", d$person, "): ", d$begruendung))
  }
  s
}

#' Compare two versions of a harmonised dataset
#'
#' @param old,new data frames (previous and current version)
#' @param key column that identifies rows (default: first time column, else all rows in order)
#' @return data frame with one row per column: values changed, flags
#'   changed, plus rows added and removed in attribute `rows`
#' @export
compare_versions <- function(old, new, key = NULL) {
  if (is.null(key)) {
    tc <- names(new)[vapply(new, inherits, logical(1), "POSIXct")]
    key <- if (length(tc)) tc[1] else NA
  }
  if (!is.na(key) && key %in% names(old) && key %in% names(new)) {
    ko <- as.character(old[[key]]); kn <- as.character(new[[key]])
    if (inherits(new[[key]], "POSIXct")) {
      kn <- format(new[[key]], "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
      ko <- if (inherits(old[[key]], "POSIXct")) format(old[[key]], "%Y-%m-%dT%H:%M:%SZ", tz = "UTC") else ko
    }
    both <- intersect(kn, ko)
    o <- old[match(both, ko), , drop = FALSE]; n <- new[match(both, kn), , drop = FALSE]
    rows <- c(added = length(setdiff(kn, ko)), removed = length(setdiff(ko, kn)))
  } else {
    m <- min(nrow(old), nrow(new)); o <- old[seq_len(m), , drop = FALSE]; n <- new[seq_len(m), , drop = FALSE]
    rows <- c(added = max(0, nrow(new) - m), removed = max(0, nrow(old) - m))
  }
  cols <- setdiff(intersect(names(o), names(n)), key)
  res <- do.call(rbind, lapply(cols, function(cn) {
    a <- o[[cn]]; b <- n[[cn]]
    if (is.numeric(a) || is.numeric(b)) {
      a <- suppressWarnings(as.numeric(a)); b <- suppressWarnings(as.numeric(b))
      ch <- xor(is.na(a), is.na(b)) | (!is.na(a) & !is.na(b) & abs(a - b) > 1e-9 * pmax(1, abs(a)))
    } else ch <- xor(is.na(a), is.na(b)) | (!is.na(a) & !is.na(b) & as.character(a) != as.character(b))
    data.frame(column = cn, changed = sum(ch), stringsAsFactors = FALSE)
  }))
  if (is.null(res)) res <- data.frame(column = character(), changed = integer())
  res$added_columns <- ""; res$removed_columns <- ""
  attr(res, "rows") <- rows
  attr(res, "columns") <- list(added = setdiff(names(new), names(old)), removed = setdiff(names(old), names(new)))
  res
}

# write a data frame to CSV with ISO times
write_data_csv <- function(d, file) {
  tc <- vapply(d, inherits, logical(1), "POSIXct")
  d[tc] <- lapply(d[tc], format, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  utils::write.csv(d, file, row.names = FALSE, fileEncoding = "UTF-8", na = "")
  invisible(file)
}

file_md5 <- function(f) if (!is.null(f) && length(f) && all(file.exists(f))) unname(tools::md5sum(f)) else rep("", length(f))

#' Write W3C PROV-JSON provenance for one processing run
#'
#' Describes which files were used (raw data, neighbour series,
#' calibration and decision files), which files were produced, by which
#' activity, software and persons. Each file carries its MD5 checksum.
#'
#' @param id dataset identifier
#' @param inputs named character vector of input files (names = role, e.g. `rohdaten`)
#' @param outputs named character vector of produced files
#' @param log processing log
#' @param started,ended POSIXct
#' @param organisation name of the responsible organisation
#' @param file path of the JSON file
#' @return path, invisibly
#' @export
write_provenance <- function(id, inputs, outputs, log, started, ended, organisation, file) {
  ts <- function(t) format(t, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  ent <- function(f, role) list(`prov:label` = basename(f), `prov:type` = role, `eh:md5` = file_md5(f),
                                `eh:bytes` = if (file.exists(f)) file.info(f)$size else NA)
  ins <- inputs[nzchar(inputs)]; outs <- outputs[nzchar(outputs)]
  if (!length(ins)) ins <- c(x = "")[0]
  entity <- c(stats::setNames(Map(ent, ins, names(ins)), sprintf("eh:in_%d", seq_along(ins))),
              stats::setNames(Map(ent, outs, names(outs)), sprintf("eh:out_%d", seq_along(outs))))
  act <- paste0("eh:harmonisierung_", id)
  persons <- setdiff(unique(log$actor), c("automatisch", NA, ""))
  agent <- c(list(`eh:software` = list(`prov:type` = "prov:SoftwareAgent", `prov:label` = software_version()),
                  `eh:organisation` = list(`prov:type` = "prov:Organization", `prov:label` = organisation)),
             stats::setNames(lapply(persons, function(p) list(`prov:type` = "prov:Person", `prov:label` = p)),
                             sprintf("eh:person_%d", seq_along(persons))))
  steps <- log[log$n > 0 | log$step %in% c("decision", "homogenisation"), , drop = FALSE]
  activity <- stats::setNames(list(list(
    `prov:startTime` = ts(started), `prov:endTime` = ts(ended), `prov:label` = "Pr\u00fcfung, Korrektur und Harmonisierung",
    `eh:steps` = lapply(seq_len(nrow(steps)), function(i) as.list(steps[i, c("variable", "method", "description", "n", "details", "actor", "at")])))), act)
  rel <- function(prefix, items) if (length(items)) stats::setNames(items, sprintf("_:%s%d", prefix, seq_along(items))) else structure(list(), names = character())
  prov <- list(
    prefix = list(eh = "urn:envharmon:", prov = "http://www.w3.org/ns/prov#"),
    entity = entity, activity = activity, agent = agent,
    used = rel("u", lapply(sprintf("eh:in_%d", seq_along(ins)), function(e) list(`prov:activity` = act, `prov:entity` = e))),
    wasGeneratedBy = rel("g", lapply(sprintf("eh:out_%d", seq_along(outs)), function(e) list(`prov:entity` = e, `prov:activity` = act))),
    wasAssociatedWith = rel("a", lapply(names(agent), function(a) list(`prov:activity` = act, `prov:agent` = a))),
    wasDerivedFrom = rel("d", unlist(lapply(sprintf("eh:out_%d", seq_along(outs)), function(o)
      lapply(sprintf("eh:in_%d", seq_along(ins)), function(i) list(`prov:generatedEntity` = o, `prov:usedEntity` = i))), recursive = FALSE)))
  writeLines(jsonlite::toJSON(prov, auto_unbox = TRUE, pretty = TRUE, null = "null", na = "null"), file, useBytes = TRUE)
  invisible(file)
}

#' Write ISO 19115/19139 metadata with lineage (INSPIRE style)
#'
#' The record contains identification, contact, keywords, licence, spatial
#' and temporal extent, reference system and the data quality section with
#' lineage: one process step per entry of the processing log (what, how,
#' how many values, who, when) and the raw files as sources with checksums.
#' It can be imported into a metadata catalogue (e.g. GeoNetwork) and
#' passed on to the Geoportal.
#'
#' @param entry catalogue entry from [catalog_entry()]
#' @param log processing log
#' @param sources named character vector of input files
#' @param file path of the XML file
#' @param contact list with `organisation`, `email`
#' @param topic ISO topic category, e.g. `climatologyMeteorologyAtmosphere`, `biota`, `environment`
#' @return path, invisibly
#' @export
write_iso_metadata <- function(entry, log, sources = character(), file, contact = list(organisation = "Nationalpark Hainich", email = ""),
                               topic = "environment") {
  x <- function(s) { s <- gsub("&", "&amp;", as.character(s), fixed = TRUE); s <- gsub("<", "&lt;", s, fixed = TRUE); gsub(">", "&gt;", s, fixed = TRUE) }
  cs <- function(s) sprintf("<gco:CharacterString>%s</gco:CharacterString>", x(s))
  party <- function(org, role, person = NULL) sprintf(
    "<gmd:CI_ResponsibleParty>%s<gmd:organisationName>%s</gmd:organisationName><gmd:contactInfo><gmd:CI_Contact><gmd:address><gmd:CI_Address><gmd:electronicMailAddress>%s</gmd:electronicMailAddress></gmd:CI_Address></gmd:address></gmd:CI_Contact></gmd:contactInfo><gmd:role><gmd:CI_RoleCode codeList=\"http://standards.iso.org/iso/19139/resources/gmxCodelists.xml#CI_RoleCode\" codeListValue=\"%s\">%s</gmd:CI_RoleCode></gmd:role></gmd:CI_ResponsibleParty>",
    if (is.null(person)) "" else sprintf("<gmd:individualName>%s</gmd:individualName>", cs(person)), cs(org), cs(contact$email), role, role)
  now <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S", tz = "UTC")
  day <- substr(now, 1, 10)
  bb <- suppressWarnings(as.numeric(strsplit(if (is.null(entry$bbox_wgs84)) "" else entry$bbox_wgs84, ",")[[1]]))
  ext_geo <- if (length(bb) == 4 && all(is.finite(bb))) sprintf(
    "<gmd:geographicElement><gmd:EX_GeographicBoundingBox><gmd:westBoundLongitude><gco:Decimal>%.6f</gco:Decimal></gmd:westBoundLongitude><gmd:eastBoundLongitude><gco:Decimal>%.6f</gco:Decimal></gmd:eastBoundLongitude><gmd:southBoundLatitude><gco:Decimal>%.6f</gco:Decimal></gmd:southBoundLatitude><gmd:northBoundLatitude><gco:Decimal>%.6f</gco:Decimal></gmd:northBoundLatitude></gmd:EX_GeographicBoundingBox></gmd:geographicElement>",
    bb[1], bb[3], bb[2], bb[4]) else ""
  ext_time <- if (nzchar(entry$time_start)) sprintf(
    "<gmd:temporalElement><gmd:EX_TemporalExtent><gmd:extent><gml:TimePeriod gml:id=\"tp1\"><gml:beginPosition>%s</gml:beginPosition><gml:endPosition>%s</gml:endPosition></gml:TimePeriod></gmd:extent></gmd:EX_TemporalExtent></gmd:temporalElement>",
    x(entry$time_start), x(entry$time_end)) else ""
  kw <- trimws(unlist(strsplit(paste(entry$keywords, collapse = ";"), ";")))
  kw <- unique(c(kw[nzchar(kw)], "Nationalpark Hainich"))
  keywords <- sprintf("<gmd:descriptiveKeywords><gmd:MD_Keywords>%s</gmd:MD_Keywords></gmd:descriptiveKeywords>",
                      paste0("<gmd:keyword>", vapply(kw, cs, ""), "</gmd:keyword>", collapse = ""))
  crs <- sub("^EPSG:", "", entry$crs)
  refsys <- if (nzchar(crs)) sprintf("<gmd:referenceSystemInfo><gmd:MD_ReferenceSystem><gmd:referenceSystemIdentifier><gmd:RS_Identifier><gmd:code>%s</gmd:code><gmd:codeSpace>%s</gmd:codeSpace></gmd:RS_Identifier></gmd:referenceSystemIdentifier></gmd:MD_ReferenceSystem></gmd:referenceSystemInfo>",
                                     cs(paste0("http://www.opengis.net/def/crs/EPSG/0/", crs)), cs("EPSG")) else ""
  steps <- log[log$n > 0 | log$step %in% c("decision", "homogenisation"), , drop = FALSE]
  pstep <- vapply(seq_len(nrow(steps)), function(i) {
    r <- steps[i, ]
    sprintf("<gmd:processStep><gmd:LI_ProcessStep><gmd:description>%s</gmd:description><gmd:rationale>%s</gmd:rationale><gmd:dateTime><gco:DateTime>%s</gco:DateTime></gmd:dateTime><gmd:processor>%s</gmd:processor></gmd:LI_ProcessStep></gmd:processStep>",
            cs(sprintf("%s: %s (%d Werte betroffen)", r$variable, r$description, r$n)), cs(paste0(r$details, "; ", r$software)),
            sub("Z$", "", r$at), party(contact$organisation, "processor", if (r$actor == "automatisch") "automatisch (envharmon)" else r$actor))
  }, "")
  src <- vapply(seq_along(sources), function(i) sprintf("<gmd:source><gmd:LI_Source><gmd:description>%s</gmd:description></gmd:LI_Source></gmd:source>",
                                                          cs(sprintf("%s: %s (MD5 %s)", names(sources)[i], basename(sources[i]), file_md5(sources[i])))), "")
  statement <- paste0("Rohdaten unver\u00e4ndert archiviert. Gepr\u00fcft, korrigiert und harmonisiert mit ", software_version(),
                      ". Jeder Wert tr\u00e4gt ein Qualit\u00e4tskennzeichen (0 gepr\u00fcft, 1 verd\u00e4chtig, 2 entfernt, 3 korrigiert, 4 interpoliert, 5 modelliert, 9 fehlt). Anteile: ",
                      entry$quality, ".")
  xml <- paste0(
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n",
    "<gmd:MD_Metadata xmlns:gmd=\"http://www.isotc211.org/2005/gmd\" xmlns:gco=\"http://www.isotc211.org/2005/gco\" xmlns:gml=\"http://www.opengis.net/gml/3.2\" xmlns:xlink=\"http://www.w3.org/1999/xlink\">\n",
    "<gmd:fileIdentifier>", cs(entry$id), "</gmd:fileIdentifier>\n",
    "<gmd:language><gmd:LanguageCode codeList=\"http://www.loc.gov/standards/iso639-2/\" codeListValue=\"ger\">ger</gmd:LanguageCode></gmd:language>\n",
    "<gmd:characterSet><gmd:MD_CharacterSetCode codeList=\"http://standards.iso.org/iso/19139/resources/gmxCodelists.xml#MD_CharacterSetCode\" codeListValue=\"utf8\">utf8</gmd:MD_CharacterSetCode></gmd:characterSet>\n",
    "<gmd:hierarchyLevel><gmd:MD_ScopeCode codeList=\"http://standards.iso.org/iso/19139/resources/gmxCodelists.xml#MD_ScopeCode\" codeListValue=\"dataset\">dataset</gmd:MD_ScopeCode></gmd:hierarchyLevel>\n",
    "<gmd:contact>", party(contact$organisation, "pointOfContact"), "</gmd:contact>\n",
    "<gmd:dateStamp><gco:Date>", day, "</gco:Date></gmd:dateStamp>\n",
    "<gmd:metadataStandardName>", cs("ISO 19115:2003/19139"), "</gmd:metadataStandardName>\n",
    "<gmd:metadataStandardVersion>", cs("1.0"), "</gmd:metadataStandardVersion>\n",
    refsys, "\n",
    "<gmd:identificationInfo><gmd:MD_DataIdentification>\n",
    "<gmd:citation><gmd:CI_Citation><gmd:title>", cs(entry$title), "</gmd:title>",
    "<gmd:date><gmd:CI_Date><gmd:date><gco:Date>", day, "</gco:Date></gmd:date><gmd:dateType><gmd:CI_DateTypeCode codeList=\"http://standards.iso.org/iso/19139/resources/gmxCodelists.xml#CI_DateTypeCode\" codeListValue=\"revision\">revision</gmd:CI_DateTypeCode></gmd:dateType></gmd:CI_Date></gmd:date>",
    "<gmd:edition>", cs(paste("Version", entry$version)), "</gmd:edition>",
    "<gmd:identifier><gmd:MD_Identifier><gmd:code>", cs(entry$id), "</gmd:code></gmd:MD_Identifier></gmd:identifier></gmd:CI_Citation></gmd:citation>\n",
    "<gmd:abstract>", cs(paste0(if (nzchar(entry$description)) paste0(entry$description, " ") else "", "Variablen: ", entry$variables, ".")), "</gmd:abstract>\n",
    "<gmd:pointOfContact>", party(contact$organisation, "custodian", if (nzchar(entry$creator)) entry$creator else NULL), "</gmd:pointOfContact>\n",
    keywords, "\n",
    "<gmd:resourceConstraints><gmd:MD_LegalConstraints><gmd:useLimitation>", cs(paste("Lizenz:", entry$license)), "</gmd:useLimitation>",
    "<gmd:accessConstraints><gmd:MD_RestrictionCode codeList=\"http://standards.iso.org/iso/19139/resources/gmxCodelists.xml#MD_RestrictionCode\" codeListValue=\"otherRestrictions\">otherRestrictions</gmd:MD_RestrictionCode></gmd:accessConstraints>",
    "<gmd:otherConstraints>", cs(entry$license), "</gmd:otherConstraints></gmd:MD_LegalConstraints></gmd:resourceConstraints>\n",
    "<gmd:language><gmd:LanguageCode codeList=\"http://www.loc.gov/standards/iso639-2/\" codeListValue=\"ger\">ger</gmd:LanguageCode></gmd:language>\n",
    "<gmd:topicCategory><gmd:MD_TopicCategoryCode>", x(topic), "</gmd:MD_TopicCategoryCode></gmd:topicCategory>\n",
    "<gmd:extent><gmd:EX_Extent>", ext_geo, ext_time, "</gmd:EX_Extent></gmd:extent>\n",
    "</gmd:MD_DataIdentification></gmd:identificationInfo>\n",
    "<gmd:distributionInfo><gmd:MD_Distribution><gmd:distributionFormat><gmd:MD_Format><gmd:name>", cs("CSV (UTF-8)"),
    "</gmd:name><gmd:version>", cs("RFC 4180"), "</gmd:version></gmd:MD_Format></gmd:distributionFormat></gmd:MD_Distribution></gmd:distributionInfo>\n",
    "<gmd:dataQualityInfo><gmd:DQ_DataQuality><gmd:scope><gmd:DQ_Scope><gmd:level><gmd:MD_ScopeCode codeList=\"http://standards.iso.org/iso/19139/resources/gmxCodelists.xml#MD_ScopeCode\" codeListValue=\"dataset\">dataset</gmd:MD_ScopeCode></gmd:level></gmd:DQ_Scope></gmd:scope>\n",
    "<gmd:lineage><gmd:LI_Lineage><gmd:statement>", cs(statement), "</gmd:statement>\n",
    paste(pstep, collapse = "\n"), "\n", paste(src, collapse = "\n"),
    "\n</gmd:LI_Lineage></gmd:lineage></gmd:DQ_DataQuality></gmd:dataQualityInfo>\n",
    "</gmd:MD_Metadata>\n")
  writeLines(enc2utf8(xml), file, useBytes = TRUE)
  invisible(file)
}

bbox_wgs84 <- function(data, co) {
  if (is.null(co) || !all(c(co$x, co$y) %in% names(data)) || !requireNamespace("sf", quietly = TRUE)) return("")
  x <- suppressWarnings(as.numeric(data[[co$x]])); y <- suppressWarnings(as.numeric(data[[co$y]]))
  ok <- is.finite(x) & is.finite(y)
  if (!any(ok)) return("")
  crs <- if (is.null(co$crs)) 25832 else co$crs
  p <- sf::st_as_sf(data.frame(x = range(x[ok]), y = range(y[ok])), coords = c("x", "y"), crs = crs)
  b <- sf::st_bbox(sf::st_transform(p, 4326))
  paste(sprintf("%.6f", b[c("xmin", "ymin", "xmax", "ymax")]), collapse = ",")
}

#' Store a harmonised dataset with full documentation
#'
#' Writes, into a fixed folder structure below `out_dir`:
#' \describe{
#'   \item{`daten/`}{harmonised data (`<name>_harmonisiert.csv`) and processing log (`<name>_protokoll.csv`)}
#'   \item{`berichte/`}{validation report}
#'   \item{`metadaten/`}{ISO 19139 XML with lineage, PROV-JSON, version history}
#'   \item{`versionen/`}{earlier versions of the harmonised data}
#'   \item{`steckbriefe/`}{interactive profile page (HTML)}
#'   \item{`katalog.csv`, `katalog_json/`, `index.html`}{catalogue and overview page}
#' }
#' A new version is created only if the harmonised data changed; the
#' changes against the previous version are recorded.
#'
#' @param data harmonised data (from [harmonize_table()] or the `data`
#'   attribute of [validate_table()]), an `sf` object or a `SpatRaster`
#' @param name short dataset name used for file names
#' @param schema schema list or name
#' @param out_dir output folder
#' @param inputs named character vector of input files (`rohdaten`, `nachbarstation`, `kalibrierung`, `entscheidungen`)
#' @param meta list with `title`, `creator`, `description`, `license`, `keywords`, `organisation`, `email`, `topic`
#' @param log processing log (default: `attr(data, "log")`)
#' @param report validation report (default: `attr(data, "report")`)
#' @param events data frame with `variable`, `time`, `label` (default: `attr(data, "events")`)
#' @param started start time of the processing
#' @param overview update the overview page
#' @return the catalogue entry, invisibly
#' @export
document_dataset <- function(data, name, schema = NULL, out_dir, inputs = character(), meta = list(),
                             log = attr(data, "log"), report = attr(data, "report"), events = attr(data, "events"),
                             started = Sys.time(), overview = TRUE) {
  if (!is.null(schema) && !is.list(schema)) schema <- read_schema(schema)
  name <- clean_names(name)
  dirs <- file.path(out_dir, c("daten", "berichte", "metadaten", "versionen", "steckbriefe"))
  for (d in dirs) dir.create(d, recursive = TRUE, showWarnings = FALSE)
  if (is.null(log)) log <- empty_log()
  is_raster <- inherits(data, "SpatRaster")
  datafile <- file.path(out_dir, "daten", paste0(name, if (is_raster) "_harmonisiert.tif" else "_harmonisiert.csv"))
  tmp <- tempfile(fileext = if (is_raster) ".tif" else ".csv")
  if (is_raster) terra::writeRaster(data, tmp, overwrite = TRUE, gdal = c("COMPRESS=DEFLATE", "TILED=YES"))
  else if (inherits(data, "sf")) {
    tmp <- tempfile(fileext = ".gpkg"); datafile <- sub("\\.csv$", ".gpkg", datafile)
    sf::st_write(data, tmp, quiet = TRUE)
  } else write_data_csv(as.data.frame(data), tmp)
  # versions
  histf <- file.path(out_dir, "metadaten", paste0(name, "_versionen.csv"))
  hist <- if (file.exists(histf)) utils::read.csv(histf, colClasses = "character", fileEncoding = "UTF-8") else NULL
  version <- if (is.null(hist)) 1L else max(as.integer(hist$version))
  new_md5 <- if (inherits(data, "sf")) {
    f <- tempfile(fileext = ".csv"); on.exit(unlink(f), add = TRUE)
    d <- sf::st_drop_geometry(data); d$wkt <- sf::st_as_text(sf::st_geometry(data)); write_data_csv(d, f); file_md5(f)
  } else file_md5(tmp)
  changed <- is.null(hist) || !file.exists(datafile) || !identical(hist$md5[nrow(hist)], new_md5)
  if (changed && !is.null(hist) && file.exists(datafile)) {
    summary <- tryCatch({
      if (is_raster || inherits(data, "sf")) "Datei ge\u00e4ndert" else {
        old <- utils::read.csv(datafile, colClasses = "character", fileEncoding = "UTF-8")
        new <- utils::read.csv(tmp, colClasses = "character", fileEncoding = "UTF-8")
        cmp <- compare_versions(old, new, key = names(new)[1])
        r <- attr(cmp, "rows")
        paste0(sprintf("%d Zeilen neu, %d entfernt", r[["added"]], r[["removed"]]),
               if (any(cmp$changed > 0)) paste0("; ge\u00e4ndert: ", paste(sprintf("%s %d", cmp$column[cmp$changed > 0], cmp$changed[cmp$changed > 0]), collapse = ", ")) else "")
      }
    }, error = function(e) "Datei ge\u00e4ndert")
    file.copy(datafile, file.path(out_dir, "versionen", sub("_harmonisiert", paste0("_v", version), basename(datafile))), overwrite = TRUE)
    version <- version + 1L
  } else summary <- if (is.null(hist)) "erste Version" else ""
  if (changed) file.copy(tmp, datafile, overwrite = TRUE)
  unlink(tmp)
  logf <- file.path(out_dir, "daten", paste0(name, "_protokoll.csv"))
  if (changed || !file.exists(logf)) utils::write.csv(log, logf, row.names = FALSE, fileEncoding = "UTF-8")
  repf <- character()
  if (!is.null(report)) repf <- write_report(report, file.path(out_dir, "berichte", paste0(name, "_bericht")), paste("Pr\u00fcfbericht", name))
  # catalogue entry
  m <- meta; m$id <- if (is.null(meta$id)) paste0("HAI-", name) else meta$id
  m$source <- paste(basename(inputs), collapse = "; ")
  entry <- if (is_raster) raster_entry(data, datafile, m) else catalog_entry(as.data.frame(data), schema, datafile, m)
  entry$version <- version
  if (!is_raster) entry$bbox_wgs84 <- if (inherits(data, "sf")) {
    b <- sf::st_bbox(sf::st_transform(data, 4326)); paste(sprintf("%.6f", b[c("xmin", "ymin", "xmax", "ymax")]), collapse = ",")
  } else if (!is.null(meta$lon) && !is.null(meta$lat)) paste(sprintf("%.6f", c(meta$lon, meta$lat, meta$lon, meta$lat)), collapse = ",")
    else bbox_wgs84(data, schema$coordinates)
  fl <- if (is.data.frame(data)) unlist(as.data.frame(data)[grep("_flag$", names(data))]) else NULL
  entry$measured_pct <- if (length(fl)) sprintf("%.1f", 100 * mean(fl %in% c(0L, 1L, 3L))) else ""
  entry$theme <- if (is.null(meta$theme)) (if (is.null(schema$title)) "" else schema$title) else meta$theme
  entry$profile <- file.path("steckbriefe", paste0(name, ".html"))
  entry$metadata_xml <- file.path("metadaten", paste0(name, "_iso19139.xml"))
  entry$provenance_json <- file.path("metadaten", paste0(name, "_prov.json"))
  entry$data_file <- file.path("daten", basename(datafile))
  entry$protocol_file <- file.path("daten", basename(logf))
  if (changed) {
    hist <- rbind(hist, data.frame(version = as.character(version), date = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
                                   md5 = new_md5, changes = summary, software = software_version(), stringsAsFactors = FALSE))
    utils::write.csv(hist, histf, row.names = FALSE, fileEncoding = "UTF-8")
  }
  org <- if (is.null(meta$organisation)) "Nationalpark Hainich" else meta$organisation
  write_iso_metadata(entry, log, inputs, file.path(out_dir, entry$metadata_xml),
                     contact = list(organisation = org, email = if (is.null(meta$email)) "" else meta$email),
                     topic = if (!is.null(meta$topic)) meta$topic else if (!is.null(schema$topic)) schema$topic else "environment")
  write_provenance(entry$id, inputs, c(harmonisiert = datafile, protokoll = logf, bericht = if (length(repf)) repf[["html"]] else ""),
                   log, started, Sys.time(), org, file.path(out_dir, entry$provenance_json))
  write_profile(data, file.path(out_dir, entry$profile), schema = schema, entry = entry, log = log, report = report,
                events = events, versions = hist,
                links = c(Daten = file.path("..", entry$data_file), Protokoll = file.path("..", entry$protocol_file),
                          `ISO-Metadaten` = file.path("..", entry$metadata_xml), Herkunft = file.path("..", entry$provenance_json),
                          Pruefbericht = if (length(repf)) file.path("..", "berichte", basename(repf[["html"]])) else ""))
  catalog <- file.path(out_dir, "katalog.csv")
  catalog_add(entry, catalog)
  if (overview) write_overview(catalog, file.path(out_dir, "index.html"))
  invisible(entry)
}

raster_entry <- function(r, file, meta) {
  e <- terra::ext(terra::project(terra::as.polygons(terra::ext(r), crs = terra::crs(r)), "EPSG:4326"))
  g <- function(k, d = "") if (is.null(meta[[k]])) d else paste(meta[[k]], collapse = "; ")
  data.frame(id = meta$id, title = g("title"), schema = "raster", description = g("description"), creator = g("creator"),
             station = "", variables = paste(names(r), collapse = "; "), rows = terra::ncell(r),
             time_start = g("time_start"), time_end = g("time_end"),
             bbox = paste(signif(as.vector(terra::ext(r))[c(1, 3, 2, 4)], 10), collapse = ","),
             crs = paste0("EPSG:", terra::crs(r, describe = TRUE)$code), quality = "",
             license = g("license", "CC-BY-4.0"), source = g("source"), keywords = g("keywords"),
             file = basename(file), md5 = file_md5(file), size_bytes = file.info(file)$size,
             created = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), software = software_version(),
             bbox_wgs84 = paste(sprintf("%.6f", c(e$xmin, e$ymin, e$xmax, e$ymax)), collapse = ","),
             stringsAsFactors = FALSE)
}
