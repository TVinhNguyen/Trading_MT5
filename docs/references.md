# References & Citations

Tài liệu này thay thế các citation placeholder (`citeturn...`) trong `deep-research-report.md` bằng URL chính thức có thể trace lại.

## A. Gold market structure

### Global hubs & volume
- World Gold Council — Global Gold Market overview: https://www.gold.org/about-gold/gold-supply
- WGC Gold Market Primer 2026 (London OTC, US futures, SGE; volume ~US$361bn/day in 2025): https://www.gold.org/goldhub/research
- WGC ETF flows monthly: https://www.gold.org/goldhub/research/gold-etfs-holdings-and-flows
- WGC Gold Demand Trends (quarterly, central bank demand): https://www.gold.org/goldhub/research/gold-demand-trends
- WGC Gold Outlook 2026: https://www.gold.org/goldhub/research/gold-outlook-2026

### LBMA (London OTC benchmark)
- LBMA Gold Price (auction 10:30 & 15:00 London time): https://www.lbma.org.uk/prices-and-data/lbma-precious-metal-prices
- LBMA Trade Data: https://www.lbma.org.uk/prices-and-data/trade-data

### CME / COMEX (futures)
- CME Gold Futures (GC): https://www.cmegroup.com/markets/metals/precious/gold.html
- CME CVOL (Gold) — implied 30-day vol, live streaming every 15s: https://www.cmegroup.com/market-data/cme-group-volatility-indexes.html
- CME FedWatch (Fed funds futures implied path): https://www.cmegroup.com/markets/interest-rates/cme-fedwatch-tool.html

### Shanghai Gold Exchange
- SGE official: https://www.sge.com.cn/

## B. Macro / monetary policy data

### Federal Reserve
- FOMC calendar (8 meetings/year, minutes ~3 weeks post-meeting): https://www.federalreserve.gov/monetarypolicy/fomccalendars.htm
- Summary of Economic Projections (SEP / dot plot): https://www.federalreserve.gov/monetarypolicy/fomccalendars.htm
- H.15 Selected Interest Rates: https://www.federalreserve.gov/releases/h15/
- H.10 Foreign Exchange Rates (USD indexes): https://www.federalreserve.gov/releases/h10/

### Treasury / yields
- Treasury Real Yield Curve Rates (TIPS-derived): https://home.treasury.gov/policy-issues/financing-the-government/interest-rate-statistics
- Treasury Auction Schedule: https://www.treasurydirect.gov/auctions/auction-calendar/
- Quarterly Refunding (QRA): https://home.treasury.gov/policy-issues/financing-the-government/quarterly-refunding

### BLS (Bureau of Labor Statistics)
- BLS release schedule: https://www.bls.gov/schedule/
- CPI: https://www.bls.gov/cpi/
- PPI: https://www.bls.gov/ppi/
- Employment Situation (NFP): https://www.bls.gov/news.release/empsit.toc.htm

### BEA (Bureau of Economic Analysis)
- BEA release schedule: https://www.bea.gov/news/schedule
- GDP: https://www.bea.gov/data/gdp/gross-domestic-product
- Personal Income & Outlays (Core PCE): https://www.bea.gov/data/income-saving/personal-income

### Census Bureau
- Retail Sales (Advance Monthly): https://www.census.gov/retail/marts/www/timeseries.html

### Federal Reserve research / FRED
- FRED API: https://fred.stlouisfed.org/docs/api/fred/

## C. Positioning data

### CFTC
- COT (Commitments of Traders) — Friday 3:30pm ET, data from prior Tuesday: https://www.cftc.gov/MarketReports/CommitmentsofTraders/index.htm
- COT Release Schedule: https://www.cftc.gov/MarketReports/CommitmentsofTraders/ReleaseSchedule/index.htm
- COT About: https://www.cftc.gov/MarketReports/CommitmentsofTraders/AbouttheCOTReports/index.htm

### CFTC enforcement (spoofing precedents in precious metals)
- CFTC Press Releases: https://www.cftc.gov/PressRoom/PressReleases

## D. Market microstructure & macro research

### BIS (Bank for International Settlements)
- BIS Quarterly Review (FX microstructure, HFT, gold cross-currents): https://www.bis.org/publ/qtrpdf/
- BIS Triennial FX Survey: https://www.bis.org/statistics/rpfx.htm
- BIS on algorithmic trading and FX fragmentation: https://www.bis.org/publ/work893.htm

### IMF
- IMF COFER (official reserve composition): https://data.imf.org/cofer

## E. Methods & academic references

