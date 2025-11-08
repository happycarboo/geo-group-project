  # 20-Minute City Analysis: Singapore
# Spatial Analysis of HDB Buildings and Urban Accessibility

# Load required libraries
library(sf)
library(ggplot2)
library(dplyr)
library(leaflet)
library(stringr)  # For string manipulation in popups

cat("=== 20-MINUTE CITY ANALYSIS: SINGAPORE ===\n\n")

# 1. Load Data
cat("1. Loading data...\n")

# Load Singapore administrative boundaries
singapore_map <- st_read("SG Map/gadm41_SGP.gpkg", layer = "ADM_ADM_1")

# Load HDB building data
hdb_buildings <- st_read("HDB/HDBExistingBuilding.geojson")

# Load HDB structured data
hdb_data <- read.csv("HDB/hdb_structured_data.csv")

# Load Singapore schools data
schools_data <- read.csv("Education/schools_with_geography.csv")

# Convert schools to spatial points
schools_sf <- schools_data %>%
  filter(!is.na(latitude) & !is.na(longitude)) %>%
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326) %>%
  st_transform(st_crs(singapore_map))

# Load CHAS clinics data
chas_clinics <- st_read("Medical/CHASClinics.geojson")

# Load supermarkets data
supermarkets_data <- read.csv("Retail/ListingofSupermarkets_with_geo.csv")

# Convert supermarkets to spatial points
supermarkets_sf <- supermarkets_data %>%
  filter(!is.na(latitude) & !is.na(longitude) & 
         geo_lookup_status == "Success") %>%
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326) %>%
  st_transform(st_crs(singapore_map))

# Load hawker centres data
hawker_centres_data <- read.csv("Eat/ListofGovernmentMarketsHawkerCentres_with_geo.csv")

# Load certificate grading data (for two-tier food scoring)
cat("Loading certificate grading data for food access scoring...\n")
certificate_grading <- st_read("Eat/CertificateGradingInfoofLicensedEatingEstablishmentsGEOJSON.geojson", quiet = TRUE)

# Extract details from CertificateGrading HTML Description fields
extract_from_html <- function(description, field_name) {
  if (is.na(description) || description == "" || is.null(description)) return("N/A")
  # Pattern to find the field and extract its value
  pattern <- paste0("<th>", field_name, "</th>\\s*<td>(.*?)</td>")
  match <- str_extract(description, pattern)
  if (!is.na(match) && match != "") {
    # Extract the value between <td> and </td>
    value <- gsub(paste0(".*<th>", field_name, "</th>\\s*<td>"), "", match)
    value <- gsub("</td>.*", "", value)
    value <- trimws(value)
    return(ifelse(is.na(value) || value == "", "N/A", value))
  }
  return("N/A")
}

# Extract details from CertificateGrading
if ("Description" %in% names(certificate_grading)) {
  certificate_grading$licensee_name <- sapply(certificate_grading$Description, function(d) {
    extract_from_html(d, "LICENSEE_NAME")
  })
  certificate_grading$grade <- sapply(certificate_grading$Description, function(d) {
    extract_from_html(d, "GRADE")
  })
  certificate_grading$address <- sapply(certificate_grading$Description, function(d) {
    extract_from_html(d, "PREMISES_ADDRESS")
  })
  certificate_grading$licence_number <- sapply(certificate_grading$Description, function(d) {
    extract_from_html(d, "LICENCE_NUMBER")
  })
} else {
  certificate_grading$licensee_name <- "N/A"
  certificate_grading$grade <- "N/A"
  certificate_grading$address <- "N/A"
  certificate_grading$licence_number <- "N/A"
}

# Convert certificate grading to spatial points (these are restaurants/food establishments)
# Note: Certificate grading data should already be points, but ensure it's in the right format
certificate_grading_points <- st_point_on_surface(certificate_grading)

cat("- Certificate Grading Info:", nrow(certificate_grading), "\n")
cat("  (Used in two-tier food scoring: Hawker Centres (tier 1), then Certificate Grading restaurants (tier 2))\n\n")

# Convert hawker centres to spatial points
hawker_centres_sf <- hawker_centres_data %>%
  filter(!is.na(latitude) & !is.na(longitude) & 
         geo_lookup_status == "Success") %>%
  st_as_sf(coords = c("longitude", "latitude"), crs = 4326) %>%
  st_transform(st_crs(singapore_map))

# Load parks data
parks <- st_read("park/NParksParksandNatureReserves.geojson")

# Convert park polygons to centroids for distance calculations
parks_centroids <- st_point_on_surface(parks)

cat("Data loaded successfully!\n")
cat("- Singapore districts:", nrow(singapore_map), "\n")
cat("- HDB buildings:", nrow(hdb_buildings), "\n")
cat("- HDB records:", nrow(hdb_data), "\n")
cat("- Schools:", nrow(schools_sf), "\n")
cat("- CHAS clinics:", nrow(chas_clinics), "\n")
cat("- Supermarkets:", nrow(supermarkets_sf), "\n")
cat("- Hawker Centres:", nrow(hawker_centres_sf), "\n")
cat("- Parks:", nrow(parks), "\n\n")

# 2. Basic Analysis
cat("2. Performing basic analysis...\n")

# Convert HDB buildings to points
hdb_points <- st_point_on_surface(hdb_buildings)

# Calculate area
total_area <- st_area(singapore_map) %>% sum() / 1000000
hdb_density <- nrow(hdb_points) / total_area

cat("Singapore area:", round(total_area, 2), "km²\n")
cat("HDB density:", round(hdb_density, 2), "buildings per km²\n")
cat("School density:", round(nrow(schools_sf) / total_area, 2), "schools per km²\n")
cat("Clinic density:", round(nrow(chas_clinics) / total_area, 2), "clinics per km²\n")
cat("Supermarket density:", round(nrow(supermarkets_sf) / total_area, 2), "supermarkets per km²\n")
cat("Hawker Centre density:", round(nrow(hawker_centres_sf) / total_area, 2), "hawker centres per km²\n")
cat("Park density:", round(nrow(parks) / total_area, 2), "parks per km²\n")
cat("HDB to School ratio:", round(nrow(hdb_points) / nrow(schools_sf), 1), ":1\n")
cat("HDB to Clinic ratio:", round(nrow(hdb_points) / nrow(chas_clinics), 1), ":1\n")
cat("HDB to Supermarket ratio:", round(nrow(hdb_points) / nrow(supermarkets_sf), 1), ":1\n")
cat("HDB to Hawker Centre ratio:", round(nrow(hdb_points) / nrow(hawker_centres_sf), 1), ":1\n")
cat("HDB to Park ratio:", round(nrow(hdb_points) / nrow(parks), 1), ":1\n")
cat("School to Clinic ratio:", round(nrow(schools_sf) / nrow(chas_clinics), 1), ":1\n\n")

# 3. District Analysis
cat("3. District-wise analysis...\n")

# Spatial join
hdb_with_districts <- st_join(hdb_points, singapore_map, join = st_within)

# Count by district
district_counts <- hdb_with_districts %>%
  st_drop_geometry() %>%
  group_by(NAME_1) %>%
  summarise(hdb_count = n(), .groups = 'drop') %>%
  arrange(desc(hdb_count))

cat("HDB buildings by district:\n")
print(district_counts)

# Schools by district analysis
schools_with_districts <- st_join(schools_sf, singapore_map, join = st_within)
school_district_counts <- schools_with_districts %>%
  st_drop_geometry() %>%
  group_by(NAME_1) %>%
  summarise(school_count = n(), .groups = 'drop') %>%
  arrange(desc(school_count))

cat("\nSchools by district:\n")
print(school_district_counts)

# CHAS clinics by district analysis
chas_with_districts <- st_join(chas_clinics, singapore_map, join = st_within)
chas_district_counts <- chas_with_districts %>%
  st_drop_geometry() %>%
  group_by(NAME_1) %>%
  summarise(clinic_count = n(), .groups = 'drop') %>%
  arrange(desc(clinic_count))

