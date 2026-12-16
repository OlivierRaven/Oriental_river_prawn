# Step 3 of the modelling plan: compare three models on the same records, the same
# background and the same tests.
#   climate : the 12 WorldClim variables of Nekrasova et al. 2024 (step 1)
#   water   : the 6 DynQual water variables (step 2)
#   both    : all 18 together
#   water_corrected : the water model with DynQual temperatures corrected by
#             scripts/water_temperature_correction.R (a sensitivity test; the correction is
#             fitted mostly on European and North American rivers)
#
# Test records: the sites of step 1, with coordinates of literature sites taken from the
# current data/raw/literature_records.csv (the Guadalquivir point was corrected on 2026-12-16).
#
# Changes from steps 1 and 2:
#   - Background: 10,000 random cells with water (mean flow at least min_flow m3/s) instead of
#     any land cell. 95% of the records have at least 0.5 m3/s.
#   - Everything on the 5 arc-minute DynQual grid (WorldClim averaged from 2.5 to 5 minutes).
#   - Records: the 243 used in step 2 (step 1 records with DynQual values, one per cell).
#   - Maps: mean of 10 cross-validation runs.
#
# Tests:
#   1. random 10-fold cross-validation (optimistic, for reference)
#   2. leave one region out: train on the other regions, predict the left-out one
#   3. native range only: train on the native range, predict all introduced records
#   4. the records Nekrasova et al. did not have (86 sites, from step 1)
# Each test gives the AUC of the test records against the background (1 = perfect,
# 0.5 = no better than chance) and the share of test records above the threshold that
# maximises sensitivity + specificity on the training data.
#
# Run from the project folder, after steps 1 and 2:  Rscript scripts/model_comparison.R
# Needs the external disk. About 1 hour.
# Output: data/derived/model_comparison/ and outputs/figures/model_comparison_*.png

suppressPackageStartupMessages({
  library(terra); library(dplyr); library(readr); library(tidyr); library(maxnet)
})

# ---- Settings ----
data_disk <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data"
if (!dir.exists(data_disk)) stop("Plug in the external disk Disk_OR: ", data_disk)
cache     <- file.path(data_disk, "river_prawn_cache")
worldclim <- file.path(data_disk, "worldclim", "current_1970_2000")
step1_dir <- "data/derived/nekrasova2024_replication"
step2_dir <- "data/derived/river_model"
out_dir   <- "data/derived/model_comparison"
fig_dir   <- "outputs/figures"
min_flow     <- 0.5        # m3/s; background cells must have at least this mean flow
n_background <- 10000
n_folds      <- 10
europe       <- ext(-12, 45, 34, 72)
seed         <- 2024
native_countries <- c("CN", "HK", "MO", "TW", "JP", "KR", "KP", "VN", "MM")
terra_tmp <- file.path(data_disk, "terra_tmp")
dir.create(terra_tmp, showWarnings = FALSE)
terraOptions(tempdir = terra_tmp, progress = 0)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
set.seed(seed)

# ---- Variables on the 5' grid ----
water <- rast(file.path(cache, "river_model_variables_2000_2019.tif"))
wc_file <- file.path(cache, "worldclim_12_variables_5min.tif")
if (!file.exists(wc_file)) {
  bio <- c(1, 3, 4, 10, 11, 12, 15, 17)
  wc <- c(rast(file.path(worldclim, sprintf("wc2.1_2.5m_bio_%d.tif", bio))),
          rast(file.path(worldclim, "wc2.1_2.5m_tmin_01.tif")),
          rast(file.path(worldclim, c("wc2.1_2.5m_prec_04.tif", "wc2.1_2.5m_prec_06.tif"))),
          rast(file.path(worldclim, "wc2.1_2.5m_elev.tif")))
  names(wc) <- c(paste0("bio", bio), "tmin1", "prec4", "prec6", "elev")
  writeRaster(aggregate(wc, 2, fun = "mean", na.rm = TRUE), wc_file, overwrite = TRUE,
              gdal = "COMPRESS=DEFLATE")
}
climate <- rast(wc_file)
stopifnot(compareGeom(climate, water))
corrected <- rast(file.path(cache, "river_model_variables_corrected_2000_2019.tif"))[[1:3]]
names(corrected) <- paste0(names(corrected), "_corrected")
env <- c(climate, water, corrected)
var_sets <- list(climate = names(climate), water = names(water), both = c(names(climate), names(water)),
                 water_corrected = c(names(corrected), setdiff(names(water), names(water)[1:3])))

