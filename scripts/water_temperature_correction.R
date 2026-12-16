# Correct DynQual water temperature with measurements (step 2 of the temperature work).
#
# DynQual winters are too cold in the Danube basin (and Taiwan), summers too warm in India.
# Here measured temperature is predicted from DynQual, air temperature and flow:
#   measured = a + b * DynQual + c * air + d * log10(flow)
# separately for the yearly mean (air: WorldClim bio1), the warmest month (bio10, warmest
# quarter) and the coldest month (bio11, coldest quarter).
# Fitted on the GRQA sites of scripts/water_temperature_check.R (all 12 months, 2000-2019).
#
# Checks:
#   - leave one region out (Europe, North America, East and South Asia, other) and the Danube
#     basin: error of DynQual as it is against the corrected values
#   - Taiwan (not in GRQA): single grab samples of January (coldest month) and August
#     (warmest month) from data/raw/WQX_P_01_Resource.zip; rough, see the logbook
#
# Output:
#   river_prawn_cache/river_model_variables_corrected_2000_2019.tif on the disk (same layer
#   names as the uncorrected stack, so the models can use either)
#   data/derived/water_temperature_correction/  coefficients and checks
#
# Run from the project folder after water_temperature_check.R and model_comparison.R
# (which makes the 5' WorldClim stack): Rscript scripts/water_temperature_correction.R

suppressPackageStartupMessages({library(terra); library(data.table)})

data_disk <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data"
if (!dir.exists(data_disk)) stop("Plug in the external disk Disk_OR: ", data_disk)
cache   <- file.path(data_disk, "river_prawn_cache")
out_dir <- "data/derived/water_temperature_correction"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
terra_tmp <- file.path(data_disk, "terra_tmp"); dir.create(terra_tmp, showWarnings = FALSE)
terraOptions(tempdir = terra_tmp, progress = 0)

water <- rast(file.path(cache, "river_model_variables_2000_2019.tif"))
air   <- rast(file.path(cache, "worldclim_12_variables_5min.tif"))[[c("bio1", "bio10", "bio11")]]
pairs <- data.table(variable = c("mean", "warmest", "coldest"),
                    dynqual = c("water_temp_mean", "water_temp_warmest", "water_temp_coldest"),
                    air = c("bio1", "bio10", "bio11"))

# ---- Sites ----
s <- fread("data/derived/water_temperature_check/sites.csv")
xy <- as.matrix(s[, .(lon, lat)])
s <- cbind(s, as.data.table(terra::extract(air, xy)), log_flow = terra::extract(water[["log_flow"]], xy)[, 1])
s <- s[complete.cases(s[, .(bio1, bio10, bio11, log_flow)])]
s[, group := fifelse(in_danube, "Danube basin", region)]
cat(nrow(s), "sites\n")

fit_one <- function(d, v) {
  p <- pairs[variable == v]
  lm(as.formula(sprintf("obs_%s ~ model_%s + %s + log_flow", v, v, p$air)), data = d)
}

# ---- Leave one region out ----
check <- rbindlist(lapply(pairs$variable, \(v) rbindlist(lapply(unique(s$group), \(g) {
  train <- s[group != g & !(g == "Europe" & in_danube)]   # keep the Danube out when Europe is out
  test <- s[group == g]
  m <- fit_one(train, v)
  o <- test[[paste0("obs_", v)]]; raw <- test[[paste0("model_", v)]]; cor <- predict(m, test)
  data.table(variable = v, left_out = g, n = nrow(test),
             bias_dynqual = mean(raw - o), mae_dynqual = mean(abs(raw - o)),
             bias_corrected = mean(cor - o), mae_corrected = mean(abs(cor - o)))
}))))
fwrite(check, file.path(out_dir, "leave_region_out.csv"))
cat("\nLeft-out regions: DynQual as it is against corrected (degrees C):\n"); print(check, digits = 2)

