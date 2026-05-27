# XAUUSD AI Signaling System — Documentation

Bộ tài liệu thiết kế và triển khai hệ thống AI phát tín hiệu Buy/Sell/Wait cho XAUUSD, kết hợp rule-based engine, machine learning, meta-labeling và risk management.

## Cấu trúc tài liệu

| # | File | Mô tả |
|---|---|---|
| 00 | [Project Overview](./00-project-overview.md) | Tầm nhìn, scope, triết lý thiết kế |
| 01 | [System Architecture](./01-architecture.md) | Kiến trúc hệ thống, layer, data flow |
| 02 | [Data Sources](./02-data-sources.md) | Nguồn dữ liệu, schema, ingestion |
| 03 | [Feature Engineering](./03-feature-engineering.md) | Feature theo từng nhóm |
| 04 | [Regime Detection](./04-regime-detection.md) | HMM + rule-based regime classifier |
| 05 | [Technical Signals](./05-technical-signals.md) | Indicator, tham số, setup |
| 06 | [Macro Layer](./06-macro-layer.md) | Fed, USD, real yields, calendar |
| 07 | [Microstructure Filters](./07-microstructure-filters.md) | Spread, depth, false breakout |
| 08 | [ML Models](./08-ml-models.md) | GRU, LSTM, Transformer, hybrid |
| 09 | [Meta-Labeling](./09-meta-labeling.md) | Lopez de Prado + Triple Barrier |
| 10 | [Signal Fusion & Decision](./10-signal-fusion-decision.md) | Scoring, ngưỡng, veto |
| 11 | [Risk Management](./11-risk-management.md) | Sizing, R, drawdown limits |
| 12 | [Event Handling](./12-event-handling.md) | Blackout, news, calendar |
| 13 | [Backtesting Validation](./13-backtesting-validation.md) | WFA, CPCV, PBO, DSR |
| 14 | [Performance Metrics](./14-performance-metrics.md) | Sharpe, Sortino, Calmar, etc |
| 15 | [Tech Stack](./15-tech-stack.md) | Libraries, infra, deployment |
| 16 | [Implementation Roadmap](./16-implementation-roadmap.md) | Phase 1–6 |
| 17 | [Signal Output Spec](./17-output-spec.md) | JSON schema của signal |
| R | [References](./references.md) | Tất cả URL nguồn (Fed/BLS/BEA/CFTC/WGC/CME/LBMA/BIS, paper academic, ML libs) |

## Cách dùng

- **Người mới đọc lần đầu:** đọc 00 → 01 → 16 (roadmap) để có big picture
- **Developer triển khai:** đọc theo thứ tự tài liệu, mỗi file là 1 module
- **Quant researcher:** ưu tiên 04, 08, 09, 13, 14
- **Risk manager:** ưu tiên 10, 11, 12

## Tài liệu nguồn

Hai tài liệu nghiên cứu gốc:
- `../deep-research-report.md` — Khung nghiên cứu chi tiết
- `../summary.md` — Tóm tắt dễ tiếp cận

## Nguyên tắc

1. **Regime trước, tín hiệu sau, risk cuối cùng**
2. **WAIT là output hợp lệ và quan trọng**
3. **Macro = prior, không phải định luật cứng**
4. **Backtest đúng quan trọng hơn model phức tạp**
5. **Tín hiệu ít nhưng sạch > tín hiệu dày mà nhiễu**