# ---- Records ----
records <- read_csv(file.path(step2_dir, "records_used.csv"), show_col_types = FALSE) |>
  select(longitude, latitude, country, origin, cell)
records <- bind_cols(records, as.data.frame(env[records$cell]))
records <- records |> filter(complete.cases(across(all_of(unique(unlist(var_sets))))))
records <- records |> mutate(region = case_when(
  country == "JP" ~ "Japan",
  country == "KR" ~ "Korea",
  country == "TW" ~ "Taiwan",
  country %in% c("CN", "HK", "MO", "VN", "MM", "TH") ~ "China and south-east Asia",
  country %in% c("UA", "MD", "BY", "RU", "RO", "BG") ~ "Europe and Black Sea",
  country %in% c("IR", "IQ", "AM", "AZ", "GE", "KZ", "TM", "UZ") ~ "Caspian, Middle East, Central Asia",
  country == "US" ~ "USA",
  TRUE ~ "other"),
  native = country %in% native_countries)
records <- as.data.frame(records)
cat(nrow(records), "records\n"); print(table(records$region))

# ---- Background: random cells with water ----
# Read one layer into memory and sample cell numbers; faster than spatSample on the disk.
flow_values <- values(water[["log_flow"]], mat = FALSE)
all_ok <- which(rowSums(is.na(values(env))) == 0)
water_cells <- intersect(all_ok, which(flow_values >= log10(min_flow)))
rm(flow_values)
bg_cells <- sample(water_cells, n_background)
background <- as.data.frame(env[bg_cells])
cat("Cells with water and all variables:", length(water_cells), "of", length(all_ok), "land cells with data\n")

# ---- Helpers ----
auc <- function(p, a) {
  r <- rank(c(p, a)); (sum(r[seq_along(p)]) - length(p) * (length(p) + 1) / 2) / (length(p) * length(a))
}
fit <- function(pres, vars) {   # NULL if glmnet does not converge
  tryCatch(maxnet(c(rep(1, nrow(pres)), rep(0, nrow(background))),
                  rbind(pres[, vars], background[, vars])),
           error = function(e) NULL)
}
predict_mean <- function(models, d) {
  models <- Filter(Negate(is.null), models)
  rowMeans(sapply(models, \(m) predict(m, d, type = "cloglog")[, 1]))
}
best_threshold <- function(p_pres, p_bg) {
  cand <- sort(unique(c(p_pres, p_bg)))
  cand[which.max(sapply(cand, \(t) mean(p_pres >= t) + mean(p_bg < t) - 1))]
}
score <- function(models, train, test, vars) {
  p_train <- predict_mean(models, train[, vars]); p_bg <- predict_mean(models, background[, vars])
  p_test <- predict_mean(models, test[, vars]); thr <- best_threshold(p_train, p_bg)
  tibble(n_test = nrow(test), auc = auc(p_test, p_bg), share_above = mean(p_test >= thr),
         background_above = mean(p_bg >= thr), threshold = thr)
}

# ---- 1. Random 10-fold cross-validation; these models also make the maps ----
fold <- sample(rep(seq_len(n_folds), length.out = nrow(records)))
cv_models <- list(); results <- tibble()
for (model in names(var_sets)) {
  vars <- var_sets[[model]]
  cv_models[[model]] <- lapply(seq_len(n_folds), \(k) fit(records[fold != k, ], vars))
  for (k in seq_len(n_folds)) {
    if (is.null(cv_models[[model]][[k]])) next
    results <- bind_rows(results, tibble(model, test = "random folds", part = paste("fold", k),
                                         score(list(cv_models[[model]][[k]]), records[fold != k, ], records[fold == k, ], vars)))
  }
  cat(model, ":", sum(sapply(cv_models[[model]], is.null)), "of", n_folds, "folds did not converge\n")
}
saveRDS(cv_models, file.path(out_dir, "maxnet_models.rds"))

