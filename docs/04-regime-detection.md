# 04 — Regime Detection

Mục tiêu: phân loại thị trường vào một trong các regime để chọn playbook phù hợp.

## Regime taxonomy

| ID | Tên | Đặc trưng | Playbook |
|---|---|---|---|
| `TREND_UP` | Trend tăng | ADX cao, EMA dốc lên, ATR ổn định | Buy pullback, breakout retest |
| `TREND_DOWN` | Trend giảm | ADX cao, EMA dốc xuống | Sell pullback, breakout retest |
| `RANGE` | Đi ngang | ADX thấp, BB hẹp, giá quanh VWAP | Mean reversion, fade biên |
| `EVENT` | Trong/gần sự kiện | Trong blackout window | WAIT hoặc post-event retest |
| `HIGH_VOL` | Biến động cao | ATR percentile > 90, CVOL spike | WAIT hoặc giảm size 50% |
| `ILLIQUID` | Thanh khoản xấu | Spread > 3x median, depth < 30% | WAIT hard |

## Approach 1 — Rule-based (Phase 1)

Dễ implement, dễ explain, là baseline phải có.

```python
def classify_regime_rule(features):
    # Hard veto trước
    if features['in_blackout']:
        return 'EVENT'
    if features['spread_z_5m'] > 3 or features['depth_imbalance_persistence'] < 2:
        return 'ILLIQUID'
    if features['atr_percentile'] > 0.9:
        return 'HIGH_VOL'

    # Classify trend vs range
    adx = features['adx_14']
    ema_slope = features['ema_50_slope']
    bb_width_pct = features['bb_width_percentile']

    if adx >= 22 and bb_width_pct > 0.4:
        return 'TREND_UP' if ema_slope > 0 else 'TREND_DOWN'
    if adx <= 18 and bb_width_pct < 0.3:
        return 'RANGE'
    return 'NEUTRAL'  # ambiguous - giảm trọng số
```

**Hạn chế:** threshold cứng, không có confidence, dễ flip giữa regime ở vùng biên.

## Approach 2 — Hidden Markov Model (Phase 2+)

Probabilistic, smooth transitions, output là probability vector.

### Mô hình

- **States (hidden):** 4 regime — TREND_UP, TREND_DOWN, RANGE, HIGH_VOL
- **Observations:** vector đa biến mỗi bar
  - log_return
  - realized_vol (rolling 20)
  - usd_index_delta_1h
  - real_yield_delta_1d (forward-filled to bar)
  - spread_z
- **Emission:** Gaussian multivariate
- **Transition:** ergodic 4x4 matrix

### Training

```python
from hmmlearn.hmm import GaussianHMM

def train_hmm(observations, n_states=4, random_state=42):
    model = GaussianHMM(
        n_components=n_states,
        covariance_type='full',
        n_iter=500,
        tol=0.001,
        random_state=random_state
    )
    model.fit(observations)
    return model

# Validation
# - BIC/AIC selection cho n_states
# - Likelihood convergence
# - State interpretability: average returns/vol per state
```

### Inference (live)

```python
def infer_regime_hmm(model, recent_obs, lookback=200):
    # Forward algorithm cho probability mỗi state
    log_probs = model._compute_log_likelihood(recent_obs[-lookback:])
    posterior = model.predict_proba(recent_obs[-lookback:])
    current_probs = posterior[-1]  # (n_states,)
    most_likely = np.argmax(current_probs)
    confidence = current_probs[most_likely]
    return {
        'regime': model.state_labels[most_likely],
        'confidence': confidence,
        'probs': dict(zip(model.state_labels, current_probs))
    }
```

### State labeling (post-training)

Sau train, gán nhãn semantic cho mỗi state dựa trên thống kê:
- Average return của state → up/down
- Average vol → high/low
- Persistence (diagonal transition prob) → stable/transient

```python
def label_states(model, observations):
    states = model.predict(observations)
    labels = {}
    for s in range(model.n_components):
        mask = states == s
        avg_return = observations[mask, 0].mean()
        avg_vol = observations[mask, 1].mean()
        if avg_vol > np.percentile(observations[:, 1], 75):
            labels[s] = 'HIGH_VOL'
        elif avg_return > 0.001:
            labels[s] = 'TREND_UP'
        elif avg_return < -0.001:
            labels[s] = 'TREND_DOWN'
        else:
            labels[s] = 'RANGE'
    return labels
```

### Re-training cadence

- Re-train HMM mỗi tuần (Sunday 00:00 UTC)
- Validate trên holdout 30 ngày trước khi swap model
- Giữ history 3 model gần nhất cho rollback

## Approach 3 — Ensemble (Phase 3+)

Kết hợp rule + HMM + change point detection.

```python
def classify_regime_ensemble(features, hmm_model):
    rule_label = classify_regime_rule(features)
    hmm_result = infer_regime_hmm(hmm_model, features['obs_vector'])

    # Hard veto override
    if rule_label in ['ILLIQUID', 'EVENT']:
        return {'regime': rule_label, 'confidence': 1.0, 'method': 'veto'}

    # Agree → high confidence
    if rule_label == hmm_result['regime']:
        return {
            'regime': rule_label,
            'confidence': min(1.0, hmm_result['confidence'] + 0.1),
            'method': 'agreed'
        }

    # Disagree → use HMM if confident, else NEUTRAL
    if hmm_result['confidence'] > 0.7:
        return {**hmm_result, 'method': 'hmm_override'}
    return {'regime': 'NEUTRAL', 'confidence': 0.5, 'method': 'conflict'}
```

## Change point detection (optional)

Để phát hiện sớm regime shift trước khi HMM nhận ra:

- **Bayesian Online Change Point Detection (BOCPD)** — Adams & MacKay 2007
- **PELT (Pruned Exact Linear Time)** — ruptures library
- **Cumulative Sum (CUSUM)** test

Dùng làm early warning, không quyết định một mình.

## Đầu ra cho downstream

```json
{
  "ts": "2026-05-24T12:00:00Z",
  "regime": "TREND_UP",
  "confidence": 0.78,
  "probs": {
    "TREND_UP": 0.78,
    "TREND_DOWN": 0.03,
    "RANGE": 0.12,
    "HIGH_VOL": 0.07
  },
  "persistence_bars": 18,
  "method": "agreed"
}
```

## Quy tắc dùng regime trong signal fusion

| Regime | Trọng số nhóm tín hiệu |
|---|---|
| TREND_UP/DOWN | Technical 35%, Structure 25%, Macro 25%, Micro 15% |
| RANGE | Technical 30%, Structure 30%, Micro 25%, Macro 15% |
| EVENT | Macro 45%, Micro 25%, Structure 20%, Technical 10% |
| HIGH_VOL | Bắt buộc giảm size 50%, ưu tiên fade extremes |
| ILLIQUID | WAIT hard |

## Pitfalls

- **HMM overfitting:** đừng dùng quá nhiều states. 3-4 là sweet spot.
- **State label drift:** sau re-train, mapping state→label có thể đảo. Phải re-label tự động.
- **Lookback ngắn:** HMM cần ≥ 200 bars để stable inference.
- **Non-stationary:** nếu market chuyển structural regime (ví dụ post-2022 gold bull), retrain full không incremental.
