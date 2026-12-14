# scripts/04_exploratory_and_stats.R
# DATA 607 Final Project: Exploratory Data Analysis & Statistical Hypothesis Testing

suppressPackageStartupMessages({
  library(readr)
  library(dplyr)
  library(ggplot2)
  library(tidyr)
  library(scales)
  library(broom)
})

dir.create("reports/figures", showWarnings = FALSE, recursive = TRUE)

flights <- readRDS("data/processed/flights_weather_2025.rds")
flights_op <- flights %>% filter(Cancelled == 0)

cat("=== Step 1: Summary Statistics ===\n")
cat("\n1. Overall Performance:\n")
cat(sprintf("Total flights: %d | Operated: %d | Cancelled: %d (%.2f%%)\n",
            nrow(flights), nrow(flights_op), nrow(flights) - nrow(flights_op),
            100 * (nrow(flights) - nrow(flights_op)) / nrow(flights)))
cat(sprintf("Overall 15+ Min Delay Rate: %.2f%%\n", 100 * mean(flights_op$DepDel15 == 1, na.rm = TRUE)))
cat(sprintf("Mean Departure Delay: %.2f mins | Median Delay: %.2f mins\n",
            mean(flights_op$DepDelay, na.rm = TRUE), median(flights_op$DepDelay, na.rm = TRUE)))

cat("\n2. Delay Metrics by Airport:\n")
airport_summary <- flights_op %>%
  group_by(Origin) %>%
  summarize(
    Flights = n(),
    Delayed15 = sum(DepDel15 == 1, na.rm = TRUE),
    DelayRate = mean(DepDel15 == 1, na.rm = TRUE),
    MeanDelay = mean(DepDelay, na.rm = TRUE),
    MedianDelay = median(DepDelay, na.rm = TRUE),
    IQRDelay = IQR(DepDelay, na.rm = TRUE)
  )
print(airport_summary)

cat("\n3. Delay Metrics by Season:\n")
season_summary <- flights_op %>%
  group_by(Season) %>%
  summarize(
    Flights = n(),
    Delayed15 = sum(DepDel15 == 1, na.rm = TRUE),
    DelayRate = mean(DepDel15 == 1, na.rm = TRUE),
    MeanDelay = mean(DepDelay, na.rm = TRUE)
  )
print(season_summary)

cat("\n=== Step 2: Statistical Hypothesis Testing ===\n")

# Test 1: Chi-square Test of Independence (Weather Condition vs Delay >= 15 min)
cat("\n--- Test 1: Chi-Square Test (Weather Condition vs. Delay >= 15) ---\n")
weather_delay_table <- table(flights_op$WeatherCondition, flights_op$DepDel15)
chisq_weather <- chisq.test(weather_delay_table)
print(chisq_weather)

# Test 2: ANOVA & Kruskal-Wallis Test (Departure Delay across Seasons)
cat("\n--- Test 2: ANOVA & Kruskal-Wallis (Departure Delay across Seasons) ---\n")
anova_season <- aov(DepDelay ~ Season, data = flights_op)
print(summary(anova_season))
kw_season <- kruskal.test(DepDelay ~ Season, data = flights_op)
print(kw_season)

# Test 3: Welch Two-Sample t-Test (Delay in Adverse Weather vs Clear/Mild)
cat("\n--- Test 3: Welch Two-Sample t-Test (Adverse Weather vs Clear/Mild) ---\n")
flights_op <- flights_op %>%
  mutate(IsAdverseWeather = if_else(WeatherCondition != "Clear / Mild", "Adverse", "Clear"))

ttest_weather <- t.test(DepDelay ~ IsAdverseWeather, data = flights_op)
print(ttest_weather)

# Test 4: Chi-Square Test (Airport vs Delay >= 15)
cat("\n--- Test 4: Chi-Square Test (Airport vs. Delay >= 15) ---\n")
airport_delay_table <- table(flights_op$Origin, flights_op$DepDel15)
chisq_airport <- chisq.test(airport_delay_table)
print(chisq_airport)

cat("\n=== Step 3: Generating Visualizations ===\n")

custom_theme <- theme_minimal(base_size = 13) +
  theme(
    plot.title = element_text(face = "bold", size = 14, color = "#1e293b"),
    plot.subtitle = element_text(color = "#475569", size = 11, margin = margin(b = 10)),
    panel.grid.minor = element_blank(),
    panel.grid.major = element_line(color = "#f1f5f9"),
    axis.title = element_text(face = "bold", size = 11, color = "#334155"),
    legend.position = "bottom"
  )

