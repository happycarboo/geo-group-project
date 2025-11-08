# R Files Summary

## Essential R Files (Kept)

### Main Analysis Files
- `01_Original_Analysis/20_mins_city_analysis.R` - Main R script for original analysis
- `01_Original_Analysis/20_mins_city_analysis.Rmd` - R Markdown report for original analysis

These are the **only necessary R files** for the original analysis.

## Removed R Files

### Exploratory/Generated Scripts
- `_generated_outputs/find_problematic_hdb.R` - Removed (exploratory script)
- `_generated_outputs/district_maturity_analysis.R` - Removed (generated script)

These were exploratory/generated scripts that are not needed for the main analysis.

## Usage

### Run Original Analysis
```r
# Option 1: Run R script
setwd("01_Original_Analysis")
source("20_mins_city_analysis.R")

# Option 2: Knit R Markdown (recommended for reports)
setwd("01_Original_Analysis")
rmarkdown::render("20_mins_city_analysis.Rmd")
```

## File Structure

```
20 MINS CITY/
├── 01_Original_Analysis/
│   ├── 20_mins_city_analysis.R      ✓ Main R script
│   └── 20_mins_city_analysis.Rmd   ✓ Main R Markdown
└── [data folders...]
```

All other R files have been removed to keep only the essential analysis files.

