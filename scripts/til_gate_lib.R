# TIL gate: blocking checks run before anything is pushed and locally.
# Needs: til_lib.R (sourced first), yaml. Exit codes of til_gate_run():
#   0 pass, 1 fail (at least one red), 3 could not decide (nothing red).
# Findings never contain the matched text: only a check id, a file and a rule id,
# so a CI log or job summary cannot leak what the gate found.

# Generic private-data rules (PCRE). One home; extend here.
TIL_GATE_RULES <- c(
  phone_intl   = "(?<![[:alnum:].])\\+[0-9]{1,3}[ .-]?\\(?[0-9]{1,4}\\)?([ .-]?[0-9]{2,4}){2,4}(?![0-9])",
  phone_local  = "(?<![0-9.])0[0-9]{3,4}[ -][0-9]{3}[ -]?[0-9]{3,4}(?![0-9])",
  iban         = "\\b[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}\\b",
  postcode_gb  = "\\b[A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2}\\b",
  home_path    = "/(Users|home)/[A-Za-z0-9._-]+/",
  private_ip   = "\\b(192\\.168|10\\.[0-9]{1,3}|172\\.(1[6-9]|2[0-9]|3[01]))\\.[0-9]{1,3}\\.[0-9]{1,3}\\b",
  token_prefix = "(ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16})",
  private_key  = "-----BEGIN [A-Z ]*PRIVATE KEY-----",
  secret_assign = "(?i)(password|passwd|secret|api[_-]?key|token)[\"']?[ ]*[:=][ ]*[\"']?[A-Za-z0-9_/+-]{12,}"
)
TIL_GATE_EMAIL <- "[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)*\\.[A-Za-z]{2,}"

til_gate_row <- function(check, file, detail, level = "red") {
  data.frame(check = check, file = file, detail = detail, level = level,
             stringsAsFactors = FALSE)
}
til_gate_empty <- function() til_gate_row(character(), character(), character(), character())

til_front_matter <- function(lines) {
  if (length(lines) < 2L || trimws(lines[1]) != "---") return(NULL)
  end <- which(trimws(lines[-1]) == "---")
  if (length(end) == 0L) return(NULL)
  tryCatch(yaml::yaml.load(paste(lines[2:end[1]], collapse = "\n")),
           error = function(e) NULL)
}

til_gate_generic <- function(files, root) {
  out <- til_gate_empty()
  for (f in files) {
    lines <- readLines(f, warn = FALSE, encoding = "UTF-8")
    lines <- iconv(lines, "UTF-8", "UTF-8", sub = " ")
    rel <- sub(paste0("^", root, "/?"), "", f)
    for (rule in names(TIL_GATE_RULES)) {
      hit <- which(grepl(TIL_GATE_RULES[[rule]], lines, perl = TRUE))
      if (length(hit) > 0L) {
        out <- rbind(out, til_gate_row("generic", rel,
                                       sprintf("rule %s, %d line(s), first at line %d",
                                               rule, length(hit), hit[1])))
      }
    }
    em <- regmatches(lines, gregexpr(TIL_GATE_EMAIL, lines, perl = TRUE))
    em <- unlist(em)
    em <- em[!grepl("noreply", em, ignore.case = TRUE)]
    if (length(em) > 0L) {
      out <- rbind(out, til_gate_row("generic", rel,
                                     sprintf("rule email, %d match(es)", length(em))))
    }
  }
  out
}

til_gate_posts <- function(root, posts, projects, status_fn) {
  out <- til_gate_empty()
  allowed_full <- tolower(projects$repo)
  allowed_short <- sub("^.*/", "", allowed_full)
  for (f in posts) {
    rel <- sub(paste0("^", root, "/?"), "", f)
    lines <- readLines(f, warn = FALSE)
    fm <- til_front_matter(lines)
    if (is.null(fm)) {
      out <- rbind(out, til_gate_row("front-matter", rel, "front matter missing or unparsable"))
      next
    }
    draft <- isTRUE(fm$draft)

    src <- fm$source
    if (!is.character(src) || length(src) != 1L || !nzchar(src)) {
      out <- rbind(out, til_gate_row("source", rel, "no source URL"))
    } else {
      st <- status_fn(src)
      if (st == 200L) {
        # ok
      } else if (st == 0L || st == 429L || st >= 500L) {
        out <- rbind(out, til_gate_row("source-undecided", rel,
                                       sprintf("source answered %d, cannot decide", st),
                                       level = "undecided"))
      } else {
        out <- rbind(out, til_gate_row("source", rel,
                                       sprintf("source does not return 200 (got %d)", st)))
      }
    }

    text <- paste(lines, collapse = "\n")
    urls <- regmatches(text, gregexpr(
      "github\\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", text, perl = TRUE))[[1]]
    urls <- tolower(sub("[.]+$", "", sub("^github\\.com/", "", urls)))
    refs <- regmatches(text, gregexpr(
      "\\b[A-Za-z][A-Za-z0-9_.-]*#[0-9]+", text, perl = TRUE))[[1]]
    refs <- tolower(sub("#[0-9]+$", "", refs))
    n_bad <- sum(!(urls %in% allowed_full)) + sum(!(refs %in% allowed_short))
    if (n_bad > 0L) {
      out <- rbind(out, til_gate_row("repo-name", rel,
                     sprintf("%d repo reference(s) not on til/projects.txt", n_bad)))
    }
    cats <- unlist(fm$categories)
    if (length(cats) == 0L || any(!(tolower(cats) %in% allowed_short))) {
      out <- rbind(out, til_gate_row("repo-name", rel,
                                     "category missing or not a listed project"))
    }

    if (!draft && any(grepl("LESSON:", lines, fixed = TRUE))) {
      out <- rbind(out, til_gate_row("placeholder", rel,
                                     "published post still has the LESSON placeholder"))
    }
  }
  out
}

