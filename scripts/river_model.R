# Step 2 of the modelling plan: the same records, method and tests as the recreation of
# Nekrasova et al. 2024 (scripts/nekrasova2024_replication.R), but with water variables
# from DynQual instead of air climate from WorldClim.
#
# Variables (DynQual monthly averages 2000-2019, 5 arc-minutes, about 10 km):
#   water_temp_mean, water_temp_warmest, water_temp_coldest   degrees C (below 0 stored as 0.1)
#   log_flow        log10 of mean discharge (m3/s)
#   flow_range      log10 of highest / lowest monthly discharge
#   sea_km          distance to the sea (km), from the WorldClim land mask; the Caspian counts as sea
# Salinity is left out: DynQual has no seawater and its values are wrong in estuaries.
#
# Kept the same as step 1: the 0.1 degree thinned records (records_used.csv), maxnet with
# MaxEnt 3.4 defaults, 35-fold cross-validation, 10,000 random land cells as background,
# and the same test records they did not have.
# One addition: records in the same 10 km cell are kept once, as MaxEnt does.
#
# Run from the project folder, after step 1:  Rscript scripts/river_model.R
# Needs the external disk. About 30 minutes.
# Output: data/derived/river_model/ and outputs/figures/river_model_*.png

suppressPackageStartupMessages({
  library(terra); library(dplyr); library(readr); library(maxnet)
})

# ---- Settings ----
data_disk <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data"
if (!dir.exists(data_disk)) stop("Plug in the external disk Disk_OR: ", data_disk)
cache      <- file.path(data_disk, "river_prawn_cache")
worldclim  <- file.path(data_disk, "worldclim", "current_1970_2000")
step1_dir  <- "data/derived/nekrasova2024_replication"
out_dir    <- "data/derived/river_model"
fig_dir    <- "outputs/figures"
n_background <- 10000
n_replicates <- 35
europe     <- ext(-12, 45, 34, 72)
seed       <- 2024
terra_tmp  <- file.path(data_disk, "terra_tmp")
dir.create(terra_tmp, showWarnings = FALSE)
terraOptions(tempdir = terra_tmp, progress = 0)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
set.seed(seed)

# ---- Water variables ----
var_file <- file.path(cache, "river_model_variables_2000_2019.tif")
if (!file.exists(var_file)) {
  temp <- rast(file.path(cache, "dynqual_temperature_monthly_2000_2019.tif"))
  flow <- rast(file.path(cache, "dynqual_flow_monthly_2000_2019.tif"))
  # land: at least half of the four WorldClim 2.5' cells in each 5' cell
  land <- aggregate(!is.na(rast(file.path(worldclim, "wc2.1_2.5m_elev.tif"))), 2, fun = "mean") >= 0.5
  sea  <- classify(land, cbind(c(0, 1), c(1, NA)))      # sea 1, land NA
  sea_km <- distance(sea) / 1000                          # distance from each land cell to the sea
  vars <- c(mean(temp), max(temp), min(temp),
            log10(mean(flow) + 0.001), log10((max(flow) + 0.001) / (min(flow) + 0.001)),
            mask(sea_km, land, maskvalues = 0))
  names(vars) <- c("water_temp_mean", "water_temp_warmest", "water_temp_coldest",
                   "log_flow", "flow_range", "sea_km")
  writeRaster(vars, var_file, overwrite = TRUE, gdal = "COMPRESS=DEFLATE")
}
env <- rast(var_file)
var_names <- names(env)

# ---- Records: the same thinned points as step 1 ----
step1 <- read_csv(file.path(step1_dir, "records_used.csv"), show_col_types = FALSE)
presence <- step1 |> select(longitude, latitude, country, origin)
presence$cell <- cellFromXY(env, as.matrix(presence[, c("longitude", "latitude")]))
presence <- bind_cols(presence, terra::extract(env, presence$cell))
no_water_data <- sum(!complete.cases(presence[, var_names]))
presence <- presence |> filter(complete.cases(across(all_of(var_names)))) |> distinct(cell, .keep_all = TRUE)
presence <- as.data.frame(presence)
write_csv(presence, file.path(out_dir, "records_used.csv"))
cat(nrow(step1), "records from step 1;", no_water_data, "without DynQual values;",
    nrow(presence), "used after one per cell\n")

background <- as.data.frame(spatSample(env, n_background, method = "random", na.rm = TRUE)[, var_names])

