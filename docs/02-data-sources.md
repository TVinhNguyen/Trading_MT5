# 02 — Data Sources

## Nguyên tắc ưu tiên nguồn

```
Primary release (Fed/BLS) > Regulated market data (CME/LBMA/CFTC) > Broker feed > Headlines
```

## Bảng nguồn dữ liệu

### A. Price & execution

| Nguồn | Mục đích | Frequency | Cost |
|---|---|---|---|
| Broker XAUUSD (MT5/cTrader) | Giá thực thi, spread thật | Tick → M1 | Miễn phí qua broker |
| CME Gold Futures (GC) | Price discovery, depth, OI | M1+ | $$ qua CME DataMine hoặc qua vendor |
| LBMA Gold Price | OTC benchmark 10:30 & 15:00 London | 2x/day | Free từ LBMA |

### B. Volatility & options

| Nguồn | Mục đích |
|---|---|
| CME CVOL (Gold) / GCVL | Implied vol 30 ngày, update mỗi 15s |
| GVZ (CBOE Gold VIX) | Backup IV measure |

### C. Macro releases

| Nguồn | Dữ liệu | URL/API |
|---|---|---|
| Fed (FOMC) | Statement, SEP, minutes, dot plot | federalreserve.gov |
| Fed H.15 | Treasury rates, yields | federalreserve.gov/releases/h15 |
| Fed H.10 | USD broad/major indexes | federalreserve.gov/releases/h10 |
| BLS | CPI, PPI, Employment Situation (NFP) | bls.gov |
| BEA | GDP, PCE, Personal Income | bea.gov |
| Census | Retail Sales | census.gov |
| Treasury | Auction schedule, refunding | treasurydirect.gov |

### D. Positioning & flow

| Nguồn | Dữ liệu | Frequency |
|---|---|---|
| CFTC COT | Managed Money, Producer, Swap positions | Weekly (Fri release) |
| World Gold Council | ETF flows, central bank purchases | Monthly |
| SPDR Gold Trust (GLD) | Holdings | Daily |

### E. News & sentiment

| Nguồn | Mục đích |
|---|---|
| ForexFactory calendar / MQL5 calendar | Economic calendar |
| Reuters/Bloomberg headlines (qua API) | Real-time news |
| RavenPack / Refinitiv News Analytics | NLP sentiment score (optional) |

## Schema dữ liệu

### Price bar (TimescaleDB hypertable)

```sql
CREATE TABLE price_bars (
    symbol      TEXT NOT NULL,        -- 'XAUUSD' hoặc 'GC=F'
    venue       TEXT NOT NULL,        -- 'broker_a', 'cme'
    timeframe   TEXT NOT NULL,        -- 'M1','M5','M15','H1','H4','D1'
    ts          TIMESTAMPTZ NOT NULL, -- bar open time UTC
    open        DOUBLE PRECISION,
    high        DOUBLE PRECISION,
    low         DOUBLE PRECISION,
    close       DOUBLE PRECISION,
    volume      DOUBLE PRECISION,     -- tick count cho spot, contract cho futures
    bid         DOUBLE PRECISION,     -- close bid
    ask         DOUBLE PRECISION,     -- close ask
    spread      DOUBLE PRECISION,     -- ask - bid
    PRIMARY KEY (symbol, venue, timeframe, ts)
);
SELECT create_hypertable('price_bars', 'ts');
CREATE INDEX ON price_bars (symbol, timeframe, ts DESC);
```

### Macro release

```sql
CREATE TABLE macro_releases (
    release_id   TEXT PRIMARY KEY,    -- 'us_cpi_2026_05'
    release_name TEXT NOT NULL,       -- 'US CPI YoY'
    country      TEXT,                -- 'US'
    importance   INTEGER,             -- 1=low, 3=high
    release_time TIMESTAMPTZ NOT NULL,
    actual       DOUBLE PRECISION,
    consensus    DOUBLE PRECISION,
    previous     DOUBLE PRECISION,
    surprise     DOUBLE PRECISION,    -- actual - consensus, normalized
    source       TEXT                 -- 'BLS', 'BEA', etc
);
```

### Microstructure snapshot

```sql
CREATE TABLE microstructure (
    ts           TIMESTAMPTZ NOT NULL,
    symbol       TEXT,
    venue        TEXT,
    bid_depth_5  DOUBLE PRECISION,    -- aggregated bid volume top 5 levels
    ask_depth_5  DOUBLE PRECISION,
    imbalance    DOUBLE PRECISION,    -- (bid - ask) / (bid + ask)
    spread_bps   DOUBLE PRECISION,
    last_trade_size DOUBLE PRECISION,
    PRIMARY KEY (symbol, venue, ts)
);
SELECT create_hypertable('microstructure', 'ts');
```