# R5 (warn only): a project card needs at least one published (non-draft) TIL.
til_gate_cards <- function(root) {
  src <- file.path(root, "cards", "cards.md")
  if (!file.exists(src)) return(character())
  lines <- readLines(src, warn = FALSE)
  cards <- sub("^### \\[([^]]+)\\].*$", "\\1", grep("^### \\[", lines, value = TRUE))
  posts <- list.files(file.path(root, "til"), pattern = "^20.*\\.qmd$",
                      recursive = TRUE, full.names = TRUE)
  published <- character()
  for (f in posts) {
    fm <- til_front_matter(readLines(f, warn = FALSE))
    if (!is.null(fm) && !isTRUE(fm$draft)) {
      published <- c(published, tolower(unlist(fm$categories)))
    }
  }
  missing <- cards[!(tolower(cards) %in% published)]
  if (length(missing) == 0L) return(character())
  sprintf("card '%s' has no published TIL yet", missing)
}

til_gate_run <- function(root, status_fn = til_url_status, extra_scanner = NULL) {
  root <- normalizePath(root)
  findings <- til_gate_empty()
  til_dir <- file.path(root, "til")
  proj_file <- file.path(til_dir, "projects.txt")
  search <- file.path(root, "docs", "search.json")

  projects <- if (file.exists(proj_file)) til_parse_projects(proj_file) else NULL
  if (is.null(projects) || nrow(projects) == 0L) {
    findings <- rbind(findings, til_gate_row("inputs", "til/projects.txt",
                       "allow-list missing or empty, nothing to certify", "undecided"))
    projects <- data.frame(repo = character(), reason = character())
  }
  if (!file.exists(search)) {
    findings <- rbind(findings, til_gate_row("inputs", "docs/search.json",
                       "rendered search index missing, run quarto render first", "undecided"))
  }

  posts <- list.files(til_dir, pattern = "^20.*\\.qmd$", recursive = TRUE, full.names = TRUE)
  rendered <- list.files(file.path(root, "docs", "til"), recursive = TRUE, full.names = TRUE)
  targets <- c(posts, rendered, if (file.exists(search)) search)

  findings <- rbind(findings, til_gate_generic(targets, root))
  # With no allow-list the post checks (repo names, categories) cannot be decided.
  if (nrow(projects) > 0L) {
    findings <- rbind(findings, til_gate_posts(root, posts, projects, status_fn))
  }

  if (!is.null(extra_scanner) && nzchar(extra_scanner) && length(targets) > 0L) {
    st <- suppressWarnings(system2(extra_scanner, c("--paths", shQuote(targets)),
                                   stdout = FALSE, stderr = FALSE))
    if (st == 1L) {
      findings <- rbind(findings, til_gate_row("extra-scanner", "(scanner)",
                                               "the extra private-data scanner reported findings"))
    } else if (st != 0L) {
      findings <- rbind(findings, til_gate_row("extra-scanner", "(scanner)",
                          sprintf("the extra scanner could not decide (exit %d)", st), "undecided"))
    }
  }

  exit_code <- if (any(findings$level == "red")) 1L
               else if (any(findings$level == "undecided")) 3L
               else 0L
  list(findings = findings, warnings = til_gate_cards(root), exit_code = exit_code,
       n_posts = length(posts), n_files = length(targets))
}

til_gate_format <- function(g) {
  head <- sprintf("TIL gate: %s (%d post(s), %d file(s) scanned)",
                  c(`0` = "PASS", `1` = "FAIL", `3` = "COULD NOT DECIDE")[[as.character(g$exit_code)]],
                  g$n_posts, g$n_files)
  rows <- if (nrow(g$findings) > 0L) {
    sprintf("- %s [%s] %s: %s", toupper(g$findings$level), g$findings$check,
            g$findings$file, g$findings$detail)
  } else character()
  warn <- if (length(g$warnings) > 0L) paste0("- WARN: ", g$warnings) else character()
  c(head, rows, warn)
}
