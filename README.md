# Oriental river prawn: spread and suitability of *Macrobrachium nipponense*

Analysis for a postdoc project on the invasive oriental river prawn, *Macrobrachium nipponense*
(De Haan, 1849): where it has been recorded, which rivers could suit it now and in the future,
and how it may spread through Europe.

Manuscript: not yet written (`index.qmd`).

This project follows the [Open Research Workflow](https://olivierraven.github.io/Open_Research_Workflow/):
`analysis.qmd` is the analytical record, `index.qmd` the manuscript, version control with Git.

## How to reproduce

1. Open the project folder in Positron or RStudio.
2. Install the R packages listed in `renv.lock` with `renv::restore()`.
3. Make the large external data available (see *Data*). The analysis expects them under
   `/Volumes/Disk_OR/Freshwater_Invasion_Risk_data/` and stop with a message if that folder is
   missing; change the disk paths in the settings at the top of each step to use another location.
4. Render `analysis.qmd`. It builds the map of records and then runs each analysis step only
   when needed: when its results are missing, or its code, settings or input files changed
   since the last run (stamps in `data/derived/.stamps/`). A full run from scratch takes
   several hours; a render with nothing changed takes a few minutes. Set
   `rerun_all_steps <- TRUE` in `analysis.qmd` to force a complete run.
5. Render `index.qmd` (once written).

## Folder structure

```
.
├── _quarto.yml            # project settings, bibliography
├── analysis.qmd           # all code: map of records + one section per analysis step
├── index.qmd              # manuscript (not yet written)
├── data/
│   ├── raw/               # data as received or typed over from papers; read only
│   └── derived/           # results written by analysis.qmd, one folder per step
├── outputs/
│   ├── figures/           # figures (regenerated, not tracked)
│   └── tables/            # tables for the manuscript (regenerated, not tracked)
├── references/
│   └── references.bib     # bibliography (paper PDFs are kept locally and not shared)
├── CLAUDE.md              # project logbook: what was done, decisions, open points
├── LICENCE
└── README.md
```

### Analysis steps (sections of `analysis.qmd`)

| Step (stamp name) | What it does |
|---|---|
| `river_conditions` | DynQual river temperature, flow and salinity, and Bio-ORACLE sea salinity at the record sites |
| `nekrasova2024_replication` | Step 1: recreates the WorldClim MaxEnt model of Nekrasova et al. (2024) |
| `river_model` | Step 2: the same model with six DynQual water variables |
| `model_comparison` | Step 3: climate, water, combined and corrected-water models tested on the same records |
| `water_temperature_check` | DynQual water temperature against measurements (GRQA) |
| `water_temperature_correction` | Statistical correction of DynQual temperature (sensitivity test) |
| `taiwan_temperature_check` | DynQual water temperature against Taiwan's river monitoring |
| `future_projection` | Step 4: future suitability, 5 climate models × 3 scenarios × 4 periods |
| `spread_natural` | Step 5a: speed of the Danube invasion front and arrival times by natural spread along rivers and canals |

### Raw data (`data/raw/`)

| File | Source |
|---|---|
| `gbif_records.csv` | GBIF occurrences of *M. nipponense*, downloaded through the API by `analysis.qmd` (a citable GBIF download DOI is still to be requested) |
| `literature_records.csv` | Sites typed over from papers; each row names its source (see `references.bib`). Corrections are explained in the `note` column |
| `canals.csv` | Canals that link river basins (length, end points, year opened, source), added to the HydroRIVERS network in step 5a |
| `nekrasova2024_inputs/` | GBIF download used by Nekrasova et al. 2024 (https://doi.org/10.15468/dl.a2af8h) and USGS NAS records |
| `taiwan_wqx_p_01_water_temperature.csv`, `WQX_P_01_Resource.zip` | Taiwan Ministry of Environment, river water quality monitoring (dataset WQX_P_01), Open Government Data License Taiwan |

## Data from other sources (not in this repository)

Large data sets are kept on an external disk and are not tracked. Download them from:

- DynQual global river water quality (Jones et al. 2023, https://doi.org/10.5194/gmd-16-4481-2023):
  historical 1980–2019 https://doi.org/10.5281/zenodo.7139222; future scenarios https://doi.org/10.5281/zenodo.7811612
- WorldClim 2.1, 2.5 arc-minutes, current and CMIP6 future (https://www.worldclim.org)
- GRQA, Global River Water Quality Archive v1.4 (Virro et al. 2021, https://doi.org/10.5194/essd-13-5483-2021;
  data https://doi.org/10.5281/zenodo.15335450)
- Bio-ORACLE v3.0 sea salinity (Assis et al. 2024, https://doi.org/10.1111/geb.13813)
- HydroBASINS and HydroRIVERS (https://www.hydrosheds.org) and Natural Earth river names

The Taiwan monitoring data are downloaded with a personal MOENV API key, read from the
environment variable `MOENV_API_KEY` (in `~/.Renviron`, never in the project).

## Software

R 4.6.1 and Quarto 1.9.38. Package versions are recorded in `renv.lock`.

## Licence

Code: MIT. Data produced here and text: CC BY 4.0. Data from other sources keep their own
licences. See `LICENCE`.
