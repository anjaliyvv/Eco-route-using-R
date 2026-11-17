minmax <- function(x) { r <- range(x); if (diff(r) == 0) rep(0, length(x)) else (x - r[1]) / diff(r) }

OBJECTIVES <- c("Lowest Estimated Emissions", "Shortest Distance", "Fastest Route")

# Builds the scored route table and picks the recommended route.
# Environmental score (0-100, higher = greener, relative to the alternatives):
#   100 * (1 - (0.50*norm(CO2) + 0.25*norm(distance) + 0.25*norm(time)))
score_routes <- function(routes, mode, factor, objective) {
  df <- data.frame(
    route = paste("Route", seq_along(routes)),
    distance_km  = vapply(routes, `[[`, numeric(1), "distance_km"),
    duration_min = vapply(routes, `[[`, numeric(1), "duration_min"),
    stringsAsFactors = FALSE)
  df$co2_kg <- mapply(estimate_emissions, df$distance_km, df$duration_min, MoreArgs = list(mode = mode, factor = factor))
  df$env_score <- round(100 * (1 - (0.50 * minmax(df$co2_kg) + 0.25 * minmax(df$distance_km) + 0.25 * minmax(df$duration_min))), 1)
  # Objective decides the winner; remaining metrics break ties.
  ord <- switch(objective,
    "Lowest Estimated Emissions" = order(round(df$co2_kg, 4), df$distance_km, df$duration_min),
    "Shortest Distance"          = order(df$distance_km, df$duration_min),
    "Fastest Route"              = order(df$duration_min, df$distance_km))
  df$recommended <- seq_len(nrow(df)) == ord[1]
  df
}

explain_choice <- function(df, objective, mode) {
  rec <- df[df$recommended, ]
  if (nrow(df) == 1) return("Only one route was available, so it is recommended by default.")
  worst <- df[which.max(df$distance_km), ]
  goal <- switch(objective, "Lowest Estimated Emissions" = "lowest estimated CO2 emissions",
                 "Shortest Distance" = "shortest distance", "Fastest Route" = "shortest travel time")
  sprintf(paste0("%s was selected because it has the %s of the %d routes found (%.1f km, %s, about %.2f kg CO2). ",
                 "Compared with the longest alternative it saves %.1f km and about %.2f kg CO2. ",
                 "Emissions are estimates: real values depend on vehicle type, fuel, occupancy, traffic and other conditions."),
          rec$route, goal, nrow(df), rec$distance_km, format_duration(rec$duration_min), rec$co2_kg,
          worst$distance_km - rec$distance_km, max(df$co2_kg) - rec$co2_kg)
}
