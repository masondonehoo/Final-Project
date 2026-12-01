# API.R
# Plumber API serving the best NBA ShotOutcome predictive model

library(tidyverse)
library(tidymodels)
library(rpart)
library(ranger)
library(bundle)
library(plumber)


# Reading data, compute predictor defaults, and load the final fitted model

nba_raw <- readRDS("nba_cleaned.rds")

nba_model_data <- nba_raw %>%
  select(ShotOutcome, ShotDist, ShotType, SecLeft, ScoreDiff, QuarterLabel) %>%
  drop_na() %>%
  mutate(
    ShotOutcome = factor(ShotOutcome, levels = c("make", "miss")),
    ShotType = factor(ShotType),
    QuarterLabel = factor(QuarterLabel, levels = c("Q1", "Q2", "Q3", "Q4", "OT1", "OT2"))
  ) %>%
  droplevels()

# Default values: mean for numeric predictors, most prevalent class for categorical
default_shot_dist <- round(mean(nba_model_data$ShotDist, na.rm = TRUE), 2)
default_sec_left <- round(mean(nba_model_data$SecLeft, na.rm = TRUE), 2)
default_score_diff <- round(mean(nba_model_data$ScoreDiff, na.rm = TRUE), 2)

default_shot_type <- nba_model_data %>%
  count(ShotType, sort = TRUE) %>%
  slice(1) %>%
  pull(ShotType) %>%
  as.character()

default_quarter_label <- nba_model_data %>%
  count(QuarterLabel, sort = TRUE) %>%
  slice(1) %>%
  pull(QuarterLabel) %>%
  as.character()

# Load the bundled winning model fit to the entire dataset in index.qmd
final_model <- bundle::unbundle(readRDS("final_model_bundle.rds"))

# 2. Define Plumber API Endpoints

#* @apiTitle NBA 2020-2021 Shot Outcome Prediction API
#* @apiDescription Predicts whether an NBA field-goal attempt is a make or miss based on pre-shot context.

#* Predict NBA shot outcome and make/miss probabilities
#* @param ShotDist Shot distance in feet (numeric; default = dataset mean)
#* @param ShotType Type of shot attempted (character; default = most prevalent class)
#* @param SecLeft Seconds remaining in the quarter (numeric; default = dataset mean)
#* @param ScoreDiff Score differential Home - Away (numeric; default = dataset mean)
#* @param QuarterLabel Game quarter Q1, Q2, Q3, Q4, OT1, OT2 (character; default = most prevalent class)
#* @get /pred
function(
  ShotDist = default_shot_dist,
  ShotType = default_shot_type,
  SecLeft = default_sec_left,
  ScoreDiff = default_score_diff,
  QuarterLabel = default_quarter_label
) {
  new_obs <- tibble(
    ShotDist = as.numeric(ShotDist),
    ShotType = factor(str_trim(as.character(ShotType)), levels = levels(nba_model_data$ShotType)),
    SecLeft = as.numeric(SecLeft),
    ScoreDiff = as.numeric(ScoreDiff),
    QuarterLabel = factor(str_trim(as.character(QuarterLabel)), levels = levels(nba_model_data$QuarterLabel))
  )

  pred_class <- predict(final_model, new_data = new_obs, type = "class")
  pred_prob  <- predict(final_model, new_data = new_obs, type = "prob")

  list(
    inputs = list(
      ShotDist = new_obs$ShotDist,
      ShotType = as.character(new_obs$ShotType),
      SecLeft = new_obs$SecLeft,
      ScoreDiff = new_obs$ScoreDiff,
      QuarterLabel = as.character(new_obs$QuarterLabel)
    ),
    predicted_outcome = as.character(pred_class$.pred_class),
    prob_make = round(pred_prob$.pred_make, 4),
    prob_miss = round(pred_prob$.pred_miss, 4)
  )
}

#* Return author name and rendered GitHub Pages site URL
#* @get /info
function() {
  list(
    name = "Mason Donehoo",
    github_pages_url = "https://masondonehoo.github.io/Final-Project/"
  )
}

# -------------------------------------------------------------------------
# 3. Example API Calls (copy and paste to test when API is running on port 8000)
# -------------------------------------------------------------------------
# To run locally in R:
#   plumber::pr("API.R") |> plumber::pr_run(port = 8000)
#
# Example 1: Default values (mean numeric predictors, most prevalent categorical predictors)
#   Browser / curl URL:
#     http://localhost:8000/pred
#   R (httr):
#     httr::content(httr::GET("http://localhost:8000/pred"))
#
# Example 2: Close-range 2-pt dunk late in Q4 of a close game
#   Browser / curl URL:
#     http://localhost:8000/pred?ShotDist=1&ShotType=2-pt%20dunk&SecLeft=45&ScoreDiff=2&QuarterLabel=Q4
#   R (httr):
#     httr::content(httr::GET("http://localhost:8000/pred?ShotDist=1&ShotType=2-pt%20dunk&SecLeft=45&ScoreDiff=2&QuarterLabel=Q4"))
#
# Example 3: Deep 3-pt jump shot early in Q1 with home team trailing
#   Browser / curl URL:
#     http://localhost:8000/pred?ShotDist=26&ShotType=3-pt%20jump%20shot&SecLeft=600&ScoreDiff=-8&QuarterLabel=Q1
#   R (httr):
#     httr::content(httr::GET("http://localhost:8000/pred?ShotDist=26&ShotType=3-pt%20jump%20shot&SecLeft=600&ScoreDiff=-8&QuarterLabel=Q1"))
#
# Bonus — Info endpoint:
#   Browser / curl URL:
#     http://localhost:8000/info
#   R (httr):
#     httr::content(httr::GET("http://localhost:8000/info"))
