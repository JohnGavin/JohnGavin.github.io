### [historical](https://johngavin.github.io/historical/) — Historical Finance Database

*Last updated: 2026-12-07*

- **Multi-asset coverage** spanning equities (FAANG, S&P 500), crypto (major coins, stablecoins), macro (rates, yield curve, credit spreads, VIX), and Fama-French factors
- **Targets pipeline + DuckDB/Parquet** for fast analytics on decades of daily data, fully reproducible with Nix
- **11 interactive dashboards** covering per-asset-class dataset coverage, a strategy leaderboard with equity curves and bootstrap confidence intervals, and 155 years of equity-premium evidence across 18 countries

[GitHub](https://github.com/JohnGavin/historical) | [Leaderboard](https://johngavin.github.io/historical/leaderboard.html) | [Evidence & Context](https://johngavin.github.io/historical/evidence.html)

**Start here:** [Strategy Leaderboard](https://johngavin.github.io/historical/leaderboard.html) — rankings, equity curves, and feature importance across all 6 strategies, with a transposed metrics table, bootstrap-CI table, monthly-returns heatmap, and correlation matrix.

### [tess-transit-search](https://claude.ai/artifact/JuvD1D6XtviczaW8a5ScVQ) — Transit Search on TESS Light Curves (Research Prototype)

*Last updated: 2026-12-07*

- **Periodic-dip search** in public brightness measurements of stars from NASA's TESS space telescope (Transiting Exoplanet Survey Satellite), with statistical vetting against a noise-only control
- **Drill-down dashboard** for browsing candidate signals star by star, with a glossary and FAQ that explain each technical term
- **Reproducible R, targets and Nix pipeline** with numbered plans written before the code; no detection is claimed, and the signals found so far are candidates awaiting a confirming test

[GitHub](https://github.com/JohnGavin/tess-transit-search) | [Dashboard](https://claude.ai/artifact/JuvD1D6XtviczaW8a5ScVQ)

### [irishbuoys](https://johngavin.github.io/irishbuoys/) — Irish Weather Buoy Network Analysis

*Last updated: 2026-11-21*

- **Live marine data** from 6 Irish coastal buoys via ERDDAP, with DuckDB-backed storage for fast analytics on millions of rows
- **Predictive wave models** using Random Forest, with interactive dashboards and automated weekly data updates
- **Fully reproducible** with Nix — one command (`./default.sh`) gives you every dependency, every time

[GitHub](https://github.com/JohnGavin/irishbuoys) | [Documentation](https://johngavin.github.io/irishbuoys/) | [r-universe](https://johngavin.r-universe.dev/irishbuoys)

### [micromort](https://johngavin.github.io/micromort/) — Curated Micromort and Microlife Risk Datasets

*Last updated: 2026-11-08*

- **Atomic risk decomposition** breaking composite activities into individual risk components with hedgeability analysis
- **Interactive dashboards** for risk comparison, lifestyle tradeoffs, and "Which is riskier?" quizzes
- **91 common activities** with micromort values, cross-referenced against medical, transport, and lifestyle categories

[GitHub](https://github.com/JohnGavin/micromort) | [Documentation](https://johngavin.github.io/micromort/) | [r-universe](https://johngavin.r-universe.dev/micromort)

### [urban_planning](https://johngavin.github.io/urban_planning/) — TU Wien Raumplanung Reihungstest Study Dashboard

*Last updated: 2026-10-06*

- **Exam preparation template** for the [Bachelor Raumplanung und Raumordnung](https://www.tuwien.at/en/studies/studies/bachelor-programmes/urban-and-regional-planning) entrance exam at TU Wien (Reihungstest, 10 July 2026)
- **Fork-and-customise workflow** via [Claude Cowork](https://claude.ai/code) — students paste a single prompt and get their own cloud-backed copy with no programming required
- **Interactive study tooling** with a live demo, designed as a reusable scaffold for any timed-entrance-exam revision

[GitHub](https://github.com/JohnGavin/urban_planning) | [Live demo](https://johngavin.github.io/urban_planning/)

## Earlier work

### [footbet](https://johngavin.github.io/footbet/) — European Football Betting Analytics

*Last updated: 2026-08-04*

- **Sharp odds data** from football-data.co.uk and Pinnacle, covering major European leagues with decades of match history
- **Poisson and Dixon-Coles models** for match outcome prediction, with Kelly criterion staking for bankroll management
- **End-to-end workflow** from data cleaning through EDA to model fitting and betting strategy, documented as vignettes

[GitHub](https://github.com/JohnGavin/footbet) | [Documentation](https://johngavin.github.io/footbet/) | [Articles](https://johngavin.github.io/footbet/articles/index.html)

**Start here:** [Data Sources & Coverage](https://johngavin.github.io/footbet/articles/data-sources.html) → [EDA](https://johngavin.github.io/footbet/articles/eda.html) → [Models & Betting Strategy](https://johngavin.github.io/footbet/articles/models-betting.html)

### [randomwalk](https://johngavin.github.io/randomwalk/) — Asynchronous Pixel Walking Simulation

*Last updated: 2026-07-12*

- **Fractal pattern generation** through parallel random walk simulations on a grid, with configurable movement neighborhoods and boundary behaviors
- **Parallel processing** with chunked mode for superior collision detection, plus browser-based demos via WebR/Shinylive requiring no installation
- **Interactive Shiny dashboard** for real-time parameter adjustment, with built-in plotting and statistics tracking

[GitHub](https://github.com/JohnGavin/randomwalk) | [Documentation](https://johngavin.github.io/randomwalk/) | [r-universe](https://johngavin.r-universe.dev/randomwalk)

### [millsratio](https://johngavin.github.io/millsratio/) — Mills Ratio Analysis and Tail Thickness

*Last updated: 2026-02-23*

- **Computes and visualises Mills ratios** across probability distributions to reveal fundamental differences in tail behaviour
- **Interactive 12-page dashboard** showing how distributions appear similar centrally but diverge dramatically in the tails
- **Practical analysis tools** for comparing distributions, verifying asymptotic behaviour, and Monte Carlo validation

[GitHub](https://github.com/JohnGavin/millsratio) | [Documentation](https://johngavin.github.io/millsratio/) | [r-universe](https://johngavin.r-universe.dev/millsratio)

