# 14 — Performance Metrics

## Tại sao nhiều metric

Win-rate đơn lẻ vô nghĩa. Strategy 90% win-rate vẫn lỗ nếu losing trades quá lớn. Phải đo đa chiều:
- **Return**: lợi nhuận thực
- **Risk-adjusted**: lợi nhuận/đơn vị rủi ro
- **Drawdown**: rủi ro thực tế
- **Consistency**: phân phối returns
- **Statistical confidence**: có phải may mắn

## Core return metrics

| Metric | Formula | Target |
|---|---|---|
| **Total return** | (final / initial) - 1 | Context-dependent |
| **CAGR** | (final/initial)^(1/years) - 1 | > 10% absolute, > 15% for active strategy |
| **Cumulative R** | Σ(profit_R) | Track over time |
| **Average R per trade** | mean(profit_R) | > 0.3 |
| **Expectancy** | (WR × avg_win) - (LR × avg_loss) | > 0, ideally > 0.3R |

## Risk-adjusted ratios

### Sharpe Ratio

```python
def sharpe_ratio(returns, risk_free=0, periods_per_year=252):
    excess = returns - risk_free / periods_per_year
    if excess.std() == 0:
        return 0
    return np.sqrt(periods_per_year) * excess.mean() / excess.std()
```

| Sharpe | Interpretation |
|---|---|
| < 0.5 | Poor, likely lossy with costs |
| 0.5-1.0 | Marginal, may work in some regimes |
| 1.0-1.5 | Acceptable, deployable with caution |
| 1.5-2.0 | Good |
| 2.0-3.0 | Excellent (suspicious if unverified) |
| > 3.0 | Almost certainly overfit / leak |

### Sortino Ratio

Penalize downside vol only:
```python
def sortino_ratio(returns, mar=0, periods_per_year=252):
    downside = returns[returns < mar]
    if len(downside) == 0:
        return np.inf
    downside_std = np.sqrt((downside ** 2).mean())
    return np.sqrt(periods_per_year) * (returns.mean() - mar) / downside_std
```

Better than Sharpe for asymmetric return distributions (which gold has).

### Calmar Ratio

```python
def calmar_ratio(returns, periods_per_year=252):
    cagr = (1 + returns).prod() ** (periods_per_year / len(returns)) - 1
    mdd = max_drawdown(returns)
    return cagr / abs(mdd) if mdd != 0 else np.inf
```

| Calmar | Interpretation |
|---|---|
| < 0.3 | Poor |
| 0.5-1.0 | Acceptable |
| > 1.0 | Good |
| > 2.0 | Excellent |

### MAR Ratio

Similar to Calmar but uses average annual return / max DD.

### Information Ratio (vs benchmark)

```python
def information_ratio(strategy_returns, benchmark_returns, periods=252):
    active = strategy_returns - benchmark_returns
    return np.sqrt(periods) * active.mean() / active.std()
```

Benchmark cho XAUUSD: buy-and-hold XAUUSD, hoặc GLD ETF return.

## Drawdown metrics

```python
def max_drawdown(returns):
    cum = (1 + returns).cumprod()
    peak = cum.expanding().max()
    dd = (cum - peak) / peak
    return dd.min()

def drawdown_duration(returns):
    cum = (1 + returns).cumprod()
    peak = cum.expanding().max()
    in_dd = cum < peak
    # Find longest streak
    streaks = []
    current = 0
    for x in in_dd:
        if x:
            current += 1
        else:
            if current > 0:
                streaks.append(current)
            current = 0
    return max(streaks) if streaks else 0
```

| Metric | Target |
|---|---|
| Max drawdown | < 15% (paper), < 20% (live tolerance) |
| Average drawdown | < 5% |
| Max DD duration | < 60 trading days |
| Recovery factor | net_profit / max_dd > 3 |

## Trade-level metrics

```python
def trade_metrics(trades):
    wins = [t for t in trades if t['profit_r'] > 0]
    losses = [t for t in trades if t['profit_r'] <= 0]
    return {
        'n_trades': len(trades),
        'win_rate': len(wins) / len(trades),
        'avg_win_r': np.mean([t['profit_r'] for t in wins]) if wins else 0,
        'avg_loss_r': np.mean([t['profit_r'] for t in losses]) if losses else 0,
        'largest_win_r': max(t['profit_r'] for t in trades) if trades else 0,
        'largest_loss_r': min(t['profit_r'] for t in trades) if trades else 0,
        'profit_factor': abs(sum(t['profit_r'] for t in wins) /
                            sum(t['profit_r'] for t in losses)) if losses else np.inf,
        'expectancy_r': np.mean([t['profit_r'] for t in trades]),
        'avg_holding_time_min': np.mean([(t['exit_ts'] - t['entry_ts']).total_seconds()/60 for t in trades]),
        'max_consecutive_losses': max_consecutive(trades, lambda t: t['profit_r'] <= 0),
        'max_consecutive_wins': max_consecutive(trades, lambda t: t['profit_r'] > 0),
    }
```

## Distribution metrics

```python
def distribution_stats(returns):
    return {
        'mean': returns.mean(),
        'std': returns.std(),
        'skew': stats.skew(returns),       # > 0 desired
        'kurtosis': stats.kurtosis(returns), # high = fat tails
        'percentile_5': np.percentile(returns, 5),
        'percentile_95': np.percentile(returns, 95),
        'var_95': value_at_risk(returns, 0.95),
        'cvar_95': conditional_var(returns, 0.95),
    }

def value_at_risk(returns, confidence=0.95):
    return np.percentile(returns, (1 - confidence) * 100)

def conditional_var(returns, confidence=0.95):
    var = value_at_risk(returns, confidence)
    return returns[returns <= var].mean()
```

