# DATA 607 Final Project Plan: Analyzing the Impact of Weather and Seasonal Trends on Flight Delays

## Top-Level Overview
This project investigates the relationship between meteorological conditions (temperature, precipitation, snowfall, wind speed), seasonal patterns, and flight departure delays across major U.S. airports (JFK, LGA, EWR, BOS, ATL) during 2025. Following the **OSEMN** data science workflow (Obtain, Scrub, Explore, Model, iNterpret), the project integrates two distinct data sources: historical Bureau of Transportation Statistics (BTS) monthly CSV flight records (from `archive/`) and historical hourly weather data retrieved via the Open-Meteo Historical Archive API. 

The primary deliverables are:
1. A reproducible Quarto document (`DATA607_Final_Project.qmd` -> `DATA607_Final_Project.html`) with embedded interactive components and statistical modeling.
2. An interactive HTML presentation slide deck (`presentation.qmd` -> `presentation.html`) summarizing motivation, methodology, data science challenges encountered, findings, and conclusions.
3. An interactive Shiny web application (`scripts/app.R`) for real-time flight delay risk estimation.

---

## Sub-Tasks

### Sub-Task 1: Environment Setup & Project Architecture
- **Intent**: Establish a structured, reproducible project workspace with dedicated directories for raw data, cached weather API extracts, scripts, and Quarto reports.
- **Expected Outcomes**:
  - Organized directory structure (`data/`, `scripts/`, `reports/`).
  - Documented list of required R packages (`tidyverse`, `httr`, `jsonlite`, `lubridate`, `quarto`, `shiny`, `broom`, `pROC`, `scales`, `knitr`).
- **Status**: `[x] done`

---

### Sub-Task 2: Flight Data Ingestion & Filtering (Obtain & Scrub - Part 1)
- **Intent**: Ingest the 12 monthly 2025 flight delay CSV files from `archive/`, filter for origin departures from target high-traffic airports (JFK, LGA, EWR, BOS, ATL), extract relevant time/delay columns, and standardize schema.
- **Expected Outcomes**:
  - Combined 2025 departures dataset filtered to target origin airports (818,063 flights).
  - Standardized columns: `FlightDate`, `Origin`, `Dest`, `CRSDepTime`, `DepTime`, `DepDelay`, `DepDel15`, `Cancelled`, `Distance`.
  - Parsed scheduled departure hour (`CRSDepHour` in `00..23` format) for weather matching.
- **Status**: `[x] done`

---

### Sub-Task 3: Open-Meteo Weather API Ingestion & Offline Caching (Obtain & Scrub - Part 2)
- **Intent**: Query the Open-Meteo Historical Archive API to acquire hourly meteorological data for each airport's geographic coordinates throughout 2025, and cache the responses locally as CSVs to guarantee offline reproducibility without external runtime dependencies.
- **Expected Outcomes**:
  - Modular API query function retrieving hourly `temperature_2m`, `precipitation`, `rain`, `snowfall`, `wind_speed_10m` for each airport coordinate in `America/New_York` timezone.
  - Cached CSV (`data/weather_cache/weather_2025_airports.csv` - 43,800 hourly records) ensuring the Quarto report knits reliably and self-contained.
- **Status**: `[x] done`

---

### Sub-Task 4: Dataset Merging & Feature Engineering (Transform)
- **Intent**: Merge the flight departure dataset with local hourly weather data on `(Origin, FlightDate, CRSDepHour)` and engineer analytical features.
- **Expected Outcomes**:
  - Unified analytical dataset joining flight and meteorological metrics with 100% match rate.
  - Engineered features:
    - `Season` (Winter: Dec-Feb, Spring: Mar-May, Summer: Jun-Aug, Fall: Sep-Nov).
    - `TimeOfDay` (Morning: 05-11, Afternoon: 12-16, Evening: 17-21, Night: 22-04).
    - Binary delay flags (`DepDel15 = DepDelay >= 15`).
    - Weather intensity indicators (`HasPrecip`, `HasSnow`, `HighWind`, `WeatherCondition`).
- **Status**: `[x] done`

---

### Sub-Task 5: Exploratory Data Analysis & Statistical Testing (Explore)
- **Intent**: Perform rigorous descriptive analytics and formal hypothesis testing evaluating delay rate variations across airports, seasons, departure hours, and adverse weather conditions.
- **Expected Outcomes**:
  - Visualizations:
    - Seasonal delay rate comparison by airport.
    - Hourly departure delay heatmap across airports.
    - Precipitation and wind speed vs. delay probability curve.
    - Weather delay breakdown chart.
  - Statistical Analyses:
    - Chi-square test of independence (Weather Event vs. Delayed >= 15 min: X^2 = 6,583.2, p < 2.2e-16).
    - One-way ANOVA across seasons (F = 950.5, p < 2.2e-16; Summer mean delay = 19.7 min vs Fall = 11.1 min).
    - Welch Two-Sample t-test (Adverse vs Clear weather: difference = +12.69 mins, t = 61.23, p < 2.2e-16).
- **Status**: `[x] done`

---

### Sub-Task 6: Predictive Delay Risk Modeling (Model)
- **Intent**: Build and evaluate a multivariable logistic regression model estimating the probability of a flight delay (>= 15 minutes) based on airport, departure hour, season, and weather predictors.
- **Expected Outcomes**:
  - Chronological train/test split (Jan-Sep 2025 training: 599,244 flights; Oct-Dec 2025 testing: 202,621 flights).
  - Logistic regression model (`glm(family = binomial)`).
  - Model summary with odds ratios: Snowfall OR = 1.82 (p < 2.2e-16), Evening OR = 3.46 (p < 2.2e-16), Summer OR = 1.45 (p < 2.2e-16), Precip OR = 1.14/mm (p < 2.2e-16).
  - Model evaluation: Holdout ROC-AUC = 0.650, confusion matrix, threshold optimization.
- **Status**: `[x] done`

---

### Sub-Task 7: Interactive Widget / Shiny Integration (iNterpret & Beyond-Class Enhancement)
- **Intent**: Develop an interactive tool embedded within the Quarto deliverable that allows users to select an airport, departure time, and weather scenario to compute predicted delay probabilities and travel recommendations.
- **Expected Outcomes**:
  - Interactive UI inputs (Airport dropdown, Season/Date, Scheduled Hour slider, Precipitation/Wind condition toggles).
  - Standalone Shiny application in `scripts/app.R` with real-time risk gauge, sensitivity charts, and travel recommendations.
- **Status**: `[x] done`

---

### Sub-Task 8: Final Quarto Report & Presentation Slide Deck (Deliverable & Presentation)
- **Intent**: Assemble the complete, self-contained, reproducible final project report in Quarto (`DATA607_Final_Project.qmd`) and the final presentation slide deck (`presentation.qmd`).
- **Expected Outcomes**:
  - Rendered `DATA607_Final_Project.html` report with full narrative adhering to OSEMN, clean code chunks, tables, and charts.
  - Rendered `presentation.html` slide deck covering project motivation, data sources, pipeline challenges & solutions, statistical findings, model performance, and conclusions.
  - Verified error-free rendering and complete local reproducibility.
- **Status**: `[x] done`
