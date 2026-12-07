# These tests inspect docs/ as produced by `quarto render`; render first.
root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
docs <- file.path(root, "docs")

test_that("the combined TIL feed exists after render", {
  expect_true(file.exists(file.path(docs, "til", "index.xml")))
})

test_that("the TIL index page and the home page exist", {
  expect_true(file.exists(file.path(docs, "til", "index.html")))
  expect_true(file.exists(file.path(docs, "index.html")))
})

test_that("a per-project page lists only that project's posts", {
  skip_if_not(file.exists(file.path(docs, "til", "micromort", "index.html")))
  # published posts only: drafts are not listed, so check the listing JSON
  # the page embeds does not mention another project's posts
  html <- paste(readLines(file.path(docs, "til", "micromort", "index.html"), warn = FALSE),
                collapse = "\n")
  expect_false(grepl("tess-transit-search/20", html, fixed = TRUE))
  expect_false(grepl("historical/20", html, fixed = TRUE))
})

test_that("no private-looking error patterns leak into rendered pages", {
  pages <- list.files(docs, pattern = "\\.html$", recursive = TRUE,
                      full.names = TRUE)
  pages <- pages[!grepl("site_libs", pages)]
  for (p in pages) {
    txt <- paste(readLines(p, warn = FALSE), collapse = "\n")
    expect_false(grepl("MISSING EVIDENCE|not found in targets|Error in ", txt),
                 info = p)
  }
})

test_that("fixture render: per-project page lists only its posts, feed has all", {
  skip_if(Sys.which("quarto") == "", "quarto not on PATH")
  tmp <- withr::local_tempdir()
  dir.create(file.path(tmp, "til", "a"), recursive = TRUE)
  dir.create(file.path(tmp, "til", "b"), recursive = TRUE)
  writeLines(c("project:", "  type: website", "  output-dir: docs",
               "  render:", "    - \"til/**/*.qmd\"", "website:",
               "  title: t", "  site-url: https://example.org",
               "  draft-mode: gone"), file.path(tmp, "_quarto.yml"))
  file.copy(file.path(root, "til", "index.qmd"), file.path(tmp, "til", "index.qmd"))
  proj_index <- readLines(file.path(root, "til", "micromort", "index.qmd"))
  # TIL_TEST_BREAK=1 makes the per-project glob match every project: must go red
  if (nzchar(Sys.getenv("TIL_TEST_BREAK"))) {
    proj_index <- sub("20\\*.qmd", "../*/20*.qmd", proj_index, fixed = FALSE)
  }
  for (p in c("a", "b")) {
    writeLines(proj_index, file.path(tmp, "til", p, "index.qmd"))
    writeLines(c("---", paste0("title: \"TIL: post ", p, "\""),
                 "date: 2026-01-01", paste0("categories: [", p, "]"),
                 "source: https://example.org", "draft: false", "---", "",
                 "Body."),
               file.path(tmp, "til", p, paste0("2026-01-01-post-", p, ".qmd")))
  }
  status <- system2("quarto", c("render", shQuote(tmp)), stdout = FALSE, stderr = FALSE)
  expect_equal(status, 0L)
  page_a <- paste(readLines(file.path(tmp, "docs", "til", "a", "index.html"), warn = FALSE), collapse = "\n")
  expect_true(grepl("2026-01-01-post-a", page_a, fixed = TRUE))
  expect_false(grepl("2026-01-01-post-b", page_a, fixed = TRUE))
  feed <- paste(readLines(file.path(tmp, "docs", "til", "index.xml")), collapse = "\n")
  expect_equal(lengths(regmatches(feed, gregexpr("<item>", feed))), 2L)
})

test_that("the home page has a Recently listing placed above the project cards", {
  html <- paste(readLines(file.path(docs, "index.html"), warn = FALSE), collapse = "\n")
  expect_true(grepl("id=\"listing-recent-til\"", html, fixed = TRUE))
  pos_recent <- regexpr("id=\"listing-recent-til\"", html, fixed = TRUE)[1]
  pos_first_card <- regexpr("### |<h3", html)[1]
  pos_card <- regexpr("<h3", html, fixed = TRUE)[1]
  expect_true(pos_recent > 0 && pos_card > pos_recent)
})
