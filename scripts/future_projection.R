# Step 4 of the modelling plan: future suitability with the water model.
#
# Model: the water model of step 3 (6 DynQual variables, water background; the 10-fold
# cross-validation runs saved in data/derived/model_comparison/maxnet_models.rds, mean of
# the runs that converged). The threshold is the one used in step 3 (mean over the folds).
#
# Future water conditions: DynQual future runs (Jones et al. 2023, 10.5281/zenodo.7811612),
# 5 climate models (GFDL, IPSL, MPI, MRI, UKESM) x 3 scenarios (SSP1-2.6, SSP3-7.0,
# SSP5-8.5) x 4 periods (2021-2040, 2041-2060, 2061-2080, 2081-2100). Each file holds the
# 12 monthly means of the period.
#
# Change method ("delta"): the model was fitted on the 2000-2019 historical run, so the
# future runs are not used directly. For each month and cell:
#   water temperature = 2000-2019 value + (future period - same climate model 2005-2020)
#   discharge         = 2000-2019 value x (future period / same climate model 2005-2020),
#                       ratio limited to 0.1 to 10
# Water temperature below 0.1 is set to 0.1, as in DynQual. Distance to the sea does not
# change. The six model variables are then made from these monthly values, as in step 2.
#
# Cells: cells with all six variables in 2000-2019 and a mean flow of at least 0.5 m3/s (the
# background of step 3), plus the cells of all records. The cell set does not change in the
# future, so drying rivers are not removed.
#
# Run from the project folder, after scripts/model_comparison.R:
#   Rscript scripts/future_projection.R
# Needs the external disk. About 30 minutes.
# Output:
#   on the disk  river_prawn_cache/future_projection/  one world map per climate model,
#                scenario and period (60 files)
#   data/derived/future_projection/  Europe maps (median of the 5 climate models), tables
#   outputs/figures/future_projection_*.png

suppressPackageStartupMessages({
  library(terra); library(dplyr); library(readr); library(tidyr); library(maxnet)
})

# ---- Settings ----
data_disk <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data"
if (!dir.exists(data_disk)) stop("Plug in the external disk Disk_OR: ", data_disk)
cache      <- file.path(data_disk, "river_prawn_cache")
future_dir <- file.path(data_disk, "dynqual", "future", "future_water_quality")
disk_out   <- file.path(cache, "future_projection")
out_dir    <- "data/derived/future_projection"
fig_dir    <- "outputs/figures"
gcms     <- c("GFDL", "IPSL", "MPI", "MRI", "UKESM")
ssps     <- c("ssp126", "ssp370", "ssp585")
periods  <- c("2021_2040", "2041_2060", "2061_2080", "2081_2100")
ssp_names <- c(ssp126 = "SSP1-2.6", ssp370 = "SSP3-7.0", ssp585 = "SSP5-8.5")
min_flow <- 0.5
ratio_limits <- c(0.1, 10)
europe   <- ext(-12, 45, 34, 72)
native_countries <- c("CN", "HK", "MO", "TW", "JP", "KR", "KP", "VN", "MM")
terra_tmp <- file.path(data_disk, "terra_tmp")
dir.create(terra_tmp, showWarnings = FALSE)
terraOptions(tempdir = terra_tmp, progress = 0)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(disk_out, recursive = TRUE, showWarnings = FALSE)

# ---- Model and threshold from step 3 ----
models <- Filter(Negate(is.null), readRDS("data/derived/model_comparison/maxnet_models.rds")$water)
threshold <- read_csv("data/derived/model_comparison/europe_area_above_threshold.csv", show_col_types = FALSE) |>
  filter(model == "water") |> pull(threshold)
predict_mean <- function(d) rowMeans(sapply(models, \(m) predict(m, d, type = "cloglog")[, 1]))
cat(length(models), "model runs, threshold", round(threshold, 3), "\n")

