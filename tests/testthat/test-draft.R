root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
source(file.path(root, "scripts", "til_lib.R"), chdir = FALSE)

# A fake GitHub: `routes` maps a regex on the URL to list(status, body).
fake_get <- function(routes, log = NULL) {
  force(routes)
  function(url) {
    if (!is.null(log)) log$urls <- c(log$urls, url)
    for (pat in names(routes)) {
      if (grepl(pat, url)) {
        r <- routes[[pat]]
        return(list(status = r$status, body = r$body %||% ""))
      }
    }
    list(status = 404L, body = "")
  }
}

json <- function(x) jsonlite::toJSON(x, auto_unbox = TRUE)
pr <- function(n, title, merged, body = "Body text of the PR.") {
  list(number = n, title = title, body = body, merged_at = merged,
       html_url = paste0("https://github.com/o/pub/pull/", n))
}

window_start <- as.Date("2026-12-02")
projects <- data.frame(repo = "o/pub", reason = "r", stringsAsFactors = FALSE)

public_routes <- function(prs, issues = list()) {
  list(
    "api.github.com/repos/o/pub$" = list(status = 200L, body = json(list(visibility = "public"))),
    "/repos/o/pub/pulls" = list(status = 200L, body = json(prs)),
    "/repos/o/pub/issues" = list(status = 200L, body = json(issues)),
    "/repos/o/pub/commits" = list(status = 200L, body = "[]")
  )
}

run_draft <- function(projects, til_dir, routes, data_routes = routes, log = NULL) {
  til_draft_all(projects, til_dir, window_start,
                get_public = fake_get(routes, log),
                get_data = fake_get(data_routes, log),
                sleep = function(s) NULL)
}

test_that("a public repo gets draft stubs with a source and draft: true", {
  til <- withr::local_tempdir()
  routes <- public_routes(
    prs = list(pr(7, "Cap the batch at 15", "2026-12-05T10:00:00Z"),
               pr(6, "Old change", "2026-11-01T10:00:00Z"),
               list(number = 5, title = "Closed not merged", body = "x",
                    merged_at = NULL, html_url = "https://github.com/o/pub/pull/5")),
    issues = list(list(number = 9, title = "Flaky cache", body = "Details here",
                       closed_at = "2026-12-04T09:00:00Z",
                       html_url = "https://github.com/o/pub/issues/9"),
                  list(number = 8, title = "A PR as issue", body = "x",
                       closed_at = "2026-12-04T09:00:00Z",
                       pull_request = list(url = "u"),
                       html_url = "https://github.com/o/pub/pull/8")))
  res <- run_draft(projects, til, routes)
  files <- list.files(file.path(til, "pub"), pattern = "^20.*\\.qmd$", full.names = TRUE)
  expect_equal(length(files), 2L)
  expect_equal(res$exit_code, 0L)
  txt <- paste(readLines(files[1]), collapse = "\n")
  expect_match(txt, "draft: true", fixed = TRUE)
  expect_match(txt, "source: https://github.com/o/pub/", fixed = TRUE)
  expect_true(file.exists(file.path(til, "pub", "index.qmd")))
})

test_that("a private or missing repo is refused and its data is never fetched", {
  til <- withr::local_tempdir()
  log <- new.env()
  proj <- data.frame(repo = c("o/priv", "o/internal"), reason = "r")
  routes <- list(
    "api.github.com/repos/o/priv$" = list(status = 404L),
    "api.github.com/repos/o/internal$" = list(status = 200L,
                                              body = json(list(visibility = "private")))
  )
  res <- run_draft(proj, til, routes, log = log)
  expect_equal(unname(res$status[c("o/priv", "o/internal")]), c("refused", "refused"))
  expect_equal(length(list.files(til, recursive = TRUE)), 0L)
  expect_false(any(grepl("/pulls|/issues|/commits", log$urls)))
})

