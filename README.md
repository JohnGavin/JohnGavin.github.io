# johngavin.github.io

Personal site, built with Quarto and served by GitHub Pages from `master:/docs`.
Rendered output is committed, so a content change is live only when a pull request that contains the re-rendered `docs/` is merged.

## What is here

| Path | Purpose |
|---|---|
| `index.qmd` | Home page: a "Recently" listing of the three newest published TILs, then the project cards |
| `cards/cards.md` | Source text of the project cards (hand-written) |
| `_cards.md` | Generated card list, sorted by last human commit (do not edit; see below) |
| `data/card_dates.csv` | Last human commit per repo, refreshed weekly; the render reads only this file |
| `til/` | TIL posts: `til/<project>/YYYY-MM-DD-slug.qmd`, one listing and feed at `til/index.qmd` |
| `til/projects.txt` | Allow-list of public repos TILs and cards may draw from |
| `scripts/` | Drafting, gate, card and feed scripts (R) |
| `tests/testthat/` | Tests for all of the above |
| `.github/workflows/` | `til-weekly.yml` (drafts a PR) and `til-render.yml` (re-renders and gates TIL PRs) |

## TIL posts

A TIL ("today I learned") is 60 to 120 words: one lesson, why it matters, and a link.
Front matter: `title` ("TIL: ..."), `date`, `categories: [<project>]`, `source:` (one public URL), `draft`.
A post with `draft: true` is not rendered at all (`draft-mode: gone`).

## Weekly flow

1. `til-weekly.yml` runs on Mondays (or by hand). It reads `til/projects.txt` and refuses any repo that the anonymous GitHub API does not report as public.
2. It writes draft stubs from the last 7 days of merged pull requests, closed issues and CHANGELOG additions, refreshes `data/card_dates.csv`, re-renders the site, and runs the gate.
3. If the gate passes it pushes branch `til/weekly` and opens one pull request. It never pushes to `master`.
4. You edit the stubs (replace the `LESSON:` line), set `draft: false` on the ones to publish, delete the rest, and merge. The merge is the publish.

While a TIL pull request is open the job only adds new stubs to its branch; it never rewrites or removes a file you edited.
`til-render.yml` re-renders `docs/` on `til/*` pull requests and commits it back only when it changed.
Runs started by the bot's own push do not trigger other workflows: push one edit to the branch, or approve the run, to get the check on the pull request.

## The gate

`Rscript scripts/til_gate.R` runs over `til/**/*.qmd`, `docs/til/**` and `docs/search.json`. It blocks on:

- generic private-data patterns (phone numbers, email addresses, IBANs, postcodes, home-directory paths, private IPs, key and token shapes);
- a `source:` URL that does not return 200 to an unauthenticated request;
- a repo name or category that is not on `til/projects.txt`;
- a published post that still has the `LESSON:` placeholder.

Exit codes: 0 pass, 1 fail, 3 could not decide (network trouble, empty allow-list, missing render).
Output names the rule and file, never the matched text.

CI has no private term list. Before pushing by hand, also run a private-term scanner by pointing `TIL_EXTRA_SCANNER` at a script that accepts `--paths FILE...`.

## Project cards

A card is added only for a project that has at least one published TIL; the gate warns (it does not block) when a card has none.
Cards are ordered by the last non-bot commit on the repo's default branch and show it as "Last updated".
A card with no human commit for `CARD_EARLIER_DAYS` days (90, in `scripts/card_lib.R`) moves under "Earlier work".
To change card text, edit `cards/cards.md` and render; `_cards.md` is rebuilt by a pre-render step.

## Build and test

```sh
quarto render                                          # needs Quarto 1.8.26
Rscript -e 'testthat::test_dir("tests/testthat")'      # needs jsonlite, yaml, cli, withr, testthat
```

A local render also runs a dark-mode contrast check through a post-render hook; CI stubs that hook out, so the check runs on local renders only.
