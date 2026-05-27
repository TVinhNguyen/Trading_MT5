# 09 — Meta-Labeling

## Tại sao đây là mảnh ghép quan trọng nhất

Meta-labeling (Lopez de Prado, 2017) tách trading decision thành 2 bước:
1. **Primary model**: quyết định **side** (Buy hay Sell)
2. **Secondary model (meta-labeler)**: quyết định **có nên trade signal đó không** + **size**

Phù hợp **hoàn hảo** với triết lý BUY/SELL/WAIT của hệ thống này: WAIT chính là output của meta-labeler khi nó dự đoán P(success) thấp.

## Empirical benefit

Theo nghiên cứu Hudson & Thames:
- Precision tăng từ 0.48 → 0.54
- Accuracy tăng từ 48% → 55%
- Sharpe ratio tăng đáng kể nhờ filter false positive

## Pipeline architecture

```
Primary Model (rule-based hoặc ML)
        │
        ▼
[Side prediction: BUY hoặc SELL]
        │
        ▼
Triple Barrier Labeling
        │
        ▼
[Historical label: 1 if profitable, 0 if not]
        │
        ▼
Meta-Labeler (XGBoost / LightGBM)
        │  Input: primary signal + features
        ▼
[P(trade success)]
        │
        ▼
If P >= threshold → emit signal with size ∝ P
Else → WAIT
```

## Step 1: Triple Barrier Method

### Concept

Cho mỗi candidate trade tại bar t:
- **Upper barrier**: profit target = entry + k_up × ATR
- **Lower barrier**: stop loss = entry - k_dn × ATR
- **Vertical barrier**: time limit = entry_time + N bars

Label:
- `+1` nếu upper barrier hit first
- `-1` nếu lower barrier hit first
- `0` nếu vertical barrier hit first

### Implementation

```python
import numpy as np
import pandas as pd

def triple_barrier_labels(bars, events,
                           pt_atr_mult=2.0,
                           sl_atr_mult=1.0,
                           vertical_bars=24):
    """
    bars: DataFrame indexed by time, columns ['close', 'high', 'low', 'atr']
    events: DataFrame with ['t_start', 'side']  (1 for long, -1 for short)
    """
    labels = []
    for _, ev in events.iterrows():
        t_start = ev['t_start']
        side = ev['side']
        entry_price = bars.loc[t_start, 'close']
        atr = bars.loc[t_start, 'atr']

        pt = entry_price + side * pt_atr_mult * atr
        sl = entry_price - side * sl_atr_mult * atr
        t_end = bars.index[bars.index.get_loc(t_start) + vertical_bars]

        path = bars.loc[t_start:t_end]

        if side == 1:  # long
            pt_hit = path.index[path['high'] >= pt].min() if (path['high'] >= pt).any() else pd.NaT
            sl_hit = path.index[path['low'] <= sl].min() if (path['low'] <= sl).any() else pd.NaT
        else:  # short
            pt_hit = path.index[path['low'] <= pt].min() if (path['low'] <= pt).any() else pd.NaT
            sl_hit = path.index[path['high'] >= sl].min() if (path['high'] >= sl).any() else pd.NaT

        # First barrier hit
        first_event = min(filter(pd.notna, [pt_hit, sl_hit, t_end]))

        if first_event == pt_hit:
            label = 1
        elif first_event == sl_hit:
            label = -1
        else:
            # Vertical barrier — label based on return sign
            ret = (path.loc[t_end, 'close'] - entry_price) * side / entry_price
            label = 1 if ret > 0 else (-1 if ret < 0 else 0)

        labels.append({
            't_start': t_start,
            't_end': first_event,
            'label': label,
            'return': (bars.loc[first_event, 'close'] - entry_price) * side / entry_price,
        })

    return pd.DataFrame(labels)
```

### Meta-label transform

Convert {-1, 0, +1} → binary {0, 1} cho meta-labeler.

**Quan trọng:** `triple_barrier_labels()` ở trên đã **side-adjusted** rồi (pt và sl đều tính theo `side`). Nên:
- `label = +1` luôn có nghĩa "primary side đúng / trade lời" — BẤT KỂ side là BUY hay SELL
- `label = -1` luôn có nghĩa "trade lỗ"
- `label = 0` = vertical barrier, return ≈ 0

Vì vậy meta-label transform đơn giản và **không phụ thuộc side**:

```python
def to_meta_label(triple_barrier_label):
    """
    Meta label = 1 if primary side prediction was profitable
                 0 otherwise
    Triple barrier already side-adjusted, so logic is uniform for BUY and SELL.
    """
    return 1 if triple_barrier_label > 0 else 0
```

> **Cảnh báo bug cũ:** Phiên bản trước đây có code `if primary_side == -1: return 1 if triple_barrier_label < 0 else 0` — code đó SAI vì triple_barrier đã side-adjusted. Đảo ngược logic làm SELL profitable bị gán meta=0.

## Step 2: Build training set for meta-labeler

```python
def build_meta_training_set(primary_predictions, bars, features):
    # Filter only events where primary emitted a signal (BUY or SELL)
    events = primary_predictions[primary_predictions['side'] != 0]

    # Apply triple barrier labeling
    tb_labels = triple_barrier_labels(bars, events)

    # Compute meta labels (triple_barrier already side-adjusted)
    events['meta_label'] = tb_labels['label'].apply(to_meta_label).values

    # Join features at signal time
    X = features.loc[events['t_start']]

    # Add primary model output as feature
    X['primary_confidence'] = events['confidence'].values
    X['primary_side'] = events['side'].values

    y = events['meta_label'].values
    return X, y
```

