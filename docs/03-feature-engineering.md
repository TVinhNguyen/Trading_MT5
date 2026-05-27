# 03 — Feature Engineering

## Nhóm features

### A. Price-based features (OHLCV)

| Feature | Công thức | Window |
|---|---|---|
| `log_return_1` | ln(close_t / close_{t-1}) | - |
| `log_return_5` | ln(close_t / close_{t-5}) | 5 |
| `realized_vol` | std(log_returns) × √(bars/year) | 20, 60 |
| `range_ratio` | (high - low) / close | - |
| `body_ratio` | abs(close - open) / (high - low) | - |
| `upper_wick_ratio` | (high - max(open, close)) / range | - |
| `lower_wick_ratio` | (min(open, close) - low) / range | - |
| `gap_ratio` | (open_t - close_{t-1}) / close_{t-1} | - |
| `close_to_high_pct` | (high - close) / high | - |
| `close_to_low_pct` | (close - low) / low | - |

### B. Technical indicator features

| Feature | Tham số khuyến nghị | Output |
|---|---|---|
| `ema_20`, `ema_50`, `ema_200` | period | giá trị + slope |
| `ema_distance` | (close - ema_50) / atr | normalized |
| `adx_14` | period 14 | + `di_plus`, `di_minus` |
| `atr_14`, `atr_percentile` | ATR + percentile rolling 252 bar | |
| `rsi_7`, `rsi_14`, `rsi_21` | 3 timeframe | |
| `rsi_divergence_flag` | regular + hidden divergence | binary |
| `macd_line`, `macd_signal`, `macd_hist` | 12/26/9 | |
| `macd_hist_flip` | sign change | binary |
| `bb_upper`, `bb_lower`, `bb_width`, `bb_pct_b` | 20, 2σ | |
| `bb_width_percentile` | rolling 60 bar | |
| `keltner_upper`, `keltner_lower` | 20, 1.5×ATR | |
| `squeeze_on` | bb inside keltner | binary |

### C. Volume & order flow

| Feature | Mô tả |
|---|---|
| `volume_z` | (volume - mean_20) / std_20 |
| `volume_ratio_5_20` | sum(vol_5) / sum(vol_20) |
| `cvd` | cumulative volume delta (cần tick data) |
| `vwap_session` | session-anchored VWAP |
| `vwap_distance` | (close - vwap) / atr |
| `avwap_weekly_open` | anchored từ weekly open |
| `avwap_fomc_last` | anchored từ FOMC bar gần nhất |

### D. Microstructure features

| Feature | Mô tả |
|---|---|
| `spread_z_5m` | spread z-score 5m bucket cùng phiên |
| `spread_pct_close` | spread / close × 10000 (bps) |
| `depth_imbalance_5lvl` | (bid_depth - ask_depth) / total |
| `depth_imbalance_persistence` | # consecutive snapshots same sign |
| `effective_spread` | 2 × |trade_price - mid| |
| `kyle_lambda` | price impact per unit volume |

### E. Macro features

| Feature | Cập nhật | Mô tả |
|---|---|---|
| `usd_index_level` | M15 | DXY hoặc broad USD |
| `usd_index_delta_1h`, `_4h`, `_1d` | M15 | % change |
| `usd_index_zscore_20d` | daily | |
| `treasury_10y_yield` | daily | nominal |
| `treasury_10y_real_yield` | daily | TIPS-derived |
| `real_yield_delta_1d`, `_5d` | daily | bps |
| `yield_curve_2s10s` | daily | |
| `fed_funds_rate` | event | from FOMC |
| `fed_funds_futures_implied_dec` | daily | implied policy |
| `breakeven_inflation_10y` | daily | |
| `vix_close` | daily | risk proxy |
| `move_index` | daily | bond vol |
| `dxy_correlation_rolling_20d` | daily | với XAUUSD |

### F. News & event features

| Feature | Mô tả |
|---|---|
| `minutes_to_next_high_impact_event` | từ calendar |
| `minutes_since_last_event` | |
| `in_blackout` | binary (30m trước FOMC, 15m trước CPI/NFP) |
| `event_surprise_score` | actual vs consensus (z-score) sau release |
| `news_sentiment_1h` | RavenPack/Refinitiv (nếu có) |

