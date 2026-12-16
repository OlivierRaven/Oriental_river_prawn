# Recreate the WorldClim MaxEnt model of Nekrasova et al. 2024 (Water 16: 2760,
# doi 10.3390/w16192760) as a baseline for our own river model.
#
# What the paper states, and is copied here:
#   - records: their GBIF download (reference 45, doi 10.15468/dl.a2af8h, 5 May 2024),
#     their ten field sites (Table 2), the USGS Nonindigenous Aquatic Species database,
#     and published papers
#   - thinning: points 0.1 units or less apart removed (ntbox); 532 points remained
#   - 12 WorldClim variables at 2.5 arc-minutes (Table 1): bio1, 3, 4, 10, 11, 12, 15, 17,
#     minimum temperature of January, precipitation of April and June, elevation
#   - current 1970-2000 and 2041-2060 (MIROC6, SSP1-2.6)
#   - MaxEnt, 35 replicates, the whole distribution (native and introduced)
#
# What the paper does not state, and is chosen here:
#   - MaxEnt settings: maxnet with its defaults, which are those of MaxEnt 3.4
#     (features by number of records, regularisation 1, cloglog output)
#   - 35 replicates as 35-fold cross-validation, the MaxEnt default replicate type
#   - background: 10,000 random land cells worldwide, the MaxEnt default
#   - their 22 papers are not listed; our literature sites from papers up to 2024 stand in
#   - record cleaning: absences, 0,0 and country-centre points removed
#   - thinning: greedy, 0.1 degree, in random order
#
# Run from the project folder:  Rscript scripts/nekrasova2024_replication.R [thinning in degrees]
# The default thinning is 0.1 degree as stated in the paper. That leaves about 270 points, not
# their 532; 0.01 degree gives about 490, so run with 0.01 as well to see if it matters.
# Needs the external disk with WorldClim (see worldclim_dir). About 1 hour.
#
# Output:
#   data/derived/nekrasova2024_replication/   records, evaluation, test sites, maps (GeoTIFF)
#   outputs/figures/nekrasova2024_replication_*.png

suppressPackageStartupMessages({
  library(terra); library(dplyr); library(readr); library(maxnet)
})
terraOptions(progress = 0)

# ---- Settings ----
worldclim_dir <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data/worldclim"
args          <- commandArgs(trailingOnly = TRUE)
thin_degrees  <- if (length(args)) as.numeric(args[1]) else 0.1
run_name      <- if (thin_degrees == 0.1) "nekrasova2024_replication" else paste0("nekrasova2024_replication_thin", thin_degrees)
out_dir       <- file.path("data/derived", run_name)
fig_dir       <- "outputs/figures"
new_site_deg  <- 0.1                       # test records must be this far from all records they used
if (!dir.exists(worldclim_dir)) stop("Plug in the external disk Disk_OR: ", worldclim_dir)
terra_tmp     <- file.path(dirname(worldclim_dir), "terra_tmp")   # temporary rasters on the disk too
dir.create(terra_tmp, showWarnings = FALSE)
terraOptions(tempdir = terra_tmp)
n_background  <- 10000
n_replicates  <- 35
europe        <- ext(-12, 45, 34, 72)      # wider than their Fig. 4 (about -8 to 41, 35 to 69)
world_factor  <- 4                         # world map at 10 arc-minutes
seed          <- 2024
inputs        <- "data/raw/nekrasova2024_inputs"

native_countries <- c("CN", "HK", "MO", "TW", "JP", "KR", "KP", "VN", "MM")
uncertain_countries <- c("IN", "TH")
country_centre_records <- c("2249500416", "2249369904", "2249502018", "2249369799", "2249371225")
papers_after_their_study <- c("Blaha2025", "Bushuiev2025", "DeCarvalhoSouza2025",
                              "Kutsarov2025", "Lepekha2025", "Zoric2026")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
set.seed(seed)

# ---- Climate layers ----
cur <- file.path(worldclim_dir, "current_1970_2000")
fut <- file.path(worldclim_dir, "future_MIROC6_ssp126_2041_2060")
bio <- c(1, 3, 4, 10, 11, 12, 15, 17)
var_names <- c(paste0("bio", bio), "tmin1", "prec4", "prec6", "elev")

