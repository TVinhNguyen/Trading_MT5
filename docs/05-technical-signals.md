# 05 — Technical Signals

## Cấu trúc timeframe

| Timeframe | Vai trò |
|---|---|
| D1 | Macro bias dài hạn, key levels |
| H4 | Primary bias, market structure |
| H1 | Setup identification |
| M15 | Entry trigger, primary signal frequency |
| M5/M1 | Confirmation chỉ khi có depth/spread tốt |

**Quy tắc:** signal M15 không được ngược H4 bias trừ khi có macro/structure override rõ ràng.

## Indicator catalogue

### Trend indicators

| Indicator | Params | Sử dụng |
|---|---|---|
| EMA 20 | 20 | Short-term momentum |
| EMA 50 | 50 | Intraday trend baseline |
| EMA 200 | 200 | Macro trend filter |
| ADX 14 | 14 | Trend strength (>22 trend, <18 range) |
| DI+ / DI- | 14 | Direction within trend |
| EMA slope | rate of change 5 bars | Trend acceleration |

**Rule trend bullish:** close > EMA 50 > EMA 200 + EMA 50 slope > 0 + ADX rising

### Momentum indicators

| Indicator | Params | Use case |
|---|---|---|
| RSI 7 | 7 | Fast intraday timing |
| RSI 14 | 14 | Standard |
| RSI 21 | 21 | Smoothed for HTF |
| MACD | 12/26/9 (swing), 8/21/5 (intraday) | Histogram flip |
| Stochastic | 14/3/3 | Range mean reversion |
| Williams %R | 14 | Confirmation |

**RSI rules theo regime:**
- Trend: pullback đến RSI 40-50, reclaim > 55 = buy signal
- Range: fade < 30 (buy) / > 70 (sell)
- Adjust 35/65 nếu high vol

### Volatility indicators

| Indicator | Params | Output |
|---|---|---|
| ATR 14 | 14 | Stop placement, position size |
| ATR percentile | rolling 252 | Volatility regime |
| Bollinger Bands | 20, 2σ | Range boundaries |
| BB Width | 20 | Squeeze detection |
| Keltner Channels | 20, 1.5×ATR | Squeeze confirmation |
| Donchian | 20 | Breakout reference |

**Squeeze setup:** BB inside Keltner → wait → BB expand outside Keltner = breakout trigger

### VWAP family

| Type | Anchor |
|---|---|
| Session VWAP | Daily open (00:00 UTC hoặc 17:00 NY close) |
| AVWAP Weekly | Weekly open (Sunday 22:00 UTC) |
| AVWAP Monthly | First trading day month |
| AVWAP FOMC | Last FOMC release bar |
| AVWAP CPI | Last CPI release bar |
| AVWAP Swing High/Low | Major pivot |

VWAP reclaim/reject là một trong signal mạnh nhất cho XAUUSD.

### Market structure (manual + auto)

| Concept | Detection |
|---|---|
| Higher high / lower low | Pivot detection 3-5 bars |
| Prior day high/low | Daily OHLC |
| Asia range | 00:00-07:00 UTC high/low |
| London range | 07:00-12:00 UTC high/low |
| Weekly high/low | Last 5 daily bars |
| Order blocks (optional) | Latest bullish/bearish candle before sharp move |
| Fair value gaps | 3-candle imbalance pattern |

## Setup catalogue (per regime)

### TREND_UP setups

**Setup T1: EMA Pullback Continuation**
```
Conditions:
- H4: close > EMA 50, EMA 50 slope > 0
- H1: ADX > 22, DI+ > DI-
- M15: pullback to EMA 20 hoặc EMA 50
- M15: RSI hồi 40-50 rồi cross > 55
- M15: bullish engulfing hoặc reclaim bar
- Spread normal, no blackout

Entry: market hoặc limit ở EMA 20
SL: prior swing low - 0.5×ATR
TP1: 1.5R
TP2: prior day high hoặc 2.5R
```

**Setup T2: Breakout Retest**
```
Conditions:
- M15: break above resistance (prior day high, AVWAP, weekly high)
- M15: pullback to broken level (now support)
- Spread bình thường, depth confirm
- Volume on breakout > 1.5x median

Entry: at retest level
SL: 1×ATR below retest
TP1: 1.8R
TP2: next resistance hoặc 3R
```

**Setup T3: VWAP Reclaim**
```
Conditions:
- Session VWAP intact as support
- Pullback to VWAP, reject lower wick
- M15 close > VWAP
- HTF bias confirmation

Entry: M15 close > VWAP
SL: low of reclaim candle - 0.3×ATR
TP: prior session high
```

### TREND_DOWN setups
Mirror của TREND_UP, đảo dấu. Sell pullback at EMA, sell breakout retest, sell VWAP reject.

### RANGE setups

**Setup R1: BB Extreme Fade**
```
Conditions:
- ADX < 18
- Price tag BB lower (long) hoặc upper (short)
- RSI confirms (<35 long, >65 short)
- Reversal candle (pin bar, engulfing)
- No major level just beyond

Entry: at close of reversal candle
SL: 0.5×ATR beyond BB extreme
TP: middle BB (VWAP) hoặc opposite BB
```

**Setup R2: Range Boundary Rejection**
```
Conditions:
- Clearly defined H1 range (≥ 5 touches)
- Price tests boundary, rejects
- Volume drops at boundary
- Time of day low activity (Asia, US close)

Entry: market on rejection confirmation
SL: 0.3×ATR beyond range boundary
TP: opposite boundary - 0.3×ATR
```

### EVENT setups

**Setup E1: Post-News Retest Continuation**
```
Conditions:
- High-impact news already released (>10 min ago)
- Spread normalized to < 1.5x median
- Initial spike direction established
- Price retests breakout/breakdown level
- Yields/USD confirm direction
- M15 reject at retest

Entry: at retest confirmation
SL: beyond initial spike high/low
TP1: 1.5R
TP2: extension target (1.272 fib of spike)
```

### HIGH_VOL setups
Giảm size 50%. Chỉ trade với extreme caution:
- Fade extreme tails when ATR spike + RSI extreme + structure level
- Hoặc WAIT

## Signal scoring per setup

Mỗi setup được chấm điểm 0-100:

```python
def score_setup_t1(features):
    score = 0
    # HTF alignment (max 30)
    if features['h4_close_above_ema50']: score += 15
    if features['h4_ema50_slope'] > 0: score += 15

    # Trend strength (max 20)
    adx = features['h1_adx']
    if adx > 28: score += 20
    elif adx > 22: score += 12

    # Setup quality (max 30)
    if features['m15_at_ema20']: score += 15
    if features['m15_rsi_reclaim_55']: score += 15

    # Confirmation (max 20)
    if features['m15_bullish_candle']: score += 10
    if features['volume_z'] > 0.5: score += 10

    return score

# Threshold: score >= 70 → eligible signal
```

## Anti-patterns

- ❌ Single indicator triggers (RSI < 30 = buy)
- ❌ Counter-trend signal khi HTF strongly trending
- ❌ Entry exactly at round numbers (1900, 2000) — usually swept
- ❌ Breakout chase without retest hoặc volume confirm
- ❌ Trade trong 30 phút sau open phiên không có liquidity
- ❌ Stack indicators saying cùng một thing (3 oscillators)

## Tham số tuning

Tham số trong file này là **starting point**. Phải tune qua walk-forward:
- Parameter ranges: ±30% từ default
- Optimization metric: Deflated Sharpe Ratio (không phải win-rate)
- Re-optimize quarterly
- Save tham số per regime, không global
