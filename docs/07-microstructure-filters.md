# 07 — Microstructure Filters

## Mục tiêu

Microstructure layer là **quality gate** cuối cùng trước khi phát signal. Không tạo signal — chỉ confirm hoặc veto.

## Tại sao quan trọng với XAUUSD

- Thị trường vàng phân mảnh: London OTC, COMEX, SGE
- Spot không có consolidated tape
- HFT chiếm tỷ trọng cao, spoofing đã có tiền lệ trong precious metals
- Spread thay đổi 5-10x giữa London-NY overlap và Asia/holiday
- False breakout phổ biến quanh benchmark windows và psychological levels

## Filter types

### 1. Spread filter

```python
def spread_filter(features, max_spread_multiple=2.0):
    spread_current = features['spread_bps']
    spread_median_bucket = features['spread_bps_median_15m_bucket']
    spread_ratio = spread_current / spread_median_bucket

    return {
        'pass': spread_ratio <= max_spread_multiple,
        'spread_ratio': spread_ratio,
        'reason': f'spread {spread_current:.1f}bps vs median {spread_median_bucket:.1f}bps'
    }
```

Median được tính per `(day_of_week, hour, minute_bucket_15m)` rolling 30 ngày.

### 2. Depth filter

```python
def depth_filter(features, min_depth_pct=0.5):
    bid_depth = features['bid_depth_5lvl']
    ask_depth = features['ask_depth_5lvl']
    total_depth = bid_depth + ask_depth
    median_depth = features['total_depth_median_15m_bucket']

    depth_ratio = total_depth / median_depth

    return {
        'pass': depth_ratio >= min_depth_pct,
        'depth_ratio': depth_ratio,
    }
```

### 3. Imbalance persistence filter

Để tránh spoofing — chỉ chấp nhận imbalance nếu nó tồn tại qua nhiều snapshot.

```python
def imbalance_persistence(snapshots, threshold=0.3, n_required=3):
    """
    snapshots: list of recent N order book snapshots
    Returns persistent imbalance signal if same direction in n_required snapshots.
    """
    imbalances = [s['imbalance'] for s in snapshots[-5:]]

    bullish_count = sum(1 for i in imbalances if i > threshold)
    bearish_count = sum(1 for i in imbalances if i < -threshold)

    if bullish_count >= n_required:
        return {'signal': 'bullish_imbalance', 'strength': np.mean(imbalances)}
    if bearish_count >= n_required:
        return {'signal': 'bearish_imbalance', 'strength': np.mean(imbalances)}
    return {'signal': 'none'}
```

### 4. False breakout detector

Phát hiện break giả qua key level → reclaim nhanh.

```python
def detect_false_breakout(bars, level, direction='above',
                          break_threshold_atr=0.3, reclaim_bars=3):
    """
    bars: recent N bars (M5 hoặc M15)
    level: prior high/low hoặc key level
    direction: 'above' (break up) hoặc 'below' (break down)

    False break = break level + reclaim within reclaim_bars
    """
    atr = bars['atr'].iloc[-1]
    threshold = break_threshold_atr * atr

    if direction == 'above':
        broke = (bars['high'] > level + threshold).any()
        reclaimed = bars['close'].iloc[-1] < level
        return broke and reclaimed
    else:
        broke = (bars['low'] < level - threshold).any()
        reclaimed = bars['close'].iloc[-1] > level
        return broke and reclaimed
```

False breakout là **reversal signal** mạnh nếu đi kèm:
- Spread normalized after break
- Volume spike during break
- Quick reclaim within 3-5 bars

### 5. Volume confirmation

```python
def volume_confirm(features, multiplier=1.5):
    vol_z = features['volume_z_20']
    vol_ratio = features['volume_ratio_5_20']

    confirmed = vol_z > 0.5 and vol_ratio > multiplier
    strong = vol_z > 1.5 and vol_ratio > 2.0

    return {
        'confirmed': confirmed,
        'strong': strong,
        'vol_z': vol_z,
        'vol_ratio': vol_ratio,
    }
```