current <- c(rast(file.path(cur, sprintf("wc2.1_2.5m_bio_%d.tif", bio))),
             rast(file.path(cur, "wc2.1_2.5m_tmin_01.tif")),
             rast(file.path(cur, c("wc2.1_2.5m_prec_04.tif", "wc2.1_2.5m_prec_06.tif"))),
             rast(file.path(cur, "wc2.1_2.5m_elev.tif")))
names(current) <- var_names
future <- c(rast(file.path(fut, "wc2.1_2.5m_bioc_MIROC6_ssp126_2041-2060.tif"))[[bio]],
            rast(file.path(fut, "wc2.1_2.5m_tmin_MIROC6_ssp126_2041-2060.tif"))[[1]],
            rast(file.path(fut, "wc2.1_2.5m_prec_MIROC6_ssp126_2041-2060.tif"))[[c(4, 6)]],
            current[["elev"]])             # elevation does not change
names(future) <- var_names

# ---- Records they used ----
their_gbif <- read_tsv(unz(file.path(inputs, "gbif_0016313-240425142415019.zip"), "occurrence.txt"),
                       col_types = cols(.default = "c"), quote = "") |>
  transmute(key = gbifID, latitude = as.numeric(decimalLatitude), longitude = as.numeric(decimalLongitude),
            country = countryCode, occurrenceStatus, origin = "their GBIF download") |>
  filter(!is.na(latitude), occurrenceStatus != "ABSENT", !(latitude == 0 & longitude == 0),
         country != "ZZ", !key %in% country_centre_records)

usgs <- jsonlite::fromJSON(file.path(inputs, "usgs_nas_macrobrachium_nipponense.json"))$results |>
  transmute(latitude = decimalLatitude, longitude = decimalLongitude, country = "US",
            origin = "USGS NAS") |>
  filter(!is.na(latitude))

literature <- read_csv("data/raw/literature_records.csv", show_col_types = FALSE) |>
  filter(precision != "coarse") |>
  transmute(latitude, longitude, country, source,
            origin = if_else(source == "Nekrasova2024", "their Table 2", "papers up to 2024"))

their_records <- bind_rows(their_gbif, usgs, filter(literature, !source %in% papers_after_their_study)) |>
  select(latitude, longitude, country, origin) |>
  distinct(latitude, longitude, .keep_all = TRUE)

# Greedy thinning: keep a point only if no kept point lies within thin_degrees.
thin <- function(d, dist) {
  d <- d[sample(nrow(d)), ]
  keep <- logical(nrow(d))
  for (i in seq_len(nrow(d))) {
    k <- which(keep)
    keep[i] <- length(k) == 0 ||
      min(sqrt((d$longitude[k] - d$longitude[i])^2 + (d$latitude[k] - d$latitude[i])^2)) > dist
  }
  d[keep, ]
}
presence <- thin(their_records, thin_degrees)
presence <- bind_cols(presence, terra::extract(current, as.matrix(presence[, c("longitude", "latitude")])))
dropped_no_climate <- sum(!complete.cases(presence[, var_names]))
presence <- as.data.frame(presence[complete.cases(presence[, var_names]), ])   # maxnet needs a data.frame
write_csv(presence, file.path(out_dir, "records_used.csv"))
cat(nrow(their_records), "records,", nrow(presence), "after thinning (paper: 532);",
    dropped_no_climate, "dropped without climate values (at sea)\n")
print(table(presence$origin))

# ---- Background ----
bg <- spatSample(current, n_background, method = "random", na.rm = TRUE, xy = TRUE)
background <- as.data.frame(bg[, var_names])

