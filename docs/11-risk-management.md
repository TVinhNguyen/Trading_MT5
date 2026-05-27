# 11 — Risk Management

## Triết lý

Risk engine là **layer cuối cùng và có quyền veto cao nhất**. Kể cả signal đẹp nhất cũng có thể bị reject nếu vi phạm risk rules.

- Bảo vệ vốn > tối đa hóa lợi nhuận
- WAIT là quyết định tốt khi không chắc
- Position sizing dựa trên ATR + confidence, không phải % vốn cố định cho mọi setup

## Risk rules tiers

### Tier 1 — Per-trade rules

| Rule | Default | Notes |
|---|---|---|
| Max risk per trade | 0.5% capital | Range: 0.25%–0.75% |
| Min R:R to TP1 | 1.5 | Reject signal nếu thấp hơn |
| Min stop distance | 1.0 × ATR | Tránh nhiễu intraday |
| Max stop distance | 3.0 × ATR | Tránh setup quá rộng |
| Min trade size | 0.01 lot | Practical minimum |
| Max trade size | Calculated from risk %, capital, SL distance |

### Tier 2 — Concurrent position limits

| Rule | Default |
|---|---|
| Max open positions | 1 (XAUUSD only) |
| Max correlated exposure | 1 (no other gold pairs) |
| Max position size scaling | 2x normal (only if pyramiding allowed & in profit) |

### Tier 3 — Daily/weekly limits

| Rule | Default | Action |
|---|---|---|
| Daily loss limit | -2R (~-1% capital) | Stop trading rest of day |
| Daily profit lock | +5R | Optional: stop or reduce size 50% |
| Weekly loss limit | -6R | Stop trading rest of week |
| Monthly drawdown | -10% capital | Emergency stop, review system |
| Max consecutive losses | 3 | Cooldown 30 min + size reduction 50% next 2 trades |

### Tier 4 — Volatility & event guards

| Rule | Trigger | Action |
|---|---|---|
| ATR spike | ATR_5m > 3x median | Pause 15 min |
| Spread blowup | Spread > 3x median | Pause until normalize |
| Pre-news blackout | T-30m FOMC, T-15m CPI/NFP | Reject new entries |
| Post-news whipsaw | First 10-15m after release | Reject new entries |
| Weekend gap risk | Friday 21:00+ UTC | Close intraday positions |

## Position sizing

### Standard sizing (fixed-fraction adjusted)

```python
def position_size(capital, risk_pct, entry, stop_loss, instrument_meta):
    """
    Compute position size in lots.
    instrument_meta: {'tick_value', 'tick_size', 'contract_size'}
    """
    risk_amount = capital * risk_pct
    stop_distance_price = abs(entry - stop_loss)
    stop_distance_ticks = stop_distance_price / instrument_meta['tick_size']
    risk_per_lot = stop_distance_ticks * instrument_meta['tick_value']

    lots = risk_amount / risk_per_lot
    return round(lots, 2)
```

### Confidence-adjusted sizing

```python
def confidence_adjusted_size(base_size, confidence, regime, vol_state):
    """
    confidence: from meta-labeler ∈ [0, 1]
    """
    # Confidence multiplier
    if confidence > 0.75:
        conf_mult = 1.2
    elif confidence > 0.65:
        conf_mult = 1.0
    elif confidence > 0.55:
        conf_mult = 0.7
    else:
        conf_mult = 0.5

    # Regime multiplier
    regime_mult = {
        'TREND_UP': 1.0,
        'TREND_DOWN': 1.0,
        'RANGE': 0.8,
        'EVENT': 0.6,  # post-event
        'HIGH_VOL': 0.5,
        'NEUTRAL': 0.7,
    }.get(regime, 1.0)

    # Volatility adjustment (inverse vol weighting)
    vol_mult = min(1.0, 0.5 / vol_state['atr_percentile_60d'])

    return base_size * conf_mult * regime_mult * vol_mult
```

### Fractional Kelly sizing

```python
def fractional_kelly(p_win, payoff_ratio, fraction=0.25, max_size=0.02):
    """
    p_win: probability from meta-labeler
    payoff_ratio: avg_win / avg_loss
    fraction: 0.25 = quarter Kelly (recommended for safety)
    max_size: cap as fraction of capital (2%)
    """
    full_kelly = (p_win * payoff_ratio - (1 - p_win)) / payoff_ratio
    safe = max(0, full_kelly * fraction)
    return min(safe, max_size)
```

## Stop-loss placement

```python
def smart_stop_loss(direction, entry, atr, structure):
    """
    structure: dict with prior_swing_low/high, asia_low/high, key_levels
    Returns SL outside meaningful structure + ATR buffer.
    """
    if direction == 'BUY':
        candidates = []
        # Below recent swing low
        candidates.append(structure['prior_swing_low'] - 0.5 * atr)
        # Below Asia range low if relevant
        if structure.get('asia_low'):
            candidates.append(structure['asia_low'] - 0.3 * atr)
        # Conservative ATR-based
        candidates.append(entry - 2.0 * atr)

        # Take tightest meaningful (highest of these)
        sl = max(c for c in candidates if c < entry)
    else:  # SELL
        candidates = []
        candidates.append(structure['prior_swing_high'] + 0.5 * atr)
        if structure.get('asia_high'):
            candidates.append(structure['asia_high'] + 0.3 * atr)
        candidates.append(entry + 2.0 * atr)
        sl = min(c for c in candidates if c > entry)

    return sl
```

