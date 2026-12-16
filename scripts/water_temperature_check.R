# Check DynQual water temperature against measured river temperatures.
#
# Measurements: GRQA, Global River Water Quality Archive v1.4 (Virro et al. 2021,
# doi 10.5194/essd-13-5483-2021; data doi 10.5281/zenodo.15335450, CC BY 4.0), parameter TEMP.
# It combines GLORICH, GEMStat, Waterbase (EU), WQP (USA) and CESI (Canada). It has no
# sites in Japan, Korea, Taiwan, Iraq, Iran or Ukraine.
#
# Method:
#   - measurements 2000-2019 (the DynQual period), IQR outliers flagged by GRQA removed
#   - per site: mean of each calendar month; first per year and month, then across years
#   - sites kept if all 12 months have data from at least min_years different years
#   - compared with the DynQual cell the site lies in: yearly mean, warmest and coldest month
#     (the variables used in the models), split by DynQual flow and region
#   - WorldClim air temperature (bio1) as a simple alternative for the yearly mean
#
# Run from the project folder: Rscript scripts/water_temperature_check.R  (needs the disk)
# Output: data/derived/water_temperature_check/ and outputs/figures/water_temperature_check*.png

suppressPackageStartupMessages({
  library(terra); library(dplyr); library(readr); library(data.table)
})

data_disk <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data"
if (!dir.exists(data_disk)) stop("Plug in the external disk Disk_OR: ", data_disk)
grqa_file <- file.path(data_disk, "grqa", "GRQA_data", "TEMP_GRQA.csv")
cache     <- file.path(data_disk, "river_prawn_cache")
out_dir   <- "data/derived/water_temperature_check"
fig_dir   <- "outputs/figures"
years     <- 2000:2019
min_years <- 2           # years with data needed for each calendar month
near_km   <- 25          # measuring sites this close to a prawn record are listed separately
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- Measured monthly means ----
d <- fread(grqa_file, sep = ";", select = c("lat_wgs84", "lon_wgs84", "obs_date", "site_id", "site_country",
                                             "obs_value", "source", "obs_iqr_outlier"))
d[, `:=`(year = as.integer(substr(obs_date, 1, 4)), month = as.integer(substr(obs_date, 6, 7)))]
d <- d[year %in% years & obs_iqr_outlier != "yes" & obs_value > -2 & obs_value < 45]
ym <- d[, .(t = mean(obs_value)), by = .(site_id, source, year, month)]
mm <- ym[, .(t = mean(t), n_years = .N), by = .(site_id, source, month)][n_years >= min_years]
full <- mm[, .N, by = .(site_id, source)][N == 12]
mm <- mm[full, on = .(site_id, source)]
obs <- mm[, .(obs_mean = mean(t), obs_warmest = max(t), obs_coldest = min(t),
              years_per_month = round(mean(n_years), 1)), by = .(site_id, source)]
loc <- unique(d[, .(site_id, source, site_country, lat = lat_wgs84, lon = lon_wgs84)], by = c("site_id", "source"))
obs <- merge(obs, loc, by = c("site_id", "source"))
# The same site can come from two sources (e.g. GEMStat and Waterbase): keep one per location
obs <- obs[order(-years_per_month)][!duplicated(obs[order(-years_per_month), .(round(lat, 3), round(lon, 3))])]
cat(uniqueN(d$site_id), "sites with measurements 2000-2019;", nrow(obs), "with all 12 months\n")

# ---- DynQual at the sites ----
temp <- rast(file.path(cache, "dynqual_temperature_monthly_2000_2019.tif"))
flow <- rast(file.path(cache, "dynqual_flow_monthly_2000_2019.tif"))
air  <- rast(file.path(cache, "worldclim_12_variables_5min.tif"))[["bio1"]]
xy <- as.matrix(obs[, .(lon, lat)])
mod <- as.matrix(terra::extract(temp, xy))
obs[, `:=`(model_mean = rowMeans(mod), model_warmest = apply(mod, 1, max), model_coldest = apply(mod, 1, min),
           flow_m3s = rowMeans(as.matrix(terra::extract(flow, xy))),
           air_mean = terra::extract(air, xy)[, 1])]
obs <- obs[!is.na(model_mean)]
obs[, flow_class := cut(flow_m3s, c(-Inf, 1, 10, 100, Inf), labels = c("< 1 m3/s", "1-10", "10-100", "> 100"))]
obs[, region := fcase(
  lon > -170 & lon < -50 & lat > 15, "North America",
  lon > -30 & lon < 45 & lat > 34, "Europe",
  lon >= 60 & lon < 150 & lat > 18, "East and South Asia",
  default = "other")]

# ---- Agreement ----
agree <- function(o, m) list(n = length(o), bias = mean(m - o), mae = mean(abs(m - o)),
                             rmse = sqrt(mean((m - o)^2)), r = cor(o, m))
