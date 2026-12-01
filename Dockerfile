FROM --platform=linux/amd64 rstudio/plumber

# System dependencies for plumber, tidyverse, and tidymodels
RUN apt-get update -qq && apt-get install -y \
    libssl-dev \
    libcurl4-gnutls-dev \
    libpng-dev \
    libxml2-dev \
    libfontconfig1-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libfreetype6-dev \
    libtiff5-dev \
    libjpeg-dev \
    pandoc

# Install required R packages
RUN R -e "install.packages(c('tidyverse', 'tidymodels', 'rpart', 'ranger', 'bundle', 'plumber'), Ncpus = parallel::detectCores())"

# Copy API script, dataset, and bundled final model into the image
COPY API.R API.R
COPY nba_cleaned.rds nba_cleaned.rds
COPY final_model_bundle.rds final_model_bundle.rds

# Expose port 8000 for the plumber API
EXPOSE 8000

# Run the plumber API when the container starts
ENTRYPOINT ["R", "-e", \
  "pr <- plumber::plumb('API.R'); pr$run(host='0.0.0.0', port=8000)"]