## Take-profit strategy

### Partial close at TP1

```python
def partial_tp_plan(direction, entry, sl, regime):
    risk = abs(entry - sl)

    if regime in ['TREND_UP', 'TREND_DOWN']:
        tp1 = entry + (1 if direction == 'BUY' else -1) * 1.5 * risk
        tp2 = entry + (1 if direction == 'BUY' else -1) * 3.0 * risk
        tp1_close_pct = 0.5
        trail_after_tp1 = True
    elif regime == 'RANGE':
        tp1 = entry + (1 if direction == 'BUY' else -1) * 1.2 * risk
        tp2 = entry + (1 if direction == 'BUY' else -1) * 2.0 * risk
        tp1_close_pct = 0.7
        trail_after_tp1 = False
    else:
        tp1 = entry + (1 if direction == 'BUY' else -1) * 1.5 * risk
        tp2 = entry + (1 if direction == 'BUY' else -1) * 2.5 * risk
        tp1_close_pct = 0.5
        trail_after_tp1 = True

    return {
        'tp1': tp1, 'tp2': tp2,
        'tp1_close_pct': tp1_close_pct,
        'trail_after_tp1': trail_after_tp1,
    }
```

### Trailing stop after TP1

```python
def trailing_stop(direction, current_price, current_sl, atr,
                  trail_atr_mult=1.0):
    if direction == 'BUY':
        new_sl = current_price - trail_atr_mult * atr
        return max(new_sl, current_sl)  # never lower SL
    else:
        new_sl = current_price + trail_atr_mult * atr
        return min(new_sl, current_sl)
```

## Risk engine state machine

```python
class RiskEngine:
    def __init__(self, capital, config):
        self.capital = capital
        self.config = config
        self.state = {
            'daily_r': 0.0,
            'weekly_r': 0.0,
            'consecutive_losses': 0,
            'last_stop_out_ts': None,
            'positions_open': 0,
            'trading_halted': False,
        }

    def check_can_trade(self, signal, now):
        # Check halt
        if self.state['trading_halted']:
            return reject('halted')

        # Daily loss limit
        if self.state['daily_r'] <= self.config['daily_loss_limit']:
            return reject('daily_loss_limit')

        # Weekly loss limit
        if self.state['weekly_r'] <= self.config['weekly_loss_limit']:
            return reject('weekly_loss_limit')

        # Consecutive losses cooldown
        if self.state['consecutive_losses'] >= 3:
            if (now - self.state['last_stop_out_ts']).seconds < 1800:
                return reject('cooldown_3_losses')

        # Position limit
        if self.state['positions_open'] >= self.config['max_positions']:
            return reject('position_limit')

        # R:R check
        if signal['rr_to_tp1'] < self.config['min_rr']:
            return reject('rr_too_low')

        return accept()

    def on_trade_close(self, trade_result):
        r = trade_result['profit_r']
        self.state['daily_r'] += r
        self.state['weekly_r'] += r
        if r < 0:
            self.state['consecutive_losses'] += 1
            self.state['last_stop_out_ts'] = trade_result['close_ts']
        else:
            self.state['consecutive_losses'] = 0
        self.state['positions_open'] -= 1
        self.persist_state()

    def reset_daily(self):
        self.state['daily_r'] = 0.0

    def reset_weekly(self):
        self.state['weekly_r'] = 0.0
```

## Slippage budget

```python
def check_slippage(expected_entry, actual_fill, max_slippage_pips=2):
    slippage = abs(actual_fill - expected_entry)
    if slippage > max_slippage_pips * 0.01:  # XAUUSD pip = 0.01
        return {'abort': True, 'slippage': slippage}
    return {'abort': False, 'slippage': slippage}
```

Nếu signal yêu cầu market order và slippage > budget → cancel, log, no retry trong 5 phút.

## Emergency shutdown

Auto-trigger:
- Drawdown > 10% capital → halt + alert
- 5 consecutive abnormal fills → halt + alert
- Data feed offline > 60s → halt + alert
- Volatility cascade (ATR > 5x normal) → halt + alert
- Risk engine state inconsistent → halt + alert + manual review

Manual review required to resume. Never auto-resume after emergency halt.

## Capital allocation across phases

| Phase | Capital allocation | Notes |
|---|---|---|
| Backtest validation | $0 (paper only) | |
| Shadow live | $0 (paper, real data) | 30 days minimum |
| Initial live | 5-10% of total trading capital | Validate slippage/spread real |
| Scaled live | 25-50% | After 2 months profitable live |
| Full deploy | 100% | After 6 months consistent metrics |

## Reporting

Risk engine outputs daily:
- Trades taken, win rate, avg R
- Daily P&L in R and $
- Drawdown current, max
- Risk events triggered (vetos, halts)
- Compliance check vs config

Weekly:
- Sharpe, Sortino, Calmar rolling 30d
- Per-regime performance
- Per-setup performance

## Anti-patterns

- ❌ Average down losing positions
- ❌ Move stop further away
- ❌ Increase size after losses to "recover"
- ❌ Skip cooldown after stop-out
- ❌ Trade during halted state by bypassing risk engine
- ❌ Same risk % regardless of setup confidence
