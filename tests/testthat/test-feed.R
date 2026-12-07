root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
source(file.path(root, "scripts", "feed_lib.R"), chdir = FALSE)

feed_xml <- function(build, items = character()) {
  c("<?xml version=\"1.0\" encoding=\"UTF-8\"?>", "<rss version=\"2.0\">", "<channel>",
    "<title>TIL</title>", items,
    paste0("<lastBuildDate>", build, "</lastBuildDate>"), "</channel>", "</rss>")
}
item <- function(pub) c("<item>", paste0("<pubDate>", pub, "</pubDate>"), "</item>")

test_that("two builds at different times normalise to identical bytes", {
  a <- withr::local_tempfile(fileext = ".xml")
  b <- withr::local_tempfile(fileext = ".xml")
  writeLines(feed_xml("Mon, 07 Dec 2026 22:41:57 GMT"), a)
  writeLines(feed_xml("Mon, 07 Dec 2026 22:47:02 GMT"), b)
  feed_normalize(a, floor = as.Date("2026-12-07"))
  feed_normalize(b, floor = as.Date("2026-12-07"))
  expect_identical(readBin(a, "raw", file.size(a)), readBin(b, "raw", file.size(b)))
})

test_that("lastBuildDate is the newest item date when that is later than the floor", {
  a <- withr::local_tempfile(fileext = ".xml")
  writeLines(feed_xml("Mon, 07 Dec 2026 22:41:57 GMT",
                      c(item("Sat, 05 Dec 2026 00:00:00 GMT"),
                        item("Sat, 12 Dec 2026 00:00:00 GMT"))), a)
  feed_normalize(a, floor = as.Date("2026-12-07"))
  expect_true(any(grepl("<lastBuildDate>Sat, 12 Dec 2026 00:00:00 GMT</lastBuildDate>",
                        readLines(a), fixed = TRUE)))
})

test_that("a feed without lastBuildDate is left alone", {
  a <- withr::local_tempfile(fileext = ".xml")
  writeLines(c("<rss>", "</rss>"), a)
  feed_normalize(a, floor = as.Date("2026-12-07"))
  expect_equal(readLines(a), c("<rss>", "</rss>"))
})
