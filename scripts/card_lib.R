# Project-card helpers (R4): last human commit per repo, and building the card
# list sorted by it. Needs til_lib.R (sourced first) for til_json().
# Base R only apart from jsonlite (via til_json).

# One home for the cutoff: cards with no human commit for this many days, counted
# from the date the dates were fetched, go under "Earlier work".
CARD_EARLIER_DAYS <- 90L

# A commit is a bot's when GitHub says so, or the login or author name looks automated.
CARD_BOT_LOGINS <- c("actions-user", "github-actions")
CARD_BOT_NAME_PATTERN <- "github action|\\bbot\\b|actions-user"

card_is_bot <- function(c) {
  login <- c$author$login
  type <- c$author$type
  name <- c$commit$author$name
  login <- if (is.character(login)) login else ""
  type <- if (is.character(type)) type else ""
  name <- if (is.character(name)) name else ""
  identical(type, "Bot") ||
    grepl("\\[bot\\]$", login) ||
    tolower(login) %in% CARD_BOT_LOGINS ||
    grepl(CARD_BOT_NAME_PATTERN, name, ignore.case = TRUE)
}

# Date (YYYY-MM-DD) of the newest non-bot commit on the default branch, or NA
# (also NA when the fetch failed; callers keep the previous value in that case).
card_last_human_commit <- function(repo, get) {
  base <- paste0("https://api.github.com/repos/", repo)
  r <- get(base)
  if (r$status != 200L) return(NA_character_)
  branch <- til_json(r)$default_branch
  if (!is.character(branch)) return(NA_character_)
  r2 <- get(paste0(base, "/commits?sha=", branch, "&per_page=50"))
  if (r2$status != 200L) return(NA_character_)
  for (cm in til_json(r2) %||% list()) {
    if (!card_is_bot(cm)) {
      d <- cm$commit$committer$date
      if (is.character(d)) return(substr(d, 1, 10))
    }
  }
  NA_character_
}

card_read_dates <- function(csv) {
  if (file.exists(csv)) {
    utils::read.csv(csv, stringsAsFactors = FALSE, na.strings = c("", "NA"))
  } else {
    data.frame(repo = character(), last_human_commit = character(),
               as_of = character(), stringsAsFactors = FALSE)
  }
}

# Refresh the committed dates file. A failed fetch leaves the old row alone.
card_dates_update <- function(csv, repos, get, as_of = Sys.Date()) {
  d <- card_read_dates(csv)
  for (repo in repos) {
    new <- card_last_human_commit(repo, get)
    if (is.na(new)) next
    row <- data.frame(repo = repo, last_human_commit = new,
                      as_of = format(as_of, "%Y-%m-%d"), stringsAsFactors = FALSE)
    d <- rbind(d[d$repo != repo, , drop = FALSE], row)
  }
  d <- d[order(d$repo), , drop = FALSE]
  utils::write.csv(d, csv, row.names = FALSE)
  invisible(d)
}

# Build the generated card list: cards sorted by last human commit (newest first),
# each with a "Last updated" line; cards past the cutoff, or with no known date,
# go under "## Earlier work". The reference date is the newest `as_of` in the csv,
# not today, so the output depends only on the inputs.
cards_build <- function(src, csv, out, earlier_days = CARD_EARLIER_DAYS) {
  lines <- readLines(src, warn = FALSE)
  starts <- grep("^### \\[", lines)
  if (length(starts) == 0L) {
    cli::cli_abort(c("x" = "No cards found in {.file {src}}",
                     "i" = "Each card starts with a {.code ### [name](url)} heading."))
  }
  ends <- c(starts[-1] - 1L, length(lines))
  names_ <- sub("^### \\[([^]]+)\\].*$", "\\1", lines[starts])

  dates <- card_read_dates(csv)
  short <- sub("^.*/", "", dates$repo)
  when <- dates$last_human_commit[match(names_, short)]
  ref <- if (nrow(dates) > 0L && any(!is.na(dates$as_of))) {
    max(as.Date(dates$as_of), na.rm = TRUE)
  } else NA
  age <- as.numeric(ref - as.Date(when))
  recent <- !is.na(age) & age <= earlier_days

  block <- function(i) {
    b <- lines[starts[i]:ends[i]]
    while (length(b) > 1L && !nzchar(trimws(b[length(b)]))) b <- b[-length(b)]
    stamp <- paste0("*Last updated: ", if (is.na(when[i])) "unknown" else when[i], "*")
    c(b[1], "", stamp, b[-1], "")
  }
  ord <- function(idx) {
    key <- ifelse(is.na(when[idx]), "0000-00-00", when[idx])
    idx[order(key, decreasing = TRUE, method = "radix")]
  }
  newest <- ord(which(recent))
  older <- ord(which(!recent))

  res <- unlist(lapply(newest, block))
  if (length(older) > 0L) {
    res <- c(res, "## Earlier work", "", unlist(lapply(older, block)))
  }
  writeLines(res, out)
  invisible(out)
}