# ---- Cells ----
base <- rast(file.path(cache, "river_model_variables_2000_2019.tif"))
vars <- names(base)
base_values <- values(base)
complete <- which(rowSums(is.na(base_values)) == 0)

records <- read_csv("data/derived/river_model/records_used.csv", show_col_types = FALSE) |>
  select(longitude, latitude, country, cell) |>
  mutate(group = if_else(country %in% native_countries, "Records used, native range",
                         "Records used, introduced range"))
new_sites <- read_csv("data/derived/model_comparison/new_sites_three_models.csv", show_col_types = FALSE) |>
  select(longitude, latitude, country, site) |>
  mutate(cell = cellFromXY(base, cbind(longitude, latitude)),
         group = case_when(country == "US" & longitude < -100 ~ "New records, California",
                           longitude > xmin(europe) & longitude < xmax(europe) &
                             latitude > ymin(europe) & latitude < ymax(europe) ~ "New records, Europe",
                           TRUE ~ "New records, other"))
sites <- bind_rows(records, new_sites) |> filter(cell %in% complete)

water_cells <- complete[base_values[complete, "log_flow"] >= log10(min_flow)]
cells <- sort(unique(c(water_cells, sites$cell)))
is_water <- cells %in% water_cells
B <- as.data.frame(base_values[cells, ]); rm(base_values); invisible(gc())
cat(length(cells), "cells,", sum(is_water), "with water\n")

# regions for summaries
xy <- xyFromCell(base, cells)
in_box <- \(x1, x2, y1, y2) xy[, 1] > x1 & xy[, 1] < x2 & xy[, 2] > y1 & xy[, 2] < y2
danube <- vect(file.path(cache, "hybas_eu_lev03_v1c", "hybas_eu_lev03_v1c.shp"))
danube <- danube[relate(danube, vect(cbind(16.37, 48.21), crs = "EPSG:4326"), "contains")[, 1], ]
regions <- list(
  "Europe" = in_box(-12, 45, 34, 72),
  "Danube basin" = relate(vect(xy, crs = "EPSG:4326"), danube, "intersects")[, 1],
  "East Asia (97-146 E, 8-46 N)" = in_box(97, 146, 8, 46),
  "USA and southern Canada" = in_box(-130, -60, 24, 55))

# monthly 2000-2019 values for the cells
T0 <- values(rast(file.path(cache, "dynqual_temperature_monthly_2000_2019.tif")))[cells, ]
F0 <- values(rast(file.path(cache, "dynqual_flow_monthly_2000_2019.tif")))[cells, ]