summarise_by <- function(dt, by) {
  rbindlist(lapply(c("mean", "warmest", "coldest"), \(v) {
    dt[, c(list(variable = v), agree(get(paste0("obs_", v)), get(paste0("model_", v)))), by = by]
  }))
}
by_flow <- summarise_by(obs, "flow_class")[order(variable, flow_class)]
by_region <- summarise_by(obs[flow_m3s >= 10], "region")[order(variable, region)]
asia <- summarise_by(obs[flow_m3s >= 10 & region == "East and South Asia"], "site_country")[order(variable, -n)]
fwrite(asia, file.path(out_dir, "agreement_asia_by_country_flow10.csv"))
fwrite(by_flow, file.path(out_dir, "agreement_by_flow.csv"))
fwrite(by_region, file.path(out_dir, "agreement_by_region_flow10.csv"))
cat("\nDynQual minus measured, by DynQual flow (all regions):\n"); print(by_flow, digits = 2)
cat("\nBy region, cells with at least 10 m3/s:\n"); print(by_region, digits = 2)
cat("\nEast and South Asia by country, at least 10 m3/s:\n"); print(asia, digits = 2)
air_vs_water <- obs[, .(n = .N, r_dynqual = cor(obs_mean, model_mean), r_air = cor(obs_mean, air_mean),
                        mae_dynqual = mean(abs(model_mean - obs_mean)), mae_air = mean(abs(air_mean - obs_mean))),
                    by = flow_class][order(flow_class)]
fwrite(air_vs_water, file.path(out_dir, "dynqual_vs_air_temperature.csv"))
cat("\nYearly mean: DynQual against WorldClim air temperature as predictor of measured water temperature:\n")
print(air_vs_water, digits = 2)
# Danube basin (HydroBASINS level 3 polygon that contains Vienna)
danube <- vect(file.path(cache, "hybas_eu_lev03_v1c", "hybas_eu_lev03_v1c.shp"))
dan_poly <- danube[relate(danube, vect(cbind(16.37, 48.21), crs = "EPSG:4326"), "contains")[, 1], ]
obs[, in_danube := relate(vect(as.matrix(obs[, .(lon, lat)]), crs = "EPSG:4326"), dan_poly, "intersects")[, 1]]
dan <- summarise_by(obs[in_danube == TRUE], "flow_class")[order(variable, flow_class)]
fwrite(dan, file.path(out_dir, "agreement_danube_basin.csv"))
cat("\nDanube basin:\n"); print(dan, digits = 2)
fwrite(obs, file.path(out_dir, "sites.csv"))

# ---- Measuring sites near prawn records ----
rec <- rbind(
  fread("data/derived/river_model/records_used.csv")[, .(longitude, latitude, country)],
  fread("data/derived/nekrasova2024_replication/test_sites_not_in_their_data.csv")[, .(longitude, latitude, country)])
dist_km <- distance(as.matrix(obs[, .(lon, lat)]), as.matrix(rec[, .(longitude, latitude)]), lonlat = TRUE) / 1000
obs[, nearest_record_km := apply(dist_km, 1, min)]
near <- obs[nearest_record_km <= near_km][order(region, site_country)]
fwrite(near, file.path(out_dir, "sites_near_prawn_records.csv"))
cat("\nMeasuring sites within", near_km, "km of a prawn record:", nrow(near), "\n")
print(near[, .(site_country, region, lat = round(lat, 2), lon = round(lon, 2), flow = round(flow_m3s),
               obs_mean, model_mean, obs_warmest, model_warmest, obs_coldest, model_coldest)], digits = 3)

# ---- Figures ----
cols <- c("< 1 m3/s" = "#D55E00", "1-10" = "#E69F00", "10-100" = "#56B4E9", "> 100" = "#0072B2")
png(file.path(fig_dir, "water_temperature_check.png"), width = 2700, height = 1000, res = 200)
par(mfrow = c(1, 3), mar = c(4.5, 4.5, 2.5, 1))
for (v in c("mean", "warmest", "coldest")) {
  o <- obs[[paste0("obs_", v)]]; m <- obs[[paste0("model_", v)]]
  lim <- range(c(o, m))
  plot(o, m, pch = 16, cex = 0.35, col = adjustcolor(cols[as.character(obs$flow_class)], 0.5),
       xlim = lim, ylim = lim, xlab = "Measured (°C)", ylab = "DynQual (°C)",
       main = c(mean = "Yearly mean", warmest = "Warmest month", coldest = "Coldest month")[v])
  abline(0, 1, col = "grey30")
  if (v == "mean") legend("topleft", legend = paste("flow", names(cols)), col = cols, pch = 16, bty = "n", cex = 0.85)
}
dev.off()
tmp <- obs[region == "Europe" & flow_m3s >= 10]
png(file.path(fig_dir, "water_temperature_check_europe_coldest_month.png"), width = 2000, height = 1600, res = 200)
eu <- ext(-12, 45, 34, 72)
plot(crop(!is.na(temp[[1]]), eu), col = c("white", "grey92"), legend = FALSE, axes = FALSE, mar = c(1, 1, 2, 5))
b <- pmax(-6, pmin(6, tmp$model_coldest - tmp$obs_coldest))
pal <- hcl.colors(13, "Blue-Red 2")
points(tmp$lon, tmp$lat, pch = 21, cex = 0.9, col = "white", lwd = 0.3, bg = pal[round((b + 6) / 12 * 12) + 1])
points(rec$longitude, rec$latitude, pch = 4, cex = 0.6, col = "grey20")
legend(x = 27, y = 71.5, bg = "white", legend = c("DynQual 6 °C warmer", "3", "same", "-3", "DynQual 6 °C colder", "prawn record"),
       pt.bg = c(pal[c(13, 10, 7, 4, 1)], NA), pch = c(21, 21, 21, 21, 21, 4), col = c(rep("white", 5), "grey20"),
       bty = "n", cex = 0.8)
title("Coldest month: DynQual minus measured, rivers of at least 10 m3/s", cex.main = 1)
dev.off()
cat("Done\n")