cat("\nCHAS clinics by district:\n")
print(chas_district_counts)

# Hawker centres by district analysis
hawker_with_districts <- st_join(hawker_centres_sf, singapore_map, join = st_within)
hawker_district_counts <- hawker_with_districts %>%
  st_drop_geometry() %>%
  group_by(NAME_1) %>%
  summarise(hawker_count = n(), .groups = 'drop') %>%
  arrange(desc(hawker_count))

cat("\nHawker centres by district:\n")
print(hawker_district_counts)

# Parks by district analysis
parks_with_districts <- st_join(parks_centroids, singapore_map, join = st_within)
parks_district_counts <- parks_with_districts %>%
  st_drop_geometry() %>%
  group_by(NAME_1) %>%
  summarise(park_count = n(), .groups = 'drop') %>%
  arrange(desc(park_count))

cat("\nParks by district:\n")
print(parks_district_counts)

# 4. Create Visualizations
cat("\n4. Creating interactive visualizations...\n")

# Create comprehensive interactive map
interactive_map <- leaflet() %>%
  addTiles() %>%
  addPolygons(
    data = singapore_map,
    fillColor = "lightblue",
    fillOpacity = 0.3,
    color = "white",
    weight = 2,
    popup = ~paste("<b>", NAME_1, "</b><br>",
                   "District:", NAME_1),
    group = "Districts"
  ) %>%
  addCircleMarkers(
    data = hdb_points,
    radius = 2,
    color = "red",
    fillOpacity = 0.6,
    popup = ~paste("HDB Building<br>",
                   "Name:", Name),
    group = "HDB Buildings"
  ) %>%
  addCircleMarkers(
    data = schools_sf,
    radius = 4,
    color = "blue",
    fillOpacity = 0.8,
    popup = ~paste("School<br>",
                   "Name:", school_name, "<br>",
                   "Type:", mainlevel_code, "<br>",
                   "Address:", address),
    group = "Schools"
  ) %>%
  addCircleMarkers(
    data = chas_clinics,
    radius = 4,
    color = "green",
    fillOpacity = 0.8,
    popup = ~paste("CHAS Clinic<br>",
                   "Name:", Name),
    group = "CHAS Clinics"
  ) %>%
  addCircleMarkers(
    data = supermarkets_sf,
    radius = 4,
    color = "orange",
    fillOpacity = 0.8,
    popup = ~paste("Supermarket<br>",
                   "Name:", business_name, "<br>",
                   "Address:", premise_address),
    group = "Supermarkets"
  ) %>%
  addCircleMarkers(
    data = hawker_centres_sf,
    radius = 4,
    color = "purple",
    fillOpacity = 0.8,
    popup = ~paste("Hawker Centre<br>",
                   "Name:", name_of_centre, "<br>",
                   "Type:", type_of_centre, "<br>",
                   "Location:", location_of_centre),
    group = "Hawker Centres"
  ) %>%
  addPolygons(
    data = parks,
    fillColor = "darkgreen",
    fillOpacity = 0.4,
    color = "green",
    weight = 2,
    popup = ~paste("Park<br>",
                   "Name:", NAME, "<br>",
                   "Type:", L_CODE, "<br>",
                   "Area:", round(Shape_Area / 1000000, 2), "km²"),
    group = "Parks"
  ) %>%
  addLayersControl(
    overlayGroups = c("Districts", "HDB Buildings", "Schools", "CHAS Clinics", "Supermarkets", "Hawker Centres", "Parks"),
    options = layersControlOptions(collapsed = FALSE)
  ) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(interactive_map)

# Create individual interactive maps for detailed analysis
cat("\nCreating individual interactive maps...\n")

# HDB Buildings Interactive Map
hdb_map <- leaflet() %>%
  addTiles() %>%
  addPolygons(
    data = singapore_map,
    fillColor = "lightgray",
    fillOpacity = 0.3,
    color = "white",
    weight = 2
  ) %>%
  addCircleMarkers(
    data = hdb_points,
    radius = 2,
    color = "red",
    fillOpacity = 0.6,
    popup = ~paste("HDB Building<br>",
                   "Name:", Name),
    clusterOptions = markerClusterOptions()
  ) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(hdb_map)

# Schools Interactive Map
schools_map <- leaflet() %>%
  addTiles() %>%
  addPolygons(
    data = singapore_map,
    fillColor = "lightgray",
    fillOpacity = 0.3,
    color = "white",
    weight = 2
  ) %>%
  addCircleMarkers(
    data = schools_sf,
    radius = 4,
    color = "blue",
    fillOpacity = 0.8,
    popup = ~paste("School<br>",
                   "Name:", school_name, "<br>",
                   "Type:", mainlevel_code, "<br>",
                   "Address:", address),
    clusterOptions = markerClusterOptions()
  ) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(schools_map)

# CHAS Clinics Interactive Map
clinics_map <- leaflet() %>%
  addTiles() %>%
  addPolygons(
    data = singapore_map,
    fillColor = "lightgray",
    fillOpacity = 0.3,
    color = "white",
    weight = 2
  ) %>%
  addCircleMarkers(
    data = chas_clinics,
    radius = 4,
    color = "green",
    fillOpacity = 0.8,
    popup = ~paste("CHAS Clinic<br>",
                   "Name:", Name),
    clusterOptions = markerClusterOptions()
  ) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(clinics_map)

# Supermarkets Interactive Map
supermarkets_map <- leaflet() %>%
  addTiles() %>%
  addPolygons(
    data = singapore_map,
    fillColor = "lightgray",
    fillOpacity = 0.3,
    color = "white",
    weight = 2
  ) %>%
  addCircleMarkers(
    data = supermarkets_sf,
    radius = 4,
    color = "orange",
    fillOpacity = 0.8,
    popup = ~paste("Supermarket<br>",
                   "Name:", business_name, "<br>",
                   "Address:", premise_address),
    clusterOptions = markerClusterOptions()
  ) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(supermarkets_map)

# Hawker Centres Interactive Map
hawker_map <- leaflet() %>%
  addTiles() %>%
  addPolygons(
    data = singapore_map,
    fillColor = "lightgray",
    fillOpacity = 0.3,
    color = "white",
    weight = 2
  ) %>%
  addCircleMarkers(
    data = hawker_centres_sf,
    radius = 4,
    color = "purple",
    fillOpacity = 0.8,
    popup = ~paste("Hawker Centre<br>",
                   "Name:", name_of_centre, "<br>",
                   "Type:", type_of_centre, "<br>",
                   "Location:", location_of_centre),
    clusterOptions = markerClusterOptions()
  ) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(hawker_map)

# Parks Interactive Map
parks_map <- leaflet() %>%
  addTiles() %>%
  addPolygons(
    data = singapore_map,
    fillColor = "lightgray",
    fillOpacity = 0.3,
    color = "white",
    weight = 2
  ) %>%
  addPolygons(
    data = parks,
    fillColor = "darkgreen",
    fillOpacity = 0.5,
    color = "green",
    weight = 2,
    popup = ~paste("Park<br>",
                   "Name:", NAME, "<br>",
                   "Type:", L_CODE, "<br>",
                   "Area:", round(Shape_Area / 1000000, 2), "km²")
  ) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(parks_map)

# 5. Postal Code Analysis
cat("\n5. Postal code analysis...\n")

hdb_postal_analysis <- hdb_data %>%
  mutate(postal_sector = substr(POSTAL_COD, 1, 2)) %>%
  group_by(postal_sector) %>%
  summarise(building_count = n(), .groups = 'drop') %>%
  arrange(desc(building_count))

cat("Top 10 postal sectors:\n")
print(head(hdb_postal_analysis, 10))

# 6. 20-MINUTE CITY MATURITY ASSESSMENT
cat("\n6. 20-MINUTE CITY MATURITY ASSESSMENT\n")
cat("================================================\n")