# ---- 35-fold cross-validation (same code as step 1) ----
auc <- function(p, a) {
  r <- rank(c(p, a)); (sum(r[seq_along(p)]) - length(p) * (length(p) + 1) / 2) / (length(p) * length(a))
}
fold <- sample(rep(seq_len(n_replicates), length.out = nrow(presence)))
models <- vector("list", n_replicates)
evaluation <- tibble()
for (k in seq_len(n_replicates)) {
  train <- presence[fold != k, var_names]; test <- presence[fold == k, var_names]
  # glmnet sometimes fails to converge for one fold; such a run is skipped and recorded
  m <- tryCatch(maxnet(c(rep(1, nrow(train)), rep(0, nrow(background))), rbind(train, background)),
                error = function(e) NULL)
  if (is.null(m)) {
    evaluation <- bind_rows(evaluation, tibble(replicate = k, n_train = nrow(train), n_test = nrow(test),
                                               converged = FALSE))
    next
  }
  models[[k]] <- m
  p_train <- predict(m, train, type = "cloglog")[, 1]
  p_test  <- predict(m, test, type = "cloglog")[, 1]
  p_bg    <- predict(m, background, type = "cloglog")[, 1]
  cand <- sort(unique(c(p_train, p_bg)))
  tss_train <- sapply(cand, \(t) mean(p_train >= t) + mean(p_bg < t) - 1)
  thr <- cand[which.max(tss_train)]
  evaluation <- bind_rows(evaluation, tibble(
    replicate = k, n_train = nrow(train), n_test = nrow(test), converged = TRUE,
    auc_train = auc(p_train, p_bg), auc_test = auc(p_test, p_bg),
    threshold = thr, tss_train = max(tss_train),
    tss_test = mean(p_test >= thr) + mean(p_bg < thr) - 1))
}
models <- Filter(Negate(is.null), models)
cat(sum(!evaluation$converged), "of", n_replicates, "runs did not converge and were skipped\n")
write_csv(evaluation, file.path(out_dir, "evaluation.csv"))
saveRDS(models, file.path(out_dir, "maxnet_models.rds"))
summary_eval <- evaluation |> summarise(across(c(auc_train, auc_test, tss_train, tss_test, threshold),
                                               list(mean = \(x) mean(x, na.rm = TRUE), sd = \(x) sd(x, na.rm = TRUE))))
write_csv(summary_eval, file.path(out_dir, "evaluation_summary.csv"))
print(as.data.frame(summary_eval), digits = 3)
threshold <- mean(evaluation$threshold, na.rm = TRUE)

mean_prediction <- function(m, d) rowMeans(sapply(m, \(x) predict(x, d, type = "cloglog")[, 1]))

# ---- Which variables matter: drop in AUC when one variable is shuffled ----
importance <- function(models, pres, bg, vars) {
  base <- auc(mean_prediction(models, pres[, vars]), mean_prediction(models, bg[, vars]))
  sapply(vars, \(v) {
    p <- pres[, vars]; b <- bg[, vars]
    both <- sample(c(p[[v]], b[[v]])); p[[v]] <- both[seq_len(nrow(p))]; b[[v]] <- both[-seq_len(nrow(p))]
    base - auc(mean_prediction(models, p), mean_prediction(models, b))
  })
}

# ---- Maps ----
predict_map <- function(e, file) {
  r <- predict(e, models, fun = mean_prediction, na.rm = TRUE)
  names(r) <- "suitability"
  writeRaster(r, file.path(out_dir, file), overwrite = TRUE, gdal = "COMPRESS=DEFLATE")
}
eu_map    <- predict_map(crop(env, europe), "europe_2000_2019_5min.tif")
world_map <- predict_map(env, "world_2000_2019_5min.tif")

# ---- Same test records as step 1, both models side by side ----
test <- read_csv(file.path(step1_dir, "test_sites_not_in_their_data.csv"), show_col_types = FALSE)
test_env <- terra::extract(env, as.matrix(test[, c("longitude", "latitude")]))
test$river_model <- NA_real_
ok <- complete.cases(test_env)
test$river_model[ok] <- mean_prediction(models, as.data.frame(test_env[ok, ]))
test <- test |> rename(worldclim_model = suitability_current) |>
  select(origin, site, country, latitude, longitude, worldclim_model, river_model)

# WorldClim model from step 1: background predictions and importance, for a fair comparison
wc_models <- readRDS(file.path(step1_dir, "maxnet_models.rds"))
wc_threshold <- mean(read_csv(file.path(step1_dir, "evaluation.csv"), show_col_types = FALSE)$threshold)
bio <- c(1, 3, 4, 10, 11, 12, 15, 17)
wc_names <- c(paste0("bio", bio), "tmin1", "prec4", "prec6", "elev")
wc <- c(rast(file.path(worldclim, sprintf("wc2.1_2.5m_bio_%d.tif", bio))),
        rast(file.path(worldclim, "wc2.1_2.5m_tmin_01.tif")),
        rast(file.path(worldclim, c("wc2.1_2.5m_prec_04.tif", "wc2.1_2.5m_prec_06.tif"))),
        rast(file.path(worldclim, "wc2.1_2.5m_elev.tif")))
