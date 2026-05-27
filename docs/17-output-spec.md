# 17 — Signal Output Spec

## Purpose

Định nghĩa **strict JSON schema** cho mỗi signal mà hệ thống xuất. Consumer có thể là:
- Dashboard hiển thị cho người dùng
- Notification (Telegram bot, email)
- Audit log
- API for external integrators
- Future auto-execution engine

## Signal schema (v1)

```json
{
  "signal_id": "sig_2026-05-24_120000_xauusd_abc123",
  "version": "1.0.0",
  "ts": "2026-05-24T12:00:00.000Z",
  "symbol": "XAUUSD",
  "timeframe": "M15",

  "direction": "BUY",
  "confidence": 0.72,
  "size_recommendation": {
    "risk_pct": 0.005,
    "lots": 0.15,
    "size_multiplier": 0.9,
    "max_loss_usd": 50.00
  },

  "regime": {
    "label": "TREND_UP",
    "confidence": 0.78,
    "probs": {
      "TREND_UP": 0.78,
      "TREND_DOWN": 0.03,
      "RANGE": 0.12,
      "HIGH_VOL": 0.07
    },
    "persistence_bars": 18,
    "method": "ensemble"
  },

  "entry": {
    "type": "limit_pullback",
    "zone_min": 2338.20,
    "zone_max": 2341.50,
    "reference_price": 2340.00,
    "max_wait_bars": 4
  },

  "stop_loss": {
    "price": 2331.00,
    "distance_pips": 90,
    "distance_atr": 1.5,
    "placement_logic": "below_prior_swing_low_minus_atr_buffer"
  },

  "take_profit": {
    "tp1": {
      "price": 2355.00,
      "rr": 1.67,
      "close_pct": 0.50
    },
    "tp2": {
      "price": 2367.00,
      "rr": 3.00,
      "close_pct": 0.50
    },
    "trailing": {
      "enabled_after": "tp1",
      "trail_atr_mult": 1.0
    }
  },

  "invalidation": {
    "price": 2335.00,
    "condition": "if H1 close below this level before TP1, exit immediately"
  },

  "reason": {
    "primary_driver": "macro",
    "primary_contribution_pct": 0.42,
    "narrative": "Setup bullish chính do macro (real yields giảm 8bps, USD index -0.4%), hỗ trợ thứ cấp từ technical (H4 trend up, M15 reclaim AVWAP). Regime TREND_UP với confidence 0.78.",
    "breakdown": {
      "macro": 0.42,
      "technical": 0.31,
      "structure": 0.18,
      "microstructure_quality": 0.85
    },
    "setup_id": "T1_ema_pullback_continuation",
    "macro_signals": [
      {"factor": "real_yield_10y", "value": -8.0, "unit": "bps_1d", "interpretation": "bullish_gold"},
      {"factor": "usd_index", "value": -0.4, "unit": "pct_1d", "interpretation": "bullish_gold"},
      {"factor": "fed_funds_implied_dec", "value": -0.25, "unit": "pct", "interpretation": "bullish_gold"}
    ],
    "technical_signals": [
      {"factor": "h4_trend", "value": "bullish", "ema50_slope": 0.15},
      {"factor": "h1_adx", "value": 24.5, "interpretation": "trending"},
      {"factor": "m15_pullback_to_ema20", "value": true},
      {"factor": "m15_rsi_reclaim_55", "value": true, "rsi": 56.2},
      {"factor": "vwap_reclaim", "value": true}
    ]
  },

  "ml_components": {
    "primary_model": {
      "version": "gru_v1.2.3",
      "p_up": 0.62,
      "p_flat": 0.28,
      "p_down": 0.10
    },
    "meta_labeler": {
      "version": "lgbm_meta_v0.8.1",
      "p_success": 0.71,
      "threshold_used": 0.55
    }
  },

  "warnings": [
    {
      "level": "info",
      "message": "FOMC meeting in 18 hours - consider reducing size or closing before"
    }
  ],

  "context": {
    "next_high_impact_event": {
      "name": "FOMC Statement",
      "time": "2026-05-25T18:00:00.000Z",
      "minutes_until": 1080,
      "importance": 4
    },
    "session": "london_ny_overlap",
    "spread_bps": 1.8,
    "spread_vs_median_ratio": 0.95,
    "atr_14_m15": 6.0,
    "atr_percentile_60d": 0.55,
    "cvol_30d": 14.2,
    "cvol_percentile_60d": 0.38
  },

  "audit": {
    "engine_version": "1.0.0",
    "config_hash": "a1b2c3d4e5f6",
    "data_quality": "good",
    "computation_time_ms": 145,
    "rule_versions_applied": ["regime_v2", "fusion_v3", "risk_v1.5"]
  }
}
```