# ---- Final fit on all sites ----
models <- lapply(pairs$variable, \(v) fit_one(s, v)); names(models) <- pairs$variable
coefs <- rbindlist(lapply(names(models), \(v) data.table(variable = v, term = names(coef(models[[v]])),
                                                         estimate = coef(models[[v]]),
                                                         r2 = summary(models[[v]])$r.squared)))
fwrite(coefs, file.path(out_dir, "coefficients.csv"))
cat("\nCoefficients:\n"); print(coefs, digits = 3)

# ---- Corrected layers ----
corr_file <- file.path(cache, "river_model_variables_corrected_2000_2019.tif")
corrected <- water
for (i in seq_len(nrow(pairs))) {
  b <- coef(models[[pairs$variable[i]]])
  r <- b[1] + b[2] * water[[pairs$dynqual[i]]] + b[3] * air[[pairs$air[i]]] + b[4] * water[["log_flow"]]
  corrected[[pairs$dynqual[i]]] <- max(r, 0)       # water does not go below 0
}
names(corrected) <- names(water)
writeRaster(corrected, corr_file, overwrite = TRUE, gdal = "COMPRESS=DEFLATE")

# ---- Taiwan grab samples (not used in the fit) ----
tw <- fread(cmd = "unzip -p data/raw/WQX_P_01_Resource.zip \"River Water Quality Monitoring Data.csv\"")
tw <- tw[itemengabbreviation == "WT", .(siteid, lon = twd97lon, lat = twd97lat,
                                         year = as.integer(substr(sampledate, 1, 4)),
                                         month = as.integer(substr(sampledate, 6, 7)),
                                         t = suppressWarnings(as.numeric(itemvalue)))][!is.na(t)]
twxy <- as.matrix(tw[, .(lon, lat)])
tw[, `:=`(coldest_raw = terra::extract(water[["water_temp_coldest"]], twxy)[, 1],
          coldest_cor = terra::extract(corrected[["water_temp_coldest"]], twxy)[, 1],
          warmest_raw = terra::extract(water[["water_temp_warmest"]], twxy)[, 1],
          warmest_cor = terra::extract(corrected[["water_temp_warmest"]], twxy)[, 1],
          flow = 10^terra::extract(water[["log_flow"]], twxy)[, 1])]
taiwan <- rbind(
  tw[year == 2021 & month == 1 & !is.na(coldest_raw),
     .(check = "January 2021 vs coldest month", sites = .N, median_measured = median(t),
       bias_dynqual = median(coldest_raw - t), bias_corrected = median(coldest_cor - t))],
  tw[year == 2026 & month == 8 & !is.na(warmest_raw),
     .(check = "August 2026 vs warmest month", sites = .N, median_measured = median(t),
       bias_dynqual = median(warmest_raw - t), bias_corrected = median(warmest_cor - t))])
fwrite(taiwan, file.path(out_dir, "taiwan_check.csv"))
cat("\nTaiwan, single daytime samples (median difference, model minus measured):\n"); print(taiwan, digits = 2)

# ---- Values at the prawn records, before and after ----
rec <- fread("data/derived/river_model/records_used.csv")
rxy <- as.matrix(rec[, .(longitude, latitude)])
rec_change <- data.table(country = rec$country,
  coldest_raw = terra::extract(water[["water_temp_coldest"]], rxy)[, 1],
  coldest_cor = terra::extract(corrected[["water_temp_coldest"]], rxy)[, 1],
  warmest_raw = terra::extract(water[["water_temp_warmest"]], rxy)[, 1],
  warmest_cor = terra::extract(corrected[["water_temp_warmest"]], rxy)[, 1])
summ <- rec_change[, .(n = .N, coldest_change = round(median(coldest_cor - coldest_raw), 1),
                       warmest_change = round(median(warmest_cor - warmest_raw), 1)), by = country][order(-n)]
fwrite(summ, file.path(out_dir, "change_at_records_by_country.csv"))
cat("\nMedian change at the prawn records (corrected minus DynQual):\n"); print(summ)
tmpFiles(current = TRUE, remove = TRUE)
cat("Done\n")