# ---- 2. Leave one region out; 3. native range only ----
for (model in names(var_sets)) {
  vars <- var_sets[[model]]
  for (r in unique(records$region)) {
    # names differ from the "test" column of results: tibble() would use that column instead
    train_set <- records[records$region != r, ]; test_set <- records[records$region == r, ]
    m <- fit(train_set, vars)
    if (!is.null(m)) results <- bind_rows(results, tibble(model, test = "region left out", part = r,
                                                          score(list(m), train_set, test_set, vars)))
  }
  train_set <- records[records$native, ]
  m <- fit(train_set, vars)
  if (!is.null(m)) {
    results <- bind_rows(results, tibble(model, test = "native only", part = "introduced records used in step 1",
                                         score(list(m), train_set, records[!records$native, ], vars)))
  }
  assign(paste0("native_model_", model), m)
}

# ---- 4. Records they did not have ----
new_sites <- read_csv(file.path(step1_dir, "test_sites_not_in_their_data.csv"), show_col_types = FALSE) |>
  select(origin, site, country, latitude, longitude)
lit_now <- read_csv("data/raw/literature_records.csv", show_col_types = FALSE) |>
  select(site, source, lat_now = latitude, lon_now = longitude)
new_sites <- new_sites |> left_join(lit_now, by = c("site", "origin" = "source")) |>
  mutate(latitude = coalesce(lat_now, latitude), longitude = coalesce(lon_now, longitude)) |>
  select(-lat_now, -lon_now)
new_sites <- bind_cols(new_sites, as.data.frame(terra::extract(env, as.matrix(new_sites[, c("longitude", "latitude")]))))
new_sites <- as.data.frame(new_sites[complete.cases(new_sites[, unique(unlist(var_sets))]), ])
not_us <- new_sites[new_sites$country != "US", ]
for (model in names(var_sets)) {
  vars <- var_sets[[model]]
  results <- bind_rows(results,
    tibble(model, test = "new records", part = "all", score(cv_models[[model]], records, new_sites, vars)),
    tibble(model, test = "new records", part = "without California", score(cv_models[[model]], records, not_us, vars)))
  native_m <- get(paste0("native_model_", model))
  if (!is.null(native_m)) results <- bind_rows(results,
    tibble(model, test = "new records, native-only model", part = "all",
           score(list(native_m), records[records$native, ], new_sites, vars)))
  new_sites[[paste0(model, "_suitability")]] <- predict_mean(cv_models[[model]], new_sites[, vars])
}
write_csv(results, file.path(out_dir, "test_results.csv"))
write_csv(new_sites |> select(origin, site, country, latitude, longitude, ends_with("_suitability")),
          file.path(out_dir, "new_sites_three_models.csv"))

summary_table <- results |>
  group_by(model, test, part = if_else(test == "random folds", "mean of folds", part)) |>
  summarise(n_test = sum(n_test), auc = mean(auc), share_above = mean(share_above),
            background_above = mean(background_above), .groups = "drop")
write_csv(summary_table, file.path(out_dir, "test_summary.csv"))
wide <- summary_table |> select(model, test, part, n_test, auc) |>
  pivot_wider(names_from = model, values_from = auc) |> arrange(test, part)
cat("\nAUC of test records against water background:\n"); print(as.data.frame(wide), digits = 3)
wide2 <- summary_table |> select(model, test, part, share_above) |>
  pivot_wider(names_from = model, values_from = share_above) |> arrange(test, part)
cat("\nShare of test records above the threshold:\n"); print(as.data.frame(wide2), digits = 2)

# ---- Maps ----
predict_map <- function(e, models, file) {
  models <- Filter(Negate(is.null), models)
  r <- predict(e, models, fun = \(m, d) predict_mean(m, d), na.rm = TRUE)
  names(r) <- "suitability"
  writeRaster(r, file.path(out_dir, file), overwrite = TRUE, gdal = "COMPRESS=DEFLATE")
}
maps_eu <- lapply(names(var_sets), \(m) predict_map(crop(env[[var_sets[[m]]]], europe), cv_models[[m]],
                                                    paste0("europe_", m, "_5min.tif")))
maps_world <- lapply(names(var_sets), \(m) predict_map(env[[var_sets[[m]]]], cv_models[[m]],
                                                       paste0("world_", m, "_5min.tif")))
