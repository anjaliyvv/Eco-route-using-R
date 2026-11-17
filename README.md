# EcoRoute - Eco-Friendly Route Optimization System
*Travel smarter. Breathe cleaner.*  Pure R: Shiny, leaflet, sf, dplyr, ggplot2, httr, jsonlite.

## Windows setup
1. Install R (https://cran.r-project.org) and VS Code with the "R" extension.
2. Open the `EcoRoute` folder in VS Code (File > Open Folder).
3. Open the terminal (Ctrl+`) and install packages once:
   `Rscript -e "install.packages(c('shiny','leaflet','sf','dplyr','ggplot2','jsonlite','httr'))"`
4. Run the app (from inside the EcoRoute folder):
   `Rscript -e "shiny::runApp()"`
   Then open the printed http://127.0.0.1:xxxx address.
   If `Rscript` is not found, add `C:\Program Files\R\R-x.y.z\bin` to PATH.

## Data sources / API configuration
- Geocoding: Nominatim (OpenStreetMap), no key. Please respect its 1 request/second policy (the app does).
- Routing (default): OSRM public servers at routing.openstreetmap.de (car, bike, foot), no key.
- Optional OpenRouteService: create a free key at https://openrouteservice.org, then create a file named `.Renviron`
  in the project folder containing `ORS_API_KEY=your_key_here`, restart R, and choose it in the app.
- If the service is unreachable, an error is shown. "Demo mode" (separate checkbox) uses clearly labelled synthetic curves, not real roads.

## How the optimization works
- Emissions (kg CO2) = distance (km) x emission factor (kg/km) x congestion adjustment (cars only, from average speed).
  Illustrative factors: Car 0.171, Bicycle 0.016, Walking 0 (editable in the app; see `emissions.R`).
- Environmental score = 100 x (1 - (0.50 x norm CO2 + 0.25 x norm distance + 0.25 x norm time)), min-max normalized across alternatives.
- Recommended route: min CO2, min distance, or min duration depending on the chosen preference (ties broken by the other metrics).
- Emissions are estimates; they depend on vehicle type, fuel, occupancy, traffic and other conditions.

## Files
`app.R` entry point | `functions.R` helpers/charts | `routing.R` geocoding + routing | `optimization.R` scoring | `emissions.R` emission model | `ui.R` | `server.R`
