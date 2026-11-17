# Illustrative emission factors in kg CO2 per km
# Car ~ average petrol passenger car, Bicycle ~ lifecycle/food estimate, Walking ~ 0.
EMISSION_FACTORS <- c(Car = 0.171, Bicycle = 0.016, Walking = 0.0)
MODE_SPEED_KMH   <- c(Car = 40, Bicycle = 15, Walking = 5)

# Car efficiency falls in stop-and-go traffic and at very high speed.
speed_adjustment <- function(avg_kmh) {
  dplyr::case_when(avg_kmh < 20 ~ 1.30, avg_kmh < 35 ~ 1.15, avg_kmh <= 90 ~ 1.00, TRUE ~ 1.12)
}

# CO2 (kg) = distance (km) x emission factor (kg/km) x congestion adjustment (cars only)
estimate_emissions <- function(distance_km, duration_min, mode, factor) {
  adj <- if (mode == "Car") speed_adjustment(distance_km / (duration_min / 60)) else 1
  distance_km * factor * adj
}