# Define parameters
cat("Walking speed: 80 meters/minute (average comfortable pace)\n")
cat("20-minute walking distance: 1,600 meters (1.6 km)\n\n")

WALKING_DISTANCE_20MIN <- 1600  # meters

# Transform all data to a projected CRS for accurate distance calculations
# Using SVY21 (EPSG:3414) - Singapore's official projected coordinate system
cat("Transforming to SVY21 coordinate system for accurate distance calculations...\n")
hdb_points_proj <- st_transform(hdb_points, 3414)
schools_sf_proj <- st_transform(schools_sf, 3414)
chas_clinics_proj <- st_transform(chas_clinics, 3414)
supermarkets_sf_proj <- st_transform(supermarkets_sf, 3414)
hawker_centres_sf_proj <- st_transform(hawker_centres_sf, 3414)
parks_centroids_proj <- st_transform(parks_centroids, 3414)
certificate_grading_proj <- st_transform(certificate_grading_points, 3414)
singapore_map_proj <- st_transform(singapore_map, 3414)

# ========================================================================
# CACHING CONFIGURATION
# ========================================================================
# Set USE_CACHE = FALSE to force recalculation (if data sources changed)
# Set USE_CACHE = TRUE to load cached results if available (much faster!)
# NOTE: After implementing two-tier food system, old caches will be invalidated automatically
USE_CACHE <- TRUE

# Cache directory
cache_dir <- "cache_accessibility"
if (!dir.exists(cache_dir)) {
  dir.create(cache_dir)
}

# Cache file path
accessibility_cache_file <- file.path(cache_dir, "hdb_accessibility.csv")

# ========================================================================

# 6.1 Calculate accessibility for each HDB
cat("\n6.1 Calculating accessibility scores for each HDB building...\n")

# Check if cached results exist
cache_valid <- FALSE
if (USE_CACHE && file.exists(accessibility_cache_file)) {
  cat("✓ Found cached accessibility results! Loading from:", accessibility_cache_file, "\n")
  hdb_accessibility <- read.csv(accessibility_cache_file, stringsAsFactors = FALSE)
  
  # Required columns for two-tier food system
  required_columns <- c("certificate_grading_within_20min", "nearest_certificate_grading_dist")
  missing_columns <- required_columns[!required_columns %in% names(hdb_accessibility)]
  
  # Verify cache matches current HDB count AND has required columns
  if (nrow(hdb_accessibility) == nrow(hdb_points_proj) && length(missing_columns) == 0) {
    cat("✓ Cache is valid (", nrow(hdb_accessibility), "HDB buildings with two-tier food system)\n")
    cat("  Skipping calculation - using cached results!\n")
    cat("  Set USE_CACHE <- FALSE to force recalculation.\n\n")
    cache_valid <- TRUE
  } else {
    if (length(missing_columns) > 0) {
      cat("⚠ Warning: Cache missing required columns:", paste(missing_columns, collapse = ", "), "\n")
      cat("  This cache was created before the two-tier food system was implemented.\n")
      cat("  Recalculating with new two-tier food system...\n\n")
    } else if (nrow(hdb_accessibility) != nrow(hdb_points_proj)) {
      cat("⚠ Warning: Cache has", nrow(hdb_accessibility), "HDBs but current data has", nrow(hdb_points_proj), "\n")
      cat("  Recalculating...\n\n")
    }
    cache_valid <- FALSE
  }
}

# Calculate if no cache or cache invalid
if (!cache_valid) {
  cat("Calculating accessibility scores (this may take several minutes)...\n")
  
  # For each HDB, count how many schools, clinics, supermarkets, and food establishments are within 20-min walking distance
  # Food access uses two-tier system: Hawker Centres (tier 1), then Certificate Grading restaurants (tier 2)
  hdb_accessibility <- data.frame(
  hdb_id = 1:nrow(hdb_points_proj),
  hdb_name = hdb_points_proj$Name,
  schools_within_20min = 0,
  clinics_within_20min = 0,
  supermarkets_within_20min = 0,
  hawker_centres_within_20min = 0,
  certificate_grading_within_20min = 0,  # Tier 2 food access
  parks_within_20min = 0,
  nearest_school_dist = NA,
  nearest_clinic_dist = NA,
  nearest_supermarket_dist = NA,
  nearest_hawker_dist = NA,
  nearest_certificate_grading_dist = NA,  # Tier 2 food access
  nearest_park_dist = NA
)

# Calculate distances (this may take a moment)
cat("Processing", nrow(hdb_points_proj), "HDB buildings...\n")

for (i in 1:nrow(hdb_points_proj)) {
  # Calculate distances to all schools
  school_distances <- st_distance(hdb_points_proj[i,], schools_sf_proj)
  school_distances_m <- as.numeric(school_distances)  # Convert to numeric meters
  schools_within <- sum(school_distances_m <= WALKING_DISTANCE_20MIN)
  nearest_school <- min(school_distances_m)
  
  # Calculate distances to all clinics
  clinic_distances <- st_distance(hdb_points_proj[i,], chas_clinics_proj)
  clinic_distances_m <- as.numeric(clinic_distances)  # Convert to numeric meters
  clinics_within <- sum(clinic_distances_m <= WALKING_DISTANCE_20MIN)
  nearest_clinic <- min(clinic_distances_m)
  
  # Calculate distances to all supermarkets
  supermarket_distances <- st_distance(hdb_points_proj[i,], supermarkets_sf_proj)
  supermarket_distances_m <- as.numeric(supermarket_distances)  # Convert to numeric meters
  supermarkets_within <- sum(supermarket_distances_m <= WALKING_DISTANCE_20MIN)
  nearest_supermarket <- min(supermarket_distances_m)
  
  # Calculate distances to all hawker centres (Tier 1 food access)
  hawker_distances <- st_distance(hdb_points_proj[i,], hawker_centres_sf_proj)
  hawker_distances_m <- as.numeric(hawker_distances)  # Convert to numeric meters
  hawker_centres_within <- sum(hawker_distances_m <= WALKING_DISTANCE_20MIN)
  nearest_hawker <- min(hawker_distances_m)
  
  # Calculate distances to all certificate grading restaurants (Tier 2 food access)
  cert_grading_distances <- st_distance(hdb_points_proj[i,], certificate_grading_proj)
  cert_grading_distances_m <- as.numeric(cert_grading_distances)  # Convert to numeric meters
  certificate_grading_within <- sum(cert_grading_distances_m <= WALKING_DISTANCE_20MIN)
  nearest_cert_grading <- min(cert_grading_distances_m)
  
  # Calculate distances to all parks
  park_distances <- st_distance(hdb_points_proj[i,], parks_centroids_proj)
  park_distances_m <- as.numeric(park_distances)  # Convert to numeric meters
  parks_within <- sum(park_distances_m <= WALKING_DISTANCE_20MIN)
  nearest_park <- min(park_distances_m)
  
  # Store results
  hdb_accessibility$schools_within_20min[i] <- schools_within
  hdb_accessibility$clinics_within_20min[i] <- clinics_within
  hdb_accessibility$supermarkets_within_20min[i] <- supermarkets_within
  hdb_accessibility$hawker_centres_within_20min[i] <- hawker_centres_within
  hdb_accessibility$certificate_grading_within_20min[i] <- certificate_grading_within
  hdb_accessibility$parks_within_20min[i] <- parks_within
  hdb_accessibility$nearest_school_dist[i] <- nearest_school
  hdb_accessibility$nearest_clinic_dist[i] <- nearest_clinic
  hdb_accessibility$nearest_supermarket_dist[i] <- nearest_supermarket
  hdb_accessibility$nearest_hawker_dist[i] <- nearest_hawker
  hdb_accessibility$nearest_certificate_grading_dist[i] <- nearest_cert_grading
  hdb_accessibility$nearest_park_dist[i] <- nearest_park
  
  # Progress indicator
  if (i %% 1000 == 0) {
    cat("  Processed", i, "/", nrow(hdb_points_proj), "HDB buildings\n")
  }
}

  cat("Accessibility calculation complete!\n")
  
  # Save to cache
  cat("\nSaving results to cache...\n")
  write.csv(hdb_accessibility, accessibility_cache_file, row.names = FALSE)
  cat("✓ Saved to:", accessibility_cache_file, "\n")
  cat("  Next run will automatically load from cache (set USE_CACHE <- FALSE to force recalculation).\n\n")
}

