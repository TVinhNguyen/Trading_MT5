# 06 — Macro Layer

## Vai trò trong AI

Macro layer cung cấp **directional prior** cho XAUUSD. Output: score [-1, +1] với:
- `+1` = strong bullish bias cho gold
- `0` = neutral
- `-1` = strong bearish bias

Không phải tín hiệu trực tiếp. Combine với technical/microstructure trong [10-signal-fusion](./10-signal-fusion-decision.md).

## Driver hierarchy

| Driver | Weight | Update freq | Direction logic |
|---|---|---|---|
| US 10Y real yield | 25% | Daily | Real yield ↑ → gold bias ↓ |
| USD broad index | 20% | M15 | USD ↑ → gold bias ↓ |
| Fed policy expectations | 20% | Daily + FOMC events | Hawkish → bearish gold |
| Risk-off proxy (VIX, MOVE) | 15% | Daily | Risk-off → bullish gold |
| Central bank demand | 10% | Monthly | Strong buying → structural bullish |
| Geopolitical risk | 10% | Event-driven | Escalation → bullish gold |

## Computation

### Real yield bias

```python
def real_yield_bias(features):
    delta_1d = features['real_yield_10y_delta_1d']  # bps
    delta_5d = features['real_yield_10y_delta_5d']
    z_60d = features['real_yield_10y_zscore_60d']

    # Negative real yield change → bullish gold
    score = 0
    if delta_1d < -5: score -= 0.5
    elif delta_1d > 5: score += 0.5
    if z_60d < -1: score -= 0.3
    elif z_60d > 1: score += 0.3

    return -np.tanh(score)  # invert: lower yield = bullish gold
```

### USD bias

```python
def usd_bias(features):
    delta_1h = features['usd_index_delta_1h']
    delta_1d = features['usd_index_delta_1d']
    z_20d = features['usd_index_zscore_20d']

    score = 0
    if delta_1d > 0.5: score += 0.4
    elif delta_1d < -0.5: score -= 0.4
    if z_20d > 1.5: score += 0.3
    elif z_20d < -1.5: score -= 0.3

    return -np.tanh(score)  # USD up = gold down
```

### Fed policy bias

```python
def fed_policy_bias(features):
    # Fed funds futures implied rate cho cuối năm
    implied_dec = features['fed_funds_futures_implied_dec']
    current = features['fed_funds_rate']
    diff = implied_dec - current

    # Cut bias (diff < 0) → bullish gold
    # Order extremes first so wider thresholds aren't shadowed
    if diff <= -0.5:
        return 0.6   # strong cut expected
    elif diff <= -0.25:
        return 0.3
    elif diff >= 0.5:
        return -0.6  # strong hike expected
    elif diff >= 0.25:
        return -0.3
    return 0
```

### Risk-off bias

```python
def riskoff_bias(features):
    vix = features['vix_close']
    move = features['move_index']
    vix_z = features['vix_zscore_20d']

    score = 0
    # Order extremes first so the wider band doesn't shadow them
    if vix > 30:
        score += 0.5
    elif vix > 25:
        score += 0.3
    if move > 130:
        score += 0.2
    if vix_z > 1.5:
        score += 0.2

    return min(score, 1.0)  # risk-off bullish for gold
```

### Aggregate

```python
def compute_macro_bias(features):
    components = {
        'real_yield': real_yield_bias(features) * 0.25,
        'usd': usd_bias(features) * 0.20,
        'fed_policy': fed_policy_bias(features) * 0.20,
        'risk_off': riskoff_bias(features) * 0.15,
        'cb_demand': cb_demand_bias(features) * 0.10,
        'geopolitical': geopolitical_bias(features) * 0.10,
    }
    total = sum(components.values())
    return {
        'macro_bias': np.clip(total, -1, 1),
        'breakdown': components,
        'confidence': compute_confidence(components),
    }
```

## Event handling

### Pre-event

Trong blackout window (xem [12-event-handling](./12-event-handling.md)):
- Freeze macro_bias ở giá trị 1h trước event
- Mark `macro_locked = True`
- Hạ trọng số macro xuống 0.5x trong fusion

### Post-event

