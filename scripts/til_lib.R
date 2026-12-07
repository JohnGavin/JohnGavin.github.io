# Shared helpers for TIL drafting and the TIL gate.
# Needs: jsonlite, cli. Network access is injected (`get` functions) so the
# logic is testable on fixtures.

`%||%` <- function(a, b) if (is.null(a)) b else a

# Cap on stubs written per project per run (one home for the value).
TIL_MAX_STUBS_PER_PROJECT <- 3L

# --- HTTP ------------------------------------------------------------------

# GET a URL with curl. Returns list(status = <int, 0 on network failure>, body).
til_http_get <- function(url, token = NULL) {
  body_file <- tempfile("til_body_")
  on.exit(unlink(body_file), add = TRUE)
  args <- c("-sS", "-L", "-o", body_file, "-w", "%{http_code}",
            "-H", "Accept: application/vnd.github+json",
            "-H", "User-Agent: til-site-job")
  if (!is.null(token) && nzchar(token)) {
    args <- c(args, "-H", paste0("Authorization: Bearer ", token))
  }
  out <- tryCatch(
    system2("curl", shQuote(c(args, url)), stdout = TRUE, stderr = FALSE),
    warning = function(w) "000"
  )
  code <- suppressWarnings(as.integer(out[length(out)]))
  if (is.na(code)) code <- 0L
  body <- if (file.exists(body_file)) {
    paste(readLines(body_file, warn = FALSE), collapse = "\n")
  } else {
    ""
  }
  list(status = code, body = body)
}

# Unauthenticated status code of a URL (for source checks): int, 0 = no answer.
til_url_status <- function(url) {
  out <- tryCatch(
    system2("curl", shQuote(c("-sS", "-L", "-o", "/dev/null", "-w", "%{http_code}",
                              "--max-time", "30", url)),
            stdout = TRUE, stderr = FALSE),
    warning = function(w) "000"
  )
  code <- suppressWarnings(as.integer(out[length(out)]))
  if (is.na(code)) 0L else code
}

til_json <- function(r) {
  tryCatch(jsonlite::fromJSON(r$body, simplifyVector = FALSE),
           error = function(e) NULL)
}

# --- projects --------------------------------------------------------------

til_parse_projects <- function(path) {
  lines <- trimws(readLines(path, warn = FALSE))
  lines <- lines[nzchar(lines) & !startsWith(lines, "#")]
  parts <- strsplit(lines, "|", fixed = TRUE)
  repo <- trimws(vapply(parts, function(p) p[1], ""))
  reason <- trimws(vapply(parts, function(p) paste(p[-1], collapse = "|"), ""))
  bad <- !grepl("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", repo)
  if (any(bad)) {
    cli::cli_abort(c("x" = "Malformed entry in {.file {path}}: {.val {repo[bad]}}",
                     "i" = "Each line is {.code owner/repo | reason}."))
  }
  data.frame(repo = repo, reason = reason, stringsAsFactors = FALSE)
}

# --- visibility ------------------------------------------------------------

# "public"   : the anonymous API says visibility is public
# "refused"  : 404 or any non-public visibility
# "undecided": rate limit, network failure, server error or an unusable answer
#              (never treated as public or as private)
til_repo_visibility <- function(repo, get = til_http_get, max_tries = 3L,
                                sleep = Sys.sleep) {
  url <- paste0("https://api.github.com/repos/", repo)
  for (i in seq_len(max_tries)) {
    r <- get(url)
    retryable <- r$status %in% c(0L, 403L, 429L) || r$status >= 500L
    if (retryable) {
      if (i < max_tries) sleep(2^i)
      next
    }
    if (r$status == 404L) return("refused")
    if (r$status == 200L) {
      v <- til_json(r)$visibility
      if (is.null(v)) return("undecided")
      return(if (identical(v, "public")) "public" else "refused")
    }
    return("undecided")
  }
  "undecided"
}

