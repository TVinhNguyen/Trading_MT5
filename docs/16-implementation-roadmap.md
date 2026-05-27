# 16 — Implementation Roadmap

## Nguyên tắc

- **Đừng nhảy phase** — value lớn nhất nằm ở Phase 1-3, không phải Phase 5-6
- **Mỗi phase phải pass validation gate** trước khi sang phase sau
- **Vẫn dùng phase trước làm fallback** khi phase sau fail

## Roadmap tổng quan

| Phase | Tên | Thời gian ước tính | Đầu ra |
|---|---|---|---|
| 0 | Infrastructure setup | 1-2 tuần | Dev env, data pipeline foundation |
| 1 | Rule-based MVP | 3-4 tuần | Working signal engine on historical data |
| 2 | Backtesting framework | 2-3 tuần | CPCV + PBO + DSR validation pipeline |
| 3 | Meta-labeling layer | 2-3 tuần | LightGBM meta-labeler integrated |
| 4 | HMM regime detection | 1-2 tuần | Probabilistic regime classifier |
| 5 | Deep learning primary | 3-4 tuần | GRU/Transformer model |
| 6 | Live deployment + monitoring | 2-3 tuần | Shadow → live with safeguards |
| 7+ | Iterate, RL, multi-symbol (optional) | Ongoing | |

**Total to live deployment: ~3-4 tháng** for focused solo developer.

---

## Phase 0 — Infrastructure (Tuần 1-2)

### Goals
Setup dev environment, data ingestion foundation, project skeleton.

### Tasks
- [ ] Create Git repo with structure from [15-tech-stack](./15-tech-stack.md)
- [ ] Setup Docker Compose: TimescaleDB, Redis, MLflow
- [ ] Install Python env (uv + pyproject.toml)
- [ ] Implement Pydantic schemas from [02-data-sources](./02-data-sources.md)
- [ ] Build broker connector (MT5 paper account)
- [ ] Build historical data downloader (5 years M15 XAUUSD)
- [ ] Build FRED API connector cho macro
- [ ] Setup CI/CD (GitHub Actions: lint, type-check, test)
- [ ] Write data quality validation scripts

### Validation gate
- [ ] 5 years XAUUSD M15 bars loaded vào TimescaleDB
- [ ] 5 years macro (yields, USD, VIX) loaded
- [ ] Data quality checks all pass
- [ ] Can query: "give me bars + macro for Jan 2024" in < 1s

### Deliverables
- Working dev environment
- `make ingest-historical` command
- Initial test suite (10+ tests)

---

## Phase 1 — Rule-based MVP (Tuần 3-6)

### Goals
End-to-end rule-based signal engine that produces BUY/SELL/WAIT signals on historical data.

### Tasks
- [ ] Implement feature builders ([03-feature-engineering](./03-feature-engineering.md))
  - [ ] Price features
  - [ ] TA features (EMA, ADX, RSI, MACD, BB, ATR)
  - [ ] Time/session features
  - [ ] Microstructure proxies (spread from broker, volume)
