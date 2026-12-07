#!/usr/bin/env Rscript
# Draft TIL stubs from the last N days of public activity of the repos listed
# in til/projects.txt. Append-only: only new files are written.
#
# Usage: Rscript scripts/til_draft.R [--days 7] [--til-dir til]
# Env:   GITHUB_TOKEN (data collection only; visibility is checked anonymously)
# Exit:  0 ok, 3 every repo undecided (rate limit or network)
# Output: "stubs_added=N" appended to $GITHUB_OUTPUT when set.

args <- commandArgs(trailingOnly = TRUE)
opt <- function(name, default) {
  i <- match(name, args)
  if (is.na(i) || i == length(args)) default else args[i + 1L]
}
days <- as.integer(opt("--days", "7"))
til_dir <- opt("--til-dir", "til")

script_dir <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
source(file.path(script_dir, "til_lib.R"))

projects <- til_parse_projects(file.path(til_dir, "projects.txt"))
token <- Sys.getenv("GITHUB_TOKEN", unset = "")
get_data <- function(url) til_http_get(url, token = token)

res <- til_draft_all(projects, til_dir, Sys.Date() - days,
                     get_public = til_http_get, get_data = get_data)

cat(sprintf("repos: %s\n", paste(sprintf("%s=%s", names(res$status), res$status),
                                 collapse = ", ")))
cat(sprintf("stubs written: %d\n", length(res$written)))
if (length(res$errors) > 0L) cat("collection errors:", res$errors, sep = "\n  ")

out <- Sys.getenv("GITHUB_OUTPUT", unset = "")
if (nzchar(out)) cat(sprintf("stubs_added=%d\n", length(res$written)), file = out, append = TRUE)
quit(status = res$exit_code)
