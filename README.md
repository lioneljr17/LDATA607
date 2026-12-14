# DATA 607 Final Project: Flight Delay and Weather Analysis (2025)

**Author**: Lionel Jr. Desroses  
**Course**: DATA 607 (Data Acquisition and Management)  
**Deliverables**: Reproducible Quarto Report (`.qmd` / `.html`), Presentation Slides (`.qmd` / `.html`), and Interactive Shiny App (`scripts/app.R`).

---

## Project Overview

This project analyzes the relationships between meteorological conditions (temperature, precipitation, snowfall, wind speed), seasonal trends, time of day, and flight departure delays across five major U.S. airports (**JFK, LGA, EWR, BOS, ATL**) during the entire calendar year 2025.

Following the **OSEMN** (*Obtain, Scrub, Explore, Model, iNterpret*) data science framework, the analysis merges:
1. **818,063 Flight Records**: 12 monthly CSV files from the Bureau of Transportation Statistics (BTS) stored in `archive/`.
2. **43,800 Hourly Weather Observations**: Extracted via the Open-Meteo Historical Archive REST API for all 5 airport coordinates and cached locally in `data/weather_cache/`.

---

## Directory Structure

```
├── DATA607_Final_Project.qmd    # Primary reproducible Quarto report
├── DATA607_Final_Project.html   # Rendered self-contained HTML report
├── presentation.qmd             # Quarto Reveal.js presentation slides
├── presentation.html            # Rendered HTML slide deck
├── proposal                     # Original project proposal text
├── requirement.                 # Course final project checklist & rubric
├── DATA607_Flight_Weather_Project_Plan.pdf # Initial project plan document
├── archive/                     # 12 monthly flight CSV files (2025-01 to 2025-12)
├── data/
│   ├── processed/               # Cleaned flight, weather, and modeling RDS datasets
│   └── weather_cache/           # Cached Open-Meteo API data (CSV and RDS)
├── scripts/
│   ├── 01_process_flight_data.R # Ingests & filters 818k flight departure records
│   ├── 02_fetch_weather_api.R   # Queries Open-Meteo REST API & caches data
│   ├── 03_merge_and_engineer.R  # Joins datasets on (Airport, Date, Hour) & builds features
│   ├── 04_exploratory_and_stats.R # Generates EDA summaries, figures, & hypothesis tests
│   ├── 05_predictive_modeling.R # Fits logistic regression, odds ratios, & ROC evaluation
│   └── app.R                   # Interactive Shiny delay risk estimator dashboard
└── reports/
    └── figures/                 # High-resolution figures used in reports & slides
```

---

## Reproducing the Analysis

### 1. Run Data Pipelines and Modeling
To execute the complete pipeline from scratch using R:

```bash
Rscript scripts/01_process_flight_data.R
Rscript scripts/02_fetch_weather_api.R
Rscript scripts/03_merge_and_engineer.R
Rscript scripts/04_exploratory_and_stats.R
Rscript scripts/05_predictive_modeling.R
```

### 2. Launch the Interactive Shiny Application
To launch the interactive flight delay risk calculator:

```r
shiny::runApp("scripts/app.R")
```

### 3. Render Quarto Deliverables
To re-render both the final report and presentation slides:

```bash
quarto render DATA607_Final_Project.qmd
quarto render presentation.qmd
```

---

## Key Findings

1. **Weather Impact**: Adverse weather (rain, snow, high wind) increases delay rates ($\ge 15$ min) from **21.1% (Clear) to 35.5%–37.3%**, adding an average of **+12.69 minutes** to departure delays ($t = 61.23, p < 2.2 \times 10^{-16}$).
2. **Summer vs. Winter**: Summer generated the highest delay rate (**27.0%**) due to afternoon thunderstorms intersecting with peak passenger volume.
3. **Daily Cascade**: Scheduled departure hour is the strongest operational delay factor ($OR = 3.46$ for evening departures vs morning baseline).
4. **Predictive Performance**: Logistic regression achieved a holdout **ROC-AUC of 0.650**, identifying snowfall ($OR = 1.82\text{/cm}$) and precipitation ($OR = 1.14\text{/mm}$) as significant risk drivers.
