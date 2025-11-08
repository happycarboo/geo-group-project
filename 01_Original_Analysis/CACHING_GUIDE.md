# Caching Guide - Save & Load Results

## How It Works

The script now **automatically saves and loads** accessibility calculation results!

### First Run
1. Script calculates accessibility for all 12,847 HDB buildings (takes several minutes)
2. **Automatically saves** results to `cache_accessibility/hdb_accessibility.csv`
3. Next time you run, it will load from cache instead!

### Subsequent Runs
1. Script checks for cached file
2. If found and valid → **Loads instantly** (saves time!)
3. If not found or invalid → Recalculates and saves again

## Configuration

In `20_mins_city_analysis.R`, around line 428:

```r
USE_CACHE <- TRUE   # Load from cache if available (faster!)
USE_CACHE <- FALSE  # Force recalculation (if data changed)
```

## When to Force Recalculation

Set `USE_CACHE <- FALSE` if:
- ✅ You updated HDB data files
- ✅ You updated amenity data (schools, clinics, etc.)
- ✅ You want fresh calculations
- ✅ Cache seems corrupted

## Cache Location

- **Cache folder**: `cache_accessibility/`
- **Cache file**: `cache_accessibility/hdb_accessibility.csv`
- **Cache size**: ~1-2 MB (small file, loads instantly)

## Benefits

**Before caching:**
- Every run: Calculate for 12,847 HDBs (5-15 minutes) ⏱️

**With caching:**
- First run: Calculate and save (5-15 minutes) ⏱️
- Next runs: Load from cache (< 1 second) ⚡

**Time saved: 99%+** 🚀

## Cache Validation

The script automatically checks:
- ✅ Cache file exists
- ✅ Cache has correct number of HDBs
- ✅ If invalid → Recalculates automatically

## Manual Cache Management

**Delete cache to force recalculation:**
```r
# In R:
unlink("cache_accessibility", recursive = TRUE)
```

**Or delete manually:**
- Delete the `cache_accessibility` folder

---

**That's it!** The caching is automatic - just run the script normally and it will save/load results automatically! 🎯

