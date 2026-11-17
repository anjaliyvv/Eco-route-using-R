app_css <- "
body{background:#F7F8F5;color:#1f2a24;font-family:Inter,'Segoe UI',system-ui,sans-serif}
.container-fluid{max-width:1280px;padding:0 20px 40px}
.topbar{padding:28px 0 12px}
.brand{font-size:28px;font-weight:700;color:#2F6B4F;letter-spacing:-0.5px}
.tagline{color:#5b6b61;font-size:15px}
.card{background:#fff;border-radius:16px;box-shadow:0 2px 14px rgba(30,50,40,.07);padding:20px;margin-bottom:20px}
.card h4{margin-top:0;font-weight:600}
.nav-pills>li>a{color:#2F6B4F;border-radius:10px}
.nav-pills>li.active>a,.nav-pills>li.active>a:focus,.nav-pills>li.active>a:hover{background:#2F6B4F;color:#fff}
.tab-content{padding-top:16px}
.btn-primary{background:#2F6B4F;border-color:#2F6B4F;border-radius:10px;width:100%;margin-top:6px}
.btn-primary:hover,.btn-primary:focus{background:#265a42;border-color:#265a42}
.btn-default{border-radius:10px;width:100%;margin-top:8px}
.form-control{border-radius:10px;box-shadow:none}
.alert-box{background:#fdf3f0;border-left:4px solid #c0583c;border-radius:10px;padding:12px 16px;margin-bottom:16px}
.demo-box{background:#fff8e6;border-left:4px solid #d9a21b;border-radius:10px;padding:12px 16px;margin-bottom:16px}
.kpi{text-align:left}.kpi .v{font-size:30px;font-weight:700;color:#2F6B4F}.kpi .l{color:#5b6b61;font-size:13px}
.route-card{border:2px solid transparent;display:block}.route-card.rec{border-color:#2F6B4F}
.route-card .m{color:#5b6b61;font-size:13px}
.badge{background:#2F6B4F;color:#fff;border-radius:20px;padding:3px 10px;font-size:11px}
.table-wrap{overflow-x:auto}
.route-table{width:100%;border-collapse:collapse}
.route-table th{text-align:left;color:#5b6b61;font-weight:500;font-size:13px;padding:10px;border-bottom:1px solid #e6eae4}
.route-table td{padding:12px 10px;border-bottom:1px solid #f0f2ee}
.route-table tr.rec-row td{background:#eaf3ed;font-weight:600}
.note{color:#5b6b61;font-size:12.5px;margin-top:12px}
.leaflet-container{border-radius:12px}
.bar-row{display:flex;align-items:center;gap:10px;margin:14px 0}.bar-label{width:70px;font-size:13px;color:#5b6b61}.bar-track{flex:1;background:#eef1ec;border-radius:8px;height:26px;overflow:hidden}.bar-fill{height:100%;background:#80A98A;border-radius:8px}.bar-fill.rec{background:#2F6B4F}.bar-val{width:60px;text-align:right;font-weight:600;font-size:13px}.bar-legend{color:#5b6b61;font-size:12px;margin-top:8px}
"

ui <- fluidPage(
  title = "EcoRoute",
  tags$head(tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
            tags$style(HTML(app_css))),
  div(class = "topbar", div(class = "brand", "EcoRoute"), div(class = "tagline", "Travel smarter. Breathe cleaner.")),
  tabsetPanel(id = "tabs", type = "pills",
    tabPanel("Planner",
      fluidRow(
        column(4, div(class = "card",
          h4("Plan a route"),
          textInput("origin", "Starting location", placeholder = "e.g. Faridabad, Haryana"),
          textInput("dest", "Destination", placeholder = "e.g. India Gate, New Delhi"),
          selectInput("mode", "Travel mode", c("Car", "Bicycle", "Walking")),
          radioButtons("objective", "Optimization preference", OBJECTIVES),
          numericInput("factor", "Emission factor (kg CO2 per km)", value = EMISSION_FACTORS[["Car"]], min = 0, step = 0.005),
          selectInput("provider", "Routing service", c("OSRM (no key needed)" = "osrm", "OpenRouteService (needs ORS_API_KEY)" = "ors")),
          checkboxInput("demo", "Demo mode (synthetic sample, no internet)", FALSE),
          actionButton("find", "Find routes", class = "btn-primary"),
          actionButton("reset", "Reset", class = "btn-default"))),
        column(8, uiOutput("banner"),
          div(class = "card", leafletOutput("map", height = 460)),
          uiOutput("cards"))),
      fluidRow(column(12, div(class = "card", h4("Route comparison"),
        uiOutput("table"), uiOutput("explain"), br(), downloadButton("dl", "Download comparison (CSV)"))))),
    tabPanel("Dashboard",
      uiOutput("kpis"),
      fluidRow(column(4, div(class = "card", h4("CO2 emissions (kg)"), uiOutput("p_co2"))),
               column(4, div(class = "card", h4("Distance (km)"), uiOutput("p_dist"))),
               column(4, div(class = "card", h4("Travel time (min)"), uiOutput("p_time")))),
      div(class = "card", h4("Recommendations"), uiOutput("recs"))),
    tabPanel("History", div(class = "card", h4("Routes calculated this session"), uiOutput("history")))
  )
)
