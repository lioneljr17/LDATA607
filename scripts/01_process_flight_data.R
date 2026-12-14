# scripts/01_process_flight_data.R
# DATA 607 Final Project: Ingest & Process Flight Data

suppressPackageStartupMessages({
  library(readr)
  library(dplyr)
  library(stringr)
  library(lubridate)
})

cat("=== Step 1: Locating Monthly Flight CSVs ===\n")
csv_files <- list.files("archive", pattern = "flight_delays_2025_.*\\.csv$", full.names = TRUE)
csv_files <- sort(csv_files)
cat(sprintf("Found %d CSV files in archive/\n", length(csv_files)))

target_airports <- c("JFK", "LGA", "EWR", "BOS", "ATL")
cat("Filtering for origin airports:", paste(target_airports, collapse = ", "), "\n")

selected_cols <- cols_only(
  Year = col_integer(),
  Month = col_integer(),
  DayofMonth = col_integer(),
  DayOfWeek = col_integer(),
  FlightDate = col_date(format = "%Y-%m-%d"),
  Reporting_Airline = col_character(),
  Flight_Number_Reporting_Airline = col_character(),
  Origin = col_character(),
  OriginCityName = col_character(),
  OriginState = col_character(),
  Dest = col_character(),
  DestCityName = col_character(),
  DestState = col_character(),
  CRSDepTime = col_character(),
  DepTime = col_character(),
  DepDelay = col_double(),
  DepDelayMinutes = col_double(),
  DepDel15 = col_double(),
  Cancelled = col_double(),
  CancellationCode = col_character(),
  Distance = col_double(),
  CarrierDelay = col_double(),
  WeatherDelay = col_double(),
  NASDelay = col_double(),
  SecurityDelay = col_double(),
  LateAircraftDelay = col_double()
)

flight_list <- list()

for (f in csv_files) {
  cat("Reading", basename(f), "...\n")
  df_month <- read_csv(f, col_types = selected_cols, lazy = FALSE) %>%
    filter(Origin %in% target_airports)
  flight_list[[f]] <- df_month
  cat(sprintf("  -> Retained %d departure records for target airports\n", nrow(df_month)))
}

flights_all <- bind_rows(flight_list)

cat("\n=== Step 2: Processing and Feature Extraction ===\n")
cat(sprintf("Total raw target airport departures: %d\n", nrow(flights_all)))

flights_clean <- flights_all %>%
  mutate(
    # Clean scheduled departure hour (0-23)
    CRSDepTime_num = as.numeric(CRSDepTime),
    CRSDepHour = as.integer(CRSDepTime_num %/% 100),
    CRSDepMinute = as.integer(CRSDepTime_num %% 100),
    # Ensure hour is within 0-23 (handle edge case of 2400)
    CRSDepHour = if_else(CRSDepHour == 24, 0L, CRSDepHour),
    
    # Delayed 15 flag: if DepDel15 is NA but DepDelay is present, compute it
    DepDel15 = case_when(
      !is.na(DepDel15) ~ as.integer(DepDel15),
      !is.na(DepDelay) & DepDelay >= 15 ~ 1L,
      !is.na(DepDelay) & DepDelay < 15 ~ 0L,
      TRUE ~ NA_integer_
    ),
    
    # Cancelled flag
    Cancelled = as.integer(coalesce(Cancelled, 0)),
    
    # Month name and Day name
    MonthName = month(FlightDate, label = TRUE, abbr = TRUE),
    DayName = wday(FlightDate, label = TRUE, abbr = TRUE)
  )

cat("Summary by Origin Airport:\n")
flights_clean %>%
  group_by(Origin) %>%
  summarize(
    TotalFlights = n(),
    CancelledFlights = sum(Cancelled == 1, na.rm = TRUE),
    OperatedFlights = sum(Cancelled == 0, na.rm = TRUE),
    Delayed15Flights = sum(DepDel15 == 1, na.rm = TRUE),
    DelayRate = mean(DepDel15 == 1, na.rm = TRUE),
    MeanDepDelay = mean(DepDelay, na.rm = TRUE),
    MedianDepDelay = median(DepDelay, na.rm = TRUE)
  ) %>%
  print()

output_path <- "data/processed/flights_2025_filtered.rds"
saveRDS(flights_clean, output_path)
cat(sprintf("\nSaved cleaned flight data to: %s (%d rows)\n", output_path, nrow(flights_clean)))

