# 13 — Backtesting & Validation

## Triết lý

> "Backtest đẹp trên giấy không phải bằng chứng strategy hoạt động — chỉ là điều kiện cần."

Mục tiêu: validate strategy theo cách giảm thiểu **backtest overfitting** và đo lường confidence rằng performance sẽ giữ ở live.

## Common pitfalls phải tránh

| Pitfall | Cách phòng |
|---|---|
| Lookahead bias | Strict time-ordered features, `.shift(1)` |
| Survivorship bias | Include delisted/inactive periods nếu có |
| Selection bias | Track tất cả strategies tested, not just winners |
| Overfitting | CPCV + PBO + Deflated Sharpe |
| Data snooping | Pre-register hypothesis, không tweak sau khi thấy result |
| Optimistic costs | Use realistic spread, slippage, commission |
| Optimistic fills | Limit orders may not fill at touch |
| Regime confounding | Test on out-of-sample periods covering ≥ 2 regimes |
| Train-test contamination | Purge & embargo cross-validation |

## Validation framework hierarchy

```
Level 0: In-sample fit (just to check model trains)
Level 1: Simple train/test split (only for first sanity check)
Level 2: Walk-Forward Analysis (baseline)
Level 3: Combinatorial Purged Cross-Validation (CPCV)
Level 4: PBO + Deflated Sharpe Ratio (statistical significance)
Level 5: Out-of-distribution stress test (different regime)
Level 6: Paper trading live (shadow mode)
Level 7: Small live allocation
Level 8: Full deployment
```

Không deploy nếu chưa qua Level 4 + 6 ít nhất.

## Walk-Forward Analysis

### Cấu trúc

```
[----Train 12m----][--Test 3m--]
       [----Train 12m----][--Test 3m--]
              [----Train 12m----][--Test 3m--]
                     ...
```

```python
def walk_forward_analysis(strategy_fn, data, train_months=12, test_months=3,
                          step_months=3, embargo_bars=24):
    """
    embargo_bars: gap (in bars) between train_end and test_start to prevent
                  label leakage when triple-barrier horizons span the boundary.
    """
    results = []
    start_date = data.index.min()
    end_date = data.index.max()

    current = start_date
    while current + relativedelta(months=train_months + test_months) <= end_date:
        train_end = current + relativedelta(months=train_months)
        # Embargo: skip `embargo_bars` after train_end before test starts.
        train_end_idx = data.index.get_indexer([train_end], method='nearest')[0]
        test_start_idx = train_end_idx + embargo_bars
        if test_start_idx >= len(data.index):
            break
        test_start = data.index[test_start_idx]
        test_end = test_start + relativedelta(months=test_months)

        # Half-open intervals to avoid shared endpoint leakage.
        # pandas .loc[] is inclusive on both ends, so use boolean masks.
        train_data = data.loc[(data.index >= current) & (data.index < train_end)]
        test_data  = data.loc[(data.index >= test_start) & (data.index < test_end)]

        # Train only on train_data, never peeking at test_data.
        params = strategy_fn.fit(train_data)

        # Out-of-sample evaluation
        oos_trades = strategy_fn.predict(test_data, params)
        results.append({
            'train_start': current, 'train_end': train_end,
            'test_start': test_start, 'test_end': test_end,
            'trades': oos_trades,
            'metrics': compute_metrics(oos_trades),
        })

        current += relativedelta(months=step_months)

    return aggregate_results(results)
```

### Performance decay rate

Sau WFA, kiểm tra **performance decay** giữa in-sample và out-of-sample:

```python
def decay_rate(is_metrics, oos_metrics):
    return {
        'sharpe_decay': (is_metrics['sharpe'] - oos_metrics['sharpe']) / is_metrics['sharpe'],
        'win_rate_decay': (is_metrics['win_rate'] - oos_metrics['win_rate']) / is_metrics['win_rate'],
        'profit_factor_decay': (is_metrics['pf'] - oos_metrics['pf']) / is_metrics['pf'],
    }
```