## WAIT signal schema

WAIT signal vẫn phải có đầy đủ `regime`, `reason`, `context`, `audit` để pass Pydantic validation. Chỉ entry/SL/TP/invalidation/size_recommendation là `null`.

```json
{
  "signal_id": "sig_2026-05-24_121500_xauusd_def456",
  "version": "1.0.0",
  "ts": "2026-05-24T12:15:00.000Z",
  "symbol": "XAUUSD",
  "timeframe": "M15",

  "direction": "WAIT",
  "confidence": 0,
  "size_recommendation": null,

  "regime": {
    "label": "EVENT",
    "confidence": 1.0,
    "probs": {
      "TREND_UP": 0.20,
      "TREND_DOWN": 0.18,
      "RANGE": 0.30,
      "HIGH_VOL": 0.32
    },
    "persistence_bars": 0,
    "method": "veto"
  },

  "entry": null,
  "stop_loss": null,
  "take_profit": null,
  "invalidation": null,

  "reason": {
    "primary_driver": "blackout",
    "primary_contribution_pct": 1.0,
    "narrative": "CPI release in 12 minutes. New entries paused until 20 minutes post-release.",
    "breakdown": {
      "blackout": 1.0,
      "macro": 0.0,
      "technical": 0.0,
      "structure": 0.0
    },
    "setup_id": null,
    "macro_signals": [],
    "technical_signals": [],
    "rejection_reasons": [
      "pre_cpi_blackout"
    ]
  },

  "ml_components": null,

  "warnings": [
    {
      "level": "info",
      "message": "Resume signal evaluation 20 minutes after CPI release"
    }
  ],

  "context": {
    "next_high_impact_event": {
      "name": "US CPI YoY",
      "time": "2026-05-24T12:30:00.000Z",
      "minutes_until": 12,
      "importance": 4
    },
    "session": "london_ny_overlap",
    "spread_bps": 2.1,
    "spread_vs_median_ratio": 1.10,
    "atr_14_m15": 6.2,
    "atr_percentile_60d": 0.58,
    "cvol_30d": 14.5,
    "cvol_percentile_60d": 0.41
  },

  "audit": {
    "engine_version": "1.0.0",
    "config_hash": "a1b2c3d4e5f6",
    "data_quality": "good",
    "computation_time_ms": 28,
    "rule_versions_applied": ["regime_v2", "fusion_v3", "risk_v1.5"]
  }
}
```

## Pydantic schema (Python)