# 6.2 Calculate Maturity Scores
cat("\n6.2 Calculating 20-minute city maturity scores...\n")

# Maturity scoring system (0-250 scale: 50 points each for schools, clinics, supermarkets, hawker centres, parks)
hdb_maturity <- hdb_accessibility %>%
  mutate(
    # School accessibility score (0-50 points)
    # - 25 points: Has at least 1 school within 20-min walk
    # - Additional points: Up to 25 more points for multiple schools (capped at 5 schools)
    school_access_score = ifelse(schools_within_20min > 0, 25, 0) + 
                         pmin(schools_within_20min * 5, 25),
    
    # Clinic accessibility score (0-50 points)
    # - 25 points: Has at least 1 clinic within 20-min walk
    # - Additional points: Up to 25 more points for multiple clinics (capped at 5 clinics)
    clinic_access_score = ifelse(clinics_within_20min > 0, 25, 0) + 
                         pmin(clinics_within_20min * 5, 25),
    
    # Supermarket accessibility score (0-50 points)
    # - 25 points: Has at least 1 supermarket within 20-min walk
    # - Additional points: Up to 25 more points for multiple supermarkets (capped at 5 supermarkets)
    supermarket_access_score = ifelse(supermarkets_within_20min > 0, 25, 0) + 
                              pmin(supermarkets_within_20min * 5, 25),
    
    # Food access score (0-50 points) - TWO-TIER SYSTEM:
    # Tier 1 (Preferred): Hawker Centres
    # Tier 2 (Fallback): Certificate Grading restaurants
    # - If hawker centres available: Use hawker centre count
    # - If no hawker centres: Use certificate grading restaurant count
    # - 25 points: Has at least 1 food establishment within 20-min walk
    # - Additional points: Up to 25 more points for multiple establishments (capped at 5)
    food_access_count = ifelse(hawker_centres_within_20min > 0, 
                               hawker_centres_within_20min, 
                               certificate_grading_within_20min),
    food_access_score = ifelse(food_access_count > 0, 25, 0) + 
                        pmin(food_access_count * 5, 25),
    # Also keep separate hawker score for reporting
    hawker_access_score = ifelse(hawker_centres_within_20min > 0, 25, 0) + 
                         pmin(hawker_centres_within_20min * 5, 25),
    
    # Park accessibility score (0-50 points)
    # - 25 points: Has at least 1 park within 20-min walk
    # - Additional points: Up to 25 more points for multiple parks (capped at 5 parks)
    park_access_score = ifelse(parks_within_20min > 0, 25, 0) + 
                       pmin(parks_within_20min * 5, 25),
    
    # Total maturity score (0-250)
    # Uses two-tier food access system
    maturity_score = school_access_score + clinic_access_score + supermarket_access_score + 
                     food_access_score + park_access_score,
    
    # Maturity classification (adjusted for 250-point scale)
    maturity_level = case_when(
      maturity_score >= 200 ~ "Excellent",
      maturity_score >= 150 ~ "Good",
      maturity_score >= 100 ~ "Moderate",
      maturity_score >= 50 ~ "Basic",
      TRUE ~ "Poor"
    ),
    
    # Distance classifications
    school_access_level = case_when(
      nearest_school_dist <= 400 ~ "Very Close (<5 min)",
      nearest_school_dist <= 800 ~ "Close (5-10 min)",
      nearest_school_dist <= 1600 ~ "Walkable (10-20 min)",
      TRUE ~ "Beyond 20 min"
    ),
    
    clinic_access_level = case_when(
      nearest_clinic_dist <= 400 ~ "Very Close (<5 min)",
      nearest_clinic_dist <= 800 ~ "Close (5-10 min)",
      nearest_clinic_dist <= 1600 ~ "Walkable (10-20 min)",
      TRUE ~ "Beyond 20 min"
    ),
    
    supermarket_access_level = case_when(
      nearest_supermarket_dist <= 400 ~ "Very Close (<5 min)",
      nearest_supermarket_dist <= 800 ~ "Close (5-10 min)",
      nearest_supermarket_dist <= 1600 ~ "Walkable (10-20 min)",
      TRUE ~ "Beyond 20 min"
    ),
    
    hawker_access_level = case_when(
      nearest_hawker_dist <= 400 ~ "Very Close (<5 min)",
      nearest_hawker_dist <= 800 ~ "Close (5-10 min)",
      nearest_hawker_dist <= 1600 ~ "Walkable (10-20 min)",
      TRUE ~ "Beyond 20 min"
    ),
    
    # Food access level (two-tier system)
    food_access_level = case_when(
      hawker_centres_within_20min > 0 ~ hawker_access_level,
      certificate_grading_within_20min > 0 ~ case_when(
        nearest_certificate_grading_dist <= 400 ~ "Very Close (<5 min)",
        nearest_certificate_grading_dist <= 800 ~ "Close (5-10 min)",
        nearest_certificate_grading_dist <= 1600 ~ "Walkable (10-20 min)",
        TRUE ~ "Beyond 20 min"
      ),
      TRUE ~ "Beyond 20 min"
    ),
    
    park_access_level = case_when(
      nearest_park_dist <= 400 ~ "Very Close (<5 min)",
      nearest_park_dist <= 800 ~ "Close (5-10 min)",
      nearest_park_dist <= 1600 ~ "Walkable (10-20 min)",
      TRUE ~ "Beyond 20 min"
    )
  )

# Add geometry back
hdb_maturity_sf <- hdb_points_proj %>%
  mutate(hdb_id = 1:nrow(hdb_points_proj)) %>%
  left_join(hdb_maturity, by = "hdb_id")

# 6.3 Summary Statistics
cat("\n6.3 MATURITY ASSESSMENT SUMMARY\n")
cat("================================================\n")

# Overall statistics
cat("\nOverall Accessibility:\n")
cat("- HDB buildings with at least 1 school within 20-min walk:", 
    sum(hdb_maturity$schools_within_20min > 0), 
    "(", round(sum(hdb_maturity$schools_within_20min > 0) / nrow(hdb_maturity) * 100, 1), "%)\n")
cat("- HDB buildings with at least 1 clinic within 20-min walk:", 
    sum(hdb_maturity$clinics_within_20min > 0), 
    "(", round(sum(hdb_maturity$clinics_within_20min > 0) / nrow(hdb_maturity) * 100, 1), "%)\n")
cat("- HDB buildings with at least 1 supermarket within 20-min walk:", 
    sum(hdb_maturity$supermarkets_within_20min > 0), 
    "(", round(sum(hdb_maturity$supermarkets_within_20min > 0) / nrow(hdb_maturity) * 100, 1), "%)\n")
cat("- HDB buildings with at least 1 hawker centre within 20-min walk:", 
    sum(hdb_maturity$hawker_centres_within_20min > 0), 
    "(", round(sum(hdb_maturity$hawker_centres_within_20min > 0) / nrow(hdb_maturity) * 100, 1), "%)\n")
cat("- HDB buildings with at least 1 certificate grading restaurant within 20-min walk:", 
    sum(hdb_maturity$certificate_grading_within_20min > 0), 
    "(", round(sum(hdb_maturity$certificate_grading_within_20min > 0) / nrow(hdb_maturity) * 100, 1), "%)\n")
cat("- HDB buildings with food access (hawker centre OR restaurant) within 20-min walk:", 
    sum(hdb_maturity$food_access_count > 0), 
    "(", round(sum(hdb_maturity$food_access_count > 0) / nrow(hdb_maturity) * 100, 1), "%)\n")