Sau release (10-20 phút):
- Compute surprise score: `(actual - consensus) / std(historical_surprises)`
- Update real_yield và USD bias với data mới
- Recompute macro_bias
- Wait cho price + yield + USD đồng bộ trước khi unfreeze

```python
def evaluate_post_event(release, market_response_window=15):
    surprise = compute_surprise(release)

    # Check market reaction alignment
    yield_change = features['real_yield_10y_delta_15m']
    usd_change = features['usd_index_delta_15m']
    gold_change = features['xauusd_delta_15m']

    expected_directions = {
        'CPI': {
            'high_surprise': {'yield': 'up', 'usd': 'up', 'gold': 'down'},
            'low_surprise': {'yield': 'down', 'usd': 'down', 'gold': 'up'},
        },
        # ... similar for NFP, GDP, etc
    }

    is_aligned = check_alignment(surprise, yield_change, usd_change, gold_change)

    return {
        'surprise_z': surprise,
        'market_aligned': is_aligned,
        'tradeable': is_aligned and abs(surprise) > 1.0,
    }
```

## Macro snapshot template

> **Quy tắc:** KHÔNG hard-code bối cảnh thị trường vào docs. Snapshot phải được ingest từ nguồn chính thức với timestamp rõ ràng, và refresh định kỳ. Mục này là **template** để tham khảo cách lưu snapshot, không phải "chân lý thời sự".

Mỗi snapshot lưu kèm `as_of` timestamp và source:

```yaml
# data/macro/snapshot_<YYYY-MM-DD>.yaml
as_of: "2026-05-24T00:00:00Z"
sources:
  fed_funds_path: "https://www.cmegroup.com/markets/interest-rates/cme-fedwatch-tool.html"
  central_bank_demand: "https://www.gold.org/goldhub/research/gold-demand-trends"
  bis_correlation: "https://www.bis.org/publ/qtrpdf/"
state:
  fed_path_bias:        # ingest từ FedWatch tool
    next_meeting_cut_prob: <0-1>
    eoy_implied_rate: <float>
  cb_demand_ytd_tonnes: <float>     # ingest từ WGC quarterly
  etf_flow_30d_usd_bn: <float>      # ingest từ WGC ETF flows
  gold_real_yield_corr_60d: <float> # rolling correlation
  gold_usd_corr_60d: <float>
```

**Hàm ý cho AI:**
- Macro layer KHÔNG hard-code "always bullish" hoặc "always bearish"
- Track rolling 60-day correlation giữa gold vs real_yield, gold vs USD
- Nếu correlation breakdown (|corr| < 0.3) → giảm trọng số driver đó (xem `adaptive_weights` bên dưới)
- Lịch sử snapshots cần lưu lại để backtest có thể as-of join

**Tham khảo nguồn ingest:**
- Fed funds path: CME FedWatch + Fed SEP dot plot
- Central bank demand: WGC quarterly Gold Demand Trends
- ETF flows: WGC monthly + SPDR GLD daily holdings
- Correlation breakdown patterns: BIS Quarterly Review (search "gold")

## Correlation monitoring

```python
def adaptive_weights(features, base_weights, lookback=60):
    """Adjust macro driver weights based on rolling correlation."""
    adjusted = base_weights.copy()
    for driver in ['real_yield', 'usd', 'vix']:
        corr = features[f'corr_gold_{driver}_{lookback}d']
        # Strong correlation → keep weight
        # Weak correlation → reduce weight
        adjusted[driver] *= min(1.0, abs(corr) / 0.5)

    # Renormalize
    total = sum(adjusted.values())
    return {k: v / total for k, v in adjusted.items()}
```

## Macro context dashboard

Render real-time:
- Real yield 10Y curve (last 90 days)
- USD broad index
- Fed funds futures implied path
- VIX/MOVE side-by-side
- COT positioning vs gold price
- ETF flows 30-day

## Pitfalls

- **Lookahead trap:** dùng macro release với `release_date` không có `release_time` → leak 12-24h future
- **Forward-fill abuse:** carry stale macro through events
- **Hardcoded thresholds:** "real yield 4% always bearish" — sai khi structural shift
- **Ignore correlations:** assume gold-USD luôn -0.7 — không đúng
- **Single source:** rely chỉ DXY thay vì broad USD index