### 6. Effective spread vs quoted spread

```python
def effective_vs_quoted_spread(trades, quotes):
    """
    Effective spread = 2 × |trade_price - mid_at_trade|
    Quoted spread = ask - bid

    Effective/Quoted ratio:
    < 0.5 → trades inside spread (normal)
    > 1.0 → trades outside spread (toxic flow, avoid)
    """
    eff = 2 * abs(trades['price'] - quotes['mid'])
    quoted = quotes['ask'] - quotes['bid']
    ratio = (eff / quoted).mean()
    return ratio
```

### 7. Time-of-day liquidity bucket

Track spread/depth/ATR percentile theo bucket 15m × day_of_week. Pre-compute table:

| Time UTC | Day | Avg Spread | Avg Depth | Liquidity Score |
|---|---|---|---|---|
| 00:00-00:15 | Mon | 2.5 bps | 50 | LOW |
| 07:00-07:15 | Mon | 1.2 bps | 150 | HIGH |
| 13:00-13:15 | Mon | 0.8 bps | 200 | HIGH |
| 21:00-21:15 | Mon | 3.5 bps | 30 | VERY LOW |
| ... | ... | | | |

Veto trade trong bucket có `Liquidity Score = VERY LOW` trừ khi setup quá mạnh.

### 8. Benchmark window filter

```python
LBMA_AM_FIX_UTC = "10:30"  # London 10:30 GMT
LBMA_PM_FIX_UTC = "15:00"

def in_benchmark_window(now, window_minutes=5):
    london_now = now.astimezone(LONDON_TZ).strftime('%H:%M')
    for fix in [LBMA_AM_FIX_UTC, LBMA_PM_FIX_UTC]:
        delta = abs(minutes_diff(london_now, fix))
        if delta <= window_minutes:
            return True
    return False
```

Trong benchmark window: hạ confidence 30%, không scalp M1/M5.

## Combined microstructure check

```python
def microstructure_gate(features, snapshots):
    checks = {
        'spread': spread_filter(features),
        'depth': depth_filter(features),
        'imbalance': imbalance_persistence(snapshots),
        'volume': volume_confirm(features),
        'liquidity_bucket': check_liquidity_bucket(features['ts']),
        'benchmark_window': not in_benchmark_window(features['ts']),
    }

    hard_veto = not checks['spread']['pass'] or \
                not checks['depth']['pass'] or \
                checks['liquidity_bucket'] == 'VERY_LOW'

    return {
        'pass': not hard_veto,
        'checks': checks,
        'micro_score': compute_micro_score(checks),
    }
```

`micro_score` ∈ [0, 1]: feed vào signal fusion.

## Anti-manipulation patterns

Phát hiện và avoid các pattern khả nghi:

### Layering / Spoofing
- Large order ở 1-3 level từ best → suddenly canceled → opposite direction move
- Detection: track order book changes, flag nếu top-of-book order cancel rate > 80%

### Quote stuffing
- Hàng ngàn order updates/giây trong vài giây → spread/depth temporarily distorted
- Detection: message rate per second, alert nếu > 5x normal

### Banging the close (cho benchmark)
- Aggressive volume vào vài phút trước LBMA fix
- Detection: volume z-score > 3 trong 5 phút trước fix

→ Khi phát hiện: hard veto 5 phút sau pattern resolve.

## Pitfalls

- **Spread data không đầy đủ:** broker chỉ cho top-of-book → không tính depth được
- **CME depth đắt:** nếu không afford, fallback dùng volume + spread thôi
- **Time alignment:** spread tại tick X có thể không match bar OHLC tại bar X — careful aggregation
- **Survivorship bias:** spread median tính từ active hours only

## Khi nào nâng cấp microstructure layer

Phase 1 (MVP): chỉ cần spread + volume + liquidity bucket
Phase 3: thêm depth nếu có data
Phase 5: thêm tick-by-tick order flow analysis
Phase 6: real-time spoofing detection
