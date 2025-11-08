# Original 20-Minute City Analysis

This directory contains the **original baseline analysis** of Singapore's 20-minute city maturity assessment.

## Files

### Analysis Scripts
- `20_mins_city_analysis.R` - Main R script for original analysis
- `20_mins_city_analysis.Rmd` - R Markdown report with original scoring

### Output Files
- `hdb_maturity_scores.csv` - Original maturity scores (0-250 points)
- `hdb_with_maturity_scores.gpkg` - Spatial data with original scores
- `district_maturity_summary.csv` - District-level summary
- `district_analysis.csv` - District analysis
- `postal_analysis.csv` - Postal code analysis
- `problematic_hdb_analysis.csv` - HDBs with low scores
- `hdb_with_districts.gpkg` - HDB buildings with district information

### Documentation
- `20_MIN_CITY_MATURITY_REPORT.md` - Original analysis report

## Original Scoring System

### Total Score: 0-250 points
- **Schools**: 0-50 points
- **Clinics**: 0-50 points
- **Supermarkets**: 0-50 points
- **Food** (Hawker Centres or Restaurants): 0-50 points
- **Parks**: 0-50 points

### Scoring Logic
- Base score: 25 points if any facility exists within 20-min walk
- Additional points: 5 points per facility (capped at 25 additional points)
- Two-tier food system: Hawker centres preferred, restaurants as fallback

### Maturity Levels
- **Excellent**: ≥200 points
- **Good**: 150-199 points
- **Moderate**: 100-149 points
- **Basic**: 50-99 points
- **Poor**: <50 points

## How to Run

### Option 1: Run R Script
```r
source("20_mins_city_analysis.R")
```

### Option 2: Knit R Markdown
```r
rmarkdown::render("20_mins_city_analysis.Rmd")
```

## Data Requirements

All data files should be in parent directories:
- `../HDB/` - HDB building data
- `../Education/` - School data
- `../Medical/` - Clinic data
- `../Retail/` - Supermarket data
- `../Eat/` - Food establishment data
- `../park/` - Park data
- `../SG Map/` - Singapore administrative boundaries

## Notes

- This is the baseline analysis used for comparison
- All facilities within each category are treated equally
- No differentiation between facility types
- Results show high concentration of "Excellent" scores (99%+)

