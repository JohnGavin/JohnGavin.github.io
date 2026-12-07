root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
stub <- file.path(root, "scripts", "ci_stub_contrast.sh")

quarto_postrender <- function() {
  cfg <- yaml::read_yaml(file.path(root, "_quarto.yml"))
  unlist(cfg$project$`post-render`)
}

test_that("the CI stub script exists", {
  expect_true(file.exists(stub))
})

test_that("the stub creates an executable no-op at the path given", {
  target <- file.path(withr::local_tempdir(), "deep", "dir", "contrast.sh")
  status <- system2(stub, env = paste0("CONTRAST_STUB_PATH=", target))
  expect_equal(status, 0L)
  expect_true(file.exists(target))
  expect_true(file.access(target, 1) == 0)
  expect_equal(system2(target), 0L)
})

test_that("the stub default path is the one _quarto.yml post-render names", {
  default <- system2(stub, "--print-default", stdout = TRUE)
  expect_true(default %in% quarto_postrender())
})

test_that("every workflow creates the stub before rendering", {
  wf <- Sys.glob(file.path(root, ".github", "workflows", "*.yml"))
  skip_if(length(wf) == 0, "no workflows yet")
  for (f in wf) {
    txt <- readLines(f)
    i_stub <- grep("ci_stub_contrast.sh", txt, fixed = TRUE)
    i_render <- grep("quarto render", txt, fixed = TRUE)
    expect_true(length(i_stub) > 0, info = f)
    expect_true(min(i_stub) < min(i_render), info = f)
  }
})

test_that("every workflow parses and pins every action by a 40-hex commit SHA", {
  wf <- Sys.glob(file.path(root, ".github", "workflows", "*.yml"))
  expect_true(length(wf) >= 2L)
  for (f in wf) {
    expect_no_error(yaml::read_yaml(f))
    uses <- sub("^.*uses:[[:space:]]*", "", grep("uses:", readLines(f), value = TRUE))
    expect_true(all(grepl("@[0-9a-f]{40}([[:space:]]|$)", uses)), info = f)
  }
})

test_that("workflows never push to master and the render job filters on the head", {
  weekly <- paste(readLines(file.path(root, ".github", "workflows", "til-weekly.yml")), collapse = "\n")
  render <- paste(readLines(file.path(root, ".github", "workflows", "til-render.yml")), collapse = "\n")
  expect_false(grepl("push origin master|HEAD:master|--force|push -f", weekly))
  expect_true(grepl("startsWith(github.head_ref, 'til/')", render, fixed = TRUE))
})
