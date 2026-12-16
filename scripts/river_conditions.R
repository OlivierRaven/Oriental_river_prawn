# River temperature, flow and salinity at every site where the prawn was recorded.
#
# Run from the project folder: Rscript scripts/river_conditions.R
# Output:
#   data/derived/river_conditions.csv   one row per 10 km grid cell with records
#   monthly averages 2000-2019  world maps, in river_prawn_cache on the external disk
#                               (also usable for modelling)
#
# Sources:
#   DynQual (Jones et al. 2023, 10.5194/gmd-16-4481-2023), data 10.5281/zenodo.7139222
#   Bio-ORACLE v3.0 (Assis et al. 2024, 10.1111/geb.13813)
#
# Needs the external disk Disk_OR. The DynQual files are read from its dynqual folder, and
# downloaded there (9 GB) if missing. Nothing large is stored on the computer.

suppressPackageStartupMessages({library(terra); library(dplyr); library(readr)})
options(timeout = 7200)

# ---- Settings ----
years <- 2000:2019            # same period as the Bio-ORACLE sea layers
max_uncertainty_m <- 5000     # half a grid cell; stricter than the map
low_flow <- 10                # m3/s; below this, modelled temperatures are less reliable
sea_search_km <- 50
max_temp_gap <- 5             # degrees C; larger differences from the surrounding cells are flagged
max_salinity <- 5             # g/l; higher river values are flagged (seawater is about 35)
# Large data live on the external disk, not on the computer.
data_disk <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data"
if (!dir.exists(data_disk)) stop("Plug in the external disk Disk_OR: ", data_disk)
cache <- file.path(data_disk, "river_prawn_cache")
dynqual_dir <- file.path(data_disk, "dynqual", "historical_1980_2019")
dir.create(cache, showWarnings = FALSE)

# ---- Monthly averages from DynQual ----
dynqual_files <- tribble(
  ~variable,     ~file,                                        ~md5,
  "temperature", "waterTemperature_monthlyAvg_1980_2019.nc",   "7f0be67e752c90c5685aa751726fccc6",
  "flow",        "discharge_monthlyAvg_1980_2019.nc",          "49f50226b7b6cee8783f6dece3071183",
  "salinity",    "salinity_monthlyAvg_1980_2019.nc",           "98c104a5b0803c9880adbabab11c0ed4"
)

monthly_average <- function(variable, file, md5) {
  out <- file.path(cache, sprintf("dynqual_%s_monthly_%d_%d.tif", variable, min(years), max(years)))
  if (file.exists(out)) return(rast(out))
  nc <- file.path(dynqual_dir, file)
  if (!file.exists(nc) || tools::md5sum(nc) != md5) {
    message("Downloading ", file)
    url <- paste0("https://zenodo.org/api/records/7139222/files/", file, "/content")
    status <- system2("curl", c("-sSfL", "-C", "-", "--retry", "5", "-o", shQuote(nc), url))
    if (status != 0 || tools::md5sum(nc) != md5) stop("Download failed or incomplete: ", file)
  }
  message("Averaging ", variable)
  x <- rast(nc)
  stopifnot(nlyr(x) == 480)   # 12 months x 40 years, starting January 1980
  keep <- rep(1980:2019, each = 12) %in% years
  x <- tapp(x[[which(keep)]], rep(1:12, length(years)), mean, na.rm = TRUE)
  names(x) <- month.abb
  part <- sub("\\.tif$", "_part.tif", out)
  writeRaster(x, part, overwrite = TRUE, gdal = "COMPRESS=DEFLATE")
  file.rename(part, out)
  rast(out)
}
dynqual <- lapply(seq_len(nrow(dynqual_files)), \(i) do.call(monthly_average, as.list(dynqual_files[i, ])))
names(dynqual) <- dynqual_files$variable

# ---- Sea surface salinity from Bio-ORACLE ----
sea_file <- file.path(cache, "bio_oracle_sea_salinity_2000_2019.nc")
if (!file.exists(sea_file)) {
  part <- paste0(sea_file, ".part")
  download.file(paste0("https://erddap.bio-oracle.org/erddap/griddap/so_baseline_2000_2019_depthsurf.nc?",
                       "so_mean%5B0:1:1%5D%5B(5):(62)%5D%5B(-130):(155)%5D"), part, mode = "wb", quiet = TRUE)
  file.rename(part, sea_file)
}
sea <- mean(rast(sea_file), na.rm = TRUE)   # two decades, 2000s and 2010s

# ---- Records (same cleaning as analysis.qmd, apart from the uncertainty limit) ----
country_centre_records <- c(
  "2249500416", "2249369904",   # Iran
  "2249502018",                 # Iraq
  "2249369799", "2249371225"    # Japan
)
gbif <- read_csv("data/raw/gbif_records.csv", col_types = cols(.default = "c")) |>
  transmute(key, latitude = as.numeric(decimalLatitude), longitude = as.numeric(decimalLongitude),
            uncertainty = as.numeric(coordinateUncertaintyInMeters), year = as.integer(year),
            country = if_else(countryCode == "ZZ" & latitude > 30, "JP", countryCode),
            site = coalesce(locality, stateProvince), occurrenceStatus, origin = "GBIF") |>
  filter(!occurrenceStatus %in% c("ABSENT", "NOT_DETECTED"), !(latitude == 0 & longitude == 0),
         !key %in% country_centre_records,
         !(round(latitude, 1) == latitude & round(longitude, 1) == longitude),
         is.na(uncertainty) | uncertainty <= max_uncertainty_m)