names(wc) <- wc_names
wc_background <- as.data.frame(spatSample(wc, n_background, method = "random", na.rm = TRUE)[, wc_names])
wc_bg_pred <- mean_prediction(wc_models, wc_background)
river_bg_pred <- mean_prediction(models, background)

test <- test |> mutate(worldclim_above = worldclim_model >= wc_threshold,
                       river_above = river_model >= threshold)
write_csv(test, file.path(out_dir, "test_sites_both_models.csv"))
both <- test |> filter(!is.na(worldclim_model), !is.na(river_model))
comparison <- tibble(
  model = c("WorldClim (step 1)", "Water (step 2)"),
  n_variables = c(length(wc_names), length(var_names)),
  auc_random_folds = c(mean(read_csv(file.path(step1_dir, "evaluation.csv"), show_col_types = FALSE)$auc_test),
                       mean(evaluation$auc_test, na.rm = TRUE)),
  test_sites = nrow(both),
  auc_new_sites_vs_background = c(auc(both$worldclim_model, wc_bg_pred), auc(both$river_model, river_bg_pred)),
  share_new_sites_above_threshold = c(mean(both$worldclim_above), mean(both$river_above)),
  share_background_above_threshold = c(mean(wc_bg_pred >= wc_threshold), mean(river_bg_pred >= threshold)),
  median_new_sites = c(median(both$worldclim_model), median(both$river_model)))
write_csv(comparison, file.path(out_dir, "comparison_with_worldclim.csv"))
cat("\nTest records they did not have:", nrow(test), "; with values in both models:", nrow(both), "\n")
print(as.data.frame(comparison), digits = 3)
cat("\nBy region (median suitability, number above each model's threshold):\n")
print(as.data.frame(both |>
  mutate(region = case_when(country == "US" ~ "USA", country %in% c("DE", "HU", "RS", "RO", "BG") ~ "Danube",
                            TRUE ~ "other")) |>
  group_by(region) |>
  summarise(n = n(), worldclim_median = median(worldclim_model), worldclim_above = sum(worldclim_above),
            river_median = median(river_model), river_above = sum(river_above))), digits = 2)
named <- c("Racklau harbour, Passau", "Kövecses pond, Lipót", "Boljetin River, Lepenski Vir")
print(as.data.frame(test |> filter(site %in% named) |> select(site, worldclim_model, river_model)), digits = 2)

set.seed(seed)
imp <- bind_rows(
  tibble(model = "Water (step 2)", variable = var_names,
         auc_drop = importance(models, presence, background, var_names)),
  tibble(model = "WorldClim (step 1)", variable = wc_names,
         auc_drop = importance(wc_models, as.data.frame(step1), wc_background, wc_names))) |>
  arrange(model, desc(auc_drop))
write_csv(imp, file.path(out_dir, "variable_importance.csv"))
cat("\nDrop in AUC when a variable is shuffled:\n"); print(as.data.frame(imp), digits = 2)

# ---- Figures ----
pal <- hcl.colors(100, "Reds 3", rev = TRUE)
panel <- function(r, title, e, pts_used = NULL, pts_new = NULL) {
  plot(crop(!is.na(env[["sea_km"]]), e), col = c("white", "grey92"), legend = FALSE, axes = FALSE,
       mar = c(1, 1, 2, 4))
  plot(r, col = pal, range = c(0, 1), add = TRUE, plg = list(title = "Suitability", cex = 0.8))
  if (!is.null(pts_used)) points(pts_used$longitude, pts_used$latitude, pch = 16, cex = 0.5, col = "grey20")
  if (!is.null(pts_new)) points(pts_new$longitude, pts_new$latitude, pch = 21, cex = 0.9, bg = "#3B82F6", col = "white")
  title(title, cex.main = 1)
}
in_e <- \(d, e) d[d$longitude > xmin(e) & d$longitude < xmax(e) & d$latitude > ymin(e) & d$latitude < ymax(e), ]
wc_eu <- rast(file.path(step1_dir, "europe_current_2.5min.tif"))
png(file.path(fig_dir, "river_model_vs_worldclim_europe.png"), width = 2400, height = 1150, res = 200)
par(mfrow = c(1, 2))
panel(wc_eu, "Air climate (WorldClim, step 1)", europe, in_e(step1, europe), in_e(test, europe))
panel(eu_map, "Water (DynQual 2000-2019, step 2)", europe, in_e(presence, europe), in_e(test, europe))
mtext("Dark dots: records used for the model. Blue: records they did not have.",
      side = 1, outer = TRUE, line = -1.2, cex = 0.8)
dev.off()
png(file.path(fig_dir, "river_model_world.png"), width = 2400, height = 1150, res = 200)
panel(world_map, "Water model (DynQual 2000-2019)", ext(world_map), presence, test)
dev.off()
tmpFiles(current = TRUE, remove = TRUE)
cat("Done\n")