```python
from datetime import datetime
from enum import Enum
from typing import Optional, List, Dict, Any
from pydantic import BaseModel, Field, condecimal

class Direction(str, Enum):
    BUY = "BUY"
    SELL = "SELL"
    WAIT = "WAIT"

class Regime(str, Enum):
    TREND_UP = "TREND_UP"
    TREND_DOWN = "TREND_DOWN"
    RANGE = "RANGE"
    EVENT = "EVENT"
    HIGH_VOL = "HIGH_VOL"
    ILLIQUID = "ILLIQUID"
    NEUTRAL = "NEUTRAL"

class SizeRecommendation(BaseModel):
    risk_pct: float = Field(..., ge=0, le=0.05)
    lots: float = Field(..., ge=0)
    size_multiplier: float = Field(default=1.0, ge=0, le=2.0)
    max_loss_usd: float

class RegimeInfo(BaseModel):
    label: Regime
    confidence: float = Field(..., ge=0, le=1)
    probs: Dict[str, float] = Field(default_factory=dict)
    persistence_bars: Optional[int] = None
    method: Optional[str] = None

class EntrySpec(BaseModel):
    type: str  # "market", "limit_pullback", "limit_breakout"
    zone_min: float
    zone_max: float
    reference_price: float
    max_wait_bars: int = 8

class StopLossSpec(BaseModel):
    price: float
    distance_pips: float
    distance_atr: float
    placement_logic: str

class TakeProfitLevel(BaseModel):
    price: float
    rr: float = Field(..., ge=0)
    close_pct: float = Field(..., ge=0, le=1)

class TrailingSpec(BaseModel):
    enabled_after: str = "tp1"
    trail_atr_mult: float = 1.0

class TakeProfitSpec(BaseModel):
    tp1: TakeProfitLevel
    tp2: Optional[TakeProfitLevel] = None
    trailing: Optional[TrailingSpec] = None

class InvalidationSpec(BaseModel):
    price: float
    condition: str

class MacroSignal(BaseModel):
    factor: str
    value: Any
    unit: Optional[str] = None
    interpretation: Optional[str] = None

class ReasonBreakdown(BaseModel):
    primary_driver: str
    primary_contribution_pct: float
    narrative: str
    breakdown: Dict[str, float]
    setup_id: Optional[str] = None
    macro_signals: List[MacroSignal] = Field(default_factory=list)
    technical_signals: List[Dict[str, Any]] = Field(default_factory=list)
    rejection_reasons: List[str] = Field(default_factory=list)

class MLPrimaryOutput(BaseModel):
    version: str
    p_up: float = Field(..., ge=0, le=1)
    p_flat: float = Field(..., ge=0, le=1)
    p_down: float = Field(..., ge=0, le=1)

class MLMetaOutput(BaseModel):
    version: str
    p_success: float = Field(..., ge=0, le=1)
    threshold_used: float

class MLComponents(BaseModel):
    primary_model: Optional[MLPrimaryOutput] = None
    meta_labeler: Optional[MLMetaOutput] = None

class Warning(BaseModel):
    level: str  # "info", "warning", "critical"
    message: str

class EventInfo(BaseModel):
    name: str
    time: datetime
    minutes_until: int
    importance: int

class SignalContext(BaseModel):
    next_high_impact_event: Optional[EventInfo] = None
    session: str
    spread_bps: float
    spread_vs_median_ratio: float
    atr_14_m15: float
    atr_percentile_60d: float
    cvol_30d: Optional[float] = None
    cvol_percentile_60d: Optional[float] = None

class SignalAudit(BaseModel):
    engine_version: str
    config_hash: str
    data_quality: str
    computation_time_ms: int
    rule_versions_applied: List[str]

class TradingSignal(BaseModel):
    signal_id: str
    version: str = "1.0.0"
    ts: datetime
    symbol: str
    timeframe: str

    direction: Direction
    confidence: float = Field(..., ge=0, le=1)
    size_recommendation: Optional[SizeRecommendation] = None

    regime: RegimeInfo
    entry: Optional[EntrySpec] = None
    stop_loss: Optional[StopLossSpec] = None
    take_profit: Optional[TakeProfitSpec] = None
    invalidation: Optional[InvalidationSpec] = None

    reason: ReasonBreakdown
    ml_components: Optional[MLComponents] = None
    warnings: List[Warning] = Field(default_factory=list)
    context: SignalContext
    audit: SignalAudit

    class Config:
        json_schema_extra = {
            "example": {
                # ... example từ trên ...
            }
        }
```

## Versioning policy

- **MAJOR.MINOR.PATCH** semantic versioning
- MAJOR: breaking schema changes (rename, remove field)
- MINOR: new optional fields
- PATCH: bug fixes, narrative format changes

Consumer code MUST check `version` field before parsing.

## Storage

Mỗi signal được:
1. Persist vào TimescaleDB `signals` table (xem [02-data-sources](./02-data-sources.md))
2. Push to Redis Stream `signals:xauusd` cho real-time consumers
3. Log to file (JSONL) cho daily backup
4. Optionally push to Telegram channel cho human review

## Dashboard rendering hints

UI rendering theo direction:
- **BUY**: green background, ↑ arrow
- **SELL**: red background, ↓ arrow
- **WAIT**: gray, hourglass icon

Each signal card MUST show:
- Direction + confidence as headline
- Entry zone visualized on chart
- SL and TP levels marked
- Reason narrative below
- Warnings as badges
- Time-to-next-event countdown

## Backwards compatibility

Khi update schema:
- Old signals trong DB phải vẫn parse được
- Add migration scripts
- Maintain v1 endpoint song song v2 trong 30 ngày

## Validation tests

Đặt trong `tests/test_signal_schema.py`. Mỗi PR phải pass tất cả test này.