test_that("a rate limit is undecided, not refused, and retries with backoff", {
  til <- withr::local_tempdir()
  slept <- c()
  proj <- data.frame(repo = "o/limited", reason = "r")
  res <- til_draft_all(proj, til, window_start,
                       get_public = fake_get(list("repos/o/limited" = list(status = 429L))),
                       get_data = fake_get(list()),
                       sleep = function(s) slept <<- c(slept, s))
  expect_equal(unname(res$status["o/limited"]), "undecided")
  expect_true(length(slept) >= 1L)
  expect_equal(res$exit_code, 3L)
})

test_that("one undecided repo among decided ones does not fail the run", {
  til <- withr::local_tempdir()
  proj <- data.frame(repo = c("o/pub", "o/limited"), reason = "r")
  routes <- c(public_routes(list(pr(7, "A change", "2026-12-05T10:00:00Z"))),
              list("repos/o/limited" = list(status = 429L)))
  res <- run_draft(proj, til, routes)
  expect_equal(unname(res$status), c("public", "undecided"))
  expect_equal(res$exit_code, 0L)
})

test_that("a quiet week writes no stubs", {
  til <- withr::local_tempdir()
  routes <- public_routes(list(pr(6, "Old change", "2026-11-01T10:00:00Z")))
  res <- run_draft(projects, til, routes)
  expect_equal(length(res$written), 0L)
  expect_equal(length(list.files(til, pattern = "^20", recursive = TRUE)), 0L)
})

test_that("a second run is append-only: an edited stub survives byte-identical", {
  til <- withr::local_tempdir()
  routes1 <- public_routes(list(pr(7, "Cap the batch at 15", "2026-12-05T10:00:00Z")))
  run_draft(projects, til, routes1)
  stub <- list.files(file.path(til, "pub"), pattern = "^20.*\\.qmd$", full.names = TRUE)
  expect_equal(length(stub), 1L)
  writeLines(c(readLines(stub), "My own edited lesson sentence."), stub)
  before <- readBin(stub, "raw", file.size(stub))

  routes2 <- public_routes(list(pr(7, "Cap the batch at 15", "2026-12-05T10:00:00Z"),
                                pr(10, "A newer change", "2026-12-06T10:00:00Z")))
  res2 <- run_draft(projects, til, routes2)
  expect_equal(length(res2$written), 1L)
  expect_identical(readBin(stub, "raw", file.size(stub)), before)
  expect_equal(length(list.files(file.path(til, "pub"), pattern = "^20.*\\.qmd$")), 2L)
})

test_that("at most the per-project cap of stubs is written per run", {
  til <- withr::local_tempdir()
  prs <- lapply(1:6, function(i) pr(i, paste("Change", i), "2026-12-05T10:00:00Z"))
  res <- run_draft(projects, til, public_routes(prs))
  expect_equal(length(res$written), TIL_MAX_STUBS_PER_PROJECT)
})

test_that("repo visibility treats a decided answer as decided and a 5xx as retryable", {
  expect_equal(til_repo_visibility("o/x", fake_get(list("repos/o/x" = list(status = 404L))),
                                   sleep = function(s) NULL), "refused")
  expect_equal(til_repo_visibility("o/x", fake_get(list("repos/o/x" = list(status = 503L))),
                                   sleep = function(s) NULL), "undecided")
})

test_that("projects.txt parsing rejects a malformed repo entry", {
  f <- withr::local_tempfile()
  writeLines(c("# c", "a/b | reason", "not a repo | x"), f)
  expect_error(til_parse_projects(f))
  writeLines(c("# c", "a/b | reason one", "", "c/d | two"), f)
  expect_equal(til_parse_projects(f)$repo, c("a/b", "c/d"))
})

test_that("the real projects.txt parses", {
  p <- til_parse_projects(file.path(root, "til", "projects.txt"))
  expect_true(nrow(p) >= 1L)
})
