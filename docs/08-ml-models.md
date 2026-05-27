# 08 — ML Models

## Vị trí trong pipeline

ML models KHÔNG thay thế rule-based engine — chúng **complement**:
- **Primary ML model**: predict directional probability (P_up, P_down, P_flat)
- **Meta-labeler** (xem [09-meta-labeling](./09-meta-labeling.md)): filter signal quality

Rule-based engine luôn là fallback nếu ML model fail.

## Model phases

### Phase 1: No ML
Pure rule-based. Validate framework, data quality, infrastructure.

### Phase 2: Baseline ML
- **XGBoost / LightGBM** trên engineered features
- Predict: 3-class (up / flat / down) cho horizon N bars
- Use case: validation rằng features có predictive power

### Phase 3: Sequence model
- **GRU** (recommended start) hoặc **LSTM**
- Input: sequence of last N bars × M features
- Output: probability vector

### Phase 4: Hybrid
- **CNN-BiLSTM** (PLoS ONE 2024) — local pattern + temporal
- **LSTM-Autoencoder** cho anomaly + denoising

### Phase 5: Transformer
- **LSTM-Transformer-XGBoost** 3-stage fusion (Springer 2025)
- Multi-head attention cho long-range macro dependencies
- Cần ≥ 5 năm intraday data

### Phase 6: RL (optional)
- **PPO** cho position sizing dynamic
- **DQN** cho discrete action (Buy/Sell/Wait)
- Cảnh báo: rất nhạy với transaction cost

## Recommended baseline: GRU + Bayesian HPO

Theo nghiên cứu 2025, GRU + Bayesian optimization với window 16/32 cho kết quả tốt nhất trên XAUUSD.

### Architecture

```python
import torch
import torch.nn as nn

class GRUSignalModel(nn.Module):
    def __init__(self, n_features, hidden_dim=64, n_layers=2,
                 dropout=0.2, n_classes=3):
        super().__init__()
        self.gru = nn.GRU(
            input_size=n_features,
            hidden_size=hidden_dim,
            num_layers=n_layers,
            dropout=dropout if n_layers > 1 else 0,
            batch_first=True,
        )
        self.fc = nn.Sequential(
            nn.Linear(hidden_dim, hidden_dim // 2),
            nn.ReLU(),
            nn.Dropout(dropout),
            nn.Linear(hidden_dim // 2, n_classes)
        )

    def forward(self, x):
        # x: (batch, seq_len, n_features)
        _, h = self.gru(x)
        last = h[-1]  # (batch, hidden_dim)
        logits = self.fc(last)
        return logits
```

### Input/Output spec

| Field | Shape | Description |
|---|---|---|
| `X` | (batch, window=32, n_features=~80) | Sequence of bar features |
| `y` | (batch,) | Class label: 0=down, 1=flat, 2=up |

### Hyperparameter search (Bayesian Optimization)

```python
from skopt import gp_minimize
from skopt.space import Real, Integer, Categorical

space = [
    Integer(16, 64, name='window'),
    Integer(32, 256, name='hidden_dim'),
    Integer(1, 3, name='n_layers'),
    Real(0.0, 0.5, name='dropout'),
    Real(1e-4, 1e-2, prior='log-uniform', name='lr'),
    Integer(32, 256, name='batch_size'),
]

def objective(params):
    model = train_with_params(params)
    val_metric = evaluate(model, val_set)  # e.g., F1 macro
    return -val_metric  # minimize negative

result = gp_minimize(objective, space, n_calls=50, random_state=42)
```

### Training loop

```python
def train_gru(model, train_loader, val_loader, n_epochs=100,
              early_stop_patience=10):
    optimizer = torch.optim.Adam(model.parameters(), lr=lr)
    criterion = nn.CrossEntropyLoss(weight=class_weights)  # handle imbalance
    scheduler = torch.optim.lr_scheduler.ReduceLROnPlateau(optimizer, patience=5)

    best_val_loss = float('inf')
    no_improve = 0

    for epoch in range(n_epochs):
        model.train()
        for X, y in train_loader:
            optimizer.zero_grad()
            logits = model(X)
            loss = criterion(logits, y)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            optimizer.step()

        val_loss = validate(model, val_loader, criterion)
        scheduler.step(val_loss)

        if val_loss < best_val_loss:
            best_val_loss = val_loss
            no_improve = 0
            torch.save(model.state_dict(), 'best_gru.pt')
        else:
            no_improve += 1
            if no_improve >= early_stop_patience:
                break

    return model
```

