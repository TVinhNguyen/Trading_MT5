# 00 — Project Overview

## Vision

Xây dựng một hệ thống AI phát tín hiệu giao dịch XAUUSD (spot gold vs USD) có khả năng:
- Xuất tín hiệu **BUY / SELL / WAIT** với confidence score và lý do giải thích
- Hoạt động ổn định qua nhiều regime thị trường (trend, range, event-driven, illiquid)
- Tích hợp đa lớp: kỹ thuật + macro + microstructure + ML
- Quản trị rủi ro chặt chẽ bằng veto cứng và risk engine độc lập

## Scope

**Trong scope:**
- Phát tín hiệu XAUUSD trên timeframe M15 → H4 (primary)
- Backtesting framework với CPCV/WFA validation
- Live signal generation (paper trading hoặc real với broker MT5/cTrader)
- Explainability cho mọi tín hiệu
- Dashboard giám sát

**Ngoài scope (phase đầu):**
- Auto-execution (chỉ phát signal, không tự đặt lệnh)
- Multi-asset (chỉ XAUUSD)
- HFT (không trade dưới M1)
- Options/derivatives strategies

## Triết lý thiết kế

### 1. Regime-first
Mọi quyết định phải biết "thị trường đang ở chế độ nào" trước. Không có chiến lược nào tốt cho mọi regime.

### 2. Multi-layer scoring, không phải single-indicator
Không bao giờ: "RSI quá bán = Buy". Luôn: tổng điểm có trọng số từ macro + technical + microstructure + structure.

### 3. WAIT là tín hiệu hợp lệ
Không phát signal khi: gần news, spread xấu, regime không rõ, conflict tín hiệu. WAIT bảo vệ vốn.

### 4. Macro = Bayesian prior
USD mạnh và real yields tăng → bearish prior cho vàng, nhưng KHÔNG phải hard rule. Vàng có thể tăng bất chấp nếu risk-off mạnh.

### 5. Validate trước, deploy sau
Không chạy live nếu chưa qua: walk-forward → CPCV → Deflated Sharpe Ratio ≥ 0.95 → Probability of Backtest Overfitting < 50%.

> DSR là xác suất ∈ [0, 1] (theo Bailey & López de Prado), KHÔNG phải ratio. 0.95 = 95% xác suất true Sharpe vượt ngưỡng benchmark. Xem [13-backtesting-validation](./13-backtesting-validation.md#deflated-sharpe-ratio-dsr).

### 6. Meta-labeling, không monolithic ML
Primary model quyết định side. Secondary model (meta-labeler) quyết định có trade không. Tách biệt → dễ debug, dễ improve.

## User personas

| Persona | Nhu cầu chính |
|---|---|
| Retail trader có kỷ luật | Signal rõ ràng + lý do + entry/SL/TP cụ thể |
| Prop trader | Tín hiệu nhiều regime, R:R tốt, có thể scale size |
| Quant developer | Pipeline rõ, dễ extend, dễ A/B test |
| Risk manager | Hard veto, drawdown limits, transparency |

## Output cuối cùng

Mỗi signal là 1 JSON object (xem [17-output-spec](./17-output-spec.md)) gồm:
- Direction (BUY/SELL/WAIT)
- Confidence (0-100)
- Regime hiện tại
- Entry zone, SL, TP1, TP2
- R:R
- Lý do (macro/technical/microstructure)
- Cảnh báo (news, spread, volatility)
- Invalidation level

## Success criteria

Phase 1 (rule-based MVP):
- Sharpe > 0.8 trên out-of-sample
- Max drawdown < 15%
- Win-rate > 45% với R:R trung bình > 1.5

Phase 5 (full ML stack):
- Deflated Sharpe Ratio ≥ 0.97 (DSR là xác suất, cao hơn nghĩa là confidence cao hơn)
- PBO < 30%
- Calmar > 1.0
- Sharpe out-of-sample > 1.2
- Trade frequency: 5–20 signal/tuần (không spam)

## Phi mục tiêu

- KHÔNG đi tìm "Holy Grail" win-rate 90%
- KHÔNG tối đa hóa số lệnh
- KHÔNG dùng leverage cao như công cụ chính
- KHÔNG bắt đỉnh/đáy
- KHÔNG trade khi không hiểu vì sao tín hiệu xuất hiện
