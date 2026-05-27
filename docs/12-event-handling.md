# 12 — Event Handling

## Mục tiêu

Quản lý interaction giữa hệ thống và **các sự kiện vĩ mô có khả năng tạo whipsaw**: FOMC, CPI, NFP, PCE, Retail Sales, GDP, Treasury auctions, LBMA fix, geopolitical news.

Triết lý: **không đoán cú nến đầu tiên, trade hậu sự kiện đã có hướng**.

## Event taxonomy

| Loại event | Mức nguy hiểm | Frequency |
|---|---|---|
| FOMC statement + SEP | Critical | 8/năm |
| FOMC minutes | High | 8/năm (3 tuần sau meeting) |
| CPI US | Critical | Monthly |
| Core PCE | Critical | Monthly |
| NFP / Employment Situation | Critical | Monthly |
| PPI | High | Monthly |
| GDP US (advance/2nd/3rd) | High | Quarterly × 3 revisions |
| Retail Sales US | Medium-High | Monthly |
| ISM Manufacturing/Services | Medium | Monthly |
| Treasury auctions (10Y, 30Y, 10Y TIPS) | Medium-High | Monthly |
| Treasury QRA (refunding) | High | Quarterly |
| LBMA Gold Fix | Low-Medium (intraday) | 2x daily |
| Fed speakers | Variable | Frequent |
| Geopolitical breaking news | Variable | Unpredictable |

## Calendar data source

Primary: pull từ official sources:
- Fed FOMC calendar: federalreserve.gov/monetarypolicy/fomccalendars.htm
- BLS release schedule: bls.gov/schedule/
- BEA release schedule: bea.gov/news/schedule
- Treasury auction schedule: treasurydirect.gov

Backup aggregators (dùng cross-check, không primary):
- ForexFactory calendar
- MQL5 economic calendar
- FRED API cho macro data

## Calendar schema

```python
@dataclass
class EconomicEvent:
    event_id: str
    name: str
    country: str
    importance: int  # 1=low, 2=medium, 3=high, 4=critical
    release_time: datetime  # UTC
    blackout_before_min: int  # minutes
    blackout_after_min: int
    consensus: Optional[float]
    actual: Optional[float]  # filled post-release
    previous: Optional[float]
    source: str
```

## Blackout windows

| Event | Pre-blackout | Post-blackout (no new entries) | Cooldown after |
|---|---|---|---|
| FOMC statement | 30 min | Until press conference ends + 15 min | Full hour minimum |
| FOMC minutes | 15 min | 30 min | 15 min |
| CPI | 15 min | 15-20 min | 10 min |
| Core PCE | 15 min | 15-20 min | 10 min |
| NFP | 15 min | 20-30 min | 15 min |
| PPI | 10 min | 15 min | 10 min |
| GDP | 10 min | 15 min | 10 min |
| Retail Sales | 10 min | 15 min | 10 min |
| Treasury auction | 5 min | 10 min after results | 5 min |
| LBMA AM/PM Fix | 3 min | 5 min | 0 |
| Fed speaker (Powell, Williams) | 5 min | 15 min | 5 min |

## Blackout logic

```python
def check_blackout(now, calendar, lookback_min=60, lookahead_min=60):
    """
    Returns dict: {'in_blackout': bool, 'event': EconomicEvent or None,
                   'reason': str, 'severity': int}
    """
    upcoming = [e for e in calendar
                if 0 <= (e.release_time - now).total_seconds() / 60 <= lookahead_min
                and e.importance >= 3]

    for e in upcoming:
        mins_until = (e.release_time - now).total_seconds() / 60
        if mins_until <= e.blackout_before_min:
            return {
                'in_blackout': True,
                'event': e,
                'reason': f'pre_{e.name}_blackout',
                'severity': e.importance,
                'phase': 'pre_event',
            }

    recent = [e for e in calendar
              if 0 <= (now - e.release_time).total_seconds() / 60 <= lookback_min
              and e.importance >= 3]

    for e in recent:
        mins_since = (now - e.release_time).total_seconds() / 60
        if mins_since <= e.blackout_after_min:
            return {
                'in_blackout': True,
                'event': e,
                'reason': f'post_{e.name}_blackout',
                'severity': e.importance,
                'phase': 'post_event',
            }

    return {'in_blackout': False, 'event': None, 'reason': None}
```

## Post-event handling

### Step 1: Wait for spread/depth normalize

```python
def wait_for_normalization(features, max_wait_min=20, check_interval_sec=30):
    elapsed = 0
    while elapsed < max_wait_min * 60:
        if (features['spread_z'] < 1.5
            and features['depth_ratio'] > 0.7):
            return {'normalized': True, 'wait_seconds': elapsed}
        time.sleep(check_interval_sec)
        elapsed += check_interval_sec
        features = refresh_features()
    return {'normalized': False, 'wait_seconds': elapsed}
```

### Step 2: Compute surprise & market reaction