cat("- HDB buildings with at least 1 park within 20-min walk:", 
    sum(hdb_maturity$parks_within_20min > 0), 
    "(", round(sum(hdb_maturity$parks_within_20min > 0) / nrow(hdb_maturity) * 100, 1), "%)\n")
cat("- Average schools within 20-min walk per HDB:", 
    round(mean(hdb_maturity$schools_within_20min), 1), "\n")
cat("- Average clinics within 20-min walk per HDB:", 
    round(mean(hdb_maturity$clinics_within_20min), 1), "\n")
cat("- Average supermarkets within 20-min walk per HDB:", 
    round(mean(hdb_maturity$supermarkets_within_20min), 1), "\n")
cat("- Average hawker centres within 20-min walk per HDB:", 
    round(mean(hdb_maturity$hawker_centres_within_20min), 1), "\n")
cat("- Average certificate grading restaurants within 20-min walk per HDB:", 
    round(mean(hdb_maturity$certificate_grading_within_20min), 1), "\n")
cat("- Average food establishments (tier 1 or tier 2) within 20-min walk per HDB:", 
    round(mean(hdb_maturity$food_access_count), 1), "\n")
cat("- Average parks within 20-min walk per HDB:", 
    round(mean(hdb_maturity$parks_within_20min), 1), "\n")

# Maturity distribution
maturity_distribution <- table(hdb_maturity$maturity_level)
cat("\nMaturity Level Distribution:\n")
print(maturity_distribution)
cat("\nPercentage Distribution:\n")
print(round(prop.table(maturity_distribution) * 100, 1))

# Distance statistics
cat("\nDistance to Nearest Facilities:\n")
cat("- Average distance to nearest school:", 
    round(mean(hdb_maturity$nearest_school_dist, na.rm = TRUE), 0), "meters\n")
cat("- Average distance to nearest clinic:", 
    round(mean(hdb_maturity$nearest_clinic_dist, na.rm = TRUE), 0), "meters\n")
cat("- Average distance to nearest supermarket:", 
    round(mean(hdb_maturity$nearest_supermarket_dist, na.rm = TRUE), 0), "meters\n")
cat("- Median distance to nearest school:", 
    round(median(hdb_maturity$nearest_school_dist, na.rm = TRUE), 0), "meters\n")
cat("- Median distance to nearest clinic:", 
    round(median(hdb_maturity$nearest_clinic_dist, na.rm = TRUE), 0), "meters\n")
cat("- Median distance to nearest supermarket:", 
    round(median(hdb_maturity$nearest_supermarket_dist, na.rm = TRUE), 0), "meters\n")
cat("- Average distance to nearest hawker centre:", 
    round(mean(hdb_maturity$nearest_hawker_dist, na.rm = TRUE), 0), "meters\n")
cat("- Median distance to nearest hawker centre:", 
    round(median(hdb_maturity$nearest_hawker_dist, na.rm = TRUE), 0), "meters\n")
cat("- Average distance to nearest certificate grading restaurant:", 
    round(mean(hdb_maturity$nearest_certificate_grading_dist, na.rm = TRUE), 0), "meters\n")
cat("- Median distance to nearest certificate grading restaurant:", 
    round(median(hdb_maturity$nearest_certificate_grading_dist, na.rm = TRUE), 0), "meters\n")
cat("- Average distance to nearest park:", 
    round(mean(hdb_maturity$nearest_park_dist, na.rm = TRUE), 0), "meters\n")
cat("- Median distance to nearest park:", 
    round(median(hdb_maturity$nearest_park_dist, na.rm = TRUE), 0), "meters\n")

# 6.4 District-level Maturity Analysis
cat("\n6.4 District-level Maturity Analysis\n")

# Join with districts
hdb_maturity_with_districts <- st_join(hdb_maturity_sf, singapore_map_proj, join = st_within)

district_maturity_summary <- hdb_maturity_with_districts %>%
  st_drop_geometry() %>%
  group_by(NAME_1) %>%
  summarise(
    hdb_count = n(),
    avg_maturity_score = round(mean(maturity_score, na.rm = TRUE), 1),
    excellent_count = sum(maturity_level == "Excellent"),
    good_count = sum(maturity_level == "Good"),
    moderate_count = sum(maturity_level == "Moderate"),
    basic_count = sum(maturity_level == "Basic"),
    poor_count = sum(maturity_level == "Poor"),
    avg_schools_within_20min = round(mean(schools_within_20min, na.rm = TRUE), 1),
    avg_clinics_within_20min = round(mean(clinics_within_20min, na.rm = TRUE), 1),
    avg_supermarkets_within_20min = round(mean(supermarkets_within_20min, na.rm = TRUE), 1),
    avg_hawker_centres_within_20min = round(mean(hawker_centres_within_20min, na.rm = TRUE), 1),
    avg_parks_within_20min = round(mean(parks_within_20min, na.rm = TRUE), 1),
    .groups = 'drop'
  ) %>%
  arrange(desc(avg_maturity_score))

cat("\nDistrict Maturity Rankings:\n")
print(district_maturity_summary)

# 6.5 Detailed Analysis of Problem Areas
cat("\n6.5 DETAILED ANALYSIS OF PROBLEM AREAS\n")
cat("================================================\n")

# Identify problematic HDBs
problematic_hdb <- hdb_maturity %>%
  filter(maturity_level %in% c("Moderate", "Basic", "Poor")) %>%
  arrange(maturity_score)

cat("\nProblematic HDB Buildings (Moderate/Basic/Poor):\n")
cat("Total problematic HDBs:", nrow(problematic_hdb), "\n\n")

if (nrow(problematic_hdb) > 0) {
  cat("Detailed breakdown:\n")
  print(problematic_hdb)
  
  # Analyze patterns in problematic areas
  cat("\nPattern Analysis:\n")
  cat("- Average schools within 20-min:", round(mean(problematic_hdb$schools_within_20min), 1), "\n")
  cat("- Average clinics within 20-min:", round(mean(problematic_hdb$clinics_within_20min), 1), "\n")
  cat("- Average supermarkets within 20-min:", round(mean(problematic_hdb$supermarkets_within_20min), 1), "\n")
  cat("- Average hawker centres within 20-min:", round(mean(problematic_hdb$hawker_centres_within_20min), 1), "\n")
  cat("- Average certificate grading restaurants within 20-min:", round(mean(problematic_hdb$certificate_grading_within_20min), 1), "\n")
  cat("- Average food establishments (tier 1 or tier 2) within 20-min:", round(mean(problematic_hdb$food_access_count), 1), "\n")
  cat("- Average parks within 20-min:", round(mean(problematic_hdb$parks_within_20min), 1), "\n")
  cat("- Average distance to nearest school:", round(mean(problematic_hdb$nearest_school_dist), 0), "meters\n")
  cat("- Average distance to nearest clinic:", round(mean(problematic_hdb$nearest_clinic_dist), 0), "meters\n")
  cat("- Average distance to nearest supermarket:", round(mean(problematic_hdb$nearest_supermarket_dist), 0), "meters\n")
  cat("- Average distance to nearest hawker centre:", round(mean(problematic_hdb$nearest_hawker_dist), 0), "meters\n")
  cat("- Average distance to nearest certificate grading restaurant:", round(mean(problematic_hdb$nearest_certificate_grading_dist), 0), "meters\n")
  cat("- Average distance to nearest park:", round(mean(problematic_hdb$nearest_park_dist), 0), "meters\n")
  
  # Save problematic HDBs for further analysis
  write.csv(problematic_hdb, "problematic_hdb_analysis.csv", row.names = FALSE)
  cat("\nProblematic HDBs saved to: problematic_hdb_analysis.csv\n")
} else {
  cat("No problematic HDBs found!\n")
}

