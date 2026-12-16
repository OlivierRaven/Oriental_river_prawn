# DynQual water temperature against measurements in Taiwan (native range).
#
# Measurements: MOENV river water quality monitoring (dataset WQX_P_01), monthly samples at
# about 300 stations. The open-data API only holds data from January 2017. Older data are on
# MOENV's water quality monitoring site and are not used here.
#
# Comparison:
#   A. same years: measured 2017-2019 against DynQual's historical run for 2017-2019
#   B. measured 2017 onwards (all years) against DynQual 2000-2019, the period the water
#      model was fitted on. Recent warming makes the measured values somewhat higher here.
# For each station and calendar month the mean of the samples; a month counts if it has
# samples from at least 2 years. Only stations with all 12 months. Measurements are single
# daytime samples, so they are probably a little warmer than a monthly mean.
#
# The API key is read from the environment variable MOENV_API_KEY (in ~/.Renviron) and is
# never written to files or printed.
#
# Run from the project folder: Rscript scripts/taiwan_temperature_check.R
# Needs the external disk and, the first time, internet. About 5 minutes.
# Output: data/raw/taiwan_wqx_p_01_water_temperature.csv (download),
#         data/derived/taiwan_temperature_check/, outputs/figures/taiwan_temperature_check.png

suppressPackageStartupMessages({
  library(terra); library(dplyr); library(readr); library(tidyr); library(jsonlite)
})

data_disk <- "/Volumes/Disk_OR/Freshwater_Invasion_Risk_data"
if (!dir.exists(data_disk)) stop("Plug in the external disk Disk_OR: ", data_disk)
cache    <- file.path(data_disk, "river_prawn_cache")
raw_file <- "data/raw/taiwan_wqx_p_01_water_temperature.csv"
out_dir  <- "data/derived/taiwan_temperature_check"
fig_dir  <- "outputs/figures"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- Download water temperature (item WT) ----
if (!file.exists(raw_file)) {
  key <- Sys.getenv("MOENV_API_KEY")
  if (!grepl("^[0-9a-f-]{36}$", key)) stop("Put MOENV_API_KEY=<your key> in ~/.Renviron")
  hide <- \(x) gsub("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", "<key>", x)
  get_page <- function(offset) {
    u <- sprintf("https://data.moenv.gov.tw/api/v2/wqx_p_01?api_key=%s&format=JSON&limit=1000&offset=%d&filters=itemengabbreviation,EQ,WT&sort=sampledate%%20asc",
                 key, offset)
    for (attempt in 1:3) {
      x <- tryCatch(fromJSON(paste(readLines(url(u), warn = FALSE, encoding = "UTF-8"), collapse = "")),
                    error = \(e) { message("retry: ", hide(conditionMessage(e))); NULL })
      if (!is.null(x)) return(x)
      Sys.sleep(5)
    }
    stop("download failed at offset ", offset)
  }
  pages <- list(); offset <- 0
  repeat {
    p <- get_page(offset)
    if (length(p) == 0 || NROW(p) == 0) break
    pages[[length(pages) + 1]] <- as_tibble(p)
    if (NROW(p) < 1000) break
    offset <- offset + 1000
    Sys.sleep(0.5)
  }
  wt <- bind_rows(pages) |>
    select(siteid, sitename, county, basin, river, twd97lon, twd97lat, sampledate, itemvalue, itemunit, note)
  write_csv(wt, raw_file)
  cat("Downloaded", nrow(wt), "water temperature rows in", length(pages), "calls\n")
}

wt <- read_csv(raw_file, col_types = cols(.default = "c")) |>
  mutate(lon = as.numeric(twd97lon), lat = as.numeric(twd97lat), value = suppressWarnings(as.numeric(itemvalue)),
         date = coalesce(as.Date(substr(sampledate, 1, 10), "%Y-%m-%d"), as.Date(substr(sampledate, 1, 8), "%Y%m%d")),
         year = as.integer(format(date, "%Y")),
         month = as.integer(format(date, "%m"))) |>
  filter(!is.na(value), value > 0, value < 40, !is.na(lon), !is.na(lat), !is.na(date)) |>
  distinct(siteid, date, value, .keep_all = TRUE)   # 2020 has many rows listed twice
