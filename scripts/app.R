# scripts/app.R
# DATA 607 Final Project: Interactive Flight Delay Risk Calculator (Shiny App)

suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
  library(bsicons)
  library(dplyr)
  library(ggplot2)
  library(scales)
})

# Load trained logistic regression model
model_path <- model_path <- if (file.exists("data/processed/delay_model.rds")) {
  "data/processed/delay_model.rds"
} else if (file.exists("../data/processed/delay_model.rds")) {
  "../data/processed/delay_model.rds"
} else {
  "data/processed/delay_model.rds"
}
if (file.exists(model_path)) {
  delay_model <- readRDS(model_path)
} else {
  stop("Model file not found. Run scripts/05_predictive_modeling.R first.")
}

ui <- page_sidebar(
  theme = bs_theme(
    version = 5,
    bootswatch = "cerulean",
    primary = "#2563eb",
    base_font = font_google("Inter")
  ),
  title = "✈️ 2025 Flight Delay Risk Estimator | DATA 607",
  
  sidebar = sidebar(
    title = "Flight & Weather Parameters",
    width = 320,
    
    selectInput(
      "airport", "Origin Airport:",
      choices = c("Atlanta (ATL)" = "ATL", "Boston (BOS)" = "BOS",
                  "Newark (EWR)" = "EWR", "New York JFK (JFK)" = "JFK",
                  "New York LaGuardia (LGA)" = "LGA"),
      selected = "JFK"
    ),
    
    selectInput(
      "season", "Travel Season:",
      choices = c("Winter (Dec-Feb)" = "Winter", "Spring (Mar-May)" = "Spring",
                  "Summer (Jun-Aug)" = "Summer", "Fall (Sep-Nov)" = "Fall"),
      selected = "Summer"
    ),
    
    sliderInput(
      "hour", "Scheduled Departure Hour (24h):",
      min = 0, max = 23, value = 18, step = 1
    ),
    
    radioButtons(
      "weekend", "Day Type:",
      choices = c("Weekday" = "Weekday", "Weekend" = "Weekend"),
      selected = "Weekday", inline = TRUE
    ),
    
    hr(),
    h5("Forecasted Weather Conditions"),
    
    sliderInput("temp", "Temperature (°C):", min = -15, max = 38, value = 22, step = 1),
    sliderInput("precip", "Precipitation (mm/h):", min = 0, max = 20, value = 2, step = 0.5),
    sliderInput("snow", "Snowfall (cm/h):", min = 0, max = 15, value = 0, step = 0.5),
    sliderInput("wind", "Wind Speed (km/h):", min = 0, max = 65, value = 20, step = 1)
  ),
  
  layout_columns(
    col_widths = c(12),
    card(
      card_header("Predicted Departure Delay Risk (>= 15 Minutes)"),
      layout_columns(
        col_widths = c(4, 8),
        uiOutput("risk_box_ui"),
        card_body(
          h4(textOutput("risk_label")),
          p(textOutput("recommendation_text"), style = "font-size: 1.05rem; line-height: 1.6;"),
          p(textOutput("details_text"), style = "color: #64748b; font-size: 0.9rem;")
        )
      )
    )
  ),
  
  layout_columns(
    col_widths = c(6, 6),
    card(
      card_header("Delay Probability by Departure Time of Day"),
      plotOutput("time_curve_plot", height = "320px")
    ),
    card(
      card_header("Baseline vs. Adverse Weather Sensitivity"),
      plotOutput("sensitivity_plot", height = "320px")
    )
  )
)