# ---- Projection ----
read_cells <- function(variable, gcm, ssp, period) {
  f <- file.path(future_dir, gcm, ssp, sprintf("%s_monthAvg_%s_%s_%s.nc", variable, gcm, ssp, period))
  v <- values(rast(f))[cells, ]; invisible(gc()); v
}
make_vars <- function(Tm, Fm) {
  data.frame(water_temp_mean = rowMeans(Tm), water_temp_warmest = apply(Tm, 1, max),
             water_temp_coldest = apply(Tm, 1, min),
             log_flow = log10(rowMeans(Fm) + 0.001),
             flow_range = log10((apply(Fm, 1, max) + 0.001) / (apply(Fm, 1, min) + 0.001)),
             sea_km = B$sea_km)
}
p_now <- predict_mean(B[, vars])
combos <- expand_grid(gcm = gcms, ssp = ssps, period = periods)
P <- matrix(NA_real_, length(cells), nrow(combos))
checks <- tibble()
for (g in gcms) for (s in ssps) {
  t_ref <- read_cells("waterTemp", g, s, "2005_2020"); f_ref <- read_cells("discharge", g, s, "2005_2020")
  # how close the climate model's 2005-2020 run is to the 2000-2019 historical run
  ref_diff_t <- median(rowMeans(t_ref - 273.15) - rowMeans(T0), na.rm = TRUE)
  for (pe in periods) {
    i <- which(combos$gcm == g & combos$ssp == s & combos$period == pe)
    dt <- read_cells("waterTemp", g, s, pe) - t_ref
    ratio <- (read_cells("discharge", g, s, pe) + 0.001) / (f_ref + 0.001)
    missing <- rowSums(is.na(dt) | is.na(ratio)) > 0
    dt[is.na(dt)] <- 0; ratio[is.na(ratio)] <- 1
    limited <- mean(ratio < ratio_limits[1] | ratio > ratio_limits[2])
    ratio <- pmin(pmax(ratio, ratio_limits[1]), ratio_limits[2])
    V <- make_vars(pmax(T0 + dt, 0.1), F0 * ratio)
    P[, i] <- predict_mean(V)
    checks <- bind_rows(checks, tibble(
      gcm = g, ssp = s, period = pe, ref_minus_historical_temp = ref_diff_t,
      cells_without_future_values = mean(missing), monthly_flow_ratios_limited = limited,
      change_mean_temp_europe = median(V$water_temp_mean[regions$Europe & is_water] - B$water_temp_mean[regions$Europe & is_water]),
      change_coldest_temp_europe = median(V$water_temp_coldest[regions$Europe & is_water] - B$water_temp_coldest[regions$Europe & is_water]),
      change_coldest_temp_danube = median(V$water_temp_coldest[regions$`Danube basin` & is_water] - B$water_temp_coldest[regions$`Danube basin` & is_water]),
      change_coldest_temp_east_asia = median(V$water_temp_coldest[regions[[3]] & is_water] - B$water_temp_coldest[regions[[3]] & is_water])))
    r <- rast(base, nlyrs = 1); r[cells[is_water]] <- P[is_water, i]; names(r) <- "suitability"
    writeRaster(r, file.path(disk_out, sprintf("water_model_%s_%s_%s.tif", g, s, pe)), overwrite = TRUE,
                datatype = "FLT4S", gdal = "COMPRESS=DEFLATE")
    cat(g, s, pe, "done\n")
  }
  rm(t_ref, f_ref); invisible(gc())
}
write_csv(checks, file.path(out_dir, "projection_checks.csv"))

# ---- Summaries ----
# share of water cells above the threshold, per region and run
area <- bind_rows(
  tibble(gcm = "none", ssp = "current", period = "2000_2019",
         !!!lapply(regions, \(r) mean(p_now[r & is_water] >= threshold))),
  bind_cols(combos, as_tibble(sapply(regions, \(r) colMeans(P[r & is_water, , drop = FALSE] >= threshold)))))
area <- area |> pivot_longer(-c(gcm, ssp, period), names_to = "region", values_to = "share_above_threshold")
write_csv(area, file.path(out_dir, "area_above_threshold.csv"))

# sites: suitability now and in each run, then median and range over the climate models
site_idx <- match(sites$cell, cells)
sites_long <- bind_cols(sites |> select(group, site, country, longitude, latitude),
                        current = p_now[site_idx], as_tibble(P[site_idx, ], .name_repair = \(x) paste(combos$gcm, combos$ssp, combos$period, sep = "|"))) |>
  pivot_longer(contains("|"), names_to = "run", values_to = "suitability") |>
  separate(run, c("gcm", "ssp", "period"), sep = "\\|")
write_csv(sites_long, file.path(out_dir, "sites_all_runs.csv"))
site_summary <- sites_long |>
  group_by(group, ssp, period, gcm) |>
  summarise(n = n(), median_suitability = median(suitability), share_above = mean(suitability >= threshold),
            median_now = median(current), share_above_now = mean(current >= threshold), .groups = "drop") |>
  group_by(group, n, ssp, period, median_now, share_above_now) |>
  summarise(median_suitability = median(median_suitability), share_above_median = median(share_above),
            share_above_min = min(share_above), share_above_max = max(share_above), .groups = "drop")
write_csv(site_summary, file.path(out_dir, "site_groups_summary.csv"))