names(maps_eu) <- names(maps_world) <- names(var_sets)
# share of European water cells above each model's threshold (from the 10-fold runs)
thr_cv <- results |> filter(test == "random folds") |> group_by(model) |> summarise(threshold = mean(threshold))
eu_water <- crop(water[["log_flow"]], europe) >= log10(min_flow)
area <- sapply(names(var_sets), \(m) {
  t <- thr_cv$threshold[thr_cv$model == m]
  global(mask(maps_eu[[m]] >= t, eu_water, maskvalues = c(0, NA)), "mean", na.rm = TRUE)[1, 1]
})
cat("\nShare of European water cells above each model's threshold:\n"); print(round(area, 3))
write_csv(tibble(model = names(area), share_of_european_water_cells_above_threshold = area,
                 threshold = thr_cv$threshold[match(names(area), thr_cv$model)]),
          file.path(out_dir, "europe_area_above_threshold.csv"))

# ---- Figures ----
pal <- hcl.colors(100, "Reds 3", rev = TRUE)
titles <- c(climate = "Air climate (12 WorldClim variables)", water = "Water (6 DynQual variables)",
            both = "Both (18 variables)", water_corrected = "Water, corrected temperatures")
land <- !is.na(water[["sea_km"]])
panel <- function(r, title, e, pts_used = NULL, pts_new = NULL) {
  plot(crop(land, e), col = c("white", "grey92"), legend = FALSE, axes = FALSE, mar = c(1, 1, 2, 4))
  plot(r, col = pal, range = c(0, 1), add = TRUE, plg = list(title = "Suitability", cex = 0.8))
  if (!is.null(pts_used)) points(pts_used$longitude, pts_used$latitude, pch = 16, cex = 0.5, col = "grey20")
  if (!is.null(pts_new)) points(pts_new$longitude, pts_new$latitude, pch = 21, cex = 0.9, bg = "#3B82F6", col = "white")
  title(title, cex.main = 1)
}
in_e <- \(d, e) d[d$longitude > xmin(e) & d$longitude < xmax(e) & d$latitude > ymin(e) & d$latitude < ymax(e), ]
png(file.path(fig_dir, "model_comparison_europe.png"), width = 2400, height = 2300, res = 200)
par(mfrow = c(2, 2))
for (m in names(var_sets)) panel(maps_eu[[m]], titles[m], europe, in_e(records, europe), in_e(new_sites, europe))
mtext("Background: cells with water. Dark dots: records used. Blue: records they did not have.",
      side = 1, outer = TRUE, line = -1.2, cex = 0.8)
dev.off()
png(file.path(fig_dir, "model_comparison_world.png"), width = 2400, height = 4400, res = 200)
par(mfrow = c(4, 1))
for (m in names(var_sets)) panel(maps_world[[m]], titles[m], ext(maps_world[[m]]), records, new_sites)
dev.off()

# Test results as a dot chart: one row per test, one colour per model
cols <- c(climate = "#0072B2", water = "#E69F00", both = "#009E73", water_corrected = "#CC79A7")
plot_data <- summary_table |> filter(test != "random folds" | part == "mean of folds") |>
  mutate(label = case_when(test == "random folds" ~ "Random folds (optimistic)",
                           test == "region left out" ~ paste("Left out:", part),
                           test == "native only" ~ "Native only -> introduced records",
                           test == "new records" ~ paste("New records,", part),
                           TRUE ~ paste("Native only -> new records")))
rows <- unique(plot_data$label)
png(file.path(fig_dir, "model_comparison_tests.png"), width = 2000, height = 1400, res = 200)
par(mar = c(4, 17, 2, 1))
plot(NA, xlim = c(0.4, 1), ylim = c(0.5, length(rows) + 0.5), yaxt = "n", xlab = "AUC against water background",
     ylab = "", main = "")
abline(v = c(0.5, 0.7, 0.9), col = "grey88"); abline(h = seq_along(rows), col = "grey95")
axis(2, at = seq_along(rows), labels = rows, las = 1, cex.axis = 0.8)
for (m in names(var_sets)) {
  d <- plot_data[plot_data$model == m, ]
  points(d$auc, match(d$label, rows) + c(climate = -0.27, water = -0.09, both = 0.09, water_corrected = 0.27)[m], pch = 19, col = cols[m], cex = 1.2)
}
legend("bottomleft", legend = titles, col = cols, pch = 19, bty = "n", cex = 0.8)
text(0.5, length(rows) + 0.45, "chance", cex = 0.7, col = "grey40")
dev.off()
tmpFiles(current = TRUE, remove = TRUE)
cat("Done\n")