```python
def post_event_analysis(event, features_pre, features_post_15m):
    surprise = (event.actual - event.consensus) / event_std_history(event.name)

    reactions = {
        'gold_pct': (features_post_15m['close'] - features_pre['close']) / features_pre['close'],
        'usd_pct': (features_post_15m['usd_index'] - features_pre['usd_index']) / features_pre['usd_index'],
        'yield_bps': features_post_15m['real_yield_10y'] - features_pre['real_yield_10y'],
    }

    # Check alignment with surprise direction
    expected = expected_reaction(event.name, surprise)
    alignment = check_alignment(reactions, expected)

    return {
        'surprise': surprise,
        'reactions': reactions,
        'alignment_score': alignment,  # 0-1
        'tradeable': alignment > 0.7 and abs(surprise) > 0.8,
    }
```

### Step 3: Retest entry trigger

```python
def post_event_retest_setup(event, post_analysis, current_features):
    if not post_analysis['tradeable']:
        return None

    direction = infer_direction(event.name, post_analysis['surprise'])
    initial_spike_extreme = features_at_spike_extreme(event)

    # Compute retest level: 38-50% Fibonacci retracement of spike
    retest_level = compute_retracement(
        spike_high=initial_spike_extreme['high'],
        spike_low=initial_spike_extreme['low'],
        retracement_pct=[0.382, 0.5],
        direction=direction,
    )

    # Check if price approaching retest
    distance_to_retest_atr = abs(current_features['close'] - retest_level['mid']) / current_features['atr']

    if distance_to_retest_atr < 0.5:
        return {
            'setup': 'post_event_retest_continuation',
            'direction': direction,
            'entry_zone': retest_level,
            'sl': beyond_spike_extreme(initial_spike_extreme, direction, buffer_atr=0.5),
            'tp1': spike_extreme_target(initial_spike_extreme, direction, 1.272),
            'event_context': event.name,
        }
    return None
```

## Special event handling

### FOMC week

Beyond blackout, also:
- Reduce position sizes 50% trên all days in FOMC week
- Avoid new swing entries Wed-Fri after meeting until weekend close
- Monitor SEP dot plot publication separately

### Quarterly Refunding Announcement (QRA)

Treasury QRA can cause yield shock → gold reaction:
- Blackout 5 min before, 30 min after
- Check 10Y auction size + composition
- If duration extension > expected → yield ↑ → bearish gold
- If duration reduction → yield ↓ → bullish gold

### Geopolitical breakage

Cannot pre-plan. Circuit breaker:
- If gold moves > 3 ATR in < 30 min absent scheduled event → halt 20 min
- Check news feed for headlines
- Wait for direction confirmation across yield + USD
- Allow only post-confirmation retest trades

### LBMA windows

- 10:30 London (AM Fix)
- 15:00 London (PM Fix)

Within ± 3 minutes:
- Hard veto M1/M5 entries
- Reduce M15 setup confidence by 30%
- Wait for benchmark flow to clear

## News sentiment (optional, Phase 4+)

Sources:
- Bloomberg API (paid)
- Refinitiv News Analytics (paid)
- RavenPack (paid)
- NewsAPI + custom NLP (cheaper, lower quality)

Output: sentiment score [-1, +1] cho gold-relevant news in last 60 min.

Integration:
```python
def adjust_confidence_for_news(signal, news_sentiment, conflict_threshold=0.3):
    if signal['direction'] == 'BUY' and news_sentiment < -conflict_threshold:
        return reduce_confidence(signal, factor=0.6)
    if signal['direction'] == 'SELL' and news_sentiment > conflict_threshold:
        return reduce_confidence(signal, factor=0.6)
    return signal
```

## Calendar sync workflow

```python
@scheduled(cron='0 0 * * *')  # daily 00:00 UTC
def sync_calendar():
    """Daily calendar sync from official sources."""
    fomc_events = fetch_fed_calendar()
    bls_events = fetch_bls_calendar()
    bea_events = fetch_bea_calendar()
    treasury_events = fetch_treasury_calendar()

    all_events = merge_and_dedupe([fomc_events, bls_events, bea_events, treasury_events])

    # Cross-check with aggregator
    ff_events = fetch_forexfactory_calendar()
    discrepancies = find_discrepancies(all_events, ff_events)
    if discrepancies:
        alert(f"Calendar discrepancies: {discrepancies}")

    upsert_events(all_events)
```

```python
@scheduled('after FOMC release time + 5 min')
def fetch_actuals(event_id):
    """Pull actual value after release."""
    actual = fetch_official_release(event_id)
    update_event(event_id, actual=actual)
    trigger_post_event_analysis(event_id)
```

## Pitfalls

- ❌ Trust aggregator over official source for timing (off by minutes)
- ❌ Forget timezone DST transitions
- ❌ Same blackout duration cho mọi event severity
- ❌ Trade pre-FOMC because "setup too good to miss"
- ❌ Trade first 60-second post-CPI bar (random whipsaw)
- ❌ Forget Treasury auction settling effect on yield curve
- ❌ Skip LBMA window because "spread looks fine"