**Red flag:** decay > 40% → strategy overfit.

## Combinatorial Purged Cross-Validation (CPCV)

Per Lopez de Prado, CPCV outperforms WFA cho ML strategies. Implementation:

### Concept
- Split time series vào N folds
- Tạo k-of-N combinations làm test set
- Apply **purging** (remove training samples overlapping with test horizon)
- Apply **embargo** (gap between train and test to prevent leakage)

### Implementation sketch

```python
from itertools import combinations

def cpcv_splits(n_samples, n_folds=10, n_test_folds=2,
                horizon_bars=24, embargo_bars=10):
    fold_size = n_samples // n_folds
    folds = [(i * fold_size, (i+1) * fold_size) for i in range(n_folds)]

    test_combos = list(combinations(range(n_folds), n_test_folds))

    for combo in test_combos:
        test_idx = []
        for f in combo:
            test_idx.extend(range(folds[f][0], folds[f][1]))

        # Purge: remove training samples whose horizon overlaps with test
        train_idx = []
        for i in range(n_samples):
            if i in test_idx:
                continue
            # Check overlap
            i_end = i + horizon_bars
            overlaps_test = any(t in range(i, i_end) for t in test_idx)
            if not overlaps_test:
                # Check embargo
                near_test = any(abs(i - t) < embargo_bars for t in test_idx)
                if not near_test:
                    train_idx.append(i)

        yield np.array(train_idx), np.array(test_idx)
```

### Aggregate metrics

```python
def cpcv_run(model, X, y, **kwargs):
    paths = []
    for train_idx, test_idx in cpcv_splits(len(X), **kwargs):
        model.fit(X[train_idx], y[train_idx])
        preds = model.predict(X[test_idx])
        path_returns = simulate_trades(preds, X[test_idx])
        paths.append(path_returns)

    # Get distribution of Sharpe across paths
    sharpes = [path_sharpe(p) for p in paths]
    return {
        'mean_sharpe': np.mean(sharpes),
        'std_sharpe': np.std(sharpes),
        'sharpe_distribution': sharpes,
        'all_paths': paths,
    }
```

## Probability of Backtest Overfitting (PBO)

Lopez de Prado method:

```python
def compute_pbo(performance_matrix):
    """
    performance_matrix: (n_strategies, n_periods) Sharpe per period per strategy.
    Returns PBO ∈ [0, 1]: probability that selected best strategy is below median OOS.
    """
    n_strategies, n_periods = performance_matrix.shape

    # Split periods into IS/OOS halves combinatorially
    all_combos = list(combinations(range(n_periods), n_periods // 2))
    n_overfit = 0
    n_total = len(all_combos)

    for is_periods in all_combos:
        oos_periods = [p for p in range(n_periods) if p not in is_periods]
        is_perf = performance_matrix[:, is_periods].mean(axis=1)
        oos_perf = performance_matrix[:, oos_periods].mean(axis=1)

        # Pick best strategy on IS
        best_strat = np.argmax(is_perf)

        # Check if it's below OOS median
        if oos_perf[best_strat] < np.median(oos_perf):
            n_overfit += 1

    return n_overfit / n_total
```

**Interpretation:**
- PBO < 0.3 → low overfitting risk
- 0.3 ≤ PBO < 0.5 → moderate risk
- PBO ≥ 0.5 → strategy likely overfit

## Deflated Sharpe Ratio (DSR)

Adjusts Sharpe cho selection bias + non-normality.