server <- function(input, output, session) {
  
  # Determine time of day factor from hour input
  time_of_day <- reactive({
    h <- input$hour
    if (h >= 5 && h < 12) {
      "Morning"
    } else if (h >= 12 && h < 17) {
      "Afternoon"
    } else if (h >= 17 && h < 22) {
      "Evening"
    } else {
      "Night"
    }
  })
  
  # Reactive prediction
  pred_prob <- reactive({
    newdata <- data.frame(
      Origin = factor(input$airport, levels = c("ATL", "BOS", "EWR", "JFK", "LGA")),
      Season = factor(input$season, levels = c("Winter", "Spring", "Summer", "Fall")),
      TimeOfDay = factor(time_of_day(), levels = c("Morning", "Afternoon", "Evening", "Night")),
      IsWeekend = factor(input$weekend, levels = c("Weekday", "Weekend")),
      temp_c = input$temp,
      precipitation_mm = input$precip,
      snowfall_cm = input$snow,
      wind_speed_kmh = input$wind
    )
    
    as.numeric(predict(delay_model, newdata = newdata, type = "response"))
  })
  
  output$risk_box_ui <- renderUI({
    p <- pred_prob()
    theme_color <- if (p < 0.20) "success" else if (p < 0.35) "warning" else "danger"
    icon_name <- if (p < 0.20) "check-circle-fill" else if (p < 0.35) "exclamation-triangle-fill" else "shield-fill-exclamation"
    
    value_box(
      title = "Estimated Delay Probability",
      value = sprintf("%.1f%%", p * 100),
      showcase = bs_icon(icon_name),
      theme = theme_color
    )
  })
  
  output$risk_label <- renderText({
    p <- pred_prob()
    if (p < 0.20) "🟢 Low Delay Risk" else if (p < 0.35) "🟡 Moderate Delay Risk" else "🔴 High Delay Risk"
  })
  
  output$recommendation_text <- renderText({
    p <- pred_prob()
    tod <- time_of_day()
    if (p > 0.35) {
      if (input$snow > 0 || input$precip > 5 || input$wind > 35) {
        "Severe weather alerts active. Expect ground delay programs, de-icing operations, and holding patterns. Recommended: monitor airline notifications and consider rebooking to an earlier morning slot."
      } else {
        "High congestion anticipated during this evening / summer departure block. Recommended: allow extra terminal transit time and expect minor gate holds."
      }
    } else if (p > 0.20) {
      "Normal seasonal operations with moderate delay potential. Allow standard buffer times for connections."
    } else {
      "Optimal travel window! Early departure slots and mild weather conditions provide the most reliable on-time performance."
    }
  })
  
  output$details_text <- renderText({
    sprintf("Airport: %s | Season: %s | Departure Block: %s (%02d:00) | Day: %s",
            input$airport, input$season, time_of_day(), input$hour, input$weekend)
  })
  
  output$time_curve_plot <- renderPlot({
    hours_df <- data.frame(
      Hour = 5:23,
      TimeOfDay = factor(case_when(
        5:23 < 12 ~ "Morning",
        5:23 < 17 ~ "Afternoon",
        5:23 < 22 ~ "Evening",
        TRUE ~ "Night"
      ), levels = c("Morning", "Afternoon", "Evening", "Night")),
      Origin = factor(input$airport, levels = c("ATL", "BOS", "EWR", "JFK", "LGA")),
      Season = factor(input$season, levels = c("Winter", "Spring", "Summer", "Fall")),
      IsWeekend = factor(input$weekend, levels = c("Weekday", "Weekend")),
      temp_c = input$temp,
      precipitation_mm = input$precip,
      snowfall_cm = input$snow,
      wind_speed_kmh = input$wind
    )
    
    hours_df$Prob <- predict(delay_model, newdata = hours_df, type = "response")
    
    ggplot(hours_df, aes(x = Hour, y = Prob)) +
      geom_area(fill = "#93c5fd", alpha = 0.4) +
      geom_line(color = "#2563eb", linewidth = 1.2) +
      geom_point(data = filter(hours_df, Hour == input$hour), color = "#dc2626", size = 4) +
      scale_x_continuous(breaks = seq(5, 23, by = 2), labels = sprintf("%02d:00", seq(5, 23, by = 2))) +
      scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, max(0.5, max(hours_df$Prob) * 1.15))) +
      labs(
        x = "Departure Hour", y = "Predicted Delay Probability",
        title = sprintf("Hourly Risk Trajectory at %s (Red Point = %02d:00)", input$airport, input$hour)
      ) +
      theme_minimal(base_size = 12) +
      theme(plot.title = element_text(face = "bold", size = 12))
  })
  
  output$sensitivity_plot <- renderPlot({
    scenarios <- tibble(
      Scenario = c("Ideal Clear", "Current Input", "Heavy Rain (5mm)", "Snowstorm (2cm)", "High Winds (45km/h)"),
      temp_c = c(20, input$temp, 15, -2, 10),
      precipitation_mm = c(0, input$precip, 5, 1, 0),
      snowfall_cm = c(0, input$snow, 0, 2, 0),
      wind_speed_kmh = c(10, input$wind, 20, 30, 45),
      Origin = factor(input$airport, levels = c("ATL", "BOS", "EWR", "JFK", "LGA")),
      Season = factor(input$season, levels = c("Winter", "Spring", "Summer", "Fall")),
      TimeOfDay = factor(time_of_day(), levels = c("Morning", "Afternoon", "Evening", "Night")),
      IsWeekend = factor(input$weekend, levels = c("Weekday", "Weekend"))
    )
    
    scenarios$Prob <- predict(delay_model, newdata = scenarios, type = "response")
    
    ggplot(scenarios, aes(x = reorder(Scenario, Prob), y = Prob, fill = Scenario == "Current Input")) +
      geom_col(width = 0.6, show.legend = FALSE) +
      geom_text(aes(label = sprintf("%.1f%%", Prob * 100)), hjust = -0.1, fontface = "bold", size = 4) +
      scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, max(0.6, max(scenarios$Prob) * 1.2))) +
      scale_fill_manual(values = c("FALSE" = "#94a3b8", "TRUE" = "#2563eb")) +
      coord_flip() +
      labs(
        x = "", y = "Delay Probability (>= 15 min)",
        title = "Weather Scenario Comparison for Selected Flight"
      ) +
      theme_minimal(base_size = 12) +
      theme(plot.title = element_text(face = "bold", size = 12))
  })
}

# Run with shinyApp(ui, server) if executed directly
if (interactive() || !is.null(shiny::shinyOptions()$appDir)) {
  shinyApp(ui = ui, server = server)
}