cat(nrow(wt), "usable samples,", n_distinct(wt$siteid), "stations,", format(min(wt$date)), "to", format(max(wt$date)), "\n")

# station coordinates: the most recent ones (a few stations moved slightly)
stations <- wt |> arrange(desc(date)) |> distinct(siteid, .keep_all = TRUE) |> select(siteid, sitename, river, lon, lat)

climatology <- function(d) {
  d |> group_by(siteid, month, year) |> summarise(value = mean(value), .groups = "drop") |>
    group_by(siteid, month) |> summarise(measured = mean(value), years = n(), .groups = "drop") |>
    filter(years >= 2) |> group_by(siteid) |> filter(n() == 12) |> ungroup()
}
obs_same <- climatology(wt |> filter(year %in% 2017:2019)) |> mutate(comparison = "A. same years 2017-2019")
obs_all  <- climatology(wt) |> mutate(comparison = "B. measured 2017 on vs DynQual 2000-2019")

# ---- DynQual at the stations ----
pts <- as.matrix(stations[, c("lon", "lat")])
hist_t <- rast(file.path(data_disk, "dynqual", "historical_1980_2019", "waterTemperature_monthlyAvg_1980_2019.nc"))
tm <- format(time(hist_t), "%Y")
dq_1719 <- terra::extract(hist_t[[which(tm %in% 2017:2019)]], pts)
dq_1719 <- sapply(1:12, \(m) rowMeans(dq_1719[, seq(m, 36, by = 12)]))
dq_0019 <- as.matrix(terra::extract(rast(file.path(cache, "dynqual_temperature_monthly_2000_2019.tif")), pts))
flow <- rowMeans(as.matrix(terra::extract(rast(file.path(cache, "dynqual_flow_monthly_2000_2019.tif")), pts)))
corrected <- terra::extract(rast(file.path(cache, "river_model_variables_corrected_2000_2019.tif"))[[1:3]], pts)
to_long <- \(m, name) as_tibble(m, .name_repair = \(x) as.character(1:12)) |> mutate(siteid = stations$siteid) |>
  pivot_longer(-siteid, names_to = "month", values_to = name) |> mutate(month = as.integer(month))
model <- full_join(to_long(dq_1719, "dynqual_2017_2019"), to_long(dq_0019, "dynqual_2000_2019"), by = c("siteid", "month"))

pairs <- bind_rows(
  obs_same |> left_join(model |> select(siteid, month, dynqual = dynqual_2017_2019), by = c("siteid", "month")),
  obs_all  |> left_join(model |> select(siteid, month, dynqual = dynqual_2000_2019), by = c("siteid", "month"))) |>
  left_join(tibble(siteid = stations$siteid, flow_m3s = flow), by = "siteid") |>
  filter(!is.na(dynqual)) |>
  mutate(flow_class = cut(flow_m3s, c(-Inf, 1, 10, Inf), labels = c("< 1", "1-10", "> 10")))

# per station: yearly mean, warmest and coldest month
per_station <- pairs |> group_by(comparison, siteid, flow_class) |>
  summarise(mean_measured = mean(measured), mean_dynqual = mean(dynqual),
            warmest_measured = max(measured), warmest_dynqual = max(dynqual),
            coldest_measured = min(measured), coldest_dynqual = min(dynqual), .groups = "drop") |>
  left_join(stations, by = "siteid")
write_csv(per_station, file.path(out_dir, "per_station.csv"))

long <- per_station |>
  pivot_longer(c(starts_with("mean_"), starts_with("warmest_"), starts_with("coldest_")),
               names_to = c("variable", "source"), names_sep = "_") |>
  pivot_wider(names_from = source, values_from = value) |> mutate(diff = dynqual - measured)
