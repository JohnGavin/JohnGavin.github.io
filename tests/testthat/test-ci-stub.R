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
  expect_equal(default, quarto_postrender())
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