# Create focused map for problematic areas
if (nrow(problematic_hdb) > 0) {
  cat("\nCreating focused map for problematic areas...\n")
  
  # Transform all data to WGS84 for leaflet (needed for focused map)
  schools_wgs84 <- st_transform(schools_sf_proj, 4326)
  clinics_wgs84 <- st_transform(chas_clinics_proj, 4326)
  supermarkets_wgs84 <- st_transform(supermarkets_sf_proj, 4326)
  hawker_wgs84 <- st_transform(hawker_centres_sf_proj, 4326)
  cert_grading_wgs84 <- st_transform(certificate_grading_proj, 4326)
  parks_wgs84 <- st_transform(parks, 4326)
  
  # Get coordinates of problematic HDBs
  problematic_coords <- hdb_maturity_sf %>%
    filter(maturity_level %in% c("Moderate", "Basic", "Poor")) %>%
    st_transform(4326)
  
  # Calculate bounding box for problematic areas
  if (nrow(problematic_coords) > 0) {
    bbox <- st_bbox(problematic_coords)
    
    # Create focused map
    focused_map <- leaflet() %>%
      addTiles() %>%
      # Add problematic HDBs with larger markers
      addCircleMarkers(
        data = problematic_coords %>% filter(maturity_level == "Moderate"),
        radius = 8,
        fillColor = "#fee090",
        fillOpacity = 1.0,
        stroke = TRUE,
        color = "#000000",
        weight = 3,
        popup = ~paste("<b>MODERATE ACCESSIBILITY</b><br>",
                       "HDB:", hdb_name, "<br>",
                       "Score:", maturity_score, "/250<br>",
                       "Schools within 20-min:", schools_within_20min, "<br>",
                       "Clinics within 20-min:", clinics_within_20min, "<br>",
                       "Supermarkets within 20-min:", supermarkets_within_20min, "<br>",
                       "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                        paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                        paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                       "Parks within 20-min:", parks_within_20min, "<br>",
                       "Nearest school:", round(nearest_school_dist, 0), "m<br>",
                       "Nearest clinic:", round(nearest_clinic_dist, 0), "m<br>",
                       "Nearest supermarket:", round(nearest_supermarket_dist, 0), "m<br>",
                       "Food: ", ifelse(hawker_centres_within_20min > 0,
                                        paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre)"),
                                        paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant)")), "<br>",
                       "Nearest park:", round(nearest_park_dist, 0), "m"),
        group = "Moderate (100-149)"
      ) %>%
      addCircleMarkers(
        data = problematic_coords %>% filter(maturity_level == "Basic"),
        radius = 10,
        fillColor = "#fc8d59",
        fillOpacity = 1.0,
        stroke = TRUE,
        color = "#000000",
        weight = 4,
        popup = ~paste("<b>BASIC ACCESSIBILITY</b><br>",
                       "HDB:", hdb_name, "<br>",
                       "Score:", maturity_score, "/250<br>",
                       "Schools within 20-min:", schools_within_20min, "<br>",
                       "Clinics within 20-min:", clinics_within_20min, "<br>",
                       "Supermarkets within 20-min:", supermarkets_within_20min, "<br>",
                       "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                        paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                        paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                       "Parks within 20-min:", parks_within_20min, "<br>",
                       "Nearest school:", round(nearest_school_dist, 0), "m<br>",
                       "Nearest clinic:", round(nearest_clinic_dist, 0), "m<br>",
                       "Nearest supermarket:", round(nearest_supermarket_dist, 0), "m<br>",
                       "Food: ", ifelse(hawker_centres_within_20min > 0,
                                        paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre)"),
                                        paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant)")), "<br>",
                       "Nearest park:", round(nearest_park_dist, 0), "m"),
        group = "Basic (50-99)"
      ) %>%
      addCircleMarkers(
        data = problematic_coords %>% filter(maturity_level == "Poor"),
        radius = 12,
        fillColor = "#d73027",
        fillOpacity = 1.0,
        stroke = TRUE,
        color = "#000000",
        weight = 5,
        popup = ~paste("<b>POOR ACCESSIBILITY</b><br>",
                       "HDB:", hdb_name, "<br>",
                       "Score:", maturity_score, "/250<br>",
                       "Schools within 20-min:", schools_within_20min, "<br>",
                       "Clinics within 20-min:", clinics_within_20min, "<br>",
                       "Supermarkets within 20-min:", supermarkets_within_20min, "<br>",
                       "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                        paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                        paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                       "Parks within 20-min:", parks_within_20min, "<br>",
                       "Nearest school:", round(nearest_school_dist, 0), "m<br>",
                       "Nearest clinic:", round(nearest_clinic_dist, 0), "m<br>",
                       "Nearest supermarket:", round(nearest_supermarket_dist, 0), "m<br>",
                       "Food: ", ifelse(hawker_centres_within_20min > 0,
                                        paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre)"),
                                        paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant)")), "<br>",
                       "Nearest park:", round(nearest_park_dist, 0), "m"),
        group = "Poor (0-49)"
      ) %>%
      # Add nearby schools, clinics, and supermarkets
      addCircleMarkers(
        data = schools_wgs84,
        radius = 6,
        color = "blue",
        fillOpacity = 0.8,
        popup = ~paste("School<br>", "Name:", school_name),
        group = "Schools"
      ) %>%
      addCircleMarkers(
        data = clinics_wgs84,
        radius = 6,
        color = "green",
        fillOpacity = 0.8,
        popup = ~paste("CHAS Clinic<br>", "Name:", Name),
        group = "Clinics"
      ) %>%
      addCircleMarkers(
        data = supermarkets_wgs84,
        radius = 6,
        color = "orange",
        fillOpacity = 0.8,
        popup = ~paste("Supermarket<br>", "Name:", business_name),
        group = "Supermarkets"
      ) %>%
      addCircleMarkers(
        data = hawker_wgs84,
        radius = 6,
        color = "purple",
        fillOpacity = 0.8,
        popup = ~paste("Hawker Centre<br>", "Name:", name_of_centre),
        group = "Hawker Centres"
      ) %>%
      addCircleMarkers(
        data = cert_grading_wgs84,
        radius = 4,
        color = "#00ffff",
        fillOpacity = 0.6,
        popup = ~paste("Certificate Grading Restaurant<br>", 
                      "Licensee:", ifelse(is.na(licensee_name) | licensee_name == "N/A", "N/A", licensee_name), "<br>",
                      "Grade:", ifelse(is.na(grade) | grade == "N/A", "N/A", grade)),
        group = "Certificate Grading Restaurants (Tier 2)"
      ) %>%
      addPolygons(
        data = parks_wgs84,
        fillColor = "darkgreen",
        fillOpacity = 0.4,
        color = "green",
        weight = 2,
        popup = ~paste("Park<br>", "Name:", NAME),
        group = "Parks"
      ) %>%
      addLayersControl(
        overlayGroups = c("Moderate (100-149)", "Basic (50-99)", "Poor (0-49)", 
                          "Schools", "Clinics", "Supermarkets", "Hawker Centres", 
                          "Certificate Grading Restaurants (Tier 2)", "Parks"),
        options = layersControlOptions(collapsed = FALSE)
      ) %>%
      fitBounds(bbox$xmin, bbox$ymin, bbox$xmax, bbox$ymax)
    
    print(focused_map)
    cat("Focused map created for problematic areas!\n")
  }
}

# 6.5 Create Maturity Visualization Map
cat("\n6.5 Creating 20-minute city maturity visualization...\n")

# Transform back to WGS84 for leaflet (if not already done)
if (!exists("schools_wgs84")) {
  schools_wgs84 <- st_transform(schools_sf_proj, 4326)
  clinics_wgs84 <- st_transform(chas_clinics_proj, 4326)
  supermarkets_wgs84 <- st_transform(supermarkets_sf_proj, 4326)
  hawker_wgs84 <- st_transform(hawker_centres_sf_proj, 4326)
  cert_grading_wgs84 <- st_transform(certificate_grading_proj, 4326)
  parks_wgs84 <- st_transform(parks, 4326)
}
hdb_maturity_wgs84 <- st_transform(hdb_maturity_sf, 4326)