summarise_diff <- \(d) d |> summarise(stations = n(), bias = mean(diff), median_diff = median(diff),
                                      mean_abs_error = mean(abs(diff)), correlation = cor(dynqual, measured), .groups = "drop")
summary_all  <- long |> group_by(comparison, variable) |> summarise_diff() |> mutate(flow_class = "all")
summary_flow <- long |> group_by(comparison, variable, flow_class = as.character(flow_class)) |> summarise_diff()
summary_tab <- bind_rows(summary_all, summary_flow) |> arrange(comparison, variable, flow_class)
write_csv(summary_tab, file.path(out_dir, "summary.csv"))
cat("\nDynQual minus measured (degrees C):\n"); print(as.data.frame(summary_tab), digits = 2)

# corrected temperatures (scripts/water_temperature_correction.R) against measured 2017 on
corr <- tibble(siteid = stations$siteid, mean = corrected[, 1], warmest = corrected[, 2], coldest = corrected[, 3]) |>
  pivot_longer(-siteid, names_to = "variable", values_to = "corrected") |>
  inner_join(long |> filter(startsWith(comparison, "B")) |> select(siteid, variable, measured, dynqual), by = c("siteid", "variable")) |>
  group_by(variable) |>
  summarise(stations = n(), bias_dynqual = mean(dynqual - measured), bias_corrected = mean(corrected - measured),
            mae_dynqual = mean(abs(dynqual - measured)), mae_corrected = mean(abs(corrected - measured)))
write_csv(corr, file.path(out_dir, "corrected_vs_measured.csv"))
cat("\nCorrected temperatures against measured 2017 on:\n"); print(as.data.frame(corr), digits = 2)

# by calendar month (same years)
by_month <- pairs |> filter(startsWith(comparison, "A")) |> group_by(month) |>
  summarise(measured_median = median(measured), dynqual_median = median(dynqual),
            diff_median = median(dynqual - measured), q25 = quantile(dynqual - measured, 0.25),
            q75 = quantile(dynqual - measured, 0.75), .groups = "drop")
write_csv(by_month, file.path(out_dir, "by_month_2017_2019.csv"))
cat("\nBy month, 2017-2019 (median over stations):\n"); print(as.data.frame(by_month), digits = 2)

# ---- Figure ----
cols <- c("< 1" = "#9AA5B1", "1-10" = "#C46A0A", "> 10" = "#2166AC")
png(file.path(fig_dir, "taiwan_temperature_check.png"), width = 2600, height = 1000, res = 200)
par(mfrow = c(1, 3), mar = c(4.5, 4.5, 2.5, 1), oma = c(1.5, 0, 0, 0), las = 1)
d <- long |> filter(startsWith(comparison, "A"))
for (v in c("coldest", "mean", "warmest")) {
  x <- d[d$variable == v, ]
  lim <- range(c(x$measured, x$dynqual))
  plot(x$measured, x$dynqual, xlim = lim, ylim = lim, pch = 21, bg = adjustcolor(cols[as.character(x$flow_class)], 0.8),
       col = "white", cex = 1.1, xlab = "Measured (C)", ylab = "DynQual (C)", bty = "l",
       main = "")
  title(c(coldest = "Coldest month", mean = "Yearly mean", warmest = "Warmest month")[v], line = 1.3, cex.main = 1)
  abline(0, 1, col = "grey40", lty = 2)
  mtext(sprintf("mean difference %+.1f C", mean(x$dynqual - x$measured)), side = 3, line = 0.1, cex = 0.7, col = "grey30")
  present <- names(cols)[names(cols) %in% as.character(d$flow_class)]
  if (v == "coldest") legend("topleft", legend = paste("DynQual flow", present, "m3/s"), pt.bg = cols[present], pch = 21,
                             col = "white", bty = "n", cex = 0.8)
}
mtext("Taiwan river stations (MOENV), 2017-2019, against DynQual 2017-2019. Dashed: 1 to 1.", side = 1,
      outer = TRUE, line = 0.4, cex = 0.7)
dev.off()
cat("Done\n")