### Signal output (cho audit)

```sql
CREATE TABLE signals (
    signal_id    UUID PRIMARY KEY,
    ts           TIMESTAMPTZ NOT NULL,
    symbol       TEXT,
    direction    TEXT,                -- 'BUY','SELL','WAIT'
    confidence   DOUBLE PRECISION,
    regime       TEXT,
    entry_min    DOUBLE PRECISION,
    entry_max    DOUBLE PRECISION,
    stop_loss    DOUBLE PRECISION,
    take_profit_1 DOUBLE PRECISION,
    take_profit_2 DOUBLE PRECISION,
    rr_ratio     DOUBLE PRECISION,
    reason       JSONB,               -- breakdown contributions
    warnings     JSONB,
    invalidation DOUBLE PRECISION
);
```

## Data quality checks

Mỗi pipeline run phải pass:

| Check | Pass condition |
|---|---|
| Missing bars | Tỷ lệ < 0.1%; gap-fill bằng NaN, không interpolate |
| Stale data | Last bar nhỏ hơn 2× timeframe so với now |
| Outlier price | \|z-score\| < 6; winsorize chứ không drop |
| Spread normal | spread ≤ median × 5 (vượt ngưỡng = anomaly → veto bar) |
| Volume zero | Tỷ lệ < 1%; alert nếu vượt |
| Timezone consistency | Tất cả về UTC, broker quote về spot |

## Ingestion pipeline

```python
# Pseudocode pattern
@task(retries=3, retry_delay=60)
def ingest_broker_bars(symbol, timeframe, start, end):
    raw = broker_api.get_bars(symbol, timeframe, start, end)
    validated = validate_schema(raw)  # Pydantic
    cleaned = remove_outliers(validated)
    upsert_to_timescaledb(cleaned, table='price_bars')
    return len(cleaned)

@task
def ingest_cme_depth(symbol, ts):
    snapshot = cme_api.get_book_snapshot(symbol, ts)
    compute_imbalance_and_persist(snapshot)
```

Orchestrator: **Prefect 3.x** (GA từ Sept 2024, current 3.7.x trở lên) hoặc Airflow.

## Storage layout

```
/data
├── timescaledb/             # primary OLTP store
├── parquet_lake/            # daily snapshot dumps cho backtest
│   ├── price/symbol=XAUUSD/tf=M15/year=2026/month=05/
│   ├── macro/
│   └── signals/
└── feature_store/           # Feast hoặc tự build với DuckDB
```

## Historical data minimum

Để train ML model:
- **Price M15**: ≥ 5 năm (cho ~125K bars)
- **Price H1**: ≥ 10 năm
- **Price D1**: ≥ 20 năm
- **Macro releases**: ≥ 15 năm với surprise score
- **CME futures depth**: ≥ 3 năm (đắt)
- **COT**: ≥ 10 năm

## Cảnh báo cấp data

- **KHÔNG** dùng feed broker làm "ground truth" cho price discovery — dùng CME futures
- **KHÔNG** tin consensus từ aggregator free — dùng chính thức từ Fed/BLS
- **PHẢI** đánh dấu rõ data release time với timezone, vì backtest dễ sai timestamp

### Forward-fill policy cho macro

Phân biệt rõ hai loại macro data để tránh lookahead bias:

| Loại | Có ffill được? | Quy tắc |
|---|---|---|
| **Event release** (CPI, NFP, PCE, FOMC, GDP) | **KHÔNG** ffill qua thời điểm release | Trước `release_time`: dùng prior value. Sau `release_time + 1s`: dùng actual. Không bao giờ "kéo" actual ngược về quá khứ. |
| **Daily state variable** (10Y yield, real yield, USD index, VIX) | **Có**, giới hạn 1 trading day | As-of join là chuẩn. Nếu thị trường đóng (weekend, holiday), ffill từ close trước đó tối đa 1 ngày làm việc. |
| **Weekly state** (COT) | Có, đến report release time tiếp theo | COT publish thứ Sáu 3:30pm ET với data thứ Ba. Trước thứ Sáu: dùng prior week. Sau release: dùng new value. |
| **Intraday tick state** (microstructure, spot) | **KHÔNG** ffill | Stale là stale; mark NaN và flag `data_quality = poor`. |

Code mẫu cho as-of join (daily state):

```python
# Macro state đã có release_time hoặc timestamp đúng
bars.merge_asof(
    macro_daily.sort_values('ts'),
    left_index=True, right_on='ts',
    direction='backward',
    tolerance=pd.Timedelta(days=1)  # cap ffill at 1 trading day
)
```
