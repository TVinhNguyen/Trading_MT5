# 10 — Signal Fusion & Decision Logic

## Mục tiêu

Tổng hợp output từ các layer khác (technical, macro, microstructure, ML primary, meta-labeler) thành **1 quyết định cuối cùng**: BUY / SELL / WAIT + entry/SL/TP + confidence.

## Decision flow

```
[ Regime detected ]
        │
        ▼
[ Check hard veto: news blackout, spread, depth, daily R ]
        │
        ├── Veto fail → WAIT
        ▼
[ Compute layer scores: technical, macro, micro, ML primary ]
        │
        ▼
[ Apply regime-specific weights ]
        │
        ▼
[ Aggregate composite score ∈ [-1, +1] ]
        │
        ▼
[ Apply meta-labeler filter ]
        │
        ├── P(success) < threshold → WAIT
        ▼
[ Apply final threshold gate ]
        │
        ├── composite ∈ [-thr_sell, +thr_buy] → WAIT
        ▼
[ Emit BUY hoặc SELL with sizing, SL, TP, reason ]
        │
        ▼
[ Risk engine final check + audit log ]
```

## Layer scores

Mỗi layer xuất score ∈ [-1, +1] (positive = bullish gold, negative = bearish):

| Layer | Source | Range |
|---|---|---|
| Technical | `score_technical()` | [-1, 1] |
| Macro | `compute_macro_bias()` (xem [06](./06-macro-layer.md)) | [-1, 1] |
| Microstructure | `microstructure_gate()` (xem [07](./07-microstructure-filters.md)) | [0, 1] (quality multiplier) |
| ML primary | `model.predict()` softmax | [-1, 1] derived from class probs |
| Structure | Prior day H/L, key level analysis | [-1, 1] |

## Regime weighting

| Regime | Tech | Struct | Macro | Micro |
|---|---|---|---|---|
| TREND_UP/DOWN | 0.35 | 0.25 | 0.25 | 0.15 |
| RANGE | 0.30 | 0.30 | 0.15 | 0.25 |
| EVENT (post) | 0.10 | 0.20 | 0.45 | 0.25 |
| HIGH_VOL | 0.20 | 0.25 | 0.30 | 0.25 + size_mult=0.5 |
| NEUTRAL | 0.25 | 0.25 | 0.25 | 0.25 |
| ILLIQUID | Hard veto |
| EVENT (in blackout) | Hard veto |

## Aggregation formula

```python
def compute_composite_score(layer_scores, regime):
    weights = REGIME_WEIGHTS[regime]

    # Micro score is quality multiplier, not directional
    micro_quality = layer_scores['microstructure']  # [0, 1]

    directional = (
        weights['tech'] * layer_scores['technical'] +
        weights['struct'] * layer_scores['structure'] +
        weights['macro'] * layer_scores['macro']
    )

    # Renormalize since tech/struct/macro might not sum to 1
    directional /= (weights['tech'] + weights['struct'] + weights['macro'])

    # Apply microstructure as quality multiplier
    composite = directional * micro_quality

    return np.clip(composite, -1, 1)
```

## ML primary integration

ML model output augments rule-based scores (not replaces in early phases):

```python
def integrate_ml_primary(rule_score, ml_probs, ml_weight=0.4):
    """
    ml_probs: {'p_down': x, 'p_flat': y, 'p_up': z}
    Converts ML output to score in [-1, 1] then blends.
    """
    ml_score = ml_probs['p_up'] - ml_probs['p_down']  # ∈ [-1, 1]
    blended = (1 - ml_weight) * rule_score + ml_weight * ml_score
    return blended
```

`ml_weight` ramp up từ 0 (Phase 1) → 0.4 (Phase 3) → 0.6 (Phase 5+).

## Decision thresholds

