# scripts/03_merge_and_engineer.R
# DATA 607 Final Project: Merge Flight Departures with Hourly Weather & Engineer Features

suppressPackageStartupMessages({
  library(readr)
  library(dplyr)
  library(lubridate)
  library(stringr)
  library(tidyr)
})

cat("=== Step 1: Loading Processed Flights & Weather Data ===\n")
flights <- readRDS("data/processed/flights_2025_filtered.rds")
weather <- readRDS("data/weather_cache/weather_2025_airports.rds")

cat(sprintf("Flights count: %d rows\n", nrow(flights)))
cat(sprintf("Weather records: %d rows\n", nrow(weather)))

cat("\n=== Step 2: Merging Datasets on Airport + Date + Scheduled Hour ===\n")
# Ensure key types match exactly
flights <- flights %>%
  mutate(
    Origin = as.character(Origin),
    FlightDate = as.Date(FlightDate),
    CRSDepHour = as.integer(CRSDepHour)
  )

weather <- weather %>%
  mutate(
    airport = as.character(airport),
    date_local = as.Date(date_local),
    hour_local = as.integer(hour_local)
  )

# Perform Left Join
flights_merged <- flights %>%
  left_join(
    weather %>% select(
      airport, date_local, hour_local,
      temp_c, humidity_pct, precipitation_mm, rain_mm, snowfall_cm,
      wind_speed_kmh, pressure_hpa, weather_code
    ),
    by = c("Origin" = "airport", "FlightDate" = "date_local", "CRSDepHour" = "hour_local")
  )

unmatched_count <- sum(is.na(flights_merged$temp_c))
cat(sprintf("Total merged flights: %d\nUnmatched records: %d (%.4f%%)\n", 
            nrow(flights_merged), unmatched_count, 100 * unmatched_count / nrow(flights_merged)))

cat("\n=== Step 3: Feature Engineering ===\n")
flights_final <- flights_merged %>%
  mutate(
    # Season classification (Meteorological standard)
    Season = factor(case_when(
      Month %in% c(12, 1, 2) ~ "Winter",
      Month %in% c(3, 4, 5)  ~ "Spring",
      Month %in% c(6, 7, 8)  ~ "Summer",
      Month %in% c(9, 10, 11) ~ "Fall"
    ), levels = c("Winter", "Spring", "Summer", "Fall")),
    
    # Time of Day block
    TimeOfDay = factor(case_when(
      CRSDepHour >= 5 & CRSDepHour < 12  ~ "Morning",
      CRSDepHour >= 12 & CRSDepHour < 17 ~ "Afternoon",
      CRSDepHour >= 17 & CRSDepHour < 22 ~ "Evening",
      TRUE                              ~ "Night"
    ), levels = c("Morning", "Afternoon", "Evening", "Night")),
    
    # Weekend Flag
    IsWeekend = factor(if_else(DayOfWeek %in% c(6, 7), 1L, 0L), levels = c(0, 1), labels = c("Weekday", "Weekend")),
    
    # Adverse Weather Indicators
    HasPrecip = factor(if_else(precipitation_mm > 0, 1L, 0L), levels = c(0, 1), labels = c("No", "Yes")),
    HasSnow = factor(if_else(snowfall_cm > 0, 1L, 0L), levels = c(0, 1), labels = c("No", "Yes")),
    HighWind = factor(if_else(wind_speed_kmh >= 25, 1L, 0L), levels = c(0, 1), labels = c("Normal", "High")),
    FreezingTemp = factor(if_else(temp_c <= 0, 1L, 0L), levels = c(0, 1), labels = c("AboveFreezing", "Freezing")),
    
    # Combined Weather Condition Category
    WeatherCondition = factor(case_when(
      snowfall_cm > 0 ~ "Snow",
      precipitation_mm >= 2.5 ~ "Heavy Rain",
      precipitation_mm > 0 ~ "Light Rain",
      wind_speed_kmh >= 28 ~ "High Wind Only",
      TRUE ~ "Clear / Mild"
    ), levels = c("Clear / Mild", "Light Rain", "Heavy Rain", "Snow", "High Wind Only")),
    
    # Delay categorization (for non-cancelled flights)
    DelayCategory = factor(case_when(
      Cancelled == 1 ~ "Cancelled",
      DepDelay < 0 ~ "Early",
      DepDelay >= 0 & DepDelay < 15 ~ "On-Time (0-14m)",
      DepDelay >= 15 & DepDelay < 60 ~ "Moderate Delay (15-59m)",
      DepDelay >= 60 & DepDelay < 120 ~ "Heavy Delay (60-119m)",
      DepDelay >= 120 ~ "Severe Delay (120m+)"
    ), levels = c("Early", "On-Time (0-14m)", "Moderate Delay (15-59m)", "Heavy Delay (60-119m)", "Severe Delay (120m+)", "Cancelled")),
    
    # Factor Origin for modeling baseline (ATL as largest baseline hub)
    Origin = factor(Origin, levels = c("ATL", "BOS", "EWR", "JFK", "LGA"))
  )

cat("Distribution of Weather Conditions across Flight Departures:\n")
print(count(flights_final, WeatherCondition, sort = TRUE))

cat("\nDelay Rate (DepDel15) by Weather Condition:\n")
flights_final %>%
  filter(Cancelled == 0) %>%
  group_by(WeatherCondition) %>%
  summarize(
    Flights = n(),
    Delayed15 = sum(DepDel15 == 1, na.rm = TRUE),
    DelayRate = mean(DepDel15 == 1, na.rm = TRUE),
    MeanDelayMin = mean(DepDelay, na.rm = TRUE)
  ) %>%
  print()

output_rds <- "data/processed/flights_weather_2025.rds"
saveRDS(flights_final, output_rds)
cat(sprintf("\nSaved final merged dataset to %s (%d rows)\n", output_rds, nrow(flights_final)))

# Save a 10,000-row sample CSV for quick inspection / repository lightweight inclusion
sample_csv <- "data/processed/flights_weather_2025_sample.csv"
set.seed(607)
flights_sample <- flights_final %>% slice_sample(n = 10000)
write_csv(flights_sample, sample_csv)
cat(sprintf("Saved representative 10k-sample to %s\n", sample_csv))

