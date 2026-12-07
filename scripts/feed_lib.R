# Make RSS feeds deterministic: Quarto stamps <lastBuildDate> with the wall clock,
# so every render would differ from the last and "docs/ changed" would never be
# false. Replace it with max(newest item pubDate, floor), which depends only on
# committed inputs. Base R only.

feed_rfc822 <- function(d) {
  old <- Sys.getlocale("LC_TIME")
  on.exit(Sys.setlocale("LC_TIME", old), add = TRUE)
  Sys.setlocale("LC_TIME", "C")
  format(as.POSIXct(d, tz = "UTC"), "%a, %d %b %Y %H:%M:%S GMT", tz = "UTC")
}

feed_parse_rfc822 <- function(x) {
  old <- Sys.getlocale("LC_TIME")
  on.exit(Sys.setlocale("LC_TIME", old), add = TRUE)
  Sys.setlocale("LC_TIME", "C")
  as.POSIXct(x, format = "%a, %d %b %Y %H:%M:%S", tz = "UTC")
}

feed_normalize <- function(path, floor) {
  lines <- readLines(path, warn = FALSE)
  i <- grep("<lastBuildDate>.*</lastBuildDate>", lines)
  if (length(i) == 0L) return(invisible(FALSE))
  pubs <- sub(".*<pubDate>(.*)</pubDate>.*", "\\1", grep("<pubDate>", lines, value = TRUE))
  stamp <- as.POSIXct(format(floor, "%Y-%m-%d"), tz = "UTC")
  if (length(pubs) > 0L) {
    newest <- max(feed_parse_rfc822(pubs), na.rm = TRUE)
    if (is.finite(newest) && newest > stamp) stamp <- newest
  }
  lines[i] <- sub("<lastBuildDate>.*</lastBuildDate>",
                  paste0("<lastBuildDate>", feed_rfc822(stamp), "</lastBuildDate>"),
                  lines[i])
  writeLines(lines, path)
  invisible(TRUE)
}