```python
from scipy.stats import norm

def deflated_sharpe_ratio(sharpe_observed, n_trials, returns):
    """
    sharpe_observed: SR from backtest
    n_trials: number of strategies tried (selection bias)
    returns: actual returns to compute skew/kurt
    """
    n_obs = len(returns)
    skew = stats.skew(returns)
    kurt = stats.kurtosis(returns) + 3  # excess to actual

    # SR(0) = expected max SR under null (no skill)
    emc = 0.5772  # Euler-Mascheroni constant
    sr0_var = (1 - emc) * norm.ppf(1 - 1/n_trials) + emc * norm.ppf(1 - 1/(n_trials * np.e))

    # PSR (probabilistic SR)
    psr_denom = np.sqrt(
        (1 - skew * sharpe_observed + ((kurt - 1) / 4) * sharpe_observed**2) / (n_obs - 1)
    )
    psr = norm.cdf((sharpe_observed - sr0_var) / psr_denom)

    return {
        'dsr': psr,
        'sr0_expected_max': sr0_var,
        'observed_sr': sharpe_observed,
    }
```

**Interpretation:**
- DSR ≥ 0.95 → strategy likely real edge
- DSR < 0.95 → could be lucky from selection

## Transaction cost modeling

Realistic backtest MUST include. **Quan trọng: convert tất cả về cùng đơn vị** (USD) trước khi subtract.

```python
def apply_costs(trades, cost_model, instrument):
    """
    cost_model: {
        'spread_bps': function(ts) → bps,
        'slippage_bps': function(ts, size, atr) → bps,
        'commission_per_lot': float ($),
        'overnight_swap': function(direction, size) → daily $,
    }
    instrument: {'contract_size': 100 for XAUUSD, 'tick_value': 1.0, ...}

    Trả về P&L theo USD cho mỗi trade.
    """
    for trade in trades:
        notional = trade.entry_price * trade.size * instrument['contract_size']

        # Costs in bps → convert to USD via notional
        spread_bps = cost_model['spread_bps'](trade.entry_ts)
        slip_entry_bps = cost_model['slippage_bps'](trade.entry_ts, trade.size, trade.atr_entry)
        slip_exit_bps = cost_model['slippage_bps'](trade.exit_ts, trade.size, trade.atr_exit)

        spread_usd = notional * spread_bps / 10_000
        slip_entry_usd = notional * slip_entry_bps / 10_000
        slip_exit_usd = notional * slip_exit_bps / 10_000

        # Costs already in $
        commission_usd = cost_model['commission_per_lot'] * trade.size * 2  # round-trip
        swap_usd = compute_swap(trade, cost_model['overnight_swap'])  # cộng dồn theo ngày giữ

        # Gross P&L in USD
        direction_sign = 1 if trade.side == 'BUY' else -1
        gross_pnl_usd = (trade.exit_price - trade.entry_price) * direction_sign \
                        * trade.size * instrument['contract_size']

        total_cost_usd = spread_usd + slip_entry_usd + slip_exit_usd + commission_usd + swap_usd
        net_pnl_usd = gross_pnl_usd - total_cost_usd

        # Convert to R-units and percentage return
        trade.gross_pnl_usd = gross_pnl_usd
        trade.total_cost_usd = total_cost_usd
        trade.net_pnl_usd = net_pnl_usd
        trade.net_return_pct = net_pnl_usd / notional
        trade.net_r = net_pnl_usd / trade.risk_usd  # risk_usd = capital × risk_pct
```

Conservative defaults cho XAUUSD (1 lot = 100 oz):
- Spread: 1.5-3 bps trong active hours, 5-10 bps off-hours
- Slippage: 0.5-1 bps for limit orders, 2-5 bps for market orders
- Commission: $7 per lot round-trip (typical broker)
- Overnight swap: dao động ± $5-15/lot/day tùy broker và lãi suất

> **Bug đã sửa:** version trước trừ trực tiếp bps + $ + decimal return trong cùng công thức — sai đơn vị nghiêm trọng.

## Regime stratification

Compute metrics per regime, not just aggregate:

```python
def stratified_metrics(trades, regime_data):
    metrics = {}
    for regime in ['TREND_UP', 'TREND_DOWN', 'RANGE', 'EVENT', 'HIGH_VOL']:
        regime_trades = [t for t in trades if t.regime == regime]
        metrics[regime] = compute_metrics(regime_trades)
    metrics['overall'] = compute_metrics(trades)
    return metrics
```

