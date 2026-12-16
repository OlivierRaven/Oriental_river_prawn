# Oriental river prawn postdoc

Postdoc project on the spread and effects of the invasive oriental river prawn, *Macrobrachium nipponense*.

## Instructions for Claude

- Keep the logbook below up to date: after each piece of work, add what was done, which files changed, decisions made and open points. Newest date last; do not rewrite earlier entries.
- Verify references against Crossref or the publication itself. Never fill in citation details from memory.
- Say clearly when something is based on an abstract only.
- Olivier's ScienceEcosystem library is available through the `scienceecosystem` connector. The project folder there is "Oriental River Prawn" (id 19107). Check it, and search its PDFs, before looking for papers elsewhere. The connector can read the library but not add to it.

## Files

The project follows Olivier's Open Research Workflow (https://olivierraven.github.io/Open_Research_Workflow/): all code in `analysis.qmd`, manuscript in `index.qmd`, `data/raw` read only, results in `data/derived`, figures and tables in `outputs/`. Git repository, public on GitHub: https://github.com/OlivierRaven/Oriental_river_prawn (branch `main`). Commit after each piece of work; push only when Olivier asks.

- `README.md`, `LICENCE` (code MIT, data and text CC BY 4.0), `_quarto.yml` (project settings, bibliography), `.gitignore` (keeps out paper PDFs, `.tif`, `.rds`, zips, html and `outputs/`), `renv.lock` (R 4.6.1 and package versions; written with `renv::snapshot()`, renv not activated).
- `index.qmd`: manuscript, empty so far.
- `analysis.qmd`: the whole analysis. First the interactive world map of records and river basins, then one section per analysis step (river conditions, step 1 Nekrasova recreation at 0.1 and 0.01 degree, step 2 water model, temperature checks against GRQA, correction, Taiwan, step 3 model comparison, step 4 future, step 5a natural spread). Render with `quarto render analysis.qmd`; output `analysis.html` (single shareable file). Needs internet (map) and the external disk.
  - Each step's code sits in `quote({...})` and is run by `run_if_needed()`: only when its outputs are missing or its code (without comments), settings or input files changed. Stamps are in `data/derived/.stamps/`. Set `rerun_all_steps <- TRUE` to force everything (several hours). The environment variable `ANALYSIS_STAMP_ONLY=true` marks existing results as current without running.
  - When a step's code or inputs change, the steps that read its outputs run again too (their inputs changed).
