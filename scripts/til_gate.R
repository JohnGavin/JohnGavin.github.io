#!/usr/bin/env Rscript
# Run the TIL gate over til/**/*.qmd, docs/til/** and docs/search.json.
#
# Usage: Rscript scripts/til_gate.R [--root .]
# Env:   TIL_EXTRA_SCANNER  optional path to an extra scanner that accepts
#                           `--paths FILE...` (exit 1 = findings, 3 = undecided).
#                           Use it locally to run a private-term scan; CI never
#                           has the private term list.
# Exit:  0 pass, 1 fail, 3 could not decide. Output never contains matched text.

args <- commandArgs(trailingOnly = TRUE)
i <- match("--root", args)
root <- if (!is.na(i) && i < length(args)) args[i + 1L] else "."

script_dir <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE)[1]))
source(file.path(script_dir, "til_lib.R"))
source(file.path(script_dir, "til_gate_lib.R"))

g <- til_gate_run(root, extra_scanner = Sys.getenv("TIL_EXTRA_SCANNER", unset = ""))
lines <- til_gate_format(g)
cat(lines, sep = "\n")

summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY", unset = "")
if (nzchar(summary_file)) cat(c("### TIL gate", "", lines, ""), sep = "\n", file = summary_file, append = TRUE)
out <- Sys.getenv("GITHUB_OUTPUT", unset = "")
if (nzchar(out)) cat(sprintf("gate_exit=%d\n", g$exit_code), file = out, append = TRUE)
quit(status = g$exit_code)
