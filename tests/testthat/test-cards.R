root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
source(file.path(root, "scripts", "til_lib.R"), chdir = FALSE)
source(file.path(root, "scripts", "card_lib.R"), chdir = FALSE)

json <- function(x) jsonlite::toJSON(x, auto_unbox = TRUE)
cm <- function(date, login = "someone", type = "User", name = "Some One") {
  list(author = list(login = login, type = type),
       commit = list(author = list(name = name),
                     committer = list(date = date)))
}
fake <- function(routes) {
  function(url) {
    for (pat in names(routes)) {
      if (grepl(pat, url)) return(routes[[pat]])
    }
    list(status = 404L, body = "")
  }
}
repo_routes <- function(commits, branch = "main") {
  list("repos/o/r$" = list(status = 200L, body = json(list(default_branch = branch))),
       "repos/o/r/commits" = list(status = 200L, body = json(commits)))
}

test_that("a newer bot commit is skipped: the last human date is used", {
  commits <- list(cm("2026-12-07T18:00:00Z", "actions-user", "User", "GitHub Action"),
                  cm("2026-12-06T10:00:00Z", "dependabot[bot]", "Bot", "dependabot[bot]"),
                  cm("2026-11-21T09:00:00Z"),
                  cm("2026-11-04T09:00:00Z"))
  d <- card_last_human_commit("o/r", fake(repo_routes(commits)))
  expect_equal(d, "2026-11-21")
})

test_that("only bot commits means no date, not a bot date", {
  commits <- list(cm("2026-12-07T18:00:00Z", "actions-user", "User", "GitHub Action"))
  expect_true(is.na(card_last_human_commit("o/r", fake(repo_routes(commits)))))
})

test_that("a failed fetch keeps the previous csv value rather than guessing", {
  csv <- withr::local_tempfile(fileext = ".csv")
  utils::write.csv(data.frame(repo = "o/r", last_human_commit = "2026-10-20",
                              as_of = "2026-12-06"), csv, row.names = FALSE)
  card_dates_update(csv, "o/r", fake(list()), as_of = as.Date("2026-12-07"))
  d <- utils::read.csv(csv, stringsAsFactors = FALSE)
  expect_equal(d$last_human_commit, "2026-10-20")
  # and a successful fetch replaces it
  card_dates_update(csv, "o/r", fake(repo_routes(list(cm("2026-12-05T10:00:00Z")))),
                    as_of = as.Date("2026-12-07"))
  d <- utils::read.csv(csv, stringsAsFactors = FALSE)
  expect_equal(d$last_human_commit, "2026-12-05")
  expect_equal(d$as_of, "2026-12-07")
})

src_cards <- c(
  "### [alpha](https://example.org/alpha/) - A", "", "- one", "",
  "### [beta](https://example.org/beta/) - B", "", "- two", "",
  "### [gamma](https://example.org/gamma/) - C", "", "- three", "",
  "### [delta](https://example.org/delta/) - D", "", "- four", "")

build_cards <- function(dates) {
  src <- withr::local_tempfile(fileext = ".md")
  csv <- withr::local_tempfile(fileext = ".csv")
  out <- withr::local_tempfile(fileext = ".md")
  writeLines(src_cards, src)
  utils::write.csv(data.frame(repo = paste0("o/", names(dates)),
                              last_human_commit = unlist(dates),
                              as_of = "2026-12-07"), csv, row.names = FALSE)
  cards_build(src, csv, out)
  readLines(out)
}

card_names <- function(lines) {
  sub("^### \\[([a-z]+)\\].*$", "\\1", grep("^### ", lines, value = TRUE))
}

test_that("cards are sorted by last human commit, newest first", {
  out <- build_cards(list(alpha = "2026-11-20", beta = "2026-12-05", gamma = "2026-12-02",
                          delta = "2026-12-03"))
  expect_equal(card_names(out), c("beta", "delta", "gamma", "alpha"))
  expect_true(any(grepl("Last updated: 2026-12-05", out, fixed = TRUE)))
})

test_that("cards older than the cutoff go under Earlier work; unknown dates too", {
  out <- build_cards(list(alpha = "2026-12-05", beta = "2026-08-04", gamma = "2026-02-23",
                          delta = NA_character_))
  i_earlier <- grep("^## Earlier work", out)
  expect_length(i_earlier, 1L)
  before <- out[seq_len(i_earlier - 1L)]
  after <- out[-seq_len(i_earlier)]
  expect_equal(card_names(before), "alpha")
  expect_setequal(card_names(after), c("beta", "gamma", "delta"))
})

test_that("no Earlier work heading when every card is recent", {
  out <- build_cards(list(alpha = "2026-12-05", beta = "2026-12-04", gamma = "2026-12-03",
                          delta = "2026-12-02"))
  expect_false(any(grepl("^## Earlier work", out)))
})

test_that("the build is deterministic: same inputs, identical output", {
  dates <- list(alpha = "2026-11-20", beta = "2026-12-05", gamma = "2026-02-23", delta = "2026-12-03")
  expect_identical(build_cards(dates), build_cards(dates))
})

test_that("card text is preserved verbatim", {
  out <- build_cards(list(alpha = "2026-12-05", beta = "2026-12-04", gamma = "2026-12-03",
                          delta = "2026-12-02"))
  expect_true(all(c("- one", "- two", "- three", "- four") %in% out))
})

test_that("the committed _cards.md equals a rebuild from cards/cards.md and the csv", {
  out <- withr::local_tempfile(fileext = ".md")
  cards_build(file.path(root, "cards", "cards.md"),
              file.path(root, "data", "card_dates.csv"), out)
  expect_identical(readLines(out), readLines(file.path(root, "_cards.md")))
})

test_that("every card in cards.md has a row in data/card_dates.csv", {
  src <- readLines(file.path(root, "cards", "cards.md"))
  names_ <- sub("^### \\[([^]]+)\\].*$", "\\1", grep("^### \\[", src, value = TRUE))
  d <- card_read_dates(file.path(root, "data", "card_dates.csv"))
  expect_true(all(names_ %in% sub("^.*/", "", d$repo)))
})
