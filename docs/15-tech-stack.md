# 15 — Tech Stack

## Tổng quan

Stack tối ưu cho one-developer hoặc small team. Mọi component đều open-source hoặc có free tier.

## Core language

**Python 3.11+**
- Rich ecosystem cho quant
- Type hints (Pydantic, mypy) cho safety
- Async support cho live data

Alternatives nếu cần performance:
- Rust + PyO3 cho hot paths (feature computation, backtest engine)
- Cython cho specific bottlenecks

## Data layer

### Time-series database
**TimescaleDB** (PostgreSQL extension)
- ACID compliant
- SQL familiarity
- Hypertable partitioning
- Built-in compression
- Free open source

Alternatives:
- InfluxDB (purpose-built TSDB, easier to start)
- DuckDB (single-file analytical, great cho backtest)
- ClickHouse (huge scale, complex setup)

### Data lake
**Parquet files** trên local filesystem hoặc S3-compatible
- DVC cho versioning
- Polars/pandas to read

### Cache
**Redis** cho:
- Real-time feature cache
- Rate limiting
- Pub/sub between services

## ML / DS libraries

### Numerical
```
numpy, pandas, polars (faster), pyarrow
```

### Technical analysis
```
TA-Lib (C-based, fast, full)
pandas-ta (Python-native, easier install)
ta (lightweight alternative)
```

### ML frameworks
```
scikit-learn      # baseline models, preprocessing
xgboost           # gradient boosting
lightgbm          # gradient boosting (meta-labeler primary choice)
torch             # deep learning (GRU, LSTM, Transformer)
hmmlearn          # HMM for regime detection
ruptures          # change point detection
imbalanced-learn  # class imbalance
shap              # explainability
```

### Statistical
```
scipy            # stats tests, optimization
statsmodels      # time series stats
arch             # GARCH models
```

### Hyperparameter optimization
```
optuna           # primary choice, async support
scikit-optimize  # Bayesian optimization
hyperopt         # alternative
```

### Experiment tracking
```
mlflow           # primary, self-hosted
weights-and-biases  # if cloud OK, more features
```

## Backtesting

### Custom-built (recommended)
Build với numpy/pandas + Numba for speed. Maximum control over realism (slippage, partial fills, multi-exit).

### Off-the-shelf
- **vectorbt** — fast vectorized backtest, great cho exploration
- **backtrader** — event-driven, more realistic but slower
- **zipline-reloaded** — Quantopian legacy, less maintained
- **nautilus_trader** — modern event-driven, Rust core

Recommendation: **vectorbt** cho exploration, custom engine cho production.

## Live data & execution

### Broker integration

| Platform | Pros | Cons |
|---|---|---|
| **MetaTrader 5 (Python API)** | Most retail brokers support | Windows-friendlier, MT5 quirks |
| **cTrader Open API** | Cleaner API, FIX | Fewer brokers |
| **Interactive Brokers** | Pro-grade, multi-asset | Setup complexity |
| **Binance/OANDA APIs** | If crypto/FX broker | XAUUSD via OANDA only |

Use case for this project:
- **Phase 1-3 (paper):** MT5 Python API connected to demo
- **Phase 4+ (live):** Same MT5 broker, or upgrade to IB if scale

### Streaming data
- WebSocket from broker
- Aggregate to OHLCV using `aiohttp` + custom aggregator
- Buffer in Redis

### Macro data feeds
- FRED API (free, comprehensive)
- Federal Reserve API
- BLS API
- Treasury Direct API
- ForexFactory calendar scraper (be careful with rate limits)

### News (optional)
- NewsAPI (free tier limited)
- Bloomberg API (expensive)
- Refinitiv Eikon (expensive)
- RavenPack (expensive, NLP-ready)

## Orchestration