## Advanced statistical metrics

### Deflated Sharpe Ratio
Xem [13-backtesting-validation](./13-backtesting-validation.md#deflated-sharpe-ratio-dsr).

### Probabilistic Sharpe Ratio (PSR)

```python
def psr(observed_sr, sr_benchmark, n_obs, skew, kurt):
    """
    Probability that true SR > sr_benchmark.
    """
    denom = np.sqrt(
        (1 - skew * observed_sr + (kurt - 1) / 4 * observed_sr ** 2) / (n_obs - 1)
    )
    return norm.cdf((observed_sr - sr_benchmark) / denom)
```

### Probability of Backtest Overfitting (PBO)
Xem [13-backtesting-validation](./13-backtesting-validation.md#probability-of-backtest-overfitting-pbo).

### Win/Loss asymmetry

```python
def win_loss_asymmetry(trades):
    wins = [t['profit_r'] for t in trades if t['profit_r'] > 0]
    losses = [t['profit_r'] for t in trades if t['profit_r'] <= 0]

    return {
        'win_loss_ratio': np.mean(wins) / abs(np.mean(losses)) if losses else np.inf,
        'win_loss_std_ratio': np.std(wins) / np.std(losses) if losses else np.inf,
        'expectancy_quality': (np.mean(wins) - abs(np.mean(losses))) / np.std([t['profit_r'] for t in trades]),
    }
```

## Per-regime / per-setup performance

```python
def stratify_performance(trades, key='regime'):
    grouped = defaultdict(list)
    for t in trades:
        grouped[t[key]].append(t)
    return {k: trade_metrics(v) for k, v in grouped.items()}
```

Track separately:
- Per regime (TREND_UP, TREND_DOWN, RANGE, EVENT, HIGH_VOL)
- Per setup (T1, T2, T3, R1, R2, E1, etc.)
- Per session (Asia, London, NY, overlap)
- Per day of week
- Per macro context (USD up/down, yields up/down)

## Reporting dashboard layout

### Top section — Headline
- Total return, CAGR
- Sharpe, Sortino, Calmar
- Max DD, current DD
- DSR, PBO

### Middle section — Equity & DD curve
- Cumulative R curve
- Drawdown curve (underwater)
- Rolling 30-day Sharpe

### Lower section — Trade analytics
- Win rate, expectancy
- Profit factor
- Trade distribution histogram
- Holding time distribution
- Per-regime breakdown table
- Per-setup breakdown table

### Bottom — Statistical confidence
- PSR vs 0, vs 1
- DSR
- PBO
- Monte Carlo simulation results (resample trades)

## Monte Carlo bootstrap

Test sensitivity to trade order:

```python
def monte_carlo_bootstrap(trade_returns, n_simulations=10000):
    sharpes = []
    max_dds = []
    final_returns = []
    for _ in range(n_simulations):
        sampled = np.random.choice(trade_returns, size=len(trade_returns), replace=True)
        equity = (1 + sampled).cumprod()
        sharpes.append(sharpe_ratio(pd.Series(sampled)))
        max_dds.append(max_drawdown(pd.Series(sampled)))
        final_returns.append(equity[-1] - 1)
    return {
        'sharpe_5th': np.percentile(sharpes, 5),
        'sharpe_50th': np.percentile(sharpes, 50),
        'sharpe_95th': np.percentile(sharpes, 95),
        'mdd_95th': np.percentile(max_dds, 95),  # worst-case 5%
        'mdd_50th': np.percentile(max_dds, 50),
        'final_return_5th': np.percentile(final_returns, 5),
    }
```

Use 5th percentile metrics as conservative deployment baseline.

## Real-time monitoring metrics

When live, track in real-time:

| Metric | Frequency | Alert threshold |
|---|---|---|
| Live Sharpe (rolling 30d) | Daily | Drop > 30% from backtest |
| Live win-rate (rolling 50 trades) | Per trade close | Drop > 15% from backtest |
| Drawdown current | Per trade close | > 50% of max DD allowed |
| Trade frequency | Daily | > 2x backtest expected |
| Avg trade R | Weekly | < 50% of backtest expected |
| Spread experienced | Per trade | > 2x backtest assumption |
| Slippage experienced | Per trade | > 2x backtest assumption |
| Model prediction confidence | Per signal | Drift > 25% |

## Strategy degradation detection

```python
def detect_degradation(recent_metrics, backtest_metrics, alpha=0.05):
    """
    Statistical test: are recent results consistent with backtest distribution?
    """
    # Two-sample Kolmogorov-Smirnov test
    ks_stat, p_value = stats.ks_2samp(recent_metrics['returns'], backtest_metrics['returns'])

    if p_value < alpha:
        return {'degraded': True, 'p_value': p_value, 'action': 'pause_and_review'}

    # Bayesian probability strategy still has edge
    # ... (Beta-Binomial update on win rate)

    return {'degraded': False, 'p_value': p_value}
```

## Benchmark comparison

Always compare vs:
- Buy & hold XAUUSD over same period
- Buy & hold GLD ETF
- 60/40 stock/bond portfolio
- Strategy without ML (rule only)
- Strategy without meta-labeler

Strategy must outperform on **risk-adjusted basis** (Sharpe/Sortino), not just return.

## Pitfalls

- ❌ Only show Sharpe without other metrics
- ❌ Use annualized Sharpe with too few trades (< 30 per year)
- ❌ Ignore tail risk (kurtosis, CVAR)
- ❌ Compare strategy returns to risk-free at 0% in low-rate years
- ❌ Skip cost-adjusted Sharpe
- ❌ Cherry-pick best timeframe for reporting
- ❌ Forget that 1 year of live data ≠ 1 year of backtest (live noise)