# Create color palette for maturity levels
maturity_colors <- c("Poor" = "#d73027", "Basic" = "#fc8d59", 
                     "Moderate" = "#fee090", "Good" = "#91bfdb", 
                     "Excellent" = "#4575b4")

# Get color for each HDB
hdb_maturity_wgs84$color <- maturity_colors[hdb_maturity_wgs84$maturity_level]

# Create maturity assessment map with filtering capabilities
maturity_map <- leaflet() %>%
  addTiles() %>%
  # Add HDB points by maturity level (separate groups for filtering)
  addCircleMarkers(
    data = hdb_maturity_wgs84 %>% filter(maturity_level == "Excellent"),
    radius = 2,
    color = "#4575b4",
    fillOpacity = 0.6,
    stroke = FALSE,
    popup = ~paste("<b>HDB Building</b><br>",
                   "Name:", hdb_name, "<br>",
                   "Maturity Score:", maturity_score, "/250<br>",
                   "Level:", maturity_level, "<br>",
                   "<b>Accessibility (20-min walk):</b><br>",
                   "Schools:", schools_within_20min, "<br>",
                   "Clinics:", clinics_within_20min, "<br>",
                   "Supermarkets:", supermarkets_within_20min, "<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                    paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                    paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                   "Parks:", parks_within_20min, "<br>",
                   "<b>Nearest Distances:</b><br>",
                   "School:", round(nearest_school_dist, 0), "m", 
                   "(", school_access_level, ")<br>",
                   "Clinic:", round(nearest_clinic_dist, 0), "m",
                   "(", clinic_access_level, ")<br>",
                   "Supermarket:", round(nearest_supermarket_dist, 0), "m",
                   "(", supermarket_access_level, ")<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0,
                                    paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre - ", hawker_access_level, ")"),
                                    paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant - ", food_access_level, ")")), "<br>",
                   "Park:", round(nearest_park_dist, 0), "m",
                   "(", park_access_level, ")"),
    group = "Excellent (200-250)"
  ) %>%
  addCircleMarkers(
    data = hdb_maturity_wgs84 %>% filter(maturity_level == "Good"),
    radius = 3,
    color = "#91bfdb",
    fillOpacity = 0.8,
    stroke = FALSE,
    popup = ~paste("<b>HDB Building</b><br>",
                   "Name:", hdb_name, "<br>",
                   "Maturity Score:", maturity_score, "/250<br>",
                   "Level:", maturity_level, "<br>",
                   "<b>Accessibility (20-min walk):</b><br>",
                   "Schools:", schools_within_20min, "<br>",
                   "Clinics:", clinics_within_20min, "<br>",
                   "Supermarkets:", supermarkets_within_20min, "<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                    paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                    paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                   "Parks:", parks_within_20min, "<br>",
                   "<b>Nearest Distances:</b><br>",
                   "School:", round(nearest_school_dist, 0), "m", 
                   "(", school_access_level, ")<br>",
                   "Clinic:", round(nearest_clinic_dist, 0), "m",
                   "(", clinic_access_level, ")<br>",
                   "Supermarket:", round(nearest_supermarket_dist, 0), "m",
                   "(", supermarket_access_level, ")<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0,
                                    paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre - ", hawker_access_level, ")"),
                                    paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant - ", food_access_level, ")")), "<br>",
                   "Park:", round(nearest_park_dist, 0), "m",
                   "(", park_access_level, ")"),
    group = "Good (150-199)"
  ) %>%
  addCircleMarkers(
    data = hdb_maturity_wgs84 %>% filter(maturity_level == "Moderate"),
    radius = 4,
    fillColor = "#fee090",
    fillOpacity = 0.9,
    stroke = TRUE,
    color = "#000000",
    weight = 2,
    popup = ~paste("<b>HDB Building</b><br>",
                   "Name:", hdb_name, "<br>",
                   "Maturity Score:", maturity_score, "/250<br>",
                   "Level:", maturity_level, "<br>",
                   "<b>Accessibility (20-min walk):</b><br>",
                   "Schools:", schools_within_20min, "<br>",
                   "Clinics:", clinics_within_20min, "<br>",
                   "Supermarkets:", supermarkets_within_20min, "<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                    paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                    paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                   "Parks:", parks_within_20min, "<br>",
                   "<b>Nearest Distances:</b><br>",
                   "School:", round(nearest_school_dist, 0), "m", 
                   "(", school_access_level, ")<br>",
                   "Clinic:", round(nearest_clinic_dist, 0), "m",
                   "(", clinic_access_level, ")<br>",
                   "Supermarket:", round(nearest_supermarket_dist, 0), "m",
                   "(", supermarket_access_level, ")<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0,
                                    paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre - ", hawker_access_level, ")"),
                                    paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant - ", food_access_level, ")")), "<br>",
                   "Park:", round(nearest_park_dist, 0), "m",
                   "(", park_access_level, ")"),
    group = "Moderate (100-149)"
  ) %>%
  addCircleMarkers(
    data = hdb_maturity_wgs84 %>% filter(maturity_level == "Basic"),
    radius = 5,
    fillColor = "#fc8d59",
    fillOpacity = 1.0,
    stroke = TRUE,
    color = "#000000",
    weight = 3,
    popup = ~paste("<b>HDB Building</b><br>",
                   "Name:", hdb_name, "<br>",
                   "Maturity Score:", maturity_score, "/250<br>",
                   "Level:", maturity_level, "<br>",
                   "<b>Accessibility (20-min walk):</b><br>",
                   "Schools:", schools_within_20min, "<br>",
                   "Clinics:", clinics_within_20min, "<br>",
                   "Supermarkets:", supermarkets_within_20min, "<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                    paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                    paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                   "Parks:", parks_within_20min, "<br>",
                   "<b>Nearest Distances:</b><br>",
                   "School:", round(nearest_school_dist, 0), "m", 
                   "(", school_access_level, ")<br>",
                   "Clinic:", round(nearest_clinic_dist, 0), "m",
                   "(", clinic_access_level, ")<br>",
                   "Supermarket:", round(nearest_supermarket_dist, 0), "m",
                   "(", supermarket_access_level, ")<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0,
                                    paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre - ", hawker_access_level, ")"),
                                    paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant - ", food_access_level, ")")), "<br>",
                   "Park:", round(nearest_park_dist, 0), "m",
                   "(", park_access_level, ")"),
    group = "Basic (50-99)"
  ) %>%
  addCircleMarkers(
    data = hdb_maturity_wgs84 %>% filter(maturity_level == "Poor"),
    radius = 6,
    fillColor = "#d73027",
    fillOpacity = 1.0,
    stroke = TRUE,
    color = "#000000",
    weight = 4,
    popup = ~paste("<b>HDB Building</b><br>",
                   "Name:", hdb_name, "<br>",
                   "Maturity Score:", maturity_score, "/250<br>",
                   "Level:", maturity_level, "<br>",
                   "<b>Accessibility (20-min walk):</b><br>",
                   "Schools:", schools_within_20min, "<br>",
                   "Clinics:", clinics_within_20min, "<br>",
                   "Supermarkets:", supermarkets_within_20min, "<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                    paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                    paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                   "Parks:", parks_within_20min, "<br>",
                   "<b>Nearest Distances:</b><br>",
                   "School:", round(nearest_school_dist, 0), "m", 
                   "(", school_access_level, ")<br>",
                   "Clinic:", round(nearest_clinic_dist, 0), "m",
                   "(", clinic_access_level, ")<br>",
                   "Supermarket:", round(nearest_supermarket_dist, 0), "m",
                   "(", supermarket_access_level, ")<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0,
                                    paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre - ", hawker_access_level, ")"),
                                    paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant - ", food_access_level, ")")), "<br>",
                   "Park:", round(nearest_park_dist, 0), "m",
                   "(", park_access_level, ")"),
    group = "Poor (0-49)"
  ) %>%
  # Add all HDB buildings (unfiltered)
  addCircleMarkers(
    data = hdb_maturity_wgs84,
    radius = 2,
    color = "gray",
    fillColor = "gray",
    fillOpacity = 0.5,
    stroke = TRUE,
    weight = 1,
    popup = ~paste("<b>HDB Building</b><br>",
                   "Name:", hdb_name, "<br>",
                   "Maturity Score:", maturity_score, "/250<br>",
                   "Level:", maturity_level, "<br>",
                   "<b>Accessibility (20-min walk):</b><br>",
                   "Schools:", schools_within_20min, "<br>",
                   "Clinics:", clinics_within_20min, "<br>",
                   "Supermarkets:", supermarkets_within_20min, "<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0, 
                                    paste0(hawker_centres_within_20min, " Hawker Centre(s)"), 
                                    paste0(certificate_grading_within_20min, " Restaurant(s)")), "<br>",
                   "Parks:", parks_within_20min, "<br>",
                   "<b>Nearest Distances:</b><br>",
                   "School:", round(nearest_school_dist, 0), "m", 
                   "(", school_access_level, ")<br>",
                   "Clinic:", round(nearest_clinic_dist, 0), "m",
                   "(", clinic_access_level, ")<br>",
                   "Supermarket:", round(nearest_supermarket_dist, 0), "m",
                   "(", supermarket_access_level, ")<br>",
                   "Food: ", ifelse(hawker_centres_within_20min > 0,
                                    paste0(round(nearest_hawker_dist, 0), "m (Hawker Centre - ", hawker_access_level, ")"),
                                    paste0(round(nearest_certificate_grading_dist, 0), "m (Restaurant - ", food_access_level, ")")), "<br>",
                   "Park:", round(nearest_park_dist, 0), "m",
                   "(", park_access_level, ")"),
    group = "HDB"
  ) %>%
  # Add schools
  addCircleMarkers(
    data = schools_wgs84,
    radius = 5,
    color = "blue",
    fillOpacity = 0.8,
    popup = ~paste("School<br>", "Name:", school_name),
    group = "Schools"
  ) %>%
  # Add clinics
  addCircleMarkers(
    data = clinics_wgs84,
    radius = 5,
    color = "green",
    fillOpacity = 0.8,
    popup = ~paste("CHAS Clinic<br>", "Name:", Name),
    group = "Clinics"
  ) %>%
  # Add supermarkets
  addCircleMarkers(
    data = supermarkets_wgs84,
    radius = 5,
    color = "orange",
    fillOpacity = 0.8,
    popup = ~paste("Supermarket<br>", "Name:", business_name, "<br>",
                   "Address:", premise_address),
    group = "Supermarkets"
  ) %>%
  # Add hawker centres
  addCircleMarkers(
    data = hawker_wgs84,
    radius = 5,
    color = "purple",
    fillOpacity = 0.8,
    popup = ~paste("Hawker Centre<br>", "Name:", name_of_centre, "<br>",
                   "Type:", type_of_centre),
    group = "Hawker Centres"
  ) %>%
  # Add parks
  addPolygons(
    data = parks_wgs84,
    fillColor = "darkgreen",
    fillOpacity = 0.4,
    color = "green",
    weight = 2,
    popup = ~paste("Park<br>", "Name:", NAME, "<br>",
                   "Type:", L_CODE),
    group = "Parks"
  ) %>%
  # Add certificate grading restaurants (Tier 2 food access - used in scoring when no hawker centres)
  addCircleMarkers(
    data = st_transform(certificate_grading_points, 4326),
    radius = 3,
    color = "#00ffff",
    fillColor = "#00ffff",
    fillOpacity = 0.6,
    stroke = TRUE,
    weight = 1,
    popup = ~paste("<b>Certificate Grading Restaurant</b><br>",
                   "<b>Licensee:</b>", ifelse(is.na(licensee_name) | licensee_name == "N/A", "N/A", licensee_name), "<br>",
                   "<b>Grade:</b>", ifelse(is.na(grade) | grade == "N/A", "N/A", grade), "<br>",
                   "<b>Address:</b>", ifelse(is.na(address) | address == "N/A", "N/A", address), "<br>",
                   "<b>Licence:</b>", ifelse(is.na(licence_number) | licence_number == "N/A", "N/A", licence_number), "<br>",
                   "<i>(Tier 2 food access - used in scoring if no hawker centres nearby)</i>"),
    group = "Certificate Grading Restaurants (Tier 2)"
  ) %>%
  # Add legend
  addLegend(
    position = "bottomright",
    colors = c("#4575b4", "#91bfdb", "#fee090", "#fc8d59", "#d73027"),
    labels = c("Excellent (200-250)", "Good (150-199)", "Moderate (100-149)", 
               "Basic (50-99)", "Poor (0-49)"),
    title = "20-Min City Maturity",
    opacity = 0.8
  ) %>%
  addLayersControl(
    overlayGroups = c("HDB", "Excellent (200-250)", "Good (150-199)", "Moderate (100-149)", 
                      "Basic (50-99)", "Poor (0-49)", "Schools", "Clinics", 
                      "Supermarkets", "Hawker Centres", "Certificate Grading Restaurants (Tier 2)", "Parks"),
    options = layersControlOptions(collapsed = FALSE),
    position = "topright"
  ) %>%
  # Hide all layers by default - user must check boxes to see them
  hideGroup(c("HDB", "Excellent (200-250)", "Good (150-199)", "Moderate (100-149)",
              "Basic (50-99)", "Poor (0-49)", "Schools", "Clinics",
              "Supermarkets", "Hawker Centres", "Certificate Grading Restaurants (Tier 2)", "Parks")) %>%
  setView(lng = 103.8, lat = 1.35, zoom = 11)