## Labeling strategy

**Bắt buộc dùng Triple Barrier Method** (chi tiết ở [09-meta-labeling](./09-meta-labeling.md)):
- Upper barrier: +2×ATR
- Lower barrier: -1×ATR (asymmetric for trend bias)
- Vertical barrier: 24 bars (M15)
- Label = barrier hit first

KHÔNG dùng fixed-horizon return label — generate noisy labels.

## Sample weighting

Vàng có serial correlation cao → bars gần nhau không độc lập. Dùng:

### Time decay weights
```python
weights_time = np.exp(-decay_rate * (n_samples - i) / n_samples)
```

### Uniqueness weights (Lopez de Prado)
Bars có overlap horizon → giảm trọng số:
```python
def get_uniqueness_weights(events, n_bars):
    """
    events: DataFrame với t_start, t_end
    n_bars: total bars
    Returns: weight per event based on overlap
    """
    # Implementation per Lopez de Prado AFML chapter 4
    pass
```

## Class imbalance handling

Vàng thường flat-ish → class 'flat' chiếm 60-70%. Solutions:

| Method | Khi dùng |
|---|---|
| Class weights in loss | Default |
| Focal loss | Class imbalance + want focus on hard examples |
| Undersample majority | Khi data lớn |
| SMOTE | KHÔNG dùng cho time series (tạo synthetic break causality) |
| Threshold tuning | Tune ngưỡng prediction thay vì 0.5 |

## Validation methodology

KHÔNG dùng random K-fold. Bắt buộc:

1. **Walk-forward** baseline
2. **Combinatorial Purged Cross-Validation (CPCV)** cho production
3. Compute **Deflated Sharpe Ratio** và **PBO**

Xem chi tiết [13-backtesting-validation](./13-backtesting-validation.md).

## Model versioning & deployment

### Versioning
- MLflow hoặc Weights & Biases cho experiment tracking
- DVC cho data versioning
- Save model + metadata: training data range, features list, hyperparams, validation metrics

### Inference pipeline

```python
class ModelService:
    def __init__(self, model_path, feature_pipeline_path):
        self.model = torch.load(model_path)
        self.model.eval()
        self.feature_pipeline = load_pickle(feature_pipeline_path)

    def predict(self, raw_bars):
        features = self.feature_pipeline.transform(raw_bars)
        X = self._build_sequence(features)
        with torch.no_grad():
            logits = self.model(X)
            probs = torch.softmax(logits, dim=-1)
        return {
            'p_down': probs[0, 0].item(),
            'p_flat': probs[0, 1].item(),
            'p_up': probs[0, 2].item(),
            'predicted_class': probs.argmax(dim=-1).item(),
            'max_prob': probs.max().item(),
        }
```

### Shadow mode

Trước khi go live:
- Run model in shadow mode 30 ngày
- Compare predictions vs actual outcomes
- Compare vs rule-based baseline
- Only switch nếu shadow stats > baseline

### Champion-Challenger

Always run 2 models in parallel:
- **Champion**: current production model
- **Challenger**: new candidate

Compare metrics weekly. Promote challenger nếu DSR > champion DSR + 0.2 consistently.

## Monitoring in production

| Metric | Alert threshold |
|---|---|
| Prediction confidence drift | mean confidence drop > 20% vs baseline |
| Class distribution drift | KS test p < 0.01 vs training |
| Feature drift (PSI) | PSI > 0.2 cho any feature |
| Realized vs predicted | win-rate drop > 15% from backtest |
| Inference latency | p99 > 500ms |
| Stale model | days_since_retrain > 90 |

## Pitfalls

- **Train on test:** dù vô tình — e.g., normalize trên full dataset trước split
- **Lookahead in features:** target leak qua future-aware features (most common!)
- **Unrealistic Sharpe in backtest:** > 2.0 trên out-of-sample → suspicious, recheck
- **Too many parameters / too little data:** XAUUSD M15 chỉ ~25K bars/năm → đừng dùng model 10M params
- **Concept drift:** model trained on 2020-2023 bull may fail 2024 consolidation
- **Train-serve skew:** feature pipeline khác nhau giữa training và inference
