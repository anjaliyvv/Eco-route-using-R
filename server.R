route_table_ui <- function(df) {
  hdr <- c("Route", "Distance (km)", "Estimated duration", "Estimated CO2 (kg)", "Environmental score", "Recommendation")
  rows <- lapply(seq_len(nrow(df)), function(i) {
    r <- df[i, ]
    tags$tr(class = if (r$recommended) "rec-row",
      tags$td(r$route), tags$td(sprintf("%.1f", r$distance_km)), tags$td(format_duration(r$duration_min)),
      tags$td(sprintf("%.2f", r$co2_kg)), tags$td(sprintf("%.0f", r$env_score)),
      tags$td(if (r$recommended) span(class = "badge", "Recommended") else "Alternative"))
  })
  div(class = "table-wrap", tags$table(class = "route-table",
    tags$thead(tags$tr(lapply(hdr, tags$th))), tags$tbody(rows)))
}

server <- function(input, output, session) {
  rv <- reactiveValues(res = NULL, geom = NULL, from = NULL, to = NULL, explain = NULL,
                       selected = NULL, error = NULL, demo = FALSE, history = data.frame())

  observeEvent(input$mode, updateNumericInput(session, "factor", value = EMISSION_FACTORS[[input$mode]]))

  observeEvent(input$find, {
    rv$error <- NULL
    o <- trimws(input$origin); d <- trimws(input$dest)
    if (!isTRUE(input$demo)) {
      if (!nzchar(o) || !nzchar(d)) { rv$error <- "Enter both a starting location and a destination."; return() }
      if (tolower(o) == tolower(d)) { rv$error <- "Starting location and destination must be different."; return() }
    }
    if (is.null(input$factor) || is.na(input$factor) || input$factor < 0) {
      rv$error <- "Emission factor must be a number of 0 or more."; return()
    }
    out <- withProgress(message = "Finding routes", value = 0.1, {
      tryCatch({
        if (isTRUE(input$demo)) {
          x <- demo_data(input$mode)
        } else {
          setProgress(0.2, detail = "Locating places")
          from <- geocode_location(o); Sys.sleep(1.1)  # Nominatim usage policy: max 1 request/second
          to <- geocode_location(d)
          setProgress(0.6, detail = "Retrieving road routes")
          x <- list(from = from, to = to, routes = fetch_routes(from, to, input$mode, input$provider))
        }
        x
      }, error = function(e) e)
    })
    if (inherits(out, "error")) {
      rv$error <- paste("Could not complete the request:", conditionMessage(out),
                        "Check your connection, or tick Demo mode to preview the app with sample data.")
      return()
    }
    df <- score_routes(out$routes, input$mode, input$factor, input$objective)
    rv$res <- df; rv$geom <- routes_to_sf(out$routes); rv$from <- out$from; rv$to <- out$to
    rv$demo <- isTRUE(input$demo)
    rv$explain <- explain_choice(df, input$objective, input$mode)
    rv$selected <- which(df$recommended)
    rec <- df[df$recommended, ]
    rv$history <- bind_rows(rv$history, data.frame(
      Time = format(Sys.time(), "%H:%M:%S"), From = out$from$name, To = out$to$name, Mode = input$mode,
      Objective = input$objective, Recommended = rec$route, Distance_km = round(rec$distance_km, 1),
      Duration = format_duration(rec$duration_min), CO2_kg = round(rec$co2_kg, 2),
      Distance_saved_km = round(max(df$distance_km) - rec$distance_km, 1),
      CO2_saved_kg = round(max(df$co2_kg) - rec$co2_kg, 2), stringsAsFactors = FALSE))
  })

  observeEvent(input$reset, {
    updateTextInput(session, "origin", value = ""); updateTextInput(session, "dest", value = "")
    updateSelectInput(session, "mode", selected = "Car")
    updateRadioButtons(session, "objective", selected = OBJECTIVES[1])
    updateCheckboxInput(session, "demo", value = FALSE)
    rv$res <- NULL; rv$geom <- NULL; rv$error <- NULL; rv$selected <- NULL
    leafletProxy("map") %>% clearShapes() %>% clearMarkers() %>% clearControls() %>% setView(78.9, 22.5, 4)
  })

  lapply(1:4, function(i) observeEvent(input[[paste0("pick_", i)]], rv$selected <- i, ignoreInit = TRUE))

  output$banner <- renderUI({
    if (!is.null(rv$error)) div(class = "alert-box", rv$error)
    else if (isTRUE(rv$demo) && !is.null(rv$res))
      div(class = "demo-box", strong("Demo mode: "), "these routes are synthetic curves, not real roads.")
  })

  output$map <- renderLeaflet( leaflet() %>% addProviderTiles(providers$OpenStreetMap) %>% setView(78.9, 22.5, 4))

  observe({
    req(rv$res, rv$geom, rv$selected)
    df <- rv$res; sel <- rv$selected; rec <- which(df$recommended)
    cols <- rep(ALT_COLORS, length.out = nrow(df)); cols[rec] <- COL_PRIMARY
    labels <- sprintf("%s: %.1f km, %s", df$route, df$distance_km, vapply(df$duration_min, format_duration, ""))
    px <- leafletProxy("map") %>% clearShapes() %>% clearMarkers() %>% clearControls()
    for (i in c(setdiff(seq_len(nrow(df)), sel), sel))
      px <- px %>% addPolylines(data = rv$geom[[i]], color = cols[i], weight = if (i == sel) 8 else 5,
                                opacity = if (i == sel) 1 else 0.6, label = labels[i])
    bb <- sf::st_bbox(rv$geom[[sel]])
    px %>% addCircleMarkers(rv$from$lon, rv$from$lat, radius = 9, color = "#fff", weight = 3, fillColor = COL_PRIMARY, fillOpacity = 1, popup = paste("Start:", rv$from$name)) %>%
      addCircleMarkers(rv$to$lon, rv$to$lat, radius = 9, color = "#fff", weight = 3, fillColor = "#1f2a24", fillOpacity = 1, popup = paste("Destination:", rv$to$name)) %>%
      addLegend("bottomright", colors = cols, labels = paste0(df$route, ifelse(df$recommended, " (recommended)", "")), title = "Routes", opacity = 1) %>%
      fitBounds(bb[["xmin"]], bb[["ymin"]], bb[["xmax"]], bb[["ymax"]])
  })

  output$cards <- renderUI({
    req(rv$res); df <- rv$res
    fluidRow(lapply(seq_len(nrow(df)), function(i) column(max(3, 12 %/% nrow(df)),
      actionLink(paste0("pick_", i), label = tagList(
        div(strong(df$route[i]), if (df$recommended[i]) span(class = "badge", style = "margin-left:8px", "Recommended")),
        div(class = "m", sprintf("%.1f km  |  %s", df$distance_km[i], format_duration(df$duration_min[i]))),
        div(class = "m", sprintf("%.2f kg CO2 (est.)  |  score %.0f", df$co2_kg[i], df$env_score[i]))),
      class = paste("card route-card", if (df$recommended[i]) "rec")))))
  })

  output$table <- renderUI({
    if (is.null(rv$res)) div(class = "note", "Enter two locations and select Find routes to compare alternatives.")
    else route_table_ui(rv$res)
  })
  output$explain <- renderUI(if (!is.null(rv$explain)) div(class = "note", strong("Why this route? "), rv$explain))

  output$dl <- downloadHandler(
    filename = function() paste0("ecoroute_comparison_", format(Sys.Date(), "%Y%m%d"), ".csv"),
    content = function(file) {
      df <- rv$res
      if (is.null(df)) df <- data.frame(message = "No routes calculated yet")
      else df <- data.frame(Route = df$route, Distance_km = round(df$distance_km, 2),
                            Duration = vapply(df$duration_min, format_duration, ""),
                            Estimated_CO2_kg = round(df$co2_kg, 3), Environmental_Score = df$env_score,
                            Recommendation = ifelse(df$recommended, "Recommended", "Alternative"))
      write.csv(df, file, row.names = FALSE)
    })

  output$kpis <- renderUI({
    h <- rv$history; n <- nrow(h)
    kpi <- function(v, l) column(3, div(class = "card kpi", div(class = "v", v), div(class = "l", l)))
    fluidRow(kpi(n, "Total routes calculated"),
             kpi(sprintf("%.1f km", if (n) sum(h$Distance_saved_km) else 0), "Distance saved"),
             kpi(sprintf("%.2f kg", if (n) sum(h$CO2_saved_kg) else 0), "Estimated CO2 saved"),
             kpi(if (n) tail(h$Mode, 1) else "-", "Latest travel mode"))
  })
  bar_chart <- function(col) renderUI({
    df <- rv$res
    if (is.null(df)) return(div(class = "note", "Calculate a route to see this chart."))
    vals <- df[[col]]; mx <- max(vals, na.rm = TRUE); if (!is.finite(mx) || mx <= 0) mx <- 1
    tagList(
      lapply(seq_len(nrow(df)), function(i) div(class = "bar-row",
        div(class = "bar-label", df$route[i]),
        div(class = "bar-track", div(class = paste("bar-fill", if (df$recommended[i]) "rec"),
                                     style = sprintf("width:%.1f%%", 100 * vals[i] / mx))),
        div(class = "bar-val", sprintf("%.2f", vals[i])))),
      div(class = "bar-legend", "Dark green = recommended route"))
  })
  output$p_co2  <- bar_chart("co2_kg")
  output$p_dist <- bar_chart("distance_km")
  output$p_time <- bar_chart("duration_min")

  output$recs <- renderUI({
    h <- rv$history
    if (nrow(h) == 0) return(div(class = "note", "Recommendations appear after you calculate a route."))
    tags$ul(lapply(rev(seq_len(nrow(h)))[1:min(5, nrow(h))], function(i)
      tags$li(sprintf("%s to %s by %s: %s (%.1f km, %s) saves about %.2f kg CO2 and %.1f km versus the longest option.",
              h$From[i], h$To[i], tolower(h$Mode[i]), h$Recommended[i], h$Distance_km[i], h$Duration[i], h$CO2_saved_kg[i], h$Distance_saved_km[i]))))
  })

  output$history <- renderUI({
    h <- rv$history
    if (nrow(h) == 0) return(div(class = "note", "No routes yet in this session."))
    h <- h[rev(seq_len(nrow(h))), ]
    div(class = "table-wrap", tags$table(class = "route-table",
      tags$thead(tags$tr(lapply(gsub("_", " ", names(h)), tags$th))),
      tags$tbody(lapply(seq_len(nrow(h)), function(i) tags$tr(lapply(h[i, ], function(v) tags$td(as.character(v))))))))
  })
}
