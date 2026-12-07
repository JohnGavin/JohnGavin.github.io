root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
source(file.path(root, "scripts", "til_lib.R"), chdir = FALSE)
source(file.path(root, "scripts", "til_gate_lib.R"), chdir = FALSE)

# Build a throwaway site tree: til/<project>/<post>.qmd, til/projects.txt, docs/.
make_site <- function(posts = list(), projects = "a/proj | r", search = "[]") {
  site <- withr::local_tempdir(.local_envir = parent.frame())
  dir.create(file.path(site, "til", "proj"), recursive = TRUE)
  dir.create(file.path(site, "docs", "til"), recursive = TRUE)
  writeLines(c("# c", projects), file.path(site, "til", "projects.txt"))
  writeLines(search, file.path(site, "docs", "search.json"))
  for (nm in names(posts)) {
    writeLines(posts[[nm]], file.path(site, "til", "proj", nm))
  }
  site
}

post <- function(body = "One lesson about caches.", source = "https://github.com/a/proj/pull/1",
                 draft = "false", categories = "proj") {
  c("---", "title: \"TIL: a lesson\"", "date: 2026-12-03",
    paste0("categories: [", categories, "]"),
    paste0("source: ", source), paste0("draft: ", draft), "---", "", body,
    "", "Source: [proj#1](https://github.com/a/proj/pull/1).")
}

PNAME <- "2026-12-03-a.qmd"
ok200 <- function(url) 200L
run_gate <- function(site, status_fn = ok200) {
  til_gate_run(site, status_fn = status_fn)
}

test_that("a clean post passes", {
  site <- make_site(setNames(list(post()), PNAME))
  g <- run_gate(site)
  expect_equal(g$exit_code, 0L)
  expect_equal(nrow(g$findings), 0L)
})

test_that("a synthetic phone number is red, and the number is never printed", {
  site <- make_site(setNames(list(post(body = "Call +44 7700 900123 now.")), PNAME))
  g <- run_gate(site)
  expect_equal(g$exit_code, 1L)
  expect_true("generic" %in% g$findings$check)
  expect_false(grepl("900123", paste(capture.output(print(g$findings)), collapse = "")))
  expect_false(grepl("900123", paste(til_gate_format(g), collapse = "\n")))
})

test_that("an email address and a home-directory path are red", {
  s1 <- make_site(setNames(list(post(body = "Write to someone@example.org.")), PNAME))
  expect_equal(run_gate(s1)$exit_code, 1L)
  s2 <- make_site(setNames(list(post(body = "See /Users/someone/project/file.")), PNAME))
  expect_equal(run_gate(s2)$exit_code, 1L)
})

test_that("a source URL that returns 404 is red", {
  site <- make_site(setNames(list(post()), PNAME))
  g <- run_gate(site, status_fn = function(url) 404L)
  expect_equal(g$exit_code, 1L)
  expect_true("source" %in% g$findings$check)
})

test_that("a source that cannot be reached is indeterminate (3), not red or green", {
  site <- make_site(setNames(list(post()), PNAME))
  g <- run_gate(site, status_fn = function(url) 0L)
  expect_equal(g$exit_code, 3L)
  g2 <- run_gate(site, status_fn = function(url) 429L)
  expect_equal(g2$exit_code, 3L)
})

test_that("a post without a source is red", {
  site <- make_site(setNames(list(sub("^source:.*$", "", post())), PNAME))
  expect_equal(run_gate(site)$exit_code, 1L)
})

test_that("a repo name outside the allow-list is red", {
  site <- make_site(setNames(list(post(
    body = "Also see https://github.com/a/other/pull/3 and other#4.")), PNAME))
  g <- run_gate(site)
  expect_equal(g$exit_code, 1L)
  expect_true("repo-name" %in% g$findings$check)
})

test_that("a category that is not a listed project is red", {
  site <- make_site(setNames(list(post(categories = "secretproj")), PNAME))
  expect_equal(run_gate(site)$exit_code, 1L)
})

test_that("a published post with the LESSON placeholder is red; a draft is not", {
  body <- "LESSON: replace this line."
  s1 <- make_site(setNames(list(post(body = body, draft = "false")), PNAME))
  expect_equal(run_gate(s1)$exit_code, 1L)
  s2 <- make_site(setNames(list(post(body = body, draft = "true")), PNAME))
  expect_equal(run_gate(s2)$exit_code, 0L)
})

test_that("the rendered output is scanned too (docs/search.json)", {
  site <- make_site(setNames(list(post()), PNAME),
                    search = "[{\"text\": \"mail someone@example.org\"}]")
  expect_equal(run_gate(site)$exit_code, 1L)
})

test_that("thin inputs are not certified: empty allow-list or missing search.json is 3", {
  s1 <- make_site(setNames(list(post()), PNAME), projects = "")
  expect_equal(run_gate(s1)$exit_code, 3L)
  s2 <- make_site(setNames(list(post()), PNAME))
  unlink(file.path(s2, "docs", "search.json"))
  expect_equal(run_gate(s2)$exit_code, 3L)
})

test_that("an extra scanner that fails makes the gate red; one that is undecided is 3", {
  site <- make_site(setNames(list(post()), PNAME))
  fake <- withr::local_tempfile(fileext = ".sh")
  writeLines(c("#!/bin/sh", "exit 1"), fake)
  Sys.chmod(fake, "755")
  expect_equal(til_gate_run(site, status_fn = ok200, extra_scanner = fake)$exit_code, 1L)
  writeLines(c("#!/bin/sh", "exit 3"), fake)
  expect_equal(til_gate_run(site, status_fn = ok200, extra_scanner = fake)$exit_code, 3L)
  writeLines(c("#!/bin/sh", "exit 0"), fake)
  expect_equal(til_gate_run(site, status_fn = ok200, extra_scanner = fake)$exit_code, 0L)
})

test_that("a card without a published TIL only warns (R5), a draft does not count", {
  site <- make_site(setNames(list(post()), PNAME),
                    projects = c("a/proj | r", "a/drafty | r", "a/lonely | r"))
  dir.create(file.path(site, "til", "drafty"))
  writeLines(post(draft = "true", categories = "drafty"),
             file.path(site, "til", "drafty", PNAME))
  dir.create(file.path(site, "cards"))
  writeLines(c("### [proj](https://johngavin.github.io/proj/) - x",
               "### [lonely](https://johngavin.github.io/lonely/) - y",
               "### [drafty](https://johngavin.github.io/drafty/) - z"),
             file.path(site, "cards", "cards.md"))
  g <- run_gate(site)
  expect_equal(g$exit_code, 0L)
  expect_true(any(grepl("lonely", g$warnings)))
  expect_true(any(grepl("drafty", g$warnings)))
  expect_false(any(grepl("proj", g$warnings)))
  expect_true(any(grepl("WARN", til_gate_format(g))))
})
