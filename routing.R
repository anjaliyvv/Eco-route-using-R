UA <- httr::user_agent("EcoRoute-Shiny/1.0 (educational project)")

geocode_location <- function(query) {
  resp <- httr::GET("https://nominatim.openstreetmap.org/search",
                    query = list(q = query, format = "json", limit = 1), UA, httr::timeout(15))
  if (httr::status_code(resp) != 200)
    stop(sprintf("Geocoding service returned HTTP %d. Try again shortly.", httr::status_code(resp)))
  res <- jsonlite::fromJSON(httr::content(resp, "text", encoding = "UTF-8"))
  if (NROW(res) == 0) stop(sprintf("Could not find a location called '%s'. Try a more specific name.", query))
  list(name = res$display_name[1], lon = as.numeric(res$lon[1]), lat = as.numeric(res$lat[1]))
}

osrm_routes <- function(from, to, mode) {
  server <- switch(mode, Car = "routed-car", Bicycle = "routed-bike", Walking = "routed-foot")
  url <- sprintf("https://routing.openstreetmap.de/%s/route/v1/driving/%f,%f;%f,%f",
                 server, from$lon, from$lat, to$lon, to$lat)
  resp <- httr::GET(url, query = list(alternatives = "true", overview = "full",
                                      geometries = "geojson", steps = "false"), UA, httr::timeout(30))
  if (httr::status_code(resp) != 200) stop(sprintf("Routing service returned HTTP %d.", httr::status_code(resp)))
  js <- jsonlite::fromJSON(httr::content(resp, "text", encoding = "UTF-8"), simplifyVector = FALSE)
  if (!identical(js$code, "Ok")) stop(sprintf("No route found (%s).", js$code %||% "unknown"))
  lapply(js$routes, function(r) list(
    distance_km = r$distance / 1000, duration_min = r$duration / 60,
    coords = do.call(rbind, lapply(r$geometry$coordinates, function(p) c(p[[1]], p[[2]])))))
}

# Optional: set ORS_API_KEY in .Renviron to use OpenRouteService instead.
ors_routes <- function(from, to, mode, key = Sys.getenv("ORS_API_KEY")) {
  if (!nzchar(key)) stop("ORS_API_KEY is not set. See README.md.")
  profile <- switch(mode, Car = "driving-car", Bicycle = "cycling-regular", Walking = "foot-walking")
  call <- function(body) httr::POST(paste0("https://api.openrouteservice.org/v2/directions/", profile, "/geojson"),
    httr::add_headers(Authorization = key), httr::content_type_json(), UA, httr::timeout(30),
    body = jsonlite::toJSON(body, auto_unbox = TRUE))
  coords <- list(c(from$lon, from$lat), c(to$lon, to$lat))
  resp <- call(list(coordinates = coords, alternative_routes = list(target_count = 3, share_factor = 0.6, weight_factor = 1.6)))
  if (httr::status_code(resp) != 200) resp <- call(list(coordinates = coords))  # alternatives limited to ~100 km
  if (httr::status_code(resp) != 200) stop(sprintf("OpenRouteService returned HTTP %d.", httr::status_code(resp)))
  js <- jsonlite::fromJSON(httr::content(resp, "text", encoding = "UTF-8"), simplifyVector = FALSE)
  lapply(js$features, function(f) list(
    distance_km = f$properties$summary$distance / 1000, duration_min = f$properties$summary$duration / 60,
    coords = do.call(rbind, lapply(f$geometry$coordinates, function(p) c(p[[1]], p[[2]])))))
}

fetch_routes <- function(from, to, mode, provider = "osrm") {
  routes <- if (provider == "ors") ors_routes(from, to, mode) else osrm_routes(from, to, mode)
  if (length(routes) == 0) stop("The routing service returned no routes.")
  head(routes, 4)
}

# Clearly-labelled demo data (synthetic curves, NOT real roads). Used only when Demo mode is ticked.
demo_data <- function(mode) {
  from <- list(name = "Connaught Place, New Delhi (demo)", lon = 77.2167, lat = 28.6315)
  to   <- list(name = "Sector 18, Noida (demo)", lon = 77.3260, lat = 28.5700)
  t <- seq(0, 1, length.out = 60)
  mk <- function(off) {
    mid <- c((from$lon + to$lon) / 2, (from$lat + to$lat) / 2) + off
    cbind((1-t)^2*from$lon + 2*(1-t)*t*mid[1] + t^2*to$lon,
          (1-t)^2*from$lat + 2*(1-t)*t*mid[2] + t^2*to$lat)
  }
  coords <- list(mk(c(0.005, 0.010)), mk(c(-0.02, 0)), mk(c(0.03, -0.02)))
  speeds <- list(Car = c(32, 42, 55), Bicycle = c(15, 16, 14), Walking = c(5, 5, 5))[[mode]]
  routes <- Map(function(cm, sp) { d <- geom_length_km(cm); list(distance_km = d, duration_min = d / sp * 60, coords = cm) },
                coords, speeds)
  list(from = from, to = to, routes = routes)
}

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a