# ---- 35-fold cross-validation ----
auc <- function(p, a) {                     # Mann-Whitney AUC
  r <- rank(c(p, a)); (sum(r[seq_along(p)]) - length(p) * (length(p) + 1) / 2) / (length(p) * length(a))
}
fold <- sample(rep(seq_len(n_replicates), length.out = nrow(presence)))
models <- vector("list", n_replicates)
evaluation <- tibble()
for (k in seq_len(n_replicates)) {
  train <- presence[fold != k, var_names]; test <- presence[fold == k, var_names]
  # presences are also added to the background, as MaxEnt does by default
  m <- maxnet(c(rep(1, nrow(train)), rep(0, nrow(background))), rbind(train, background))
  models[[k]] <- m
  p_train <- predict(m, train, type = "cloglog")[, 1]
  p_test  <- predict(m, test, type = "cloglog")[, 1]
  p_bg    <- predict(m, background, type = "cloglog")[, 1]
  # threshold that maximises sensitivity + specificity on the training data
  cand <- sort(unique(c(p_train, p_bg)))
  tss_train <- sapply(cand, \(t) mean(p_train >= t) + mean(p_bg < t) - 1)
  thr <- cand[which.max(tss_train)]
  evaluation <- bind_rows(evaluation, tibble(
    replicate = k, n_train = nrow(train), n_test = nrow(test),
    auc_train = auc(p_train, p_bg), auc_test = auc(p_test, p_bg),
    threshold = thr, tss_train = max(tss_train),
    tss_test = mean(p_test >= thr) + mean(p_bg < thr) - 1))
}
write_csv(evaluation, file.path(out_dir, "evaluation.csv"))
saveRDS(models, file.path(out_dir, "maxnet_models.rds"))
summary_eval <- evaluation |> summarise(across(c(auc_train, auc_test, tss_train, tss_test, threshold),
                                               list(mean = mean, sd = sd)))
write_csv(summary_eval, file.path(out_dir, "evaluation_summary.csv"))
print(as.data.frame(summary_eval), digits = 3)

# ---- Maps: average of the 35 replicates ----
mean_prediction <- function(m, d) {
  rowMeans(sapply(m, \(x) predict(x, d, type = "cloglog")[, 1]))
}
predict_map <- function(env, file) {
  r <- predict(env, models, fun = mean_prediction, na.rm = TRUE)
  names(r) <- "suitability"
  writeRaster(r, file.path(out_dir, file), overwrite = TRUE, gdal = "COMPRESS=DEFLATE")
}
eu_current <- predict_map(crop(current, europe), "europe_current_2.5min.tif")
eu_future  <- predict_map(crop(future, europe), "europe_2041_2060_2.5min.tif")
world_current <- predict_map(aggregate(current, world_factor, na.rm = TRUE), "world_current_10min.tif")
world_future  <- predict_map(aggregate(future, world_factor, na.rm = TRUE), "world_2041_2060_10min.tif")

# ---- Records they did not have ----
# GBIF records added since their download, and sites from papers after 2024, outside the
# native range and more than new_site_deg from every record they used.
our_gbif <- read_csv("data/raw/gbif_records.csv", col_types = cols(.default = "c")) |>
  filter(!key %in% read_tsv(unz(file.path(inputs, "gbif_0016313-240425142415019.zip"), "occurrence.txt"),
                            col_types = cols(.default = "c"), quote = "")$gbifID) |>
  transmute(site = coalesce(locality, stateProvince), latitude = as.numeric(decimalLatitude),
            longitude = as.numeric(decimalLongitude), country = countryCode, year = as.integer(year),
            uncertainty = as.numeric(coordinateUncertaintyInMeters), occurrenceStatus, key,
            origin = "GBIF, newer than their download") |>
  filter(!occurrenceStatus %in% c("ABSENT", "NOT_DETECTED"), !is.na(latitude),
         !(latitude == 0 & longitude == 0), !key %in% country_centre_records,
         is.na(uncertainty) | uncertainty <= 10000)
new_papers <- read_csv("data/raw/literature_records.csv", show_col_types = FALSE) |>
  filter(precision != "coarse", source %in% papers_after_their_study) |>
  transmute(site, latitude, longitude, country, year, origin = source)