# --- collecting items ------------------------------------------------------

til_clean_excerpt <- function(x, n = 300L) {
  x <- if (is.character(x) && length(x) == 1L) x else ""
  x <- gsub("<!--.*?-->", "", x)
  x <- gsub("<[^>]*>", "", x)
  x <- gsub("[[:space:]]+", " ", x)
  x <- trimws(x)
  if (nchar(x) > n) x <- paste0(substr(x, 1, n - 3L), "...")
  x
}

til_item <- function(kind, ref, title, body, source, date) {
  list(kind = kind, ref = ref, title = title,
       body = til_clean_excerpt(body), source = source,
       date = substr(date, 1, 10))
}

til_collect_items <- function(repo, since, get) {
  base <- paste0("https://api.github.com/repos/", repo)
  short <- sub("^.*/", "", repo)
  since_day <- format(since, "%Y-%m-%d")
  since_iso <- paste0(since_day, "T00:00:00Z")
  items <- list()
  errors <- character()

  r <- get(paste0(base, "/pulls?state=closed&sort=updated&direction=desc&per_page=50"))
  if (r$status == 200L) {
    for (p in til_json(r) %||% list()) {
      m <- p$merged_at
      if (is.character(m) && substr(m, 1, 10) >= since_day) {
        items[[length(items) + 1L]] <- til_item(
          "pull request", paste0(short, "#", p$number), p$title, p$body,
          p$html_url, m)
      }
    }
  } else {
    errors <- c(errors, paste0("pulls ", r$status))
  }

  r <- get(paste0(base, "/issues?state=closed&since=", since_iso, "&per_page=50"))
  if (r$status == 200L) {
    for (i in til_json(r) %||% list()) {
      c_at <- i$closed_at
      if (is.null(i$pull_request) && is.character(c_at) && substr(c_at, 1, 10) >= since_day) {
        items[[length(items) + 1L]] <- til_item(
          "issue", paste0(short, "#", i$number), i$title, i$body,
          i$html_url, c_at)
      }
    }
  } else {
    errors <- c(errors, paste0("issues ", r$status))
  }

  r <- get(paste0(base, "/commits?path=CHANGELOG.md&since=", since_iso, "&per_page=10"))
  if (r$status == 200L) {
    for (cm in til_json(r) %||% list()) {
      rc <- get(paste0(base, "/commits/", cm$sha))
      if (rc$status != 200L) {
        errors <- c(errors, paste0("commit ", rc$status))
        next
      }
      files <- til_json(rc)$files %||% list()
      for (f in files) {
        if (identical(f$filename, "CHANGELOG.md") && !is.null(f$patch)) {
          lines <- strsplit(f$patch, "\n", fixed = TRUE)[[1]]
          added <- sub("^\\+", "", lines[startsWith(lines, "+") & !startsWith(lines, "+++")])
          added <- trimws(added)
          added <- added[nzchar(added)]
          if (length(added) > 0L) {
            title <- trimws(sub("^[-*#[:space:]]+", "", added[1]))
            date <- cm$commit$committer$date %||% cm$commit$author$date %||% since_iso
            items[[length(items) + 1L]] <- til_item(
              "CHANGELOG entry", paste0(short, "@", substr(cm$sha, 1, 7)),
              title, paste(added, collapse = " "), cm$html_url, date)
          }
        }
      }
    }
  } else if (r$status != 404L) {
    errors <- c(errors, paste0("commits ", r$status))
  }
  list(items = items, errors = errors)
}

# --- stubs -----------------------------------------------------------------

til_slug <- function(x, max = 50L) {
  x <- tolower(x)
  x <- gsub("[^a-z0-9]+", "-", x)
  x <- gsub("^-+|-+$", "", x)
  x <- substr(x, 1, max)
  x <- gsub("-+$", "", x)
  if (!nzchar(x)) "post" else x
}