literature <- read_csv("data/raw/literature_records.csv", show_col_types = FALSE) |>
  filter(precision != "coarse") |>
  transmute(latitude, longitude, year, country, site, origin = source)

native_countries <- c("CN", "HK", "MO", "TW", "JP", "KR", "KP", "VN", "MM")
uncertain_countries <- c("IN", "TH")
grid <- dynqual$flow[[1]]
cells <- bind_rows(gbif, literature) |>
  mutate(range = case_when(country %in% native_countries ~ "native",
                           country %in% uncertain_countries ~ "uncertain", TRUE ~ "introduced"),
         cell = cellFromXY(grid, cbind(longitude, latitude))) |>
  arrange(origin == "GBIF") |>                     # names from papers first
  group_by(cell) |>
  summarise(site = first(na.omit(site)), country = first(country), range = first(range),
            n_records = n(), first_year = suppressWarnings(min(year, na.rm = TRUE)),
            record_lat = first(latitude), record_lon = first(longitude),
            sources = paste(unique(origin), collapse = "; "), .groups = "drop") |>
  mutate(first_year = if_else(is.finite(first_year), first_year, NA))

# ---- Values at the sites ----
quarter <- function(m, f) apply(m, 1, \(v) if (anyNA(v)) NA else f(sapply(1:12, \(i) mean(v[(i + 0:2 - 1) %% 12 + 1]))))
month   <- function(m, f) apply(m, 1, \(v) if (anyNA(v)) NA else f(v))
tw <- as.matrix(dynqual$temperature[cells$cell]); q <- as.matrix(dynqual$flow[cells$cell])
s  <- as.matrix(dynqual$salinity[cells$cell]) / 1000                       # mg/l to g/l

# Largest river within one grid cell: shows sites that lie just beside the main river.
flow_mean <- mean(dynqual$flow)
around <- adjacent(grid, cells$cell, directions = "queen", include = TRUE)
flow_around <- matrix(flow_mean[as.vector(around)][, 1], nrow = nrow(around))
largest <- apply(flow_around, 1, \(v) if (all(is.na(v))) NA else max(v, na.rm = TRUE))

# Temperature of the surrounding 5 x 5 cells. In some lake and coastal cells the model is
# stuck near freezing, which shows up as a large difference from the surroundings.
temp_mean_map <- mean(dynqual$temperature)
temp_around <- adjacent(grid, cells$cell, directions = matrix(c(rep(1, 12), 0, rep(1, 12)), 5))
temp_around <- matrix(temp_mean_map[as.vector(temp_around)][, 1], nrow = nrow(temp_around))
temp_around <- apply(temp_around, 1, median, na.rm = TRUE)

nearest_sea <- function(lon, lat) {
  dlat <- sea_search_km / 111; dlon <- dlat / cos(lat * pi / 180)
  e <- ext(lon - dlon, lon + dlon, lat - dlat, lat + dlat)
  if (is.null(intersect(e, ext(sea)))) return(c(NA, NA))
  p <- as.data.frame(crop(sea, e, snap = "out"), xy = TRUE, na.rm = TRUE)
  if (nrow(p) == 0) return(c(NA, NA))
  km <- distance(cbind(lon, lat), as.matrix(p[, 1:2]), lonlat = TRUE)[1, ] / 1000
  i <- which.min(km)
  if (km[i] > sea_search_km) c(NA, NA) else c(km[i], p[i, 3])
}
sea_values <- t(mapply(nearest_sea, cells$record_lon, cells$record_lat))

result <- cells |>
  mutate(
    temp_mean = rowMeans(tw), temp_coldest_month = month(tw, min), temp_warmest_month = month(tw, max),
    temp_coldest_quarter = quarter(tw, min), temp_warmest_quarter = quarter(tw, max),
    flow_mean = rowMeans(q), flow_lowest_month = month(q, min), flow_highest_month = month(q, max),
    salinity_mean = rowMeans(s), salinity_highest_month = month(s, max),
    largest_flow_nearby = largest,
    sea_distance_km = sea_values[, 1], sea_salinity = sea_values[, 2],
    river_data = case_when(
      is.na(temp_mean) | is.na(flow_mean) ~ "no data",
      flow_mean >= low_flow ~ "river",
      largest_flow_nearby >= low_flow ~ "small water beside a river",
      TRUE ~ "small water"
    ),
    temp_gap = temp_mean - temp_around,
    temp_check = case_when(is.na(temp_mean) ~ "no data",
                           abs(temp_gap) > max_temp_gap ~ "differs from surroundings",
                           TRUE ~ "ok"),
    salinity_check = case_when(is.na(salinity_mean) ~ "no data",
                               salinity_mean > 35 ~ "impossible",
                               salinity_mean > max_salinity ~ "suspicious",
                               TRUE ~ "not flagged")
  ) |>
  mutate(across(where(is.double), \(x) signif(x, 5)), record_lat = cells$record_lat, record_lon = cells$record_lon) |>
  arrange(range, country, desc(n_records))
dir.create("data/derived", recursive = TRUE, showWarnings = FALSE)
write_csv(result, "data/derived/river_conditions.csv", na = "")
print(count(result, range, river_data))
print(count(result, range, temp_check))
print(count(result, range, salinity_check))
