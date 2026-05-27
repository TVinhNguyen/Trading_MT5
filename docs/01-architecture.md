# 01 — System Architecture

## High-level diagram

```
┌─────────────────────────────────────────────────────────────┐
│                     DATA INGESTION LAYER                     │
│  Broker feed │ CME futures │ Fed/BLS │ LBMA │ News API      │
└──────────────────────────┬──────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────┐
│                    FEATURE ENGINEERING                       │
│  Price features │ TA features │ Macro │ Microstructure       │
└──────────────────────────┬──────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────┐
│                    REGIME DETECTION                          │
│  HMM (probabilistic) + Rule-based (ADX/BB) ensemble          │
└──────────────────────────┬──────────────────────────────────┘
                           │
       ┌───────────────────┼───────────────────┐
       ▼                   ▼                   ▼
┌──────────────┐  ┌──────────────────┐  ┌─────────────────┐
│ TECHNICAL    │  │ MACRO LAYER      │  │ MICROSTRUCTURE  │
│ - EMA/ADX    │  │ - USD/real yield │  │ - Spread        │
│ - RSI/MACD   │  │ - Fed/CPI/NFP    │  │ - Depth         │
│ - BB/VWAP    │  │ - COT positioning│  │ - VWAP          │
│ - Structure  │  │ - CB demand      │  │ - False break   │
└──────┬───────┘  └────────┬─────────┘  └────────┬────────┘
       │                   │                     │
       └───────────────────┼─────────────────────┘
                           ▼
┌──────────────────────────────────────────────────────────────┐
│              PRIMARY MODEL (Signal Generator)                 │
│   Rule-based OR GRU/LSTM/Transformer → produces SIDE          │
└──────────────────────────┬──────────────────────────────────┘
                           ▼
┌──────────────────────────────────────────────────────────────┐
│            META-LABELER (Quality Filter)                      │
│   XGBoost/LightGBM → predicts P(trade succeeds)               │
│   If P < threshold → WAIT                                     │
└──────────────────────────┬──────────────────────────────────┘
                           ▼
┌──────────────────────────────────────────────────────────────┐
│                   RISK ENGINE (Veto)                          │
│   Spread/depth check │ News blackout │ Daily R limit          │
│   ATR sanity │ Position size calc                             │
└──────────────────────────┬──────────────────────────────────┘
                           ▼
┌──────────────────────────────────────────────────────────────┐
│              SIGNAL OUTPUT + EXPLAINABILITY                   │
│   JSON signal + reason chart + dashboard                      │
└──────────────────────────────────────────────────────────────┘
```

## Layer responsibilities

### Layer 1 — Data Ingestion
- Pull price (M1, M5, M15, H1, H4, D1) từ broker
- Pull futures depth/OI/CVOL từ CME
- Pull macro releases từ Fed/BLS/BEA
- Pull news calendar (ForexFactory/MQL5)
- Store vào time-series DB (TimescaleDB hoặc InfluxDB)

### Layer 2 — Feature Engineering
- Compute TA features (EMA, RSI, ATR, ADX, BB, MACD, VWAP)
- Compute macro features (USD index delta, real yield delta)
- Compute microstructure features (spread z-score, depth imbalance)
- Output: feature dataframe theo bar

### Layer 3 — Regime Detection
- HMM 4-state với observation = (returns, vol, USD, real yield)
- Rule-based backup (ADX + BB width)
- Output: regime label + probability vector

### Layer 4 — Signal Generators (3 song song)
- **Technical:** kết hợp indicator theo regime
- **Macro:** directional bias từ macro context
- **Microstructure:** xác nhận chất lượng entry

### Layer 5 — Primary Model
- Phase 1: rule-based scoring
- Phase 5+: ML model (GRU/LSTM/Transformer) predict direction

### Layer 6 — Meta-Labeler
- Input: primary signal + features
- Output: P(trade thành công)
- Filter signal có P thấp → WAIT

### Layer 7 — Risk Engine
- Hard veto: news, spread, depth, daily R
- Position sizing dựa trên ATR và confidence
- Stop-loss/take-profit placement

### Layer 8 — Output & Explainability
- JSON signal + dashboard
- Reason breakdown: macro X%, technical Y%, micro Z%
- Audit log

## Data flow timing

| Frequency | Component |
|---|---|
| Real-time (tick/M1) | Spread, depth, slippage monitor |
| Mỗi M5 | Microstructure features, false-break detection |
| Mỗi M15 | Primary signal evaluation |
| Mỗi H1 | Regime re-classification, technical setup scan |
| Mỗi H4 | HTF bias update |
| Daily 00:00 UTC | Macro context refresh, COT update (weekly) |
| Event-driven | News blackout activation |

## Decoupling principle

Mỗi layer phải:
- Có input/output contract rõ ràng (Pydantic schema)
- Có thể test độc lập với mock data
- Không gọi trực tiếp layer khác — qua message queue (Redis Streams hoặc Kafka)
- Log mọi quyết định để audit

## Failure modes & circuit breakers

| Failure | Phản ứng hệ thống |
|---|---|
| Data feed mất > 30s | WAIT mode, alert |
| Spread > 3x median | Veto mọi signal mới |
| 3 consecutive losses | Cooldown 30 phút |
| Daily R < -2 | Stop trading hết ngày |
| Model prediction NaN | Fallback rule-based |
| Calendar API down | Conservative blackout (giả định có news) |

## Tech stack summary

Chi tiết ở [15-tech-stack](./15-tech-stack.md). Tóm tắt:
- **Language:** Python 3.11+
- **ML:** PyTorch, scikit-learn, XGBoost, LightGBM, hmmlearn
- **TA:** pandas-ta hoặc TA-Lib
- **Backtest:** Custom + vectorbt/backtrader
- **Data:** TimescaleDB
- **Orchestration:** Prefect hoặc Airflow
- **Live:** MetaTrader 5 Python API hoặc cTrader Open API