```python
THRESHOLDS = {
    'BUY':  +0.45,   # composite must be > +0.45 for BUY
    'SELL': -0.45,   # composite must be < -0.45 for SELL
    'STRONG_BUY':  +0.70,
    'STRONG_SELL': -0.70,
}

META_P_MIN = {
    'normal': 0.55,
    'event':  0.60,   # higher bar post-event
    'range':  0.58,
}

def make_decision(composite, meta_p, regime, micro_quality):
    # Quality gate
    if micro_quality < 0.4:
        return {'direction': 'WAIT', 'reason': 'poor_microstructure'}

    # Meta filter
    threshold_p = META_P_MIN.get(regime.lower(), META_P_MIN['normal'])
    if meta_p < threshold_p:
        return {'direction': 'WAIT', 'reason': 'meta_filter',
                'meta_p': meta_p, 'required': threshold_p}

    # Threshold gate
    if composite >= THRESHOLDS['BUY']:
        direction = 'BUY'
        confidence = min(1.0, (composite - THRESHOLDS['BUY']) / (1 - THRESHOLDS['BUY']) * meta_p)
    elif composite <= THRESHOLDS['SELL']:
        direction = 'SELL'
        confidence = min(1.0, (THRESHOLDS['SELL'] - composite) / (1 + THRESHOLDS['SELL']) * meta_p)
    else:
        return {'direction': 'WAIT', 'reason': 'composite_below_threshold',
                'composite': composite}

    return {
        'direction': direction,
        'confidence': confidence,
        'composite': composite,
        'meta_p': meta_p,
    }
```

## Entry / Stop / Target placement

```python
def compute_levels(direction, current_price, atr, regime, structure):
    """
    structure: dict with 'prior_swing_low', 'prior_swing_high', 'avwap', etc.
    """
    if direction == 'BUY':
        entry_min = current_price - 0.2 * atr  # allow limit fill
        entry_max = current_price + 0.1 * atr

        # SL outside nearest structure
        sl_candidates = [
            structure['prior_swing_low'] - 0.5 * atr,
            current_price - 2.0 * atr,
            structure['avwap'] - 1.0 * atr,
        ]
        sl = max(sl_candidates)  # tightest meaningful SL

        risk = current_price - sl
        if regime in ['TREND_UP', 'TREND_DOWN']:
            tp1 = current_price + 1.5 * risk
            tp2 = current_price + 2.5 * risk
        elif regime == 'RANGE':
            tp1 = current_price + 1.2 * risk
            tp2 = structure['range_top'] - 0.3 * atr
        else:
            tp1 = current_price + 1.5 * risk
            tp2 = current_price + 2.0 * risk

    else:  # SELL — mirror
        entry_min = current_price - 0.1 * atr
        entry_max = current_price + 0.2 * atr
        sl_candidates = [
            structure['prior_swing_high'] + 0.5 * atr,
            current_price + 2.0 * atr,
            structure['avwap'] + 1.0 * atr,
        ]
        sl = min(sl_candidates)
        risk = sl - current_price
        if regime in ['TREND_UP', 'TREND_DOWN']:
            tp1 = current_price - 1.5 * risk
            tp2 = current_price - 2.5 * risk
        elif regime == 'RANGE':
            tp1 = current_price - 1.2 * risk
            tp2 = structure['range_bottom'] + 0.3 * atr
        else:
            tp1 = current_price - 1.5 * risk
            tp2 = current_price - 2.0 * risk

    rr = (tp1 - current_price) / risk if direction == 'BUY' else (current_price - tp1) / risk

    return {
        'entry_min': entry_min,
        'entry_max': entry_max,
        'stop_loss': sl,
        'take_profit_1': tp1,
        'take_profit_2': tp2,
        'risk_per_unit': risk,
        'rr_to_tp1': rr,
    }
```

## R:R minimum enforcement

```python
def enforce_rr_min(levels, min_rr=1.5):
    """If R:R below minimum, reject signal."""
    if levels['rr_to_tp1'] < min_rr:
        return {'pass': False, 'reason': f"rr {levels['rr_to_tp1']:.2f} < {min_rr}"}
    return {'pass': True}
```

## Reason breakdown

Signal output phải có **lý do giải thích** cho người đọc:

```python
def build_reason(composite, layer_scores, meta_p, regime):
    contributions = {
        'macro': layer_scores['macro'] * REGIME_WEIGHTS[regime]['macro'],
        'technical': layer_scores['technical'] * REGIME_WEIGHTS[regime]['tech'],
        'structure': layer_scores['structure'] * REGIME_WEIGHTS[regime]['struct'],
    }
    sorted_contrib = sorted(contributions.items(), key=lambda x: abs(x[1]), reverse=True)

    primary_driver = sorted_contrib[0]
    secondary = sorted_contrib[1] if len(sorted_contrib) > 1 else None

    return {
        'primary_driver': primary_driver[0],
        'primary_contribution_pct': abs(primary_driver[1]) / sum(abs(c) for c in contributions.values()),
        'breakdown': contributions,
        'regime': regime,
        'meta_confidence': meta_p,
        'narrative': generate_narrative(primary_driver, secondary, regime, composite),
    }

def generate_narrative(primary, secondary, regime, composite):
    direction = 'bullish' if composite > 0 else 'bearish'
    return (
        f"Setup {direction} chính do {primary[0]} (đóng góp {abs(primary[1]):.2f}); "
        f"hỗ trợ thứ cấp từ {secondary[0]} ({abs(secondary[1]):.2f}). "
        f"Regime hiện tại: {regime}."
    )
```

## Conflict resolution rules

| Conflict | Resolution |
|---|---|
| Macro bullish + Technical bearish | Composite weighted as usual; if HTF technical strong, may reduce confidence |
| Tech bullish + Micro veto (poor liquidity) | WAIT |
| ML primary BUY + Rule-based SELL | If ml_weight < 0.5, rule wins; else flag for review, default WAIT |
| H4 trend down + M15 buy setup | Reject (HTF override) |
| Composite +0.5 + Meta P 0.45 | WAIT (meta filter) |

## Cooldown logic

```python
def apply_cooldown(state, current_ts, signal):
    """Prevent signal spam after losses or stop-outs."""
    if state['last_stop_out_ts']:
        elapsed = (current_ts - state['last_stop_out_ts']).total_seconds() / 60
        if elapsed < 30:  # 30-min cooldown after stop
            return {'direction': 'WAIT', 'reason': 'cooldown_post_stop'}

    if state['consecutive_losses'] >= 3:
        return {'direction': 'WAIT', 'reason': 'cooldown_3_losses'}

    if state['signals_in_last_hour'] >= 3:
        return {'direction': 'WAIT', 'reason': 'rate_limit'}

    return signal  # pass through
```

## Final assembly

```python
def emit_final_signal(bar, features, regime, layer_scores, ml_probs, meta_p, state):
    # Hard veto first
    veto = check_hard_veto(features, regime, state)
    if veto['veto']:
        return wait_signal(reason=veto['reason'])

    # Compute composite
    rule_score = compute_composite_score(layer_scores, regime)
    composite = integrate_ml_primary(rule_score, ml_probs)

    # Make decision
    decision = make_decision(composite, meta_p, regime, layer_scores['microstructure'])
    if decision['direction'] == 'WAIT':
        return wait_signal(**decision)

    # Compute levels
    levels = compute_levels(decision['direction'], bar['close'],
                           features['atr_14'], regime, get_structure(bar))

    # R:R check
    if not enforce_rr_min(levels)['pass']:
        return wait_signal(reason='rr_too_low')

    # Cooldown
    base_signal = {
        **decision,
        **levels,
        'reason': build_reason(composite, layer_scores, meta_p, regime),
        'warnings': collect_warnings(features),
        'ts': bar.name,
    }
    final = apply_cooldown(state, bar.name, base_signal)

    return final
```

## Anti-patterns

- ❌ Add new layer score without renormalizing weights
- ❌ Threshold too loose (BUY > 0.2) → spam signals
- ❌ Skip meta-labeler "vì lười" — that defeats the whole filter benefit
- ❌ Use same threshold cho mọi regime
- ❌ Allow signal when composite_score ∈ [-0.45, +0.45] (no-trade zone)
- ❌ Forget cooldown → consecutive losses