# ---- Europe maps: median of the 5 climate models, change, and agreement ----
eu_cells <- which(regions$Europe & is_water)
to_raster <- function(v) { r <- rast(base, nlyrs = 1); r[cells[eu_cells]] <- v; crop(r, europe) }
eu_now <- to_raster(p_now[eu_cells])
writeRaster(eu_now, file.path(out_dir, "europe_current.tif"), overwrite = TRUE, gdal = "COMPRESS=DEFLATE")
eu_median <- list(); eu_agree <- list()
for (s in ssps) for (pe in periods) {
  i <- which(combos$ssp == s & combos$period == pe)
  key <- paste(s, pe, sep = "_")
  eu_median[[key]] <- to_raster(apply(P[eu_cells, i], 1, median))
  eu_agree[[key]] <- to_raster(rowSums(P[eu_cells, i] >= threshold))
  writeRaster(c(eu_median[[key]], eu_agree[[key]]), file.path(out_dir, sprintf("europe_%s.tif", key)),
              names = c("median_suitability", "climate_models_above_threshold"), overwrite = TRUE,
              gdal = "COMPRESS=DEFLATE")
}

# ---- Printed summary ----
cat("\nShare of water cells above the threshold (median of 5 climate models; current in brackets):\n")
print(area |> filter(ssp != "current") |> group_by(region, ssp, period) |>
        summarise(median = median(share_above_threshold), min = min(share_above_threshold),
                  max = max(share_above_threshold), .groups = "drop") |>
        left_join(area |> filter(ssp == "current") |> select(region, now = share_above_threshold), by = "region") |>
        as.data.frame(), digits = 2)
cat("\nSites (median over sites, then over climate models):\n")
print(site_summary |> filter(period %in% c("2041_2060", "2081_2100")) |>
        select(group, n, ssp, period, median_now, median_suitability, share_above_now, share_above_median) |>
        as.data.frame(), digits = 2)
cat("\nChecks (median over runs):\n")
print(checks |> group_by(ssp, period) |> summarise(across(c(ref_minus_historical_temp, cells_without_future_values,
        monthly_flow_ratios_limited, starts_with("change_")), median), .groups = "drop") |> as.data.frame(), digits = 2)

# ---- Figures ----
land <- crop(!is.na(base[["sea_km"]]), europe)
pal <- hcl.colors(100, "Reds 3", rev = TRUE)
pal_change <- hcl.colors(101, "Blue-Red 3")
pal_agree <- c("grey85", hcl.colors(5, "Purples 3", rev = TRUE))
period_names <- c("2021_2040" = "2021-2040", "2041_2060" = "2041-2060", "2061_2080" = "2061-2080", "2081_2100" = "2081-2100")
eu_sites <- sites |> filter(longitude > -12, longitude < 45, latitude > 34, latitude < 72)
base_plot <- function(title) {
  plot(land, col = c("white", "grey94"), legend = FALSE, axes = FALSE, mar = c(0.5, 0.5, 2, 4.5))
  title(title, cex.main = 1)
}
add_sites <- function() points(eu_sites$longitude, eu_sites$latitude, pch = 21, cex = 0.6, bg = "#3B82F6", col = "white", lwd = 0.5)

# 1. median suitability per scenario and period
png(file.path(fig_dir, "future_projection_europe.png"), width = 3200, height = 2500, res = 200)
par(mfrow = c(3, 4), oma = c(1.5, 0, 0, 0))
for (s in ssps) for (pe in periods) {
  base_plot(paste(ssp_names[s], period_names[pe]))
  plot(eu_median[[paste(s, pe, sep = "_")]], col = pal, range = c(0, 1), add = TRUE,
       plg = list(title = "Suitability", cex = 0.7))
  add_sites()
}
mtext("Water model, median of 5 climate models (DynQual). Only cells with water. Blue: records in Europe.",
      side = 1, outer = TRUE, line = 0.3, cex = 0.8)
dev.off()

