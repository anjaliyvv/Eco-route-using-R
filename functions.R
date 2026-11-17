suppressPackageStartupMessages({
  library(shiny); library(leaflet); library(sf); library(dplyr)
  library(ggplot2); library(jsonlite); library(httr)
})
sf::sf_use_s2(TRUE)

COL_PRIMARY   <- "#2F6B4F"
COL_SECONDARY <- "#80A98A"
ALT_COLORS    <- c("#7B8FB5", "#C79A5B", "#B07A8A", "#8A9BA8")

format_duration <- function(mins) {
  mins <- round(mins); h <- mins %/% 60; m <- mins %% 60
  if (h > 0) sprintf("%d h %02d min", h, m) else sprintf("%d min", m)
}

# Length of a lon/lat coordinate matrix in km (geodesic, via sf)
geom_length_km <- function(coords) {
  as.numeric(sf::st_length(sf::st_sfc(sf::st_linestring(coords), crs = 4326))) / 1000
}

routes_to_sf <- function(routes) {
  sf::st_sfc(lapply(routes, function(r) sf::st_linestring(r$coords)), crs = 4326)
}

# One bar chart per metric, recommended route in primary green
make_bar <- function(df, col, ylab) {
  df$fill <- ifelse(df$recommended, "Recommended", "Alternative")
  ggplot(df, aes(x = route, y = .data[[col]], fill = fill)) +
    geom_col(width = 0.6) +
    geom_text(aes(label = sprintf("%.2f", .data[[col]])), vjust = -0.4, size = 3.5, colour = "#333") +
    scale_fill_manual(values = c(Recommended = COL_PRIMARY, Alternative = COL_SECONDARY)) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.15))) +
    labs(x = NULL, y = ylab, fill = NULL) +
    theme_minimal(base_size = 12) +
    theme(panel.grid.major.x = element_blank(), panel.grid.minor = element_blank(),
          legend.position = "bottom", plot.background = element_rect(fill = "white", colour = NA))
}
