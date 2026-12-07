#!/usr/bin/env Rscript
# Build the generated card list _cards.md from cards/cards.md and
# data/card_dates.csv. No network. Runs as a Quarto pre-render step.
# _cards.md is committed because Quarto resolves the include of it before the
# pre-render step runs; the pre-render step then keeps it current.
script_dir <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
source(file.path(script_dir, "til_lib.R"))
source(file.path(script_dir, "card_lib.R"))
root <- normalizePath(file.path(script_dir, ".."))
cards_build(file.path(root, "cards", "cards.md"),
            file.path(root, "data", "card_dates.csv"),
            file.path(root, "_cards.md"))