- [ ] Implement rule-based regime classifier ([04-regime-detection](./04-regime-detection.md#approach-1--rule-based-phase-1))
- [ ] Implement technical setups ([05-technical-signals](./05-technical-signals.md))
  - [ ] T1: EMA pullback
  - [ ] T2: Breakout retest
  - [ ] R1: BB extreme fade
  - [ ] E1: Post-news retest
- [ ] Implement macro layer ([06-macro-layer](./06-macro-layer.md))
- [ ] Implement event calendar + blackouts ([12-event-handling](./12-event-handling.md))
- [ ] Implement signal fusion ([10-signal-fusion-decision](./10-signal-fusion-decision.md))
- [ ] Implement risk engine ([11-risk-management](./11-risk-management.md))
- [ ] Generate signals on 2 years out-of-sample data
- [ ] Compute basic metrics (Sharpe, win rate, max DD)

### Validation gate
- [ ] Signal engine runs end-to-end on historical data without error
- [ ] OOS Sharpe > 0.5 (low bar, just sanity check)
- [ ] Max DD < 25%
- [ ] Signals are explainable (reason breakdown works)
- [ ] Signal frequency reasonable (5-20/week)

### Deliverables
- `make run-backtest` command
- Signal export to CSV/Parquet
- Initial Streamlit dashboard showing equity curve

---

## Phase 2 — Backtesting framework (Tuần 7-9)

### Goals
Replace simple backtest with proper validation: WFA + CPCV + PBO + DSR.

### Tasks
- [ ] Implement realistic backtest engine
  - [ ] Spread modeling (time-of-day aware)
  - [ ] Slippage modeling
  - [ ] Commission
  - [ ] Partial fills
  - [ ] Multiple exit logic (TP1 partial, trail)
- [ ] Implement Walk-Forward Analysis
- [ ] Implement CPCV
- [ ] Implement PBO calculation
- [ ] Implement Deflated Sharpe Ratio
- [ ] Implement Monte Carlo bootstrap
- [ ] Implement stress test scenarios
- [ ] Build standardized backtest report template

### Validation gate
- [ ] Walk-forward over 5 years
- [ ] CPCV with ≥ 10 folds
- [ ] PBO computed
- [ ] DSR computed
- [ ] Stress tests run
- [ ] All Phase 1 setups validated through this framework

### Decision point
After Phase 2, review results:
- If Phase 1 strategy has DSR > 0.95 + PBO < 0.4 → **eligible for Phase 6 (live)**
- If not → proceed to Phase 3 to improve

### Deliverables
- Full backtest report YAML
- Comparison: each setup individual vs combined
- Per-regime metrics

---

## Phase 3 — Meta-labeling (Tuần 10-12)

### Goals
Add meta-labeler to filter weak signals → higher precision, fewer trades.

### Tasks
- [ ] Implement Triple Barrier labeling ([09-meta-labeling](./09-meta-labeling.md))
- [ ] Build training dataset from Phase 1 signals
- [ ] Implement sample weights (uniqueness)
- [ ] Train LightGBM meta-labeler with TimeSeriesSplit
- [ ] Hyperparameter tune with Optuna
- [ ] Integrate meta-labeler into signal pipeline
- [ ] A/B compare: with vs without meta-labeler
- [ ] Tune threshold to optimize expectancy
- [ ] Re-run full validation (CPCV + PBO + DSR)

### Validation gate
- [ ] Meta-labeler precision > Phase 1 baseline
- [ ] Combined Sharpe > Phase 1 Sharpe
- [ ] PBO not worse than Phase 1
- [ ] DSR improved
- [ ] Trade count reduced 30-50%

### Deliverables
- Meta-labeler model in MLflow
- A/B comparison report
- Updated signal engine

---

## Phase 4 — HMM regime detection (Tuần 13-14)

### Goals
Replace rule-based regime with probabilistic HMM.

### Tasks
- [ ] Prepare observation vectors (returns, vol, USD, real yield, spread)
- [ ] Train HMM with 3-4 states using hmmlearn
- [ ] Validate state interpretability (label states)
- [ ] Implement online inference
- [ ] Build ensemble: rule + HMM
- [ ] Compare regime stability metric
- [ ] Re-run validation with ensemble regime

### Validation gate
- [ ] HMM states interpretable
- [ ] Regime transitions smoother than rule-based
- [ ] Strategy metrics ≥ Phase 3 (HMM should not hurt)
- [ ] PBO not increased

### Deliverables
- HMM model in MLflow with retraining job
- Regime probability time series
- Updated regime classifier in fusion layer

---

## Phase 5 — Deep learning primary (Tuần 15-18)

### Goals
Add GRU/LSTM primary model to complement (not replace) rule-based.

### Tasks
- [ ] Prepare sequence dataset (window=32, features ~80)
- [ ] Build GRU baseline ([08-ml-models](./08-ml-models.md#recommended-baseline-gru--bayesian-hpo))
- [ ] Bayesian hyperparameter optimization
- [ ] Train with class weighting
- [ ] Implement Champion-Challenger framework
- [ ] Integrate into signal fusion (blend with rule)
- [ ] Shadow mode test 30 days
- [ ] Re-run full validation

### Optional in Phase 5
- [ ] Try LSTM-Transformer hybrid (only if GRU underperforms)
- [ ] Try LSTM-Autoencoder for anomaly detection

### Validation gate
- [ ] GRU OOS performance ≥ rule-based
- [ ] Shadow mode 30 days metrics ≥ 70% of backtest expectation
- [ ] Inference latency < 200ms p99
- [ ] No catastrophic edge cases

### Deliverables
- GRU model in MLflow
- A/B vs rule-only
- Champion-Challenger framework

---

## Phase 6 — Live deployment (Tuần 19-21)

### Goals
Move from backtest/shadow to actual live trading with small capital.

### Tasks
- [ ] Build production deployment (Docker + systemd or k8s)
- [ ] Setup monitoring (Prometheus + Grafana)
- [ ] Setup alerting (PagerDuty, Telegram bot)
- [ ] Implement emergency shutdown procedures
- [ ] 30+ days additional paper trading on production env
- [ ] Documentation: runbook, rollback procedure
- [ ] Go-live checklist (see [13-backtesting-validation](./13-backtesting-validation.md#deployment-gate))
- [ ] Start with 5% of trading capital
- [ ] Monitor daily for 2 weeks
- [ ] Scale to 25% if metrics aligned

### Validation gate (continuous)
- [ ] All Go-Live checklist items completed
- [ ] Daily metrics review automated
- [ ] Degradation detection working
- [ ] Manual override tested
- [ ] Backup plan documented

### Deliverables
- Production deployment
- Monitoring dashboards
- Runbook
- 30-day live performance report

---

## Phase 7+ — Iteration & Extensions (Ongoing)

### Possible extensions

| Extension | Effort | Value |
|---|---|---|
| Multi-timeframe ensemble (M15 + H1 + H4 signals) | Medium | High |
| Reinforcement Learning for position sizing | High | Medium |
| News sentiment integration | Low-Medium | Medium |
| Multi-broker arbitrage | Medium | Low (regulatory) |
| Multi-symbol (Silver, Platinum) | Medium | Medium |
| Options strategies overlay | High | High |
| Mobile app for signal viewing | Medium | Low |
| Backtest as a service (SaaS) | High | High (if commercial) |

---

## Ongoing maintenance

### Weekly
- Review live performance vs backtest expectation
- Check feature drift alerts
- Review trade-by-trade for anomalies

### Monthly
- Retrain meta-labeler with latest data
- Update HMM
- Review event calendar for next month, add new events

### Quarterly
- Retrain primary ML model
- Re-validate full pipeline with CPCV
- Review and update rules based on regime changes
- Update documentation

### Yearly
- Major architecture review
- Consider new techniques from recent research
- Audit risk management defaults vs realized

---

## Risk milestones

Stop and reconsider if:
- Phase 1 OOS Sharpe < 0
- Phase 2 PBO > 0.6
- Phase 3 meta-labeler doesn't improve
- Phase 5 deep model worse than rule-based after 3 retraining attempts
- Phase 6 live drawdown > 50% of backtest max DD in first month

These are signals that the strategy thesis may be wrong, not just implementation issues.

---

## Single-developer time budget

If working 20 hrs/week:

| Phase | Weeks | Hours |
|---|---|---|
| 0 | 2 | 40 |
| 1 | 4 | 80 |
| 2 | 3 | 60 |
| 3 | 3 | 60 |
| 4 | 2 | 40 |
| 5 | 4 | 80 |
| 6 | 3 | 60 |
| **Total to live** | **21 weeks** | **420 hours** |

Full-time: ~10-12 weeks to live deployment.

---

## Anti-patterns to avoid

- ❌ "Let me start with Transformer" — start with rules
- ❌ Skip backtesting framework, jump to ML
- ❌ Live before shadow mode
- ❌ Live with full capital before small allocation
- ❌ No monitoring → silent degradation
- ❌ No rollback plan
- ❌ "Let me add 5 more features" instead of validating current ones
- ❌ Premature multi-symbol expansion