## Step 3: Train meta-labeler

```python
import lightgbm as lgb
from sklearn.model_selection import TimeSeriesSplit

def train_meta_labeler(X, y, sample_weights=None):
    tscv = TimeSeriesSplit(n_splits=5)

    params = {
        'objective': 'binary',
        'metric': 'binary_logloss',
        'num_leaves': 31,
        'learning_rate': 0.05,
        'feature_fraction': 0.8,
        'bagging_fraction': 0.8,
        'bagging_freq': 5,
        'min_data_in_leaf': 50,
        'lambda_l1': 0.1,
        'lambda_l2': 0.1,
        'verbose': -1,
    }

    models = []
    for train_idx, val_idx in tscv.split(X):
        X_tr, X_va = X.iloc[train_idx], X.iloc[val_idx]
        y_tr, y_va = y[train_idx], y[val_idx]
        w_tr = sample_weights[train_idx] if sample_weights is not None else None

        train_set = lgb.Dataset(X_tr, y_tr, weight=w_tr)
        val_set = lgb.Dataset(X_va, y_va, reference=train_set)

        model = lgb.train(
            params, train_set,
            num_boost_round=500,
            valid_sets=[val_set],
            callbacks=[lgb.early_stopping(30)],
        )
        models.append(model)

    return models  # ensemble
```

## Step 4: Inference

```python
def predict_meta(meta_models, X_new):
    """Ensemble prediction from CV models."""
    preds = np.array([m.predict(X_new) for m in meta_models])
    return preds.mean(axis=0)

def emit_signal(primary_signal, meta_p, p_threshold=0.55):
    if meta_p < p_threshold:
        return {'direction': 'WAIT', 'meta_p': meta_p, 'reason': 'meta_filter'}

    return {
        'direction': 'BUY' if primary_signal['side'] == 1 else 'SELL',
        'confidence': meta_p,
        'size_multiplier': min(1.0, (meta_p - p_threshold) / (1 - p_threshold)),
        'primary': primary_signal,
        'meta_p': meta_p,
    }
```

## Position sizing from meta-prob

```python
def kelly_size(p, b=1.5, max_size=0.02):
    """
    Kelly fraction: f = (p*b - (1-p)) / b
    p: probability of win
    b: payoff ratio (TP/SL)
    Returns fraction of capital to risk.
    """
    f = (p * b - (1 - p)) / b
    return max(0, min(f * 0.25, max_size))  # 25% Kelly for safety, cap 2%
```

## Sample weighting (important!)

Vàng có overlap horizons → bars near each other are not independent.

```python
def get_sample_weights(events, n_bars_per_event, total_bars):
    """
    Lopez de Prado AFML Ch 4: uniqueness weights.
    Each bar is weighted inversely to how many concurrent events use it.
    """
    weights = np.zeros(len(events))
    bar_count = np.zeros(total_bars)

    # Count overlaps
    for i, ev in events.iterrows():
        bar_count[ev['start_idx']:ev['end_idx']] += 1

    # Weight = avg of 1/count over event's bars
    for i, ev in events.iterrows():
        counts = bar_count[ev['start_idx']:ev['end_idx']]
        weights[i] = (1.0 / counts).mean()

    return weights
```

## Validation

Critical metrics for meta-labeler:

| Metric | Target |
|---|---|
| Precision (class 1) | > 0.55 (vs primary baseline 0.48) |
| Recall | Acceptable to be lower (0.4-0.5) — filter is OK |
| F1 | > 0.50 |
| AUC-ROC | > 0.60 |
| Net trade count | 30-50% reduction from primary signals |
| Per-trade expectancy | Increased vs primary alone |

## Threshold tuning

Don't default to p=0.5. Tune:

```python
def find_optimal_threshold(y_true, y_proba, costs, payoffs):
    thresholds = np.linspace(0.3, 0.8, 51)
    best_expectancy = -np.inf
    best_thr = 0.5
    for t in thresholds:
        preds = (y_proba >= t).astype(int)
        tp = ((preds == 1) & (y_true == 1)).sum()
        fp = ((preds == 1) & (y_true == 0)).sum()
        expectancy = tp * payoffs - fp * costs
        if expectancy > best_expectancy:
            best_expectancy = expectancy
            best_thr = t
    return best_thr, best_expectancy
```

## Anti-patterns

- ❌ Meta-labeler trained on same data as primary → leak
- ❌ Use meta-labeler để generate side (đó là primary model job)
- ❌ Skip Triple Barrier, use fixed-horizon labels
- ❌ Forget sample weighting → overconfident on overlapping samples
- ❌ Train on too few signals — need ≥ 1000 primary signals minimum

## Khi nào meta-labeling không giúp

Theo Hudson & Thames paper:
- Khi primary model đã rất tốt (precision > 0.7) → meta-labeling marginal
- Khi data quá ít → meta-labeler overfits
- Khi primary signal không có structure (random) → meta-labeler không học được gì

→ Phải A/B test: primary + meta vs primary alone. Chỉ deploy nếu meta thực sự cải thiện.