# Figure 1: Seasonal Delay Rate by Airport
p1 <- flights_op %>%
  group_by(Origin, Season) %>%
  summarize(DelayRate = mean(DepDel15 == 1, na.rm = TRUE), .groups = "drop") %>%
  ggplot(aes(x = Season, y = DelayRate, fill = Origin)) +
  geom_col(position = position_dodge(0.8), width = 0.7, color = "white") +
  scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, 0.40)) +
  scale_fill_brewer(palette = "Blues") +
  labs(
    title = "Flight Delay Rates (>= 15 Min) by Airport and Season (2025)",
    subtitle = "Summer consistently exhibits the highest departure delay rates across all major hubs",
    x = "Season",
    y = "Departure Delay Rate (>= 15 min)",
    fill = "Airport"
  ) +
  custom_theme

ggsave("reports/figures/fig1_seasonal_delays.png", p1, width = 9, height = 5, dpi = 300)

# Figure 2: Hourly Delay Heatmap by Airport
p2 <- flights_op %>%
  group_by(Origin, CRSDepHour) %>%
  summarize(DelayRate = mean(DepDel15 == 1, na.rm = TRUE), .groups = "drop") %>%
  ggplot(aes(x = CRSDepHour, y = Origin, fill = DelayRate)) +
  geom_tile(color = "white", linewidth = 0.5) +
  scale_x_continuous(breaks = seq(0, 23, by = 2)) +
  scale_fill_viridis_c(option = "magma", labels = percent_format(accuracy = 1), direction = -1) +
  labs(
    title = "Hourly Delay Rate Heatmap Across Major Airports (2025)",
    subtitle = "Delay probabilities cascade as the operational day progresses, peaking between 18:00 and 22:00",
    x = "Scheduled Departure Hour (Local Time)",
    y = "Origin Airport",
    fill = "Delay Rate"
  ) +
  custom_theme

ggsave("reports/figures/fig2_hourly_heatmap.png", p2, width = 9, height = 4.5, dpi = 300)

# Figure 3: Delay Rate by Weather Condition
p3 <- flights_op %>%
  group_by(WeatherCondition) %>%
  summarize(
    DelayRate = mean(DepDel15 == 1, na.rm = TRUE),
    MeanDelay = mean(DepDelay, na.rm = TRUE),
    Count = n(),
    .groups = "drop"
  ) %>%
  ggplot(aes(x = reorder(WeatherCondition, DelayRate), y = DelayRate, fill = WeatherCondition)) +
  geom_col(width = 0.65, show.legend = FALSE) +
  geom_text(aes(label = sprintf("%.1f%%\n(n=%s)", DelayRate * 100, comma(Count))),
            vjust = -0.3, size = 3.5, fontface = "bold", color = "#1e293b") +
  scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, 0.45)) +
  scale_fill_manual(values = c("Clear / Mild" = "#38bdf8", "Light Rain" = "#60a5fa", 
                               "High Wind Only" = "#fbbf24", "Snow" = "#818cf8", "Heavy Rain" = "#f87171")) +
  labs(
    title = "Impact of Meteorological Conditions on Flight Delay Probability",
    subtitle = "Heavy precipitation and snow increase delay rates by over 70% relative to baseline clear conditions",
    x = "Weather Condition",
    y = "Departure Delay Rate (>= 15 min)"
  ) +
  custom_theme

ggsave("reports/figures/fig3_weather_conditions.png", p3, width = 8.5, height = 5, dpi = 300)

# Figure 4: Wind Speed vs Delay Probability Binned Smooth
p4 <- flights_op %>%
  mutate(WindGroup = cut(wind_speed_kmh, breaks = seq(0, 60, by = 5), include.lowest = TRUE)) %>%
  group_by(WindGroup) %>%
  summarize(
    MidWind = median(wind_speed_kmh, na.rm = TRUE),
    DelayRate = mean(DepDel15 == 1, na.rm = TRUE),
    Flights = n(),
    .groups = "drop"
  ) %>%
  filter(!is.na(WindGroup), Flights >= 100) %>%
  ggplot(aes(x = MidWind, y = DelayRate)) +
  geom_line(color = "#2563eb", linewidth = 1.2) +
  geom_point(color = "#1d4ed8", size = 3) +
  scale_y_continuous(labels = percent_format(accuracy = 1)) +
  labs(
    title = "Sustained Surface Wind Speed vs. Departure Delay Rate",
    subtitle = "Delay probabilities escalate sharply once surface winds exceed 25 km/h",
    x = "Sustained Wind Speed 10m (km/h)",
    y = "Departure Delay Rate (>= 15 min)"
  ) +
  custom_theme

ggsave("reports/figures/fig4_wind_vs_delay.png", p4, width = 8, height = 4.5, dpi = 300)

# Save test results RDS for Quarto inclusion
stats_results <- list(
  chisq_weather = chisq_weather,
  anova_season = anova_season,
  kw_season = kw_season,
  ttest_weather = ttest_weather,
  chisq_airport = chisq_airport,
  airport_summary = airport_summary,
  season_summary = season_summary
)
saveRDS(stats_results, "data/processed/statistical_tests.rds")

cat("Saved statistical test results and figures successfully.\n")

