#!/usr/bin/env Rscript
# Quarto post-render step: make every feed under docs/ deterministic.
# The floor date is the newest `as_of` in data/card_dates.csv (a committed input).
script_dir <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
source(file.path(script_dir, "til_lib.R"))
source(file.path(script_dir, "card_lib.R"))
source(file.path(script_dir, "feed_lib.R"))
root <- normalizePath(file.path(script_dir, ".."))
dates <- card_read_dates(file.path(root, "data", "card_dates.csv"))
floor <- if (nrow(dates) > 0L) max(as.Date(dates$as_of), na.rm = TRUE) else as.Date("1970-01-01")
for (f in list.files(file.path(root, "docs"), pattern = "\\.xml$", recursive = TRUE,
                     full.names = TRUE)) {
  if (basename(f) != "sitemap.xml") feed_normalize(f, floor)
}