nearest_used <- function(lat, lon) {
  sapply(seq_along(lat), \(i) min(sqrt((their_records$longitude - lon[i])^2 + (their_records$latitude - lat[i])^2)))
}
test_sites <- bind_rows(new_papers, select(our_gbif, site, latitude, longitude, country, year, origin)) |>
  filter(!country %in% c(native_countries, uncertain_countries)) |>
  mutate(distance_to_used_deg = nearest_used(latitude, longitude)) |>
  filter(distance_to_used_deg > new_site_deg) |>
  distinct(latitude, longitude, .keep_all = TRUE)
vals <- function(r, d) terra::extract(r, as.matrix(d[, c("longitude", "latitude")]))[, 1]
test_sites <- test_sites |>
  mutate(suitability_current = vals(eu_current, test_sites),
         suitability_2041_2060 = vals(eu_future, test_sites),
         # outside the Europe window, or on a coastal cell without climate: use the world map
         suitability_current = coalesce(suitability_current, vals(world_current, test_sites)),
         suitability_2041_2060 = coalesce(suitability_2041_2060, vals(world_future, test_sites)),
         above_threshold = suitability_current >= mean(evaluation$threshold),
         above_0.5 = suitability_current >= 0.5)
write_csv(test_sites, file.path(out_dir, "test_sites_not_in_their_data.csv"))
cat("\nRecords they did not have (introduced range, >", new_site_deg, "deg from their records):",
    nrow(test_sites), "\n")
cat("Mean training threshold:", round(mean(evaluation$threshold), 3), "\n")
print(test_sites |> select(origin, site, country, suitability_current, suitability_2041_2060) |>
        arrange(suitability_current) |> as.data.frame(), digits = 2)
cat("Share above the threshold:", round(mean(test_sites$above_threshold, na.rm = TRUE), 2),
    " above 0.5:", round(mean(test_sites$above_0.5, na.rm = TRUE), 2), "\n")
# Background reference: share of random land cells above the same threshold
cat("Share of background cells above the threshold:",
    round(mean(mean_prediction(models, background) >= mean(evaluation$threshold)), 2), "\n")

# ---- Figures ----
pal <- hcl.colors(100, "Reds 3", rev = TRUE)
land <- !is.na(current[["elev"]])
map_panel <- function(r, title, pts_used, pts_new, e) {
  plot(crop(land, e), col = c("white", "grey92"), legend = FALSE, axes = FALSE, mar = c(1, 1, 2, 4))
  plot(r, col = pal, range = c(0, 1), add = TRUE, legend = TRUE,
       plg = list(title = "Suitability", cex = 0.8))
  if (!is.null(pts_used)) points(pts_used$longitude, pts_used$latitude, pch = 16, cex = 0.5, col = "grey20")
  if (!is.null(pts_new)) points(pts_new$longitude, pts_new$latitude, pch = 21, cex = 0.9, bg = "#3B82F6", col = "white")
  title(title, cex.main = 1)
}
in_eu <- \(d) d[d$longitude > xmin(europe) & d$longitude < xmax(europe) & d$latitude > ymin(europe) & d$latitude < ymax(europe), ]
png(file.path(fig_dir, paste0(run_name, "_europe.png")), width = 2400, height = 1150, res = 200)
par(mfrow = c(1, 2))
map_panel(eu_current, "Current (1970-2000)", in_eu(presence), in_eu(test_sites), europe)
map_panel(eu_future, "2041-2060, MIROC6 SSP1-2.6", in_eu(presence), in_eu(test_sites), europe)
mtext("Dark dots: records used for the model. Blue: records they did not have.",
      side = 1, outer = TRUE, line = -1.2, cex = 0.8)
dev.off()
png(file.path(fig_dir, paste0(run_name, "_world.png")), width = 2400, height = 2200, res = 200)
par(mfrow = c(2, 1))
map_panel(world_current, "Current (1970-2000), 10 arc-minutes", presence, test_sites, ext(world_current))
map_panel(world_future, "2041-2060, MIROC6 SSP1-2.6", presence, test_sites, ext(world_future))
dev.off()
tmpFiles(current = TRUE, remove = TRUE)
cat("Done\n")