### G. Positioning features

| Feature | Cập nhật | Mô tả |
|---|---|---|
| `cot_mm_net` | weekly | Managed Money net position |
| `cot_mm_net_zscore_52w` | weekly | crowding indicator |
| `cot_mm_change_4w` | weekly | momentum |
| `etf_holdings_gld` | daily | tonnes |
| `etf_flow_5d` | daily | net inflow/outflow |

### H. Time/session features

| Feature | Mô tả |
|---|---|
| `hour_of_day_utc` | 0-23 |
| `day_of_week` | 0-6 |
| `session_asia`, `session_london`, `session_ny`, `session_overlap` | binary |
| `minutes_to_lbma_am_fix` | 10:30 London |
| `minutes_to_lbma_pm_fix` | 15:00 London |
| `is_month_end`, `is_quarter_end` | binary |
| `is_holiday_us`, `is_holiday_uk` | binary |

### I. Regime probability features (output từ HMM)

| Feature | Mô tả |
|---|---|
| `regime_prob_trend_up` | 0-1 |
| `regime_prob_trend_down` | 0-1 |
| `regime_prob_range` | 0-1 |
| `regime_prob_high_vol` | 0-1 |
| `regime_persistence_bars` | # bars in current regime |

## Feature pipeline design

```python
# Conceptual structure
class FeatureBuilder:
    def __init__(self, config: FeatureConfig):
        self.transformers = [
            PriceFeatures(),
            TAFeatures(periods=[14, 20, 50, 200]),
            VolumeFeatures(),
            MicrostructureFeatures(),
            MacroFeatures(),
            EventFeatures(calendar=Calendar()),
            CotFeatures(),
            TimeFeatures(),
            RegimeFeatures(model=hmm_model),
        ]

    def transform(self, df_bars, df_macro, df_micro) -> pd.DataFrame:
        out = df_bars.copy()
        for t in self.transformers:
            out = t.transform(out, df_macro, df_micro)
        return out
```

## Quy tắc bắt buộc

### 1. KHÔNG lookahead bias
- Mọi rolling/window phải dùng `.shift(1)` sau khi compute
- Feature dùng macro release: dùng `release_time + 1ms`, không phải `release_date`
- COT data publish thứ 6 với data thứ 3: chỉ dùng từ thứ 6 trở đi

### 2. Stationary transform
- Returns thay vì prices (cho ML input)
- Z-score / percentile cho features có scale lớn
- Differences cho yields (bps change)

### 3. Missing value handling

Theo policy chi tiết trong [02-data-sources](./02-data-sources.md#forward-fill-policy-cho-macro):

- **Macro event release** (CPI/NFP/PCE/FOMC/GDP): KHÔNG ffill qua release time. Trước release dùng prior, sau release dùng actual.
- **Macro daily state** (yields, USD index, VIX): as-of join, ffill tối đa 1 trading day để cover weekend/holiday.
- **Macro weekly state** (COT): ffill đến lần release tiếp theo (Friday 3:30pm ET).
- **Microstructure**: KHÔNG fill, mark NaN → feature `data_quality` = poor.
- **Price**: gap mark, không interpolate.

### 4. Feature stability
- Track feature mean/std weekly — alert nếu drift > 2σ
- Drop feature nếu nan_ratio > 30% rolling

### 5. Multicollinearity
- Tính corr matrix trước khi train
- Nếu corr > 0.95 giữa 2 feature → giữ 1
- Dùng VIF cho linear model

## Feature store

Lưu features đã tính vào feature store để:
- Backtest và live dùng cùng feature definitions
- Tránh re-compute đắt
- Versioning feature definitions (Git + DVC)

**Options:**
- **Feast** (open source) — phù hợp scale
- **DuckDB + Parquet** — đơn giản, đủ cho 1 symbol
- **Tự build** với SQLAlchemy + TimescaleDB

## Feature importance audit

Định kỳ (monthly):
- Run SHAP trên meta-labeler để xem feature nào contribute
- Drop features có importance < 0.001
- Test thêm features mới qua A/B