- `scripts/`: empty; the former step scripts are in the first Git commit (b862aa1).
- `data/raw/gbif_records.csv`: GBIF download as received. Set `refresh_gbif <- TRUE` in `analysis.qmd` to update it.
- `data/raw/literature_records.csv`: sites copied from papers. Add new sites here as rows; explain corrections in the `note` column.
- `data/raw/canals.csv`: canals between river basins (length, end points, year opened, source), added to the river network in step 5a. Add canals here as rows.
- `data/raw/WQX_P_01_Resource.zip`: Taiwan river monitoring data (MOENV WQX_P_01), downloaded by Olivier. Only the current release: 304 stations, single samples from January 2021, October 2025 and July to October 2026.
- `data/raw/taiwan_wqx_p_01_water_temperature.csv`: water temperature samples from the MOENV API (2017 to 2026, 412 stations), downloaded by the Taiwan section of `analysis.qmd`. The API key is in `~/.Renviron` as `MOENV_API_KEY`; never write it into files.
- `data/raw/nekrasova2024_inputs/`: the GBIF download (10.15468/dl.a2af8h) and USGS records used by Nekrasova et al. 2024.
- `data/derived/river_conditions.csv`: river conditions at the record sites (moved back from `data/raw` on 2026-12-16, since it is derived). Other results in `data/derived/<step>/`.
- `outputs/figures/`, `outputs/tables/`: regenerated, not tracked in Git.
- `references/pdfs/`: full papers for Claude to read (not in Git: copyright). The subfolder `to_add_to_library/` holds PDFs that Olivier still has to add to ScienceEcosystem.
- **Large data go on the external disk Disk_OR, never on the computer** (Olivier's request, 2026-12-15). Everything is under `/Volumes/Disk_OR/Freshwater_Invasion_Risk_data/`, and the scripts stop if the disk is not plugged in:
  - `river_prawn_cache/`: watershed and river downloads, and the DynQual and Bio-ORACLE averages for 2000 to 2019 (1.8 GB). Downloaded again if missing. Its subfolder `future_projection/` holds the 60 future world maps of step 4.
  - `dynqual/`: full DynQual data (about 97 GB). `historical_1980_2019/` has six monthly files (1980 to 2019); `future/future_water_quality/` has the unzipped scenarios (one salinity file missing, see 2026-12-15), and the zip is kept beside it.
  - `worldclim/`: WorldClim 2.1 at 2.5 arc-minutes, current (1970 to 2000) and MIROC6 SSP1-2.6 2041 to 2060.
  - `grqa/`: Global River Water Quality Archive v1.4 (data zip, 1.2 GB) with the extracted `GRQA_data/TEMP_GRQA.csv`.
  - Olivier's own folders `futurestreams/`, `hydroatlas/`, `gbif_raw/` and `outputs/` (about 350 species models from biomod2) are from other work; not used yet.
- `references/references.bib`: BibTeX library. Keys are FirstauthorYear without accents (`Blaha2025`), with a/b/c where needed (`Soto2023a`).

To cite from a `.qmd` in the project root, add `bibliography: references/references.bib` to its YAML header and write `[@Blaha2025]`.

## Logbook

### 2026-12-13

**Literature list**
- Resolved Olivier's abbreviated list of 101 references to full citations: 99 through Crossref, Ghazi 2020 from its PDF, and EU Regulation 2016/1141 from EUR-Lex.
- Corrected van Kessel et al. from 2021 to 2011, and added the missing year for Ion et al. (2024).
- Kept the years from the original list where online and issue years differ: Francis 2016 (issue 2017), Manfrini 2024 (issue 2025), Soto 2023c (online 2024).

**Synthesis (abstracts only, given in chat)**
- The spread in Europe is well documented, but measured ecological impacts there are almost absent from the list.
- *M. nipponense* has apparently not been tested for crayfish plague (*Aphanomyces astaci*); the evidence is from other shrimps. Based on a brief search.
- COI similarity is over 99% between Bulgarian, Ukrainian, Chinese and Iranian samples, so microsatellites or genomic markers are probably needed to trace sources.
- Suggested first steps: sample the Danube invasion gradient early, and use the same specimens for genetics, isotopes and pathogens.

**Bibliography file**
- Wrote all 101 entries with complete author lists to `refrences/refrences.bib`, and checked that it parses with Quarto's pandoc and that author counts match the sources.
- Harmonised different spellings of the same author's given name (e.g. Haubrock, Petrusek, Kouba).

**Open points**
- Relevant papers found but not yet in the `.bib`:
  - Serbia, first record (2026): 10.3391/bir.2026.15.2.15
  - Guadalquivir, Spain, *M.* cf. *nipponense* (2025): 10.3897/emt.2.165887
  - *Zoothamnium* ciliates on prawns, Ukraine (2026): 10.3354/dao03919
  - Trace metals in prawns, Ukraine (2025): 10.3897/emt.2.176866
  - White spot virus inoculation (2017): 10.3354/dao03165
  - Diet in three Anzali habitats (2019): 10.22124/cjes.2019.3404
- Read the core prawn papers in full; so far only abstracts have been read.

**Six papers added to the bibliography**
- Olivier renamed the bibliography to `references/references.bib`; the paths under Files now match. Earlier log entries keep the old spelling.
- Added the six papers listed under Open points, so that item is closed. Total is now 107 entries.
  - `Zoric2026`: first record in Serbia
  - `DeCarvalhoSouza2025`: *M.* cf. *nipponense* in the Guadalquivir, Spain
  - `Lepekha2026`: *Zoothamnium* ciliates on prawns, Ukraine
  - `Lepekha2025b`: trace metals in prawns, Ukraine
  - `Zhao2017`: white spot virus inoculation
  - `Lavajoo2019`: diet in three Anzali habitats
- Details come from Crossref, except Lavajoo 2019, which is not in Crossref and was taken from its PDF. Full names and accents for Zorić and Zhao were checked against the journal.
- `Lepekha2025` (morphology) kept its key so existing citations do not break; the trace metals paper is `Lepekha2025b`.
- Still open: read the core prawn papers in full.

**Interactive map (`analysis.qmd`)**
- Map of all records, with the whole connected river basin coloured around each one, darker sub-watersheds where the prawn was recorded, and the river network. Checked in Chrome.
- Data: 3,511 GBIF records after cleaning (3,538 downloaded) and 45 literature sites; HydroBASINS level 8, HydroRIVERS, Natural Earth river names, Esri waterway tiles.
- Result: 231 basins with records: 25 introduced, 4 uncertain, 202 native.
- Cleaning: removed 21 "not detected" records, 5 country-centre points (Iran, Iraq, Japan) and one 0,0 point. Records less precise than 10 km are drawn but do not colour a basin.
- Decisions:
  - Native range is China, Japan, Korea, Taiwan, Vietnam and Myanmar (Cai & Ng 2002, as cited by Kutsarov et al. 2025). India and Thailand are "uncertain"; all other countries are "introduced".
  - The Volga delta and two Danube delta arms were joined to their rivers by hand, because HydroBASINS separates them.
  - The Guadalquivir coordinate in the paper lies at sea, so its basin was set from the river name.
  - Passau, Lipót and Areni use the place location from OpenStreetMap, because the sampling coordinates were not available. Anzali has one coordinate for the whole wetland.
- Kutsarov et al. 2025 give two dates for the Bulgarian record: October 2023 (abstract) and 22 September 2024 (methods). The map uses 2023.

**Open points for the map**
- Canals between basins (e.g. Rhine–Main–Danube, Volga–Don) are not included.
- Check single records that colour a very large basin: Arunachal Pradesh (Ganges–Brahmaputra), Turkmenistan (Amu Darya), Astrakhan (Volga).
- Naser et al. 2024 (10.3391/bir.2024.13.4.10) report the prawn at 17 of 20 sites in southern Iraq, but not which ones in the text read so far; not added.
- Arakelyan et al. 2024 (10.3391/bir.2024.13.2.01, Armenia) is used on the map but is not in the `.bib`.
- For a publication, request a GBIF download with its own DOI, and cite that.

**Map labels fixed**
- Country names were drawn twice, by the grey background map and by the waterway layer. The background in `analysis.qmd` is now Esri World Terrain, which has no labels. Names disappear when "All waterways worldwide" is switched off.
- The waterway layer went blank when zoomed in far, because its tiles stop at zoom 10 outside the US. They are now enlarged beyond that level.

**ScienceEcosystem library**
- Tested the connector: folders, saved papers and PDF text search all work. It is set up for all of Olivier's projects on this computer.
- The "Oriental River Prawn" folder has 15 papers; 9 are in `references/references.bib`. Not in the `.bib`:
  - Bushuiev et al. 2025, Danube population and fishery: 10.47143/1684-1557/2025.1-2.3
  - Chen et al. 2015, population structure in Taiwan: 10.1371/journal.pone.0145927
  - De Grave & Ghane 2006, Anzali Lagoon: 10.3391/ai.2006.1.4.2
  - Salman et al. 2006, southern Iraqi marshes: 10.3391/ai.2006.1.3.2
  - Ogasawara et al. 1979, larval salinity tolerance: 10.2331/suisan.45.937
  - Kibenge 2022, farmed aquatic species (book chapter): 10.1016/b978-0-12-812211-2.00041-x
- Ten prawn papers in the `.bib` are not in the library: Ghazi2020, Kutsarov2025, Lavajoo2019, Lepekha2025, Ma2010, Mirzajani2020, Son2020, Surugiu2022, Zhao2017, Zhmud2022.
- A PDF search for the species name found 3 papers (Bláha 2025, Bushuiev 2023, Chen 2015), so the others may have no PDF attached.

**Six library papers added to the bibliography and the map**
- Added to `references/references.bib` (now 114 entries): `Bushuiev2025`, `Chen2015`, `DeGrave2006`, `Kibenge2022`, `Ogasawara1979`, `Salman2006`, plus `Arakelyan2024`, which was already used on the map. Crossref lists only the first author of Salman 2006 and De Grave & Ghane 2006; the full lists come from the PDFs. Full given names for Bushuiev 2025 come from ORCID and earlier papers.
- Added 24 sites to `data/literature_records.csv` (now 69) and rendered `analysis.html` again. Result: 232 basins: 26 introduced, 4 uncertain, 202 native. The new one is near Aq Qal'eh, north-east Iran (2001). The earliest dated record for the Tigris-Euphrates is now 2005, and for Anzali 1998.
- `Kibenge2022` has no sites on the map: it is a general book chapter, not open access, and has not been read.
- Decisions:
  - Salman 2006 prints coordinates such as 30.4130. These were read as degrees, minutes and seconds (30°41'30"), which puts the sites in the marshes; as decimal degrees several would not be.
  - Bushuiev 2025 gives only a site map; its five points were read from that map (error up to about 400 m).
  - Chen 2015 and Ogasawara 1979 give names only; locations come from OpenStreetMap. River sites are placed at the mouth, with the basin set from a point upstream.
  - Yangming Lake Reservoir (Fujian, Chen 2015) was not found by name and was read from a small map. Its precision is `coarse`: drawn in the "imprecise location" layer, but it colours no basin.
- `analysis.qmd`: sites with precision `coarse` no longer colour a basin, and a popup lists every paper that reports the same spot.
- `DeCarvalhoSouza2025` is now cited as "de Carvalho-Souza" instead of "Carvalho-Souza".

**PDFs in the ScienceEcosystem library**
- The connector only searches PDF text and returns short snippets. It cannot open or download a PDF. To have a paper read in full, put the PDF in the project folder.
- Map papers not yet in the "Oriental River Prawn" folder (Olivier has to add them by hand): Zhmud2022, Lepekha2025, Kutsarov2025, Lavajoo2019, Arakelyan2024.

### 2026-12-14

**Two PDFs read (`references/pdfs/`)**
- Bláha et al. 2025: read in full, so it is no longer abstract only. The two approximate points in `data/literature_records.csv` were replaced by four (now 71 sites):
  - Lipót, Hungary: Kövecses pond, artificial channel system and oxbow lake, with the coordinates from the paper.
  - Racklau harbour, Passau: the paper gives no coordinate for the harbour. The point was placed at its west end by matching the aerial photo in the paper (Fig. 1B) to satellite imagery.
- Useful points from Bláha et al. 2025:
  - Both populations look established: several size classes and egg-bearing females.
  - None were trapped in the Danube itself near Passau (July to November 2024); all were in the harbour.
  - Kövecses pond has no direct connection to other surface waters, so people probably moved prawns there. The map still colours it as part of the Danube basin.
  - The authors think natural upstream spread is unlikely. They discuss the pet trade, ballast water, bait and visitors; the species is sold in Hungary.
  - One German and one Hungarian prawn shared a COI haplotype (PQ883994). The authors ask for microsatellite or SNP work on European and pet-trade animals.
- Nekrasova et al. 2024: only the methods and parts of the results and discussion were read. Its ten site coordinates match the ten rows already on the map, so nothing changed.

**Papers for the ScienceEcosystem folder**
- The connector cannot add papers. The website can: open the folder, then drop PDFs on the page, or paste one DOI at a time in "Add by DOI / URL".
- Put nine open PDFs in `references/pdfs/to_add_to_library/`: Arakelyan 2024, Ghazi 2020, Kutsarov 2025, Lavajoo 2019, Lepekha 2025, Naser 2024, Surugiu 2022, Zhao 2017, Zhmud 2022. Naser 2024 is not in the `.bib`.
- To add by DOI: Son2020 (its site blocks automatic downloads), Ma2010 and Mirzajani2020 (not open access).

- `analysis.html` rendered again with the four Bláha points: 71 literature sites, still 232 basins (26 introduced, 4 uncertain, 202 native); the Danube basin now has 89 records.

**Review of the model in Nekrasova et al. 2024 (answer given in chat)**
- Read the main text in full (pages 1 to 10); this replaces the earlier note that only parts were read.
- Main weaknesses: only training AUC is reported (0.984), and TSS is named without a value; no hydrological or water temperature variables; correlated climate variables; model settings, background area and extrapolation are not described; the two models use different climate variables and different emission scenarios (A1B and SSP1-2.6).
- Own check: read the colours of their current-climate map of Europe (Fig. 4A, values from the image, so approximate) at records that were not in their data. Passau, Lipót and the three Serbian sites of Zorić et al. 2026 all score about 0.03 to 0.05, against about 0.5 around Vylkove and Maiaky. Five sites are few, and Passau is a harbour that may be warmer than the river.
- Conclusion: usable as a first broad climate match, not as a forecast of spread. An improved model for the Danube could be a project for the postdoc.

**Table 2 of Nekrasova et al. 2024, and FutureStreams for modelling**
- All ten sites of their Table 2 are on the map. The Vylkove canals point is shown together with the same spot from Lepekha et al. 2025, so its popup is called "Vylkove canals" and lists both papers.
- Bosmans et al. 2022, FutureStreams (10.1038/s41597-022-01410-6, in Olivier's library, not in the `.bib`): read the article. Weekly streamflow and water temperature on a 5 arcminute grid (about 10 km), 1976 to 2099, five climate models, four RCPs, plus ready-made indicators. Suitable as the main river layer of a prawn model.
- Limits for this species: no salinity; about 10 km grid; temperature unreliable where flow is low (their mask uses 10 m3/s) and in some lakes and reservoirs; RCP scenarios from CMIP5.
- Our usable records fill about 736 of these grid cells: 622 in the native range and 114 outside it (before removing low-flow cells).
- The data are at https://doi.org/10.24416/UU01-T7TVTQ. The site blocks automatic downloads, so Olivier has to download them in a browser.

**Salinity data for the model**
- No single dataset covers rivers, estuaries and sea. Best combination found:
  - Rivers: DynQual (Jones et al. 2023, 10.5194/gmd-16-4481-2023). Same 10 km grid and model family as FutureStreams, with salinity as total dissolved solids (TDS), water temperature, flow and heat from power plants. Monthly 1980 to 2019: 10.5281/zenodo.7139222. Future (SSP1-2.6, SSP3-7.0, SSP5-8.5; five climate models; 20-year periods including 2041 to 2060): 10.5281/zenodo.7811612.
  - Sea: Bio-ORACLE v3.0 (Assis et al. 2024, 10.1111/geb.13813), 0.05 degrees, present day and SSP scenarios to 2100.
  - Measurements for checking: Thorslund & van Vliet 2020 (10.1038/s41597-020-0562-z), 45,103 surface water sites.
  - Finer option for the Black Sea only: Copernicus reanalysis BLKSEA_MULTIYEAR_PHY_007_004, about 2.5 km, from 1993, no future scenarios.
- Advice changed: use DynQual instead of FutureStreams as the river layer, because it adds salinity and power plant heat and uses SSP scenarios.
- Test on our sites (DynQual mean of February, May, August and November 2018, nearest cell): salinity is too low at brackish sites. Al-Hammar 0.6 g/l against 0.8 to 2.0 measured (Abbas 2021); around Cuciurgan mostly 0.2 to 0.5 g/l against 1.4 to 3.9 measured in 2011 to 2015 (Munjiu 2023). The DynQual paper says it leaves out saltwater intrusion.
- Bio-ORACLE does not cover the limans: the nearest sea cell to the Dniester Estuary site is 34 km away.
- Coverage: DynQual has a value in the exact cell for 108 of 114 record cells outside the native range and 557 of 621 inside it. Within 10 km of a sea cell: 14 of 114 and 236 of 621.
- The future DynQual file is 38 GB, more than the free space on this computer (about 26 GB). The historical file can be read online in parts.

**River conditions at the record sites**
- New: `scripts/river_conditions.R` and `data/derived/river_conditions.csv` (730 cells, 3,523 records). DynQual monthly averages for 2000 to 2019, plus distance to the sea and sea salinity from Bio-ORACLE. The 9 GB of downloads were deleted after averaging. Olivier made the folders `data/raw` and `data/derived`; the other data files were not moved.
- Records with an uncertainty above 5 km are left out, because the grid cells are about 10 km.
- Introduced range, 106 cells: 59 usable river cells (flow of at least 10 m3/s and plausible temperature), 27 small waters beside a river, 17 small waters, 2 without data, 1 wrong (Anzali: 0.1 degrees all year).
- Native range, 620 cells: 265 usable, 3 rivers with a flagged temperature, 224 beside a river, 65 small waters, 63 without data.
- DynQual salinity should not be used as it is. In the native range 82 of 554 cells are above 5 g/l, 13 of them above 35 g/l (highest 2,226 g/l). The model has no seawater, so these are not real estuary values. It is also too low at brackish sites.
- Temperature needs checking too. It is too high in southern Iraq (warmest month about 37 degrees; Abbas et al. 2021 measured 28 in July) and looks too low in some Japanese waters (Lake Kasumigaura: yearly mean 9.6). FutureStreams uses the same temperature model, so it probably has the same problem.
- A "river" cell describes the main river in that cell, not always the sampled water. Example: the isolated Kövecses pond gets the values of the Danube.
- Next: compare the modelled temperature with measurements before fitting a model.

### 2026-12-15

**DynQual downloaded to the external disk**
- Olivier attached the disk Disk_OR (exFAT, 1.8 TB). All DynQual files are now in `/Volumes/Disk_OR/Freshwater_Invasion_Risk_data/dynqual/`, next to Olivier's existing `futurestreams`, `hydroatlas`, `gbif_raw` and `outputs` folders.
  - `historical_1980_2019/` (19 GB, 10.5281/zenodo.7139222): monthly water temperature, discharge, salinity, channel storage, organic pollution (BOD) and pathogens (faecal coliforms), 1980 to 2019.
  - `future/` (10.5281/zenodo.7811612): `future_water_quality.zip` (38 GB) and its unzipped contents in `future_water_quality/<model>/<scenario>/` (449 files, 36 GB). Five climate models (GFDL, IPSL, MPI, MRI, UKESM), three scenarios (SSP1-2.6, SSP3-7.0, SSP5-8.5), the same six variables, for 2005 to 2020 and four 20-year periods to 2100. Each file has 12 layers: the average of each calendar month over the period.
- Every download matched its md5 checksum from Zenodo. The future zip broke off once and was resumed.
- One future file cannot be recovered: `UKESM/ssp585/salinity_monthAvg_UKESM_ssp585_2005_2020.nc`. The first 3.2 MB of the zip are zeros in Zenodo's own copy as well, so the fault is in the published file, not our download. All other 449 files passed unzip's CRC check. If needed, ask the DynQual authors (Jones et al. 2023) for it.
- Units differ: future water temperature is in kelvin (273 to 309 in a test file), the historical file in degrees Celsius.
- `scripts/river_conditions.R` still downloads its own copy and keeps only the 2000 to 2019 averages in the R cache; it does not use the disk yet.

**Large data moved to the external disk**
- Olivier asked that large downloads go on the disk, not the computer. The R cache (`~/Library/Caches/org.R-project.R/R/river_prawn`, 1.8 GB) was copied to `river_prawn_cache/` on the disk, checked (147 files, same sizes) and removed from the computer.
- `analysis.qmd` and `scripts/river_conditions.R` now use the disk and stop with a message if it is missing. `river_conditions.R` reads the DynQual files from `dynqual/historical_1980_2019/` instead of downloading them, and no longer deletes them. Rerun gave an identical `river_conditions.csv`.
- Olivier had moved `gbif_records.csv`, `literature_records.csv` and `river_conditions.csv` to `data/raw/`; the input paths in both scripts were updated.

**Recreation of the Nekrasova et al. 2024 WorldClim model (step 1 of the modelling plan)**
- Plan agreed with Olivier: (1) recreate their model as a baseline, (2) same records and method with river variables (DynQual water temperature and flow, distance to sea), (3) test both the same way, (4) future runs with DynQual's 5 climate models and 3 scenarios.
- New: `scripts/nekrasova2024_replication.R`, `data/raw/nekrasova2024_inputs/` (their GBIF download and USGS records), output in `data/derived/nekrasova2024_replication/` and `..._thin0.01/`, figures in `outputs/figures/`. WorldClim 2.1 (current and MIROC6 SSP1-2.6 2041 to 2060, 2.5 arc-minutes) on the external disk. Installed the R packages maxnet and glmnet.
- Found in the paper: the GBIF DOI in their Data Availability Statement (10.15468/dl.bf6zjp) is a download of the tick *Ixodes ricinus*. Their reference 45 (10.15468/dl.a2af8h, 5 May 2024) is the prawn download (1,842 records, 1,114 with coordinates, 518 different locations); that one was used.
- Their 12 WorldClim variables (Table 1): bio1, 3, 4, 10, 11, 12, 15, 17, minimum temperature of January, precipitation of April and June, elevation.
- Choices where the paper is silent: maxnet with MaxEnt 3.4 defaults, 35-fold cross-validation, 10,000 random land cells worldwide as background, cloglog output, greedy thinning in random order. Their 22 papers are not listed; our literature sites from papers up to 2024 stand in.
- Thinning: 0.1 degree, as stated, leaves 265 points, not their 532 (555 locations before thinning). 0.01 degree leaves 482. The two runs give almost the same map (Spearman 0.99 across Europe), so this choice does not matter.
- Results (0.1 degree run): training AUC 0.991 (theirs 0.984); test AUC on random folds 0.988 and TSS 0.90, which is optimistic because nearby points fall in both training and test folds.
- Comparison with their Fig. 4A, read from the image at 4,494 points: Spearman 0.55; 56% of our top 10% cells are also in theirs. Same hotspot in the north-western Black Sea and Ukraine; ours gives more to the middle Danube and Pannonian Basin (Lipót 0.17, Belgrade 0.33, against their 0.03 to 0.04). Passau 0.05 and Lepenski Vir 0.04 in both.
- Records they did not have (87 sites outside the native range, more than 0.1 degree from their records): 50% above the model threshold (0.19), against 3% of random land cells. Danube sites: median 0.34, 39 of 57 above the threshold. Low: Passau, Lepenski Vir, Kazakhstan, Turkmenistan and 17 California sites (0.02). Guadalquivir has no value (coordinate at sea).
- 2041 to 2060: suitability drops at most known European sites (Danube median 0.34 to 0.20) and rises further north and east.
- The California GBIF records are 25 iNaturalist observations. Check their identification: *Palaemon modestus*, also introduced there, looks similar (not verified).
- Not done yet: CliMond model (A1B); spatial block tests; step 2.

**Step 2: water model (`scripts/river_model.R`)**
- Same records (the 265 thinned points of step 1), method (maxnet, 35-fold cross-validation, 10,000 random land cells) and test sites as step 1, with six water variables from DynQual 2000 to 2019 on its 5 arc-minute grid: water temperature (yearly mean, warmest month, coldest month), log mean flow, flow range (highest / lowest month), distance to the sea. Salinity left out.
- New: `scripts/river_model.R`; output in `data/derived/river_model/` (including `comparison_with_worldclim.csv`, `test_sites_both_models.csv`, `variable_importance.csv`); figures `outputs/figures/river_model_vs_worldclim_europe.png` and `river_model_world.png`. The variable stack is saved on the disk: `river_prawn_cache/river_model_variables_2000_2019.tif`. Distance to the sea uses the WorldClim land mask, so the Caspian counts as sea.
- 22 of the 265 records have no DynQual values (coastal and island cells, mostly native range); 243 used, one per cell.
- One of the 35 runs did not converge (a known glmnet problem with maxnet; more iterations did not help). The script skips and records such runs, so the map is the mean of 34.
- Results:
  - Random-fold test AUC 0.977 (WorldClim 0.988).
  - 86 test sites with values in both models: AUC of new sites against random land 0.940 (WorldClim 0.941); 57% above the threshold (WorldClim 50%); median 0.34 (0.19).
  - Without the 17 doubtful California sites (69 sites): WorldClim 0.967, water 0.951.
  - The water model gives more of Europe as suitable: 10.6% of land above its threshold, against 5.7% for WorldClim. Part of its higher hit rate comes from this.
  - Higher than WorldClim at Passau (0.18 against 0.05, still below its threshold 0.28), Lepenski Vir (0.35 against 0.04) and California (median 0.32 against 0.02).
- Most important variables (drop in AUC when shuffled): coldest-month water temperature 0.32, mean water temperature 0.25, distance to sea 0.09, flow 0.06. For WorldClim: isothermality (bio3) 0.12, warmest-quarter temperature (bio10) 0.08.
- Warning: 56% of the records lie within 50 km of the sea, against 12% of the background. The water model therefore rates warm coasts high everywhere (Mediterranean, North Africa, Turkey). That is partly real (deltas, lagoons) and partly where people sampled. The background should be restricted to water, or to places where similar species were recorded, before these maps are trusted.
- Conclusion: so far the water model is not better than the air climate model at predicting new sites. It does show which variables matter (winter water temperature) and helps at some upstream Danube sites.

**Step 3: three models compared (`scripts/model_comparison.R`)**
- Models: climate (12 WorldClim variables), water (6 DynQual variables), both (18). Same 243 records, all on the 5 arc-minute grid (WorldClim averaged to 5', saved as `river_prawn_cache/worldclim_12_variables_5min.tif` on the disk).
- Background changed to 10,000 random cells with water (mean flow at least 0.5 m3/s; 95% of records meet this), instead of any land. Maps are the mean of 10 cross-validation runs.
- Tests: random folds; leave one of seven regions out; train on the native range only and predict the introduced records; the 86 new records from step 1. Output in `data/derived/model_comparison/` (`test_summary.csv`, `test_results.csv`, `new_sites_three_models.csv`, maps); figures `outputs/figures/model_comparison_europe.png`, `_world.png`, `_tests.png`.
- Bug found and fixed while running: a local variable named `test` was masked by the `test` column inside `tibble()`.
- glmnet did not converge for one water fold and for the water model with China left out; these are missing from the results.
- Results (AUC against the water background; climate / water / both):
  - New records, all three trained on all records: 0.947 / 0.947 / 0.952; without California 0.953 / 0.944 / 0.960.
  - Native range only, predicting the 43 introduced training records: 0.815 / 0.862 / 0.845. Predicting the 86 new records: 0.857 / 0.930 / 0.830. Share of new records above the threshold: 2% / 53% / 5%.
  - Europe and Black Sea left out: 0.882 / 0.941 / 0.887; share above the threshold 0% / 65% / 0%.
  - Caspian, Middle East, Central Asia left out (10 records): 0.632 / 0.579 / 0.698. All models do poorly there.
  - Asian regions left out: 0.91 to 0.99 for all models.
  - Share of European water cells above the threshold: 4.8% / 15.4% / 2.6%.
- Conclusions:
  - With all records, the three models predict new sites about equally well.
  - The climate models only work because introduced records are in the training data. Trained on the native range alone, they call almost every introduced site unsuitable. The water model transfers much better from the native to the introduced range, so water temperature seems closer to what limits the species.
  - The water model is generous: it rates the warm coasts of the Mediterranean, North Africa and Turkey high, where there are no records yet. That cannot be checked with presence records. Guadalquivir (Spain) is the only Mediterranean record and has no value (coordinate at sea).
  - Combining all 18 variables does not transfer better than water alone.
  - The Caspian / Middle East records are poorly predicted by all models (few records, wrong DynQual temperatures in Iraq and Anzali, possibly brackish water).
- Next options: improve the water temperature (compare with measurements), a smaller combined model, fix the Guadalquivir coordinate, then step 4 (future, DynQual 5 climate models x 3 scenarios).

### 2026-12-16

**DynQual water temperature against measurements (`scripts/water_temperature_check.R`)**
- Measurements: GRQA v1.4 (Virro et al. 2021, 10.5194/essd-13-5483-2021; data 10.5281/zenodo.15335450, CC BY 4.0), water temperature, 2000 to 2019. Downloaded to the disk (`grqa/`).
- GRQA has no sites in Japan, Korea, Taiwan, Iraq, Iran or Ukraine. Its Asian sites with full years and rivers of at least 10 m3/s are all in India, so the native range is not checked at all.
- Taiwan's open river monitoring data (MOENV dataset WQX_P_01, monthly, includes water temperature) needs a free API key, which means registering an account. Not done; Olivier can register if wanted.
- Method: monthly means per site (each calendar month from at least 2 years), sites with all 12 months (5,493 after removing sites listed twice by two sources), compared with the DynQual cell. Output in `data/derived/water_temperature_check/`; figures `outputs/figures/water_temperature_check.png` and `water_temperature_check_europe_coldest_month.png`.
- Results (DynQual minus measured):
  - Yearly mean: good. Mean absolute error 1.1 to 1.3 degrees, correlation 0.91 to 0.95. Better than using WorldClim air temperature (error 1.7 to 2.1, same correlation).
  - Coldest month: too cold by 0.4 to 0.8 on average; Europe -0.5, North America -1.2, Danube basin -0.9 to -1.7, India +1.6. Near the Danube prawn records: median -1.6 (measured about 2 to 5 degrees, DynQual 1 to 3). The 0.1 degree floor for frozen water affects only 2% of sites, so it is not the main cause.
  - Warmest month: scattered (error 2.1 to 2.4), small average bias in Europe and North America, +3.2 in India. Fits the too-hot values seen earlier in southern Iraq.
  - Pattern in Europe: winters too cold in the Danube basin and the Balkans, too warm in France.
- Meaning for the models: the coldest-month water temperature is the most important variable of the water model, and it is too cold where the prawn invades (Danube), so the water model probably underrates the Danube. Whether the native range has the opposite error cannot be checked with GRQA.
- Possible fixes: a bias correction per region with GRQA (only where there are sites), or use measured temperatures from national data (Taiwan, Japan, Korea) to check the native range first.

**California records checked**
- Olivier sent three iNaturalist photos from California. Photo 1 shows long, robust, dark second pereiopods (male *Macrobrachium*), unlike the two introduced *Palaemon* species there (*P. modestus*, *P. macrodactylus*). Photo 2 has a straight rostrum with evenly spaced dorsal teeth, as described for the Guadalquivir specimen. Photo 3 is too small to judge. Judged from photos only, not from specimens.
- iNaturalist has 32 California observations (2022 to 2026), almost all research grade with several agreeing identifiers. They start in the Sacramento-San Joaquin Delta (Oakley, Stockton, Antioch, Discovery Bay) and later appear along the water canals to the south (O'Neill Forebay, Kern County, San Bernardino, Los Angeles, Escondido).
- A talk at the 2025 Delta Invasive Species Symposium (Sky Jung, UC Davis, with Kathy Hieb, CDFW) reports *M. nipponense* in the Delta, first documented in 2020 by the US Bureau of Reclamation and spreading to Southern California. Based on a search summary only: the programme PDF (deltaconservancy.ca.gov) returned 403. No peer-reviewed paper found.
- The USGS NAS records (fetched 15 December) cover only North Carolina, South Carolina and Florida. De Carvalho-Souza et al. 2025 also mention only the US east coast.
- Decision: the California records are now treated as real. The "without California" results are kept only as a sensitivity check. This favours the water model (California median 0.32 against 0.02 for WorldClim in step 2).
- The 2000 Delta record of the "Siberian prawn" in older literature is *Palaemon modestus*, not this species.

**Guadalquivir coordinate corrected**
- The paper gives 36°46'30.3"N, 6°41'41.9"W, which OpenStreetMap places in open sea about 30 km west of the river mouth, while the text says the prawn was caught at the mouth near Sanlúcar de Barrameda. Read as 6°21'41.9"W (one digit changed), which OpenStreetMap places at La Jara, Sanlúcar de Barrameda, on the shore of the mouth.
- `data/raw/literature_records.csv`: longitude -6.694972 changed to -6.361639, precision set to approximate, note explains the assumed typo. A backup of the old file is not kept in the project.
- Worth confirming with the authors.

**Taiwan measurements (rough)**
- Compared with DynQual 2000 to 2019 monthly means (DynQual minus measured, median): January 2021 -2.0 to -2.9; July to October 2026 -1.8 to -7.4. Single daytime samples and hot recent years make the measured values somewhat high, but DynQual is clearly too cold in Taiwan, as in the Danube basin, not too warm as in India. Saved as `data/derived/water_temperature_check/taiwan_grab_samples_vs_dynqual.csv`.
- For a proper check the historical files (2000 to 2019) are needed, under "Historical Data Download" on the MOENV page.

**Corrected water temperature (`scripts/water_temperature_correction.R`)**
- Linear model per variable fitted on the GRQA sites: measured = a + b * DynQual + c * air temperature (WorldClim bio1, bio10, bio11) + d * log flow. R2: mean 0.88, warmest 0.64, coldest 0.85. Saved on the disk as `river_prawn_cache/river_model_variables_corrected_2000_2019.tif`; checks in `data/derived/water_temperature_correction/`.
- Leave one region out (mean absolute error, DynQual then corrected): Danube coldest month 1.5 to 0.9, mean 1.0 to 0.8; North America coldest 1.5 to 1.5, mean 1.4 to 1.2; India coldest 2.4 to 1.6; Europe coldest 1.3 to 1.35.
- Taiwan gets worse: January bias -2.3 to -3.4, August -3.5 to -3.9. The fit is dominated by temperate rivers and pulls subtropical values down. Odd results at single records (Thailand warmest month +19 degrees) where DynQual itself is broken.
- Conclusion: the global correction is not reliable for the native range. Used only as a sensitivity test in the model comparison.


**Model comparison rerun with corrected temperatures (`scripts/model_comparison.R`)**
- Added a fourth model, "water, corrected": the same six water variables, with the three temperatures replaced by the corrected ones. New-record tests now use the current `literature_records.csv`, so the Guadalquivir point is included, and California counts as real.
- Climate, water and both gave the same results as on 2026-12-15.
- Results (AUC; climate / water / both / water corrected):
  - New records: 0.947 / 0.947 / 0.952 / 0.948.
  - Native range only, predicting introduced training records: 0.815 / 0.862 / 0.845 / 0.908; predicting new records: 0.857 / 0.930 / 0.830 / 0.925 (share above threshold 2% / 53% / 5% / 59%).
  - Europe left out: 0.882 / 0.941 / 0.887 / 0.946 (share above threshold 0% / 65% / 0% / 74%).
  - Caspian, Middle East, Central Asia left out: 0.63 / 0.58 / 0.70 / 0.74.
  - Taiwan left out: 0.968 / 0.929 / 0.980 / 0.937; share above threshold 70% / 28% / 70% / 43%.
  - European water cells above threshold: 4.8% / 15.4% / 2.6% / 17.0%.
- The corrected model transfers from the native to the introduced range a little better than the plain water model, and gives the north-western Black Sea and lower Danube strongly. The middle and upper Danube (Passau, Lipót) still score low in all models.
- Blocky dark patches in eastern Sweden in the "both" and "corrected" maps come from the air temperature layers; probably not real.
- Decision: keep the plain water model as the main one, because the correction is wrong in the subtropical native range (Taiwan); the corrected one is a sensitivity test. The figure caption overlaps the lower legends slightly (cosmetic, not fixed).
- Next: proper native-range temperature check with Taiwan's historical files (Olivier to download), then step 4 (future maps).

**Taiwan historical temperatures: not available without an API key**
- The "Historical Data Download" on the MOENV page gives the same file Olivier already downloaded (six months only). The full history is only reachable through the MOENV API.
- data.gov.tw (dataset 6078) links the API with a shared public key, but that key had reached its limit of 5,000 calls per day. Not pursued further. Olivier can register for a free key; then 2000 to 2019 can be fetched.
- The GitHub repository of the Taiwan river pollution paper (LGoliatt/paper_wq1_taiwan_open) holds model results only, no raw data.

**Step 4: future suitability with the water model (`scripts/future_projection.R`)**
- Model: the plain water model of step 3 (9 converged cross-validation runs, threshold 0.231). The corrected-temperature model is not projected.
- Future water conditions: DynQual 5 climate models x 3 scenarios x 4 periods (2021-2040 to 2081-2100), 60 runs. Change method: for each month, water temperature = 2000-2019 value + (future period - same climate model 2005-2020); discharge = 2000-2019 value x the ratio (limited to 0.1 to 10; affects 0.3 to 1.8% of monthly values). Distance to the sea fixed.
- Cells: 1.11 million cells with mean flow at least 0.5 m3/s, plus the record cells. Reading scattered cells from the NetCDF files was far too slow (over 12 minutes per file); whole files are read (3 seconds) and then subset.
- Check: the climate models' 2005-2020 runs are within about 0.15 degrees of the 2000-2019 historical run.
- Output: 60 world maps on the disk (`river_prawn_cache/future_projection/`); in `data/derived/future_projection/` Europe maps (median and number of climate models above threshold), `area_above_threshold.csv`, `site_groups_summary.csv`, `sites_all_runs.csv`, `projection_checks.csv`; figures `outputs/figures/future_projection_europe.png`, `_change_europe.png`, `_trends.png`.
- Coldest-month water temperature change by 2081-2100 (median): Danube basin +0.5 (SSP1-2.6), +1.4 (SSP3-7.0), +2.1 (SSP5-8.5).
- Results, share of water cells rated suitable (median of 5 climate models, now 2000-2019):
  - Europe: now 15%; 2081-2100 19% (SSP1-2.6), 29% (SSP3-7.0), 28% (SSP5-8.5; range of models 27 to 44%). Gains mostly along the Mediterranean, Black Sea and Caspian coasts and lowland rivers, and some Baltic coasts.
  - Danube basin: now 10%; 2081-2100 10% / 17% / 16%. Noisy between periods and climate models, because much of the basin is close to the threshold.
  - USA and southern Canada: now 7%; 2081-2100 10% / 13% / 15%.
  - East Asia box: about 21% now and 21 to 23% later.
- Sites (median over sites and climate models): European new records 0.47 now, 0.49 to 0.60 in 2041-2060 and 2081-2100; gains in the Danube delta and Black Sea (Tulcea 0.47 to 0.86, Brăila 0.69 to 0.94 under SSP5-8.5 2081-2100), small losses in the middle Danube (Lipót 0.16 to 0.10, Iron Gates sites about 0.21 to 0.17). Passau 0.09 to 0.13. California 0.26 now, 0.33 to 0.43.
- Native range: Japan and Korea stay suitable; the south loses suitability under strong warming: Taiwan records above threshold 98% now, 55% (SSP3-7.0) and 42% (SSP5-8.5) in 2081-2100; Hong Kong 100% to 53% (SSP5-8.5). The model has learned that the hottest waters have no records; that may be where the species was not introduced or sampled rather than a heat limit, and DynQual is too cold in Taiwan, so this upper limit is unreliable.
- Conclusion: the water model predicts a moderate spread of suitable water in Europe and North America under SSP3-7.0 and SSP5-8.5, mainly in coastal lowlands, and little change under SSP1-2.6. The middle and upper Danube stay marginal in all scenarios, although the species is established there (Lipót, Passau). The model therefore underrates those sites now and in the future.
- Not done: climate-only model projections for the same 5 climate models (would need WorldClim CMIP6 files for GFDL, IPSL, MPI, MRI and UKESM; only MIROC6 SSP1-2.6 is on the disk); sea-level and salinity changes.

**Taiwan measurements against DynQual (`scripts/taiwan_temperature_check.R`)**
- Olivier registered at MOENV and put the API key in `~/.Renviron` (`MOENV_API_KEY`). The status reply of the API repeats the key, and it was printed once in the chat log; Olivier can make a new key on the MOENV site if wanted. The scripts now hide it.
- The API (WQX_P_01) only holds data from January 2017. Older data are on MOENV's water quality monitoring site, outside the open-data API; not used.
- Downloaded all water temperature samples (40 calls): 30,890 usable samples at 412 stations, 2017 to 2026. Two date formats occur (2019-12 to 2020 written as 20191202), and 2020 has many rows listed twice; both handled.
- Comparison A, same years (measured 2017-2019 against DynQual's historical run 2017-2019; 68 stations with all 12 months): DynQual is too cold. Coldest month -2.1, yearly mean -2.9, warmest month -3.0 degrees (mean difference); mean absolute error 2.2 to 3.2; correlation only 0.28 to 0.65. Too cold in every month, most in October to January (median -3.4 to -4.2).
- Comparison B (measured 2017 onwards against DynQual 2000-2019, the model's baseline; 276 stations): -3.9 coldest, -3.8 mean, -3.3 warmest. Larger, partly because of warming since 2000-2019 and a different set of stations.
- Measurements are single daytime samples, so part of the difference (perhaps up to about 1 degree, not measured) is sampling time. Most of it is not.
- The corrected temperatures are worse in Taiwan: coldest month bias -4.8 against -3.9.
- Figure: `outputs/figures/taiwan_temperature_check.png`; tables in `data/derived/taiwan_temperature_check/`.
- Meaning: DynQual is too cold in both the Danube (winter about -1 to -1.7) and Taiwan (-2 to -3 all year). The water model therefore links the species to temperatures that are too low, especially at the warm edge of its range. The southern loss of suitability in the future maps (Taiwan, Hong Kong) is probably partly caused by this.
- Possible next steps: a correction fitted with both GRQA and the Taiwan stations, or a correction for each region; similar national data for Japan and Korea, if open.


**Plausibility of the scenarios and climate models used in step 4**
- Olivier asked whether some scenarios are now seen as unlikely. Yes, checked against the papers (Crossref):
  - Van Vuuren et al. 2026, ScenarioMIP-CMIP7 (10.5194/gmd-19-2627-2026): the high emissions of SSP5-8.5 "have become implausible", citing Hausfather & Peters 2020 (10.1038/d41586-020-00177-3). The new CMIP7 high scenario is based on SSP3, with forcing below SSP5-8.5. Warming numbers for 2100 (High 3.3, SSP3-7.0 3.7, SSP5-8.5 4.7 degrees) are from a Carbon Brief explainer, not the paper.
  - "Hot models": some CMIP6 models warm too much (Hausfather et al. 2022, 10.1038/d41586-022-01192-2). In ISIMIP3b, which DynQual uses, IPSL-CM6A-LR and UKESM1-0-LL have high climate sensitivity, UKESM above the very likely range (Frieler et al. 2026, 10.5194/gmd-19-4095-2026, from a search summary; Table 4 not read).
- DynQual has no middle scenario (SSP2-4.5), which is closest to current policies. SSP1-2.6 and SSP3-7.0 bracket it.
- Without UKESM and IPSL, the medians hardly change (Europe 2081-2100: SSP3-7.0 29 to 27%, SSP5-8.5 28 to 27%; USA SSP5-8.5 15 to 12%); mainly the upper range shrinks.
- Decision proposed: report SSP1-2.6 and SSP3-7.0 as the main range, SSP5-8.5 only as an upper bound, and show results with and without the two hot models.

**Suitability versus spread: a separate question (discussion with Olivier)**
- Olivier pointed out that where the prawn could live (steps 1 to 4) and how it gets there (swimming upstream, canals, people) are different questions and should be kept apart. Agreed.
- Rough front of natural spread in the Danube, from our dated records snapped to HydroRIVERS (distance to the sea along the network; these "hydro-km" differ from official river km by up to about 50 km, e.g. Pozharevo 475 against 422 rkm): about 50 km in 2019, 140 in 2020, 200 in 2021 to 2022, 475 in 2023, 1,150 to 1,280 in 2025 (Veliko Gradište, Sava above Belgrade). That is roughly 150 to 250 km per year, but the jump in 2025 coincides with many more surveys (34 records), so detection effort inflates it. Lipót (about 1,940) and Passau (about 2,370) lie far ahead of the front: jumps, as Bláha et al. 2025 say. Scratch script only, not in the project.
- Kelheim, where the Main-Danube Canal leaves the Danube, is about 2,560 hydro-km: about 185 km above Passau and 1,300 to 1,400 km above the natural front.
- Literature checked (Crossref/OpenAlex; abstracts only unless noted):
  - Bij de Vaate et al. 2002 (10.1139/f02-098): three corridors for Ponto-Caspian species; after the Main-Danube Canal reopened in 1992 the southern corridor (Danube-Rhine) became the main route west; water supply to the canal summit from the Danube side helped mobile crustaceans; shipping also contributed.
  - Leuven et al. 2009 (10.1007/s10530-009-9491-7): six principal invasion corridors into the Rhine; 45 non-native macroinvertebrates recorded.
  - Soto et al. 2023 (`Soto2023b`): Ponto-Caspian macroinvertebrates at 265 sites in 11 countries rose from 2 species (1972) to 29 (2012).
  - Gallardo & Aldridge 2014 (`Gallardo2015`): 14 of 23 Ponto-Caspian species established in the Rhine estuary and Dutch ports. Gallardo & Aldridge 2018 (10.1016/j.watres.2018.06.056, in the library, not in the `.bib`): least-cost corridors with suitability as friction (from PDF snippet).
  - Capinha et al. 2012 (`Capinha2013`): for two invasive crayfish in Europe, propagule pressure and climate suitability explain the distribution; propagule pressure dominates for the red swamp crayfish; climate models from invaded ranges work better than from the native range (same as our step 3).
  - Kutsarov et al. 2025 (from PDF snippet): the prawn spread up to 427 rkm (Pozharevo) and 500 rkm (Ruse) from 2019 to 2023.
- Proposed step 5 (not started): a spread model kept separate from suitability: (a) natural spread along the river network plus canals (HydroRIVERS has no canals; add Main-Danube, Rhine-Rhône etc. by hand), with speed fitted to the Danube front; (b) human jumps (harbours and shipping, pet trade, angling, aquaculture), calibrated with known jumps (Passau, Lipót, Kövecses, Guadalquivir); (c) analogues: arrival times of Danube-origin species in the Rhine and Netherlands.

**Project brought in line with the Open Research Workflow**
- Olivier asked that the project follow his guide (https://olivierraven.github.io/Open_Research_Workflow/ and the starter template github.com/OlivierRaven/open-research-workflow-template). Changes:
  - Added `_quarto.yml` (from the template), `.gitignore` (template plus: `references/pdfs/`, `*.tif`, `*.rds`, `.Renviron`), a full `README.md` (renamed from the empty `README.MD`), `LICENCE` (MIT for code, CC BY 4.0 for data and text, as the guide recommends; outside data keep their own licences), `outputs/tables/`.
  - `renv.lock` written with `renv::snapshot(type = "implicit")`: R 4.6.1, 94 packages. renv itself was not activated (no `renv/` folder, no `.Rprofile`), so R works as before.
  - `river_conditions.csv` moved from `data/raw/` back to `data/derived/`, because it is produced by the analysis and `data/raw` is read only in the workflow.
  - Olivier first chose to keep the scripts with `analysis.qmd` as a hub, then asked for all code in `analysis.qmd` with long models run only when needed. Done: each former script is now a section of `analysis.qmd`, its code inside `quote({...})` and run by `run_if_needed()` (see Files). Tables for the manuscript are written to `outputs/tables/` (`water_temperature_check.csv`, `model_tests_auc.csv`, `future_area_suitable.csv`).
- GitHub: Olivier created the public repository OlivierRaven/Oriental_river_prawn and pushed a first commit (b862aa1) with the earlier layout, including the separate scripts. `gh` is not logged in on this computer; pushing works through Olivier's own Git login.
- The guide places large raw data on Zenodo; here the large data are public data sets with their own DOIs (listed in README), so they are cited rather than archived again.
- Still open from the guide: a GitHub-Zenodo connection and DOI (at submission), a journal CSL in `_quarto.yml`, a citable GBIF download DOI for `gbif_records.csv`.
- Old step scripts removed from `scripts/` with `git rm` (code now in `analysis.qmd`; old versions in commit b862aa1). README updated.
- Tested: a normal render reports every step "up to date, not run" (about 4 minutes, mostly the map). A dummy-step test confirmed: code change or input change or missing output gives a re-run; a comment-only change does not.
- **Problem found: Quarto cannot render in project mode here.** With `_quarto.yml` present, Quarto writes temporary files inside the project, and the path contains a colon (`Education:work`); Dart Sass reads the colon as its input:output separator and the theme step fails ("Theme file compilation failed"). Reproduced in a test folder `a:b`; the same project without a colon renders. Without `_quarto.yml` (single-file mode) rendering works. Fix: rename the folder `Education:work` (Olivier's decision, outside the project).

**Folder renamed: rendering fixed**
- Olivier renamed `Education:work` to `Education_work` and updated Positron. The project is now at `/Users/olivierraven/Documents/Education_work/PostDoc/Oriental_river_prawn`. Claude's memory carried over (same project key).
- Checked: Git intact (commit 1a0923d, one commit ahead of GitHub), disk Disk_OR reachable, no old paths in code or config. `quarto render analysis.qmd` now works with `_quarto.yml` (project mode), and all nine steps reported "up to date, not run".

**`analysis.qmd` checked and completed (Olivier asked whether it is complete and organised)**
- Structure now: Overview; Records and river basins (map); Analysis steps (river conditions, steps 1 and 2, water temperature checks with GRQA, correction and Taiwan as subsections, steps 3 and 4); Open questions and next steps (spread model, temperature, records, climate projections); Software.
- Each section now ends with its main findings (from this logbook, last run 2026-12-16). Added outputs that were made but not shown: both thinning runs in the step 1 table, the GRQA Europe map, the correction test table, the step 3 test figure, the step 4 Europe maps, and a table of 2081-2100 results with and without the two hot models (IPSL, UKESM).
- Fixed: four comments still pointed to the removed `scripts/*.R`; the map notes still said the Guadalquivir coordinate lies at sea; added a note that the California records are treated as real.
- Problem found: since the last commit `analysis.qmd` had been reformatted (2,389 to 4,535 lines, probably by Positron's formatter on save), which added braces around one-line `if` statements. This changed the code fingerprint, so a render started rerunning all steps. Stopped after river conditions and part of step 1. Step 1's evaluation tables and record list came out byte-identical. `river_conditions.csv` changed in one row: the Guadalquivir site now has the corrected coordinate (it had been stale since the fix; no other step reads this file).
- Fix: `run_if_needed()` now leaves out spaces, line breaks and braces when fingerprinting code, so reformatting no longer triggers reruns. Checked that all eight steps give the same fingerprint before and after the reformat. Stamps rewritten once with `ANALYSIS_STAMP_ONLY=true`.
- The Danube spread-front numbers in the open points come from a scratch analysis, not from code in the project; they move into step 5 when it starts.

**Step 5a: natural spread along rivers and canals (new section in `analysis.qmd`)**
- Olivier agreed to start step 5 with the parts that do not need the suitability model: (a) natural spread, then (c) analogues; one limited suitability fix (test: known upper-Danube sites must score as suitable) before joining spread and suitability (5b).
- Network: HydroRIVERS Europe, reaches of at least 10 m3/s (45,449), linked through NEXT_DOWN, distances from reach lengths. Three canals added from the new `data/raw/canals.csv` (lengths from Wikipedia, accessed 2026-12-16): Main-Danube (171 km, 1992, 16 locks, summit 406 m), Rhône-Rhine (237 km, 1833), Marne-Rhine (313 km, 1853). End points and destinations are town centres from OpenStreetMap, snapped to the nearest river with a minimum flow so that the main river is picked. Installed the R package igraph; `renv.lock` updated.
- Checked distances against official river km: Passau-Kelheim 192 (official 186), Mainz-Lobith 360 (364), Bamberg-Mainz 396 (about 384).
- Front: 66 dated Danube records within 10 km of the network. Front = top of the continuous chain of records from the sea; a gap of more than 300 km starts a jump. Any gap rule between 281 and 656 km flags exactly Lipót and Passau. Front: 52 km (2019), 143 (2020), 201 (2021-2022), 475 (2023), 1,279 (2025, Sava above Belgrade); past both Iron Gates dams by 2025.
- Speeds: 106 km/year (2019-2023), 165 (straight line 2019-2025), 402 (2023-2025). Detection effort rose sharply in 2025 (33 records), so the fast value is probably too high.
- Arrival (fast / middle / slow speed): from the 2025 front, Kelheim (canal) 2028 / 2033 / 2037, Mainz 2030 / 2036 / 2043, Lobith (Netherlands) 2031 / 2039 / 2046, Strasbourg 2030 / 2038 / 2045. From the Passau population, if it spread like the front: Kelheim 2025 / 2026 / 2027, Mainz 2027 / 2030 / 2032, Lobith 2028 / 2032 / 2036. Bláha et al. 2025 found none in the Danube itself near Passau, so it may not be spreading.
- Kutsarov et al. 2025 (PDF) mention prawns near Ruse (about 500 river km) in October 2023 from social media only, without coordinates; not used.
- Other likely jumps seen in GBIF (iNaturalist): Smolensk 2025 (upper Dnieper), Kursk 2017-2023 (Seym, near the nuclear plant's cooling reservoir), Brest 2023 (Bug, on the central corridor to Poland and Germany). The central corridor canals are not in the network yet.
- Limits: one constant speed up- and downstream; no effect of temperature, flow or dams; the upper Danube has many more dams than the lower part.
- Output: `data/derived/spread_natural/` (records with km, front by year, speeds, arrival times, canal and place snapping checks), `outputs/figures/spread_natural_danube.png`, `outputs/tables/spread_natural_arrival.csv`.
- Next: 5c (arrival times of other Danube species in the Rhine after 1992), then the limited suitability fix, then 5b (jumps by people).