```python
import json
import pytest
from datetime import datetime, timezone
from pydantic import ValidationError
from trading_ai.schemas import TradingSignal, Direction, Regime

# ---------- Fixtures ----------

@pytest.fixture
def buy_signal_example():
    """Mirror of BUY example in 17-output-spec.md (post-fix RR >= 1.5)."""
    return {
        "signal_id": "sig_2026-05-24_120000_xauusd_abc123",
        "version": "1.0.0",
        "ts": "2026-05-24T12:00:00.000Z",
        "symbol": "XAUUSD",
        "timeframe": "M15",
        "direction": "BUY",
        "confidence": 0.72,
        "size_recommendation": {
            "risk_pct": 0.005, "lots": 0.15,
            "size_multiplier": 0.9, "max_loss_usd": 50.00,
        },
        "regime": {
            "label": "TREND_UP", "confidence": 0.78,
            "probs": {"TREND_UP": 0.78, "TREND_DOWN": 0.03,
                      "RANGE": 0.12, "HIGH_VOL": 0.07},
            "persistence_bars": 18, "method": "ensemble",
        },
        "entry": {
            "type": "limit_pullback",
            "zone_min": 2338.20, "zone_max": 2341.50,
            "reference_price": 2340.00, "max_wait_bars": 4,
        },
        "stop_loss": {
            "price": 2331.00, "distance_pips": 90,
            "distance_atr": 1.5,
            "placement_logic": "below_prior_swing_low_minus_atr_buffer",
        },
        "take_profit": {
            "tp1": {"price": 2355.00, "rr": 1.67, "close_pct": 0.50},
            "tp2": {"price": 2367.00, "rr": 3.00, "close_pct": 0.50},
            "trailing": {"enabled_after": "tp1", "trail_atr_mult": 1.0},
        },
        "invalidation": {
            "price": 2335.00,
            "condition": "if H1 close below this level before TP1, exit",
        },
        "reason": {
            "primary_driver": "macro",
            "primary_contribution_pct": 0.42,
            "narrative": "Macro bullish + technical confirm",
            "breakdown": {"macro": 0.42, "technical": 0.31, "structure": 0.18},
            "setup_id": "T1_ema_pullback_continuation",
            "macro_signals": [],
            "technical_signals": [],
        },
        "ml_components": None,
        "warnings": [],
        "context": {
            "next_high_impact_event": None,
            "session": "london_ny_overlap",
            "spread_bps": 1.8, "spread_vs_median_ratio": 0.95,
            "atr_14_m15": 6.0, "atr_percentile_60d": 0.55,
            "cvol_30d": 14.2, "cvol_percentile_60d": 0.38,
        },
        "audit": {
            "engine_version": "1.0.0", "config_hash": "a1b2c3d4e5f6",
            "data_quality": "good", "computation_time_ms": 145,
            "rule_versions_applied": ["regime_v2", "fusion_v3", "risk_v1.5"],
        },
    }

@pytest.fixture
def wait_signal_example():
    """Mirror of WAIT example — all required fields present, entries are null."""
    return {
        "signal_id": "sig_2026-05-24_121500_xauusd_def456",
        "version": "1.0.0",
        "ts": "2026-05-24T12:15:00.000Z",
        "symbol": "XAUUSD", "timeframe": "M15",
        "direction": "WAIT", "confidence": 0,
        "size_recommendation": None,
        "regime": {
            "label": "EVENT", "confidence": 1.0,
            "probs": {"TREND_UP": 0.20, "TREND_DOWN": 0.18,
                      "RANGE": 0.30, "HIGH_VOL": 0.32},
            "persistence_bars": 0, "method": "veto",
        },
        "entry": None, "stop_loss": None,
        "take_profit": None, "invalidation": None,
        "reason": {
            "primary_driver": "blackout",
            "primary_contribution_pct": 1.0,
            "narrative": "CPI in 12 minutes",
            "breakdown": {"blackout": 1.0, "macro": 0.0,
                          "technical": 0.0, "structure": 0.0},
            "rejection_reasons": ["pre_cpi_blackout"],
        },
        "ml_components": None,
        "warnings": [{"level": "info", "message": "Resume 20m post-CPI"}],
        "context": {
            "next_high_impact_event": {
                "name": "US CPI YoY",
                "time": "2026-05-24T12:30:00.000Z",
                "minutes_until": 12, "importance": 4,
            },
            "session": "london_ny_overlap",
            "spread_bps": 2.1, "spread_vs_median_ratio": 1.10,
            "atr_14_m15": 6.2, "atr_percentile_60d": 0.58,
            "cvol_30d": 14.5, "cvol_percentile_60d": 0.41,
        },
        "audit": {
            "engine_version": "1.0.0", "config_hash": "a1b2c3d4e5f6",
            "data_quality": "good", "computation_time_ms": 28,
            "rule_versions_applied": ["regime_v2", "fusion_v3", "risk_v1.5"],
        },
    }

# ---------- Schema parse tests ----------

def test_buy_signal_parses(buy_signal_example):
    signal = TradingSignal(**buy_signal_example)
    assert signal.direction == Direction.BUY
    assert 0 <= signal.confidence <= 1
    assert signal.entry is not None
    assert signal.stop_loss is not None
    assert signal.take_profit is not None

def test_wait_signal_parses(wait_signal_example):
    signal = TradingSignal(**wait_signal_example)
    assert signal.direction == Direction.WAIT
    assert signal.confidence == 0
    assert signal.entry is None
    assert signal.stop_loss is None
    assert signal.take_profit is None
    assert signal.invalidation is None
    assert signal.size_recommendation is None
    # Required fields still present
    assert signal.regime is not None
    assert signal.reason is not None
    assert signal.context is not None
    assert signal.audit is not None

# ---------- Invariant tests ----------

def test_buy_signal_rr_meets_minimum(buy_signal_example):
    """RR to TP1 must be >= 1.5 per risk-management policy."""
    signal = TradingSignal(**buy_signal_example)
    assert signal.take_profit.tp1.rr >= 1.5, "BUY example violates min RR rule"

def test_regime_probs_sum_to_one(buy_signal_example):
    signal = TradingSignal(**buy_signal_example)
    total = sum(signal.regime.probs.values())
    assert abs(total - 1.0) < 1e-6

def test_breakdown_contributions_well_formed(buy_signal_example):
    signal = TradingSignal(**buy_signal_example)
    # primary contribution must match breakdown
    breakdown = signal.reason.breakdown
    primary_val = abs(breakdown[signal.reason.primary_driver])
    total_abs = sum(abs(v) for v in breakdown.values())
    assert abs(primary_val / total_abs - signal.reason.primary_contribution_pct) < 0.05

def test_confidence_zero_implies_wait(wait_signal_example):
    signal = TradingSignal(**wait_signal_example)
    if signal.confidence == 0:
        assert signal.direction == Direction.WAIT

def test_buy_or_sell_requires_levels(buy_signal_example):
    """BUY/SELL signals must have entry, SL, TP, invalidation."""
    signal = TradingSignal(**buy_signal_example)
    if signal.direction in (Direction.BUY, Direction.SELL):
        assert signal.entry is not None
        assert signal.stop_loss is not None
        assert signal.take_profit is not None
        assert signal.invalidation is not None
        assert signal.size_recommendation is not None

# ---------- Round-trip tests ----------

def test_buy_round_trip(buy_signal_example):
    original = TradingSignal(**buy_signal_example)
    json_str = original.model_dump_json()
    parsed = TradingSignal.model_validate_json(json_str)
    assert original == parsed

def test_wait_round_trip(wait_signal_example):
    original = TradingSignal(**wait_signal_example)
    json_str = original.model_dump_json()
    parsed = TradingSignal.model_validate_json(json_str)
    assert original == parsed

# ---------- Rejection tests ----------

def test_invalid_confidence_rejected(buy_signal_example):
    bad = {**buy_signal_example, "confidence": 1.5}
    with pytest.raises(ValidationError):
        TradingSignal(**bad)

def test_invalid_direction_rejected(buy_signal_example):
    bad = {**buy_signal_example, "direction": "MAYBE"}
    with pytest.raises(ValidationError):
        TradingSignal(**bad)

def test_missing_required_field_rejected(buy_signal_example):
    bad = {**buy_signal_example}
    del bad["audit"]  # audit is required
    with pytest.raises(ValidationError):
        TradingSignal(**bad)

def test_negative_lots_rejected(buy_signal_example):
    bad = {**buy_signal_example}
    bad["size_recommendation"] = {**bad["size_recommendation"], "lots": -0.1}
    with pytest.raises(ValidationError):
        TradingSignal(**bad)
```

## Pitfalls

- ❌ Trả về free-form text thay vì structured fields
- ❌ Forget to version schema
- ❌ Inconsistent field naming (camelCase vs snake_case) — use snake_case
- ❌ Missing `audit` block → cannot debug later
- ❌ Floating point cho prices không round → comparison fails
- ❌ Timestamps not UTC + ISO 8601
- ❌ Skip `warnings` → users miss important context
