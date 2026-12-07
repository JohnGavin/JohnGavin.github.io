#!/usr/bin/env Rscript
# Refresh data/card_dates.csv: the last human (non-bot) commit on the default
# branch of each repo on til/projects.txt. Run by the weekly job; the render only
# reads the csv, so a render without this fetch is deterministic.
#
# Usage: Rscript scripts/card_dates.R [--csv data/card_dates.csv] [--projects til/projects.txt]
# Env:   GITHUB_TOKEN (optional, raises the rate limit)
# A repo whose anonymous visibility is not public is skipped; a failed fetch
# keeps that repo's previous row.

args <- commandArgs(trailingOnly = TRUE)
opt <- function(name, default) {
  i <- match(name, args)
  if (is.na(i) || i == length(args)) default else args[i + 1L]
}
csv <- opt("--csv", "data/card_dates.csv")
projects_file <- opt("--projects", "til/projects.txt")

script_dir <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
source(file.path(script_dir, "til_lib.R"))
source(file.path(script_dir, "card_lib.R"))

projects <- til_parse_projects(projects_file)
token <- Sys.getenv("GITHUB_TOKEN", unset = "")
get_data <- function(url) til_http_get(url, token = token)

public <- projects$repo[vapply(projects$repo, function(r) {
  # The visibility field is the same with or without a token (a private repo says
  # "private" to its owner), so the token is used here to spare the anonymous quota.
  til_repo_visibility(r, get_data) == "public"
}, logical(1))]
cat(sprintf("public repos: %d of %d\n", length(public), nrow(projects)))

dir.create(dirname(csv), recursive = TRUE, showWarnings = FALSE)
d <- card_dates_update(csv, public, get_data)
print(d, row.names = FALSE)