### Lopez de Prado — meta-labeling & validation
- "Advances in Financial Machine Learning" (Wiley, 2018) — book
- Meta-Labeling Wikipedia: https://en.wikipedia.org/wiki/Meta-Labeling
- Hudson & Thames — Does Meta-Labeling Add to Signal Efficacy?: https://hudsonthames.org/does-meta-labeling-add-to-signal-efficacy-triple-barrier-method/
- Hudson & Thames working paper PDF: https://hudsonthames.org/wp-content/uploads/2022/04/Does-Meta-Labeling-Add-to-Signal-Efficacy.pdf

### Bailey & López de Prado — DSR / PBO / PSR
- The Deflated Sharpe Ratio (paper): https://www.davidhbailey.com/dhbpapers/deflated-sharpe.pdf
- SSRN: https://papers.ssrn.com/sol3/papers.cfm?abstract_id=2460551
- DSR Wikipedia: https://en.wikipedia.org/wiki/Deflated_sharpe_ratio
- "How to Use the Sharpe Ratio" (López de Prado, Lipton, Zoonekynd): https://papers.ssrn.com/sol3/papers.cfm?abstract_id=5520741

### CPCV (Combinatorial Purged Cross-Validation)
- Backtest overfitting comparison (ScienceDirect 2024): https://www.sciencedirect.com/science/article/abs/pii/S0950705124011110
- Walk-Forward Validation for Microstructure (arxiv 2025): https://arxiv.org/html/2512.12924v1

## F. ML / deep learning for gold (2025 research)

- LSTM-Transformer-XGBoost framework for gold (Springer 2025): https://link.springer.com/article/10.1007/s44163-025-00464-w
- CNN-Bi-LSTM gold price prediction (PLoS ONE): https://journals.plos.org/plosone/article/file?type=printable&id=10.1371/journal.pone.0298426
- XAUUSD Deep Learning + Bayesian/GWO/GA HPO: https://www.researchgate.net/publication/394163423_XAUUSD_Price_Prediction_Using_Deep_Learning_Hyperparameter_Optimization_with_Bayesian_Grey-Wolf_and_Genetic_Algorithms
- Forecasting gold price using ML methodologies (ScienceDirect): https://www.sciencedirect.com/science/article/abs/pii/S0960077923009803

## G. HMM regime detection

- HMM-Based Market Regime Detection with RL (IDS 2025): https://www.cloud-conf.net/datasec/2025/proceedings/pdfs/IDS2025-3SVVEmiJ6JbFRviTl4Otnv/966100a067/966100a067.pdf
- hmmlearn library: https://hmmlearn.readthedocs.io/
- ruptures (change point detection): https://centre-borelli.github.io/ruptures-docs/

## H. RL for trading

- Risk-Aware PPO for Time-Series Trading (2025): https://journals.sagepub.com/doi/10.1177/15741702251398696
- Algorithmic Trading Execution A3C-LSTM (2025 ACM): https://dl.acm.org/doi/full/10.1145/3788910.3788936
- DQN MARL for Stock Trading: https://arxiv.org/pdf/2505.03949

## I. Tech stack references

- Prefect 3.0 GA announcement (Sept 3, 2024): https://www.prefect.io/blog/prefect-3-generally-available-september-3
- Prefect 3.x docs: https://docs.prefect.io/v3/
- TimescaleDB: https://docs.timescale.com/
- TA-Lib: https://ta-lib.org/
- LightGBM: https://lightgbm.readthedocs.io/
- PyTorch: https://pytorch.org/docs/

## J. Industry reports & outlooks (2025–2026)

- WGC Gold ETF Flows monthly: https://www.gold.org/goldhub/research/gold-etfs-holdings-and-flows
- SSGA Gold 2026 Outlook: https://www.ssga.com/us/en/intermediary/insights/gold-2026-outlook-can-the-structural-bull-cycle-continue-to-5000
- JP Morgan Gold Forecast: https://www.jpmorgan.com/insights/global-research/commodities/gold-prices
- VanEck Gold 2025 Structural Strength: https://www.vaneck.com/us/en/blogs/gold-investing/gold-in-2025-a-new-era-of-structural-strength-and-enduring-appeal/
- Amundi Gold Beyond Records 2025: https://research-center.amundi.com/article/gold-beyond-records

## Cách dùng

- Khi verify claim trong các file `00`–`17`, tìm từ khóa và đối chiếu URL ở đây
- Khi update docs với data mới, cập nhật cả `references.md` với link + as_of date
- Trước khi cite, kiểm tra URL còn live (Fed/BLS/BEA giữ URL ổn định; aggregator có thể đổi)
- Thay placeholder `citeturn...` trong `deep-research-report.md` bằng anchor tới mục tương ứng ở đây