### Workflow engine
**Prefect 3.x** (recommended; GA từ Sept 2024, hiện tại ≥ 3.7.x)
- Modern Python-native, async-first
- Hybrid execution (local + cloud)
- Better DX than Airflow
- Migrating from 2.x: xem [Prefect upgrade guide](https://docs.prefect.io/v3/get-started/upgrade-to-prefect-3)

Alternatives:
- Airflow (industry standard, heavier)
- Dagster (asset-oriented, good DS fit)
- Luigi (simple, less features)

### Scheduling
- Prefect deployments + cron
- For real-time: APScheduler in-process
- For event-driven: Kafka or Redis Streams

## Inter-service communication

### Message queue
**Redis Streams** (simplest)
- Pub/sub + persistence
- Good for single-node deployment

Scale-up:
- **Kafka** for multi-node, replication
- **NATS** for ultra-low latency

### API
- **FastAPI** for REST endpoints (dashboard, signal API)
- **gRPC** if multiple services communicating heavily

## Storage & versioning

| Asset | Tool |
|---|---|
| Code | Git + GitHub/GitLab |
| Data | DVC + S3-compatible (B2, MinIO) |
| Models | MLflow Model Registry |
| Experiments | MLflow / W&B |
| Configs | Hydra hoặc OmegaConf |
| Secrets | .env + python-dotenv (dev), Vault (prod) |

## Frontend / Dashboard

**Streamlit** (recommended for solo dev)
- Pure Python
- Fast iteration
- Built-in widgets for metrics

Alternatives:
- **Dash** (Plotly) — more customizable
- **Grafana** + Prometheus — for production monitoring
- **Custom React + FastAPI** — most flexible, most work

Recommendation:
- Phase 1-3: Streamlit
- Phase 4+: Grafana for monitoring + Streamlit for analysis

## Monitoring & observability

```
prometheus_client    # metrics export
grafana              # dashboards
sentry              # error tracking
loguru              # structured logging
opentelemetry       # tracing (advanced)
```

## Testing

```
pytest              # unit + integration
hypothesis          # property-based testing
freezegun           # mock time for time-sensitive tests
responses           # mock HTTP
pytest-asyncio      # async tests
faker              # synthetic data
```

## Infrastructure

### Local development
- Docker + docker-compose for TimescaleDB, Redis, MLflow
- Conda or uv for Python env management
- VSCode + Cursor / Claude Code

### Production deployment

| Option | When |
|---|---|
| **Single VPS** (Hetzner, DigitalOcean) | Solo dev, $20-50/mo |
| **AWS/GCP small** | Need 99.9% uptime, $100-300/mo |
| **Kubernetes** | Multi-strategy, multi-symbol scale |

Recommendation: start with single VPS (4 vCPU, 8GB RAM, 100GB SSD).

### Container strategy
- Dockerfile per service (data-ingest, feature-builder, signal-engine, risk-engine, dashboard)
- docker-compose.yml for local
- Production: same compose or migrate to Kubernetes

## Specific recommended packages

Versions pinned cho reproducibility. Update qua Dependabot/Renovate, không tự nâng version trong production env.

```requirements.txt
# Core
python==3.11.*
numpy==1.26.4
pandas==2.2.3
polars==1.9.0
pyarrow==17.0.0
pydantic==2.9.2

# DB
psycopg2-binary==2.9.10
sqlalchemy==2.0.36
redis==5.2.0

# TA
ta-lib==0.4.32
pandas-ta==0.3.14b0

# ML
scikit-learn==1.5.2
xgboost==2.1.2
lightgbm==4.5.0
torch==2.5.0
hmmlearn==0.3.3
shap==0.46.0

# Stats
scipy==1.14.1
statsmodels==0.14.4
arch==7.2.0

# Optimization
optuna==4.0.0

# Backtest
vectorbt==0.26.2
numba==0.60.0

# Broker
MetaTrader5==5.0.45  # Windows only, or use mt5-py wrapper

# Data
yfinance==0.2.49     # backup macro only
fredapi==0.5.2
requests==2.32.3
aiohttp==3.10.10

# Orchestration
prefect==3.1.0  # 3.x GA since Sept 2024

# Web
fastapi==0.115.4
uvicorn==0.32.0
streamlit==1.39.0

# Tracking
mlflow==2.17.1

# Monitoring
prometheus-client==0.21.0
loguru==0.7.2
sentry-sdk==2.17.0

# Test
pytest==8.3.3
pytest-asyncio==0.24.0
hypothesis==6.115.5

# Utils
python-dotenv==1.0.1
hydra-core==1.3.2
typer==0.13.0
rich==13.9.4
```

> Version pin trên là **snapshot tham khảo cuối 2024 / đầu 2026**. Khi setup thật, dùng `pip-compile` (pip-tools) hoặc `uv pip compile` để generate lock file từ `pyproject.toml`. Mọi production deploy phải dùng lock file đã commit, không cài qua `pip install <package>` trực tiếp.

## Folder structure

```
/trading-ai/
├── docs/                       # this folder
├── data/
│   ├── raw/                    # ingested raw data
│   ├── parquet/                # processed parquet
│   └── feature_store/          # computed features
├── src/
│   ├── trading_ai/
│   │   ├── __init__.py
│   │   ├── config/             # Hydra configs
│   │   ├── data/
│   │   │   ├── ingest/         # broker, CME, Fed, BLS adapters
│   │   │   ├── storage/        # TimescaleDB models
│   │   │   └── schemas/        # Pydantic models
│   │   ├── features/           # feature builders
│   │   ├── regime/             # HMM, rule-based regime
│   │   ├── signals/
│   │   │   ├── technical/      # TA setups
│   │   │   ├── macro/          # macro bias
│   │   │   ├── microstructure/
│   │   │   └── fusion/         # signal aggregation
│   │   ├── models/
│   │   │   ├── primary/        # GRU, LSTM, Transformer
│   │   │   └── meta/           # meta-labeler
│   │   ├── risk/               # risk engine
│   │   ├── execution/          # broker integration
│   │   ├── backtest/           # custom backtest engine
│   │   ├── metrics/            # performance metrics
│   │   └── api/                # FastAPI dashboard backend
├── notebooks/                  # exploration notebooks
├── scripts/                    # one-off scripts
├── tests/                      # pytest
├── docker/                     # Dockerfiles
├── docker-compose.yml
├── pyproject.toml
├── README.md
└── .env.example
```

## Cost estimate (Phase 4+ live)

| Component | Monthly cost |
|---|---|
| VPS (Hetzner CCX23) | $30 |
| Domain + Cloudflare | $1 |
| Backup storage (B2) | $5 |
| CME market data (optional) | $50-200 |
| News API (optional) | $0-100 |
| **Total minimal** | **$36/month** |
| **Total with CME + news** | **$200-400/month** |

## Pitfalls

- ❌ Premature Kubernetes — single-VPS đủ cho 1 symbol
- ❌ Multiple frameworks (PyTorch + TF + Keras) — pick one
- ❌ No version pinning → reproducibility issues
- ❌ Skip Docker → "works on my machine" syndrome
- ❌ Use Jupyter cho production code (only exploration)
- ❌ Hardcode credentials → use .env + secret manager
- ❌ No backup database → catastrophic loss potential