print(maturity_map)

# 7. Save Results
cat("\n7. Saving results...\n")

# Save district analysis
write.csv(district_counts, "district_analysis.csv", row.names = FALSE)

# Save postal analysis
write.csv(hdb_postal_analysis, "postal_analysis.csv", row.names = FALSE)

# Save HDB points with districts
hdb_points_with_districts <- hdb_with_districts
st_write(hdb_points_with_districts, "hdb_with_districts.gpkg", driver = "GPKG", append = FALSE, delete_layer = TRUE)

# Save maturity assessment results
write.csv(hdb_maturity, "hdb_maturity_scores.csv", row.names = FALSE)
write.csv(district_maturity_summary, "district_maturity_summary.csv", row.names = FALSE)
st_write(hdb_maturity_sf, "hdb_with_maturity_scores.gpkg", driver = "GPKG", append = FALSE, delete_layer = TRUE)

cat("Files saved:\n")
cat("- district_analysis.csv\n")
cat("- postal_analysis.csv\n")
cat("- hdb_with_districts.gpkg\n")
cat("- hdb_maturity_scores.csv (NEW - detailed maturity scores for each HDB)\n")
cat("- district_maturity_summary.csv (NEW - district-level maturity summary)\n")
cat("- hdb_with_maturity_scores.gpkg (NEW - spatial data with maturity scores)\n")
cat("\nInteractive maps created:\n")
cat("- Comprehensive map with all layers\n")
cat("- HDB buildings map (with clustering)\n")
cat("- Schools map (with clustering)\n")
cat("- CHAS clinics map (with clustering)\n")
cat("- Supermarkets map (with clustering)\n")
cat("- Hawker Centres map (with clustering)\n")
cat("- 20-MINUTE CITY MATURITY MAP (NEW)\n")

cat("\n=== ANALYSIS COMPLETE ===\n")
cat("20-minute city maturity assessment complete!\n")
cat("Each HDB building now has a maturity score based on accessibility to schools, clinics, supermarkets, hawker centres, and parks.\n")
cat("Scoring system: 0-250 points (50 points each for schools, clinics, supermarkets, hawker centres, parks)\n")