Red flag: strategy works only in 1 regime → fragile.

## Stress tests

Test strategy under:

| Scenario | Test method |
|---|---|
| 2008 crisis | Backtest on Sep 2008 - Mar 2009 |
| COVID crash | Mar 2020 |
| Gold bull 2024-2025 | 2024 H2 - 2025 |
| High vol Feb 2018 | Feb 2018 spike |
| Slow grind range | Pick a 6-month range period |
| Black swan | Inject synthetic 5σ moves |
| Increased costs | Multiply costs 2x, 3x |
| Latency stress | Add 500ms-2s execution lag |

## Shadow mode validation

Trước khi go live:

```python
class ShadowMode:
    def __init__(self, strategy, days=30):
        self.strategy = strategy
        self.days = days
        self.shadow_trades = []
        self.actual_outcomes = []

    def emit_shadow_signal(self, bar):
        signal = self.strategy.predict(bar)
        if signal['direction'] != 'WAIT':
            self.shadow_trades.append({
                'signal': signal,
                'emit_ts': bar.name,
                'simulated_entry': bar['close'] + estimated_slippage,
            })

    def evaluate(self):
        # Compute what would have happened
        for trade in self.shadow_trades:
            outcome = simulate_outcome(trade, real_bars)
            self.actual_outcomes.append(outcome)

        metrics = compute_metrics(self.actual_outcomes)
        # Compare to backtest expectations
        if metrics['sharpe'] < backtest_metrics['sharpe'] * 0.7:
            return {'go_live': False, 'reason': 'shadow_underperformed'}
        return {'go_live': True, 'metrics': metrics}
```

## Backtest report template

Standardize output cho mỗi backtest run:

```yaml
strategy_id: "v1.2.3-gru-meta"
config_hash: "a1b2c3..."
data_period: "2018-01-01 to 2026-05-01"

walk_forward:
  n_windows: 24
  mean_oos_sharpe: 1.23
  oos_sharpe_std: 0.45
  performance_decay: 28%

cpcv:
  n_splits: 45
  mean_sharpe: 1.18
  sharpe_5th_percentile: 0.31
  sharpe_95th_percentile: 1.92

pbo: 0.24
deflated_sharpe: 0.97
n_strategies_tried: 12

per_regime:
  TREND_UP:  {sharpe: 1.8, win_rate: 0.56}
  TREND_DOWN:{sharpe: 1.5, win_rate: 0.52}
  RANGE:     {sharpe: 0.8, win_rate: 0.61}
  EVENT:     {sharpe: 1.2, win_rate: 0.48}

stress_tests:
  covid_crash: {sharpe: 0.9, max_dd: 8.5%}
  fed_pivot_2024: {sharpe: 1.4, max_dd: 5.2%}

cost_assumptions:
  spread_bps_active: 2.0
  spread_bps_offhours: 7.0
  slippage_bps: 1.0
  commission_lot: 7.0

verdict: "GO LIVE - small allocation (5%)"
```

## Deployment gate

Strategy chỉ được deploy nếu **TẤT CẢ** điều kiện:

- [ ] Walk-forward mean OOS Sharpe > 0.8
- [ ] CPCV 5th percentile Sharpe > 0.3
- [ ] PBO < 0.4
- [ ] DSR > 0.95
- [ ] Performance decay < 40%
- [ ] Profitable in ≥ 3 of 5 regimes
- [ ] Survives all stress tests with max DD < 20%
- [ ] 30+ days shadow mode with metrics ≥ 70% of backtest expectation
- [ ] Code review passed
- [ ] Risk engine integration tested
- [ ] Rollback plan documented

## Pitfalls

- ❌ "Backtest shows 200% return!" → almost certainly overfit
- ❌ Skip costs to "see if strategy has edge"
- ❌ Random K-fold cho time series
- ❌ Tune on out-of-sample (defeats purpose)
- ❌ "It works on Feb 2024, must work in May 2026" — single period
- ❌ Forget weekend gaps, holidays in calendar
