# scripts/02_fetch_weather_api.R
# DATA 607 Final Project: Ingest & Cache Historical Weather from Open-Meteo API

suppressPackageStartupMessages({
  library(httr)
  library(jsonlite)
  library(dplyr)
  library(purrr)
  library(readr)
  library(lubridate)
  library(stringr)
})

cat("=== Step 1: Defining Target Airports and Coordinates ===\n")
airports_meta <- tribble(
  ~airport, ~name, ~latitude, ~longitude, ~timezone,
  "JFK", "John F. Kennedy Intl", 40.6413, -73.7781, "America/New_York",
  "LGA", "LaGuardia", 40.7769, -73.8740, "America/New_York",
  "EWR", "Newark Liberty Intl", 40.6895, -74.1745, "America/New_York",
  "BOS", "Boston Logan Intl", 42.3656, -71.0096, "America/New_York",
  "ATL", "Hartsfield-Jackson Atlanta", 33.6407, -84.4277, "America/New_York"
)

print(airports_meta)

base_url <- "https://archive-api.open-meteo.com/v1/archive"
start_date <- "2025-01-01"
end_date <- "2025-12-31"

hourly_vars <- c(
  "temperature_2m",
  "relative_humidity_2m",
  "precipitation",
  "rain",
  "snowfall",
  "weather_code",
  "surface_pressure",
  "wind_speed_10m"
)

fetch_airport_weather <- function(apt_code, lat, lon, tz) {
  cat(sprintf("\nFetching weather for %s (Lat: %.4f, Lon: %.4f)... ", apt_code, lat, lon))
  
  query_params <- list(
    latitude = lat,
    longitude = lon,
    start_date = start_date,
    end_date = end_date,
    hourly = paste(hourly_vars, collapse = ","),
    timezone = tz
  )
  
  resp <- GET(base_url, query = query_params)
  
  if (status_code(resp) != 200) {
    stop(sprintf("API request failed for %s with status %d: %s", apt_code, status_code(resp), content(resp, "text")))
  }
  
  json_data <- fromJSON(content(resp, "text", encoding = "UTF-8"))
  hourly_df <- as_tibble(json_data$hourly)
  
  # Process timestamps into date and hour components
  # Open-Meteo returns 'time' in ISO8601: "YYYY-MM-DDTHH:MM" in the requested local timezone
  hourly_df <- hourly_df %>%
    mutate(
      airport = apt_code,
      time_str = time,
      # Parse local date and local hour
      date_local = as.Date(str_sub(time, 1, 10)),
      hour_local = as.integer(str_sub(time, 12, 13))
    ) %>%
    rename(
      temp_c = temperature_2m,
      humidity_pct = relative_humidity_2m,
      precipitation_mm = precipitation,
      rain_mm = rain,
      snowfall_cm = snowfall,
      wind_speed_kmh = wind_speed_10m,
      pressure_hpa = surface_pressure
    )
  
  cat(sprintf("Success (%d hourly records)\n", nrow(hourly_df)))
  return(hourly_df)
}

cat("\n=== Step 2: Querying Open-Meteo API for all 5 Airports ===\n")
weather_list <- list()

for (i in seq_len(nrow(airports_meta))) {
  apt <- airports_meta$airport[i]
  lat <- airports_meta$latitude[i]
  lon <- airports_meta$longitude[i]
  tz <- airports_meta$timezone[i]
  
  df_w <- fetch_airport_weather(apt, lat, lon, tz)
  weather_list[[apt]] <- df_w
  # Brief pause between requests to be gentle to API
  Sys.sleep(1)
}

weather_all <- bind_rows(weather_list)

cat("\n=== Step 3: Validating and Saving Weather Data ===\n")
cat(sprintf("Total hourly weather observations: %d\n", nrow(weather_all)))
print(glimpse(weather_all))

cache_csv <- "data/weather_cache/weather_2025_airports.csv"
cache_rds <- "data/weather_cache/weather_2025_airports.rds"

write_csv(weather_all, cache_csv)
saveRDS(weather_all, cache_rds)

cat(sprintf("Saved weather cache to:\n - %s\n - %s\n", cache_csv, cache_rds))