# 2. change by 2081-2100 and agreement between climate models
png(file.path(fig_dir, "future_projection_change_europe.png"), width = 3000, height = 2000, res = 200)
par(mfrow = c(2, 3), oma = c(1.5, 0, 0, 0))
for (s in ssps) {
  base_plot(paste(ssp_names[s], "2081-2100: change from 2000-2019"))
  plot(clamp(eu_median[[paste(s, "2081_2100", sep = "_")]] - eu_now, -0.5, 0.5), col = pal_change,
       range = c(-0.5, 0.5), add = TRUE, plg = list(title = "Change", cex = 0.7))
  add_sites()
}
for (s in ssps) {
  base_plot(paste(ssp_names[s], "2081-2100: climate models above threshold"))
  plot(eu_agree[[paste(s, "2081_2100", sep = "_")]], col = pal_agree, type = "classes", levels = 0:5,
       add = TRUE, plg = list(title = "Models (of 5)", cex = 0.7))
  add_sites()
}
mtext("Change in suitability (median of 5 climate models) and number of climate models that rate the cell suitable.",
      side = 1, outer = TRUE, line = 0.3, cex = 0.8)
dev.off()

# 3. share of water cells above the threshold over time
ssp_cols <- c(ssp126 = "#2166AC", ssp370 = "#C46A0A", ssp585 = "#B0246A")
mid_year <- c("2000_2019" = 2010, "2021_2040" = 2030, "2041_2060" = 2050, "2061_2080" = 2070, "2081_2100" = 2090)
png(file.path(fig_dir, "future_projection_trends.png"), width = 2400, height = 1700, res = 200)
par(mfrow = c(2, 2), mar = c(4, 4.5, 2.5, 5.5), las = 1)
for (rg in names(regions)) {
  d <- area |> filter(region == rg)
  now <- d$share_above_threshold[d$ssp == "current"] * 100
  dd <- d |> filter(ssp != "current") |> group_by(ssp, period) |>
    summarise(med = median(share_above_threshold) * 100, lo = min(share_above_threshold) * 100,
              hi = max(share_above_threshold) * 100, .groups = "drop") |> mutate(year = mid_year[period])
  ylim <- c(0, max(c(dd$hi, now)) * 1.1)
  plot(NA, xlim = c(2008, 2092), ylim = ylim, xlab = "", ylab = "Water cells rated suitable (%)",
       main = rg, cex.main = 1, bty = "l", xaxt = "n")
  axis(1, at = mid_year, labels = c("2000-19", "2021-40", "2041-60", "2061-80", "2081-2100"), cex.axis = 0.75)
  abline(h = pretty(ylim), col = "grey92")
  for (s in ssps) {
    x <- dd |> filter(ssp == s) |> arrange(year)
    polygon(c(2010, x$year, rev(x$year), 2010), c(now, x$hi, rev(x$lo), now),
            col = adjustcolor(ssp_cols[s], 0.15), border = NA)
    lines(c(2010, x$year), c(now, x$med), col = ssp_cols[s], lwd = 2)
    points(x$year, x$med, pch = 19, col = ssp_cols[s], cex = 0.8)
  }
  # labels at the line ends, pushed apart so they do not overlap
  ends <- dd |> filter(period == "2081_2100") |> arrange(med)
  y <- ends$med; gap <- diff(ylim) * 0.05
  for (k in seq_along(y)[-1]) y[k] <- max(y[k], y[k - 1] + gap)
  segments(2091, ends$med, 2095, y, col = ssp_cols[ends$ssp], lwd = 1.5, xpd = TRUE)
  text(2095, y, ssp_names[ends$ssp], pos = 4, xpd = TRUE, cex = 0.7, col = "grey20", offset = 0.2)
  points(2010, now, pch = 19, col = "grey20")
}
mtext("Lines: median of 5 climate models; bands: lowest to highest model.", side = 1, outer = TRUE,
      line = -1, cex = 0.75)
dev.off()
tmpFiles(current = TRUE, remove = TRUE)
cat("Done\n")