til_yaml_str <- function(x) {
  x <- gsub("[\r\n]+", " ", x)
  x <- gsub("\\\\", "\\\\\\\\", x)
  x <- gsub("\"", "\\\\\"", x)
  paste0("\"", x, "\"")
}

# Existing `source:` URLs across all posts under til_dir.
til_existing_sources <- function(til_dir) {
  files <- list.files(til_dir, pattern = "^20.*\\.qmd$", recursive = TRUE,
                      full.names = TRUE)
  src <- character()
  for (f in files) {
    l <- readLines(f, warn = FALSE)
    s <- l[startsWith(l, "source:")]
    if (length(s) > 0L) src <- c(src, trimws(sub("^source:", "", s[1])))
  }
  src
}

til_stub_lines <- function(item, project) {
  c("---",
    paste0("title: ", til_yaml_str(paste0("TIL: ", item$title))),
    paste0("date: ", item$date),
    paste0("categories: [", project, "]"),
    paste0("source: ", item$source),
    "draft: true",
    "---",
    "",
    "LESSON: replace this line with one lesson, then why it matters, in 60 to 120 words.",
    "",
    paste0("Context, from the public ", item$kind, ": ", item$body),
    "",
    paste0("Source: [", item$ref, "](", item$source, ")."))
}

til_ensure_project_index <- function(project, til_dir) {
  dir.create(file.path(til_dir, project), recursive = TRUE, showWarnings = FALSE)
  idx <- file.path(til_dir, project, "index.qmd")
  if (!file.exists(idx)) {
    writeLines(c("---", paste0("title: ", til_yaml_str(paste0("TIL: ", project))),
                 "title-block-style: none", "listing:",
                 "  contents: \"20*.qmd\"", "  sort: \"date desc\"",
                 "  type: default", "---"), idx)
  }
}

# Append-only: writes only files that do not exist yet.
til_write_stub <- function(item, project, til_dir) {
  dir.create(file.path(til_dir, project), recursive = TRUE, showWarnings = FALSE)
  base <- paste0(item$date, "-", til_slug(item$title))
  path <- file.path(til_dir, project, paste0(base, ".qmd"))
  k <- 2L
  while (file.exists(path)) {
    path <- file.path(til_dir, project, paste0(base, "-", k, ".qmd"))
    k <- k + 1L
  }
  writeLines(til_stub_lines(item, project), path)
  path
}

# --- the whole drafting run --------------------------------------------------

# Returns list(status = named chr per repo, written = chr paths, errors, exit_code).
# exit_code is 3 only when EVERY repo was undecided; refused repos are not errors.
til_draft_all <- function(projects, til_dir, since,
                          get_public = til_http_get, get_data = til_http_get,
                          sleep = Sys.sleep, log = function(...) cat(..., "\n")) {
  existing <- til_existing_sources(til_dir)
  status <- character()
  written <- character()
  errors <- character()
  for (repo in projects$repo) {
    st <- til_repo_visibility(repo, get_public, sleep = sleep)
    status[repo] <- st
    if (st != "public") {
      log("repo", repo, ":", st, "- no data collected")
      next
    }
    got <- til_collect_items(repo, since, get_data)
    if (length(got$errors) > 0L) errors <- c(errors, paste0(repo, ": ", got$errors))
    fresh <- Filter(function(it) !(it$source %in% existing), got$items)
    fresh <- head(fresh, TIL_MAX_STUBS_PER_PROJECT)
    project <- sub("^.*/", "", repo)
    for (it in fresh) {
      p <- til_write_stub(it, project, til_dir)
      existing <- c(existing, it$source)
      written <- c(written, p)
      log("wrote", p)
    }
    if (length(fresh) > 0L) til_ensure_project_index(project, til_dir)
  }
  all_undecided <- length(status) > 0L && all(status == "undecided")
  list(status = status, written = written, errors = errors,
       exit_code = if (all_undecided) 3L else 0L)
}
