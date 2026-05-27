# Khung AI phát tín hiệu XAUUSD hiệu quả

## Tóm tắt điều hành

Một AI phát tín hiệu XAUUSD tốt không nên là một “hộp đen” chỉ nhìn giá rồi bật Buy/Sell. Vàng phản ứng đồng thời với **chi phí cơ hội nắm giữ tài sản không sinh lãi** như vàng, **sức mạnh đồng USD**, **rủi ro và bất định vĩ mô**, và **động lượng giá**; World Gold Council gom các nhóm này thành Opportunity Cost (FX), Opportunity Cost (Interest Rates), Risk & Uncertainty, và Momentum & Trends. Ở cấp thị trường, giá vàng toàn cầu được dẫn dắt chủ yếu bởi **London OTC**, **COMEX/CME futures**, và **Shanghai Gold Exchange**, trong đó ba trung tâm này chiếm hơn 90% khối lượng toàn cầu theo ước tính của WGC; riêng London OTC khoảng 70% notional volume và COMEX active month thường đóng vai trò proxy cho spot price. [ref](./docs/references.md)

Vì vậy, kiến trúc hợp lý nhất cho AI XAUUSD là một **hệ nhiều lớp**: lớp dữ liệu giá và thanh khoản, lớp nhận diện regime, lớp tín hiệu kỹ thuật, lớp driver cơ bản/tin tức, lớp xác nhận vi cấu trúc, rồi mới đến lớp quản trị rủi ro và giải thích quyết định cho người dùng. Nguồn dữ liệu nên ưu tiên theo thứ tự: **nguồn chính thức của ngân hàng trung ương/cơ quan thống kê** cho lịch và dữ liệu vĩ mô, **CME/LBMA/CFTC** cho price discovery, volatility, depth, positioning, và cuối cùng mới là feed spot/broker để thực hiện lệnh. Điều này đặc biệt quan trọng vì thị trường FX/spot có cấu trúc điện tử phân mảnh, HFT tham gia mạnh, và các tương quan chéo với futures trở nên quan trọng hơn theo nghiên cứu của BIS. [ref](./docs/references.md)

Khuyến nghị cốt lõi là: **xác định regime trước, sau đó mới chọn playbook**. Nếu thị trường có xu hướng, ưu tiên EMA/ADX/AVWAP/ATR và continuation entries; nếu thị trường đi ngang, ưu tiên VWAP/Bollinger/RSI/divergence và fade các biên; nếu gần tin cấp một như FOMC, CPI, NFP, PCE hoặc Treasury auction quan trọng, AI phải chuyển sang **event mode** với hard veto hoặc ít nhất giảm quy mô tín hiệu. Bộ lọc bắt buộc là spread, depth, ATR percentile và tốt hơn nữa là **Gold CVOL/GCVL** của CME, vốn là thước đo implied volatility 30 ngày từ gold options và được xuất bản theo quy tắc rõ ràng; live-streaming CVOL còn được tính mỗi 15 giây trong ngày giao dịch. [ref](./docs/references.md)

## Kiến trúc AI và nguồn dữ liệu

Điểm cần nhấn mạnh là **AI phát tín hiệu** khác với bot giao dịch tự động. Mục tiêu của hệ thống không phải là gửi lệnh ngay khi có mẫu giá, mà là xuất ra một gói khuyến nghị gồm: hướng giao dịch, confidence score, regime hiện tại, lý do vào lệnh, mức vô hiệu hóa, vị trí stop, vùng take-profit, mức độ gần tin tức, và các cờ veto nếu không nên giao dịch. Thiết kế tốt nhất là để **macro quyết định directional prior**, **regime quyết định playbook**, **kỹ thuật tìm setup**, **microstructure xác nhận timing**, còn **risk engine** quyết định có cho phát tín hiệu hay không. Cách phân vai này phản ánh đúng thực tế rằng vàng có price discovery phân tán giữa London OTC và COMEX, lại giao dịch gần như liên tục theo phiên toàn cầu. [ref](./docs/references.md)

| Lớp hệ thống | Nguồn ưu tiên | Phù hợp timeframe | Vai trò trong AI |
|---|---|---|---|
| Giá thực thi và spread spot | Feed XAUUSD của broker/ECN hiện dùng | M1 đến H1 | Dùng để báo giá thực tế, spread/slippage và mức vào/ra có thể khớp |
| Price discovery tham chiếu | COMEX Gold active month, top-of-book, market depth, trades, OI, CVOL từ CME [ref](./docs/references.md) | M1 đến H4 | Dẫn hướng intraday, xác nhận breakout/pullback, đo depth, spread, volatility kỳ vọng |
| Benchmark OTC | LBMA Gold Price và LBMA Trade Data [ref](./docs/references.md) | H1 đến W1 | Xác định benchmark windows, kiểm tra bối cảnh London OTC, đánh dấu thời điểm benchmark-related flows |
| Lịch và dữ liệu vĩ mô chính thức | Fed/FOMC, BLS, BEA, Census, Treasury, Fed H.15/H.10 [ref](./docs/references.md) | Event-driven, H1 đến W1 | Điều khiển blackout windows, tính macro prior, cập nhật risk regime |
| Positioning | CFTC COT [ref](./docs/references.md) | D1 đến W1 | Không dùng để bấm lệnh intraday; dùng để biết crowded trade, positioning stretch, contrarian risk |
| Explainability và human review | Tầng nội bộ của AI | Mọi timeframe | Bắt buộc với “AI phát tín hiệu”; giúp người dùng hiểu vì sao có/không có tín hiệu |

Thứ tự ưu tiên nguồn nên là **primary release > regulated market data > broker feed > secondary headlines**. Riêng với dữ liệu “surprise” của CPI/NFP/PCE, giá trị công bố thực tế phải lấy từ nguồn chính thức; nếu AI không có consensus từ nguồn tin cậy, nó không nên tự suy luận “surprise” bằng headline, mà nên chờ xác nhận qua **real yields, USD và phản ứng microstructure** sau công bố. Điều này cũng hợp lý vì H.15 và H.10 là nguồn chính thức tốt để hiệu chuẩn mô hình và kiểm định lịch sử, nhưng không phải lúc nào cũng là nguồn intraday nhanh nhất cho phản ứng đầu tiên. [ref](./docs/references.md)

## Chỉ báo kỹ thuật và hợp nhất tín hiệu

Với XAUUSD, cấu trúc timeframe nên là **D1/H4 cho bias**, **H1/M15 cho setup**, và chỉ dùng **M5/M1 cho confirmation** nếu có feed depth/thanh khoản đủ tốt. Lý do là thị trường này giao dịch gần như suốt ngày, chịu tác động lớn bởi overlap London–New York và các cửa sổ benchmark/tin tức; nếu AI bám M1 thuần túy mà không có lớp vi cấu trúc, nó sẽ hứng nhiều nhiễu từ HFT, fragmentation và false breakout. [ref](./docs/references.md)

| Chỉ báo hoặc feature | Mục tiêu chính | Timeframe nên dùng | Range tham số khuyến nghị | Cách dùng trong XAUUSD |
|---|---|---|---|---|
| EMA stack và độ dốc | Xác định xu hướng nền | H4/D1 cho bias; H1/M15 cho setup | EMA 20/50 intraday; 50/200 cho cấu trúc; slope nhìn 5–10 bar | Long ưu tiên khi giá nằm trên EMA 50 và EMA 200, EMA 50 dốc lên; short ngược lại |
| ADX + DMI | Phân loại trend/range | H1/M15/H4 | ADX 14 mặc định; 10–20 là hợp lý; >22 nghiêng trend, >28 trend mạnh; <18 nghiêng range | Dùng như regime switch chứ không dùng đơn lẻ |
| ATR hoặc NATR | Đo volatility thực dụng | M15/H1/H4 | ATR 14 hoặc 20; stop thường 1.2–2.2 ATR tùy regime | Dùng để chuẩn hóa stop, filter breakout candles, tránh lệnh khi ATR đột biến quá mức |
| RSI | Pullback trong trend hoặc mean reversion trong range | M15/H1 | RSI 7 cho timing nhanh; 14 mặc định; 21 để mượt hơn | Trend: chờ RSI hồi về 40–50 rồi reclaim >55; Range: fade vùng <30 hoặc >70, có thể nới thành 35/65 nếu vàng biến động mạnh |
| MACD histogram | Xác nhận động lượng và nhịp chuyển pha | M15/H1/H4 | 8/21/5 cho intraday; 12/26/9 cho swing | Chỉ dùng cùng HTF bias; histogram flip cùng hướng bias có giá trị hơn cross độc lập |
| Bollinger Bands và BB width | Mean reversion và squeeze | M15/H1 | BB 20, 2.0σ; BB width xét percentile 20–60 phiên | Range: fade biên; Squeeze: chỉ trade breakout nếu có depth/volume xác nhận |
| Keltner Channel | Xác nhận squeeze và expansion | M15/H1 | KC 20, 1.5 ATR là cấu hình thực dụng | Khi BB co vào trong KC rồi bung ra, kết hợp ADX rising để bắt breakout có chọn lọc |
| Session VWAP và Anchored VWAP | Giá trị công bằng theo phiên/sự kiện | M5/M15/H1 | Session VWAP theo phiên; AVWAP neo tại weekly open, FOMC/CPI bar, swing high/low lớn | XAUUSD thường phản ứng tốt với reclaim/reject quanh VWAP/AVWAP hơn là dùng MA ngắn đơn lẻ |
| Futures volume, OI, depth, spread, CVOL | Xác nhận chất lượng tín hiệu | M1/M5/M15 cho depth; D1 cho OI; H1/D1 cho CVOL | Volume z-score 20–50 bar; OI nhìn theo ngày; depth/spread theo percentile cùng time-bucket; CVOL theo percentile 20/60/252 ngày | Breakout chỉ đáng tin khi volume và/hoặc depth đồng thuận, spread không nở rộng, CVOL không ở vùng “hoảng loạn” |
| Market structure thủ công | Bối cảnh mức giá | M15/H1/H4 | Prior day high/low, Asia range high/low, weekly high/low, swing 2–5 bar | Đặc biệt quan trọng với vàng vì false break thường xảy ra quanh đỉnh/đáy phiên và mức benchmark |

Các tham số trên là **khuyến nghị triển khai**, không phải “tham số chuẩn duy nhất”. Chúng được chọn để phù hợp với một thị trường vàng có **price discovery mạnh tại COMEX/London**, giao dịch gần như liên tục, và có dữ liệu depth/spread/OI/CVOL từ CME để kiểm tra chất lượng tín hiệu thay vì chỉ nhìn chart spot. Với riêng volume, nên ưu tiên **futures volume và market depth** vì spot XAUUSD không có consolidated tape toàn thị trường; LBMA và WGC cũng cho thấy cấu trúc vàng toàn cầu trải trên London OTC, COMEX và SGE chứ không nằm trong một sổ lệnh thống nhất. [ref](./docs/references.md)

Một khung hợp nhất tín hiệu thực dụng là chấm điểm theo regime, thay vì dùng một bộ trọng số cố định cho mọi ngày giao dịch.  

| Regime | Điều kiện nhận diện thực dụng | Trọng số khuyến nghị | Luật ra quyết định |
|---|---|---|---|
| Trend day | ADX H1 ≥ 22, EMA 50/200 cùng dốc, ATR percentile trung bình đến cao, không sát tin cấp một | Kỹ thuật 35%, Cấu trúc 25%, Macro 25%, Microstructure 15% | Ưu tiên pullback continuation và breakout sau retest |
| Range day | ADX H1 ≤ 18, BB width thấp, giá quay quanh session VWAP, lịch tin nhẹ | Kỹ thuật 30%, Cấu trúc 30%, Microstructure 25%, Macro 15% | Ưu tiên fade biên/cực trị, không đuổi giá |
| Event day | Trong hoặc gần cửa sổ CPI/NFP/PCE/FOMC/Treasury auction | Macro 45%, Microstructure 25%, Cấu trúc 20%, Kỹ thuật 10% | Chỉ giao dịch hậu sự kiện khi spreads/depth bình thường hóa |
| Illiquid day/hours | Spread nở mạnh, depth mỏng, cuối New York/đầu Asia, holiday, hoặc broker feed bất thường | Không chấm điểm vào lệnh | Hard veto, “no signal” |

Quy tắc xung đột nên đơn giản nhưng cứng: nếu **macro và higher-timeframe structure cùng chống lại setup**, AI không phát tín hiệu dù M15 có vẻ đẹp; nếu macro chỉ đồng thuận một nửa, chẳng hạn USD yếu nhưng real yields lại tăng, chỉ cho phép nửa trọng số macro; nếu spread/depth bất thường hoặc đang ở blackout window, tất cả điểm tích cực khác đều bị vô hiệu. Điều này rất quan trọng ở vàng, vì BIS chỉ ra rằng có những giai đoạn vàng tăng mạnh ngay cả khi USD mạnh và real yields tăng, nghĩa là quan hệ không hề tuyến tính tuyệt đối; AI phải học cách coi macro là **xác suất có điều kiện**, không phải định luật cứng. [ref](./docs/references.md)

## Driver cơ bản và bối cảnh thị trường

Về mặt cơ bản, XAUUSD nhạy nhất với **lãi suất thực của Mỹ, kỳ vọng chính sách Fed, và sức mạnh USD**, nhưng vàng cũng là tài sản phản ứng mạnh với **risk-off, bất định địa chính trị, và nhu cầu dự trữ của ngân hàng trung ương**. WGC nhấn mạnh đúng bốn trụ cột là opportunity cost do lãi suất, opportunity cost do FX, risk & uncertainty và momentum; trong khi BIS lưu ý các giai đoạn gần đây có thể xuất hiện “cross-currents”, khiến vàng đi lệch quan hệ thông thường với dollar và real yields. Vì vậy, AI nên coi fundamental layer như một **bayesian prior**, còn quyết định cuối cùng vẫn cần xác nhận bằng giá, yield, USD và microstructure sau tín hiệu. [ref](./docs/references.md)

| Driver cơ bản/tin tức | Nguồn chính nên dùng | Tác động điển hình lên XAUUSD | Timeframe phù hợp | Cách kết hợp vào AI |
|---|---|---|---|---|
| FOMC statement, họp Fed, SEP, minutes | Fed FOMC calendars/materials/press releases [ref](./docs/references.md) | Hawkish hơn kỳ vọng thường gây áp lực lên vàng qua lãi suất và USD; dovish hơn kỳ vọng thường hỗ trợ vàng | Event-driven; H1 đến W1 | Là event gate quan trọng nhất; SEP/presser nên có mức ưu tiên tránh giao dịch cao nhất |
| Real yields và nominal yields của Mỹ | Fed H.15, Treasury real yield data [ref](./docs/references.md) | Real yields tăng thường bất lợi cho vàng; real yields giảm thường hỗ trợ vàng | M15/H1 sau tin; D1/W1 cho bias | Dùng 10Y real yield làm macro anchor; nếu không xác nhận, hạ confidence của tín hiệu |
| Sức mạnh đồng USD | Fed H.10 dollar indexes [ref](./docs/references.md) | USD mạnh thường gây áp lực lên XAUUSD; USD yếu thường hỗ trợ | H1/D1 cho bối cảnh; intraday cần live proxy phụ trợ | Official H.10 tốt cho calibration; intraday nên có proxy live nhưng không thay thế nguồn chính thức trong kiểm định |
| CPI, PPI, PCE | BLS CPI/PPI, BEA Personal Income and Outlays [ref](./docs/references.md) | Tác động phụ thuộc vào phản ứng của real yields và USD; không phải lúc nào “lạm phát cao = vàng tăng” | Event-driven, H1 đến D1 | Nếu không có consensus đáng tin, chờ 5–15 phút và đọc phản ứng qua yield/USD rồi mới xét hậu sự kiện |
| Labor: Employment Situation/NFP, thất nghiệp, lương | BLS Employment Situation [ref](./docs/references.md) | Dữ liệu lao động quá mạnh thường đẩy lợi suất/USD lên; dữ liệu yếu có thể hỗ trợ vàng qua kỳ vọng nới lỏng hoặc risk-off | Event-driven, H1 đến D1 | Tin cấp một, đặc biệt nguy hiểm với M1–M15 |
| GDP và Retail Sales | BEA GDP schedule, Census Retail Sales schedule [ref](./docs/references.md) | Tăng trưởng mạnh thường gây bất lợi cho vàng nếu kéo lợi suất/USD lên; số yếu có thể hỗ trợ vàng | H1 đến D1 | Driver bậc hai so với FOMC/CPI/NFP nhưng vẫn đủ mạnh để phá setup kỹ thuật đẹp |
| Treasury auctions và quarterly refunding | Treasury auction schedule & refunding pages [ref](./docs/references.md) | Auction yếu hoặc refunding gây sốc lợi suất có thể làm vàng chịu áp lực; auction mạnh có thể hỗ trợ vàng qua yields thấp hơn | Intraday đến D1 | Không nên pre-position intraday quanh 10Y/30Y/10Y TIPS nếu đang trade ngắn |
| Central bank demand và rủi ro địa chính trị | WGC central-bank reports, IMF reserve research [ref](./docs/references.md) | Hỗ trợ mang tính cấu trúc hoặc bùng phát theo risk-off, sanctions risk, reserve diversification | D1 đến W1; đôi khi M15–H1 khi headline shock | Trọng số nền cho swing bias; không dùng một mình để bấm lệnh nhanh |
| COT positioning | CFTC COT [ref](./docs/references.md) | Positioning crowded làm continuation dễ mạnh nhưng cũng tăng rủi ro squeeze/reversal | D1 đến W1 | Dùng làm context filter, không dùng cho timing M15 |

Bối cảnh thị trường cũng rất quan trọng. Về địa lý thanh khoản, WGC cho thấy London OTC, US futures và SGE là ba cụm chính của thị trường vàng toàn cầu; London có lợi thế múi giờ nối Asia với US, còn COMEX ngày càng quan trọng trong price discovery. Với FX nói chung, BIS ghi nhận hoạt động thường đạt đỉnh khi **London và New York overlap**, và mỏng hơn ở giai đoạn cuối chiều New York/đầu sáng Asia; LBMA lại đặt benchmark windows cho vàng vào **10:30** và **15:00 London time**. Điều này dẫn đến khuyến nghị vận hành rất cụ thể: AI nên tính spread, depth, ATR và quality score **theo bucket thời gian trong ngày**, không dùng một ngưỡng “một cỡ cho mọi phiên”. [ref](./docs/references.md)

| Giai đoạn thanh khoản | Đặc tính thường gặp | Playbook phù hợp hơn |
|---|---|---|
| Phiên Asia | Có thể yên hơn hoặc có stop-run sớm; không nên mặc định là “nhẹ” hay “mạnh” nếu không đo depth/spread cụ thể | Mean reversion, range scalp, hoặc breakout rất chọn lọc nếu có depth bền |
| London mở cửa và trước/sau LBMA windows | Thường có benchmark-related flow và tăng price discovery | Pullback theo hướng mới hình thành hoặc chờ benchmark window đi qua |
| London–New York overlap | Thường là khoảng chất lượng tốt nhất cho trend continuation và post-data move | Trend-following, retest continuation |
| Cuối New York/đầu Asia | BIS mô tả là thin hơn; dễ có fake move và slippage | Tránh breakout entries; ưu tiên no-trade |

Bảng phiên trên là **quy tắc vận hành suy luận** dựa trên cấu trúc thanh khoản toàn cầu và benchmark windows của vàng; khi triển khai thật, AI nên học lại các thống kê này từ chính feed của broker và từ dữ liệu depth CME theo time-bucket. [ref](./docs/references.md)

## Nhiễu tín hiệu, tin tức và bộ lọc biến động

Nguồn nhiễu lớn nhất trong XAUUSD không chỉ là “chart noise”, mà là **fragmentation, HFT, spoofing, thin-liquidity periods và false break quanh benchmark/news windows**. BIS mô tả spot FX là thị trường điện tử ngày càng phân mảnh, chịu ảnh hưởng mạnh của HFT và tương quan chéo với futures; nghiên cứu BIS khác cũng lưu ý rằng algorithmic trading và fragmentation có thể làm spread trung bình hẹp hơn nhưng đồng thời làm tính mong manh thanh khoản tăng lên trong các thời điểm stress. Ở phía thực thi, CME và CFTC nêu rất rõ rằng spoofing có thể tạo cảm giác giả về áp lực mua/bán bằng các lệnh lớn đặt rồi hủy, còn CFTC đã nhiều lần xử phạt spoofing trong precious metals futures. [ref](./docs/references.md)

Vì vậy, AI không nên biến order-book imbalance thành tín hiệu nếu imbalance đó **không bền**. Một quy tắc thực dụng là chỉ chấp nhận imbalance khi nó tồn tại qua nhiều snapshot liên tiếp, đi kèm trade-through hoặc delta/volume xác nhận, và spread không nở đột biến. Tương tự, breakout qua prior high/low chỉ nên được coi là “thật” nếu có một trong hai điều kiện: hoặc đóng nến liên tiếp ngoài vùng phá vỡ với depth ổn định, hoặc có retest giữ được vùng vừa phá. Nếu phá vỡ xảy ra đúng lúc **benchmark window LBMA** hoặc trong các phút đầu của dữ liệu cấp một, mặc định độ tin cậy phải bị hạ xuống. [ref](./docs/references.md)

| Sự kiện hoặc cửa sổ rủi ro | Mức độ nên tránh | Quy tắc trước tin | Quy tắc sau tin | Bộ lọc volatility/liquidity khuyến nghị |
|---|---|---|---|---|
| FOMC statement, SEP, press conference | Tránh mạnh nhất | Không mở lệnh mới trong 30 phút trước statement; nếu có press conference, tránh giữ scalp trước khi họp công bố | Chờ ít nhất 10–15 phút sau phản ứng đầu tiên; tốt hơn là chờ hết press conference hoặc ít nhất chờ retest H1/M15 | Spread < 1.5x median cùng bucket; depth phục hồi > 70% median; không breakout khi CVOL/ATR ở cực đoan |
| CPI, PPI, PCE | Tránh mạnh | Không mở lệnh mới 10–15 phút trước công bố | Chờ 10–20 phút, rồi đọc cùng lúc XAUUSD, 10Y real yield, USD | Nếu ATR 5m vượt percentile 95 hoặc spread > 1.8x median, chỉ chờ hậu sự kiện |
| Employment Situation/NFP | Tránh mạnh | Không scalp trước tin; nếu đang giữ lệnh ngắn, tốt nhất đóng hoặc giảm mạnh | Chờ spread và wick đầu ổn định, rồi trade continuation/retest thay vì bắt cú đầu | Cần xác nhận cùng lợi suất/USD; nếu phản ứng vênh nhau, không trade |
| GDP, Retail Sales | Tránh ở mức cao nếu trade intraday | Tránh 5–10 phút trước | Chờ 1–2 nến M15 hoặc một retest rõ | Chỉ kích hoạt follow-through khi ADX tăng và spread bình thường |
| 10Y/30Y/10Y TIPS auction, refunding windows | Tránh có chọn lọc | Không đặt breakout ngắn ngay sát auction nếu đang nhạy với yield shock | Chờ phản ứng lợi suất và vàng đi cùng nhau | Nếu yields biến động mạnh mà vàng không follow-through, bỏ qua tín hiệu |
| LBMA Gold Price windows 10:30 và 15:00 London | Tránh scalp quá ngắn | Hạ confidence của mọi tín hiệu trong vài phút trước benchmark | Chờ dòng benchmark đi qua rồi mới xác nhận reclaim/reject | Không cho M1/M5 breakout engine hoạt động tự do trong window này |
| Tin địa chính trị đột xuất | Không thể “tránh lịch”, phải có circuit breaker | Không áp dụng | Chỉ phát tín hiệu khi có xác nhận bởi spread/depth và ít nhất một retest hợp lệ | Nếu spread/depth xấu, chỉ cho phép “wait” thay vì Buy/Sell |

Bảng trên dựa trên **lịch phát hành chính thức** của Fed, BLS, BEA, Census và Treasury, cộng với benchmark windows của LBMA. Bản chất của khuyến nghị là không “đoán” tin, mà chấp nhận rằng ở XAUUSD, edge tốt hơn nằm ở **hậu sự kiện đã được lọc** hơn là ở cú nến đầu tiên. Các lịch chính thức cho thấy CPI, PPI, Employment Situation, nhiều bản GDP/PCE/retail sales đều rơi vào các khung giờ Mỹ rất nhạy cảm; FOMC có tám cuộc họp thường kỳ và minutes ra sau quyết định khoảng ba tuần; Treasury công bố trước auction schedule và quarterly refunding. [ref](./docs/references.md)

Bộ lọc biến động nên dùng ít nhất ba lớp cùng lúc. Lớp thứ nhất là **realized volatility** bằng ATR/NATR trên chính chart giao dịch. Lớp thứ hai là **implied volatility** bằng Gold CVOL/GCVL của CME. Lớp thứ ba là **execution quality** gồm bid-ask spread, market depth và cost-to-trade theo time-zone bucket. Khi ba lớp này cùng báo xấu, AI phải chuyển sang “no-signal mode”. Khi chỉ một lớp xấu, có thể vẫn phát tín hiệu nhưng phải hạ size hoặc chuyển từ breakout sang pullback/retest. [ref](./docs/references.md)

## Quản trị rủi ro, logic quyết định và ma trận tín hiệu

Với giả định không có ràng buộc cụ thể về broker hay quy mô vốn, bộ quy tắc rủi ro nên được chuẩn hóa theo **% vốn và đơn vị R**, không theo số USD cố định. Mục tiêu của AI phát tín hiệu là **bảo toàn chất lượng hơn số lượng**: tín hiệu ít nhưng sạch tốt hơn tín hiệu dày mà nhiễu. Vì XAUUSD là thị trường phân mảnh, chịu tail-liquidity risk và có thể bị bóp méo trong các cửa sổ stress, risk engine phải được quyền **veto**, không chỉ “giảm điểm”. [ref](./docs/references.md)

| Quy tắc rủi ro | Khuyến nghị mặc định |
|---|---|
| Rủi ro mỗi giao dịch | 0.25% đến 0.75% vốn; mặc định 0.5% cho tín hiệu chuẩn |
| Giới hạn ngày | Dừng phát tín hiệu mới sau -1.5R đến -2R trong ngày |
| Giới hạn tuần | Dừng hoặc giảm 50% quy mô sau -4R đến -6R trong tuần |
| Stop-loss | Đặt ngoài cấu trúc + buffer ATR; không đặt stop “ngay trên/ dưới” mức swing hiển nhiên |
| Take-profit | Ưu tiên ít nhất 1.5R; trend continuation nên nhắm 1.8R–3R, mean reversion thường 1.2R–2R |
| Pyramiding | Chỉ thêm vị thế khi lệnh đầu đã giảm rủi ro hoặc đạt tối thiểu +1R |
| Averaging down | Không khuyến nghị đối với AI phát tín hiệu |
| Tin cấp một | Không mở vị thế mới trong blackout; nếu giữ swing thì chỉ giữ khi vị thế đã có cushion và vẫn đúng thesis |
| Slippage abort | Nếu spread hoặc slippage vượt budget preset, tín hiệu tự hủy |
| Cooldown | Sau stop-out do news spike hoặc fakeout, buộc chờ 15–30 phút hoặc 2 nến M15 |

Về logic ra quyết định, mô hình nên đi theo chuỗi: **kiểm tra lịch tin và chất lượng dữ liệu → phân loại regime → chấm điểm technical/macro/structure/microstructure → áp hard veto → xuất tín hiệu có giải thích**. Một quy tắc thực dụng là chỉ phát Buy khi tổng điểm vượt ngưỡng dương rõ ràng, chỉ phát Sell khi vượt ngưỡng âm rõ ràng, và còn lại là Wait. Trong XAUUSD, “Wait” là một output hợp lệ và rất quan trọng, đặc biệt ở cuối New York, trước tin lớn, hoặc khi spread/depth biến dạng. [ref](./docs/references.md)

```mermaid
flowchart TD
    A[Bắt đầu] --> B[Đồng bộ dữ liệu giá, spread, depth, lịch tin]
    B --> C{Có tin cấp một hoặc benchmark window gần kề?}
    C -- Có --> C1[Blackout hoặc giảm mạnh trọng số tín hiệu]
    C -- Không --> D[Đánh giá chất lượng thực thi]
    C1 --> D
    D --> E{Spread/depth/slippage đạt chuẩn?}
    E -- Không --> Z[WAIT / Không phát tín hiệu]
    E -- Có --> F[Phân loại regime]
    F --> F1{Trend}
    F --> F2{Range}
    F --> F3{Event shock}
    F1 --> G1[Tính điểm kỹ thuật xu hướng]
    F2 --> G2[Tính điểm mean reversion]
    F3 --> G3[Tính điểm hậu sự kiện]
    G1 --> H[Đọc macro: Fed, yields, USD, dữ liệu vừa công bố]
    G2 --> H
    G3 --> H
    H --> I[Đọc microstructure: volume, OI, depth, VWAP, false-break filter]
    I --> J[Tổng hợp điểm theo regime]
    J --> K{Có hard veto?}
    K -- Có --> Z
    K -- Không --> L{Score >= ngưỡng Buy?}
    L -- Có --> M[Phát tín hiệu BUY + entry/SL/TP + confidence]
    L -- Không --> N{Score <= ngưỡng Sell?}
    N -- Có --> O[Phát tín hiệu SELL + entry/SL/TP + confidence]
    N -- Không --> Z
    M --> P[Risk engine kiểm tra size, R, giới hạn ngày]
    O --> P
    P --> Q[Giải thích tín hiệu cho người dùng]
```

Bảng dưới đây so sánh các tổ hợp tín hiệu quan trọng. **Win-rate** và **edge** ở đây là **ước lượng định tính**, không phải thống kê phổ quát; kết quả thật phải backtest trên feed và điều kiện broker cụ thể vì XAUUSD/spot FX là môi trường phân mảnh và execution quality khác nhau theo venue. [ref](./docs/references.md)

| Tổ hợp tín hiệu | Regime tốt nhất | Mô tả logic | Ưu điểm | Nhược điểm | Win-rate kỳ vọng | Edge kỳ vọng |
|---|---|---|---|---|---|---|
| D1/H4 trend + H1 EMA pullback + M15 reclaim AVWAP | Trend day | Bias HTF cùng hướng, pullback về EMA/VWAP rồi bật lại | Sạch, dễ quản trị stop, hợp với vàng khi có xu hướng | Bỏ lỡ đoạn đầu trend; dễ bị nhiễu nếu ADX chưa thật sự lên | Trung bình-khá | Khá-cao |
| H4 bullish/bearish bias + real yields/USD cùng hướng + H1 retest | Trend + macro aligned | Chỉ trade khi macro proxy cùng xác nhận với giá | Tín hiệu ít nhưng chất lượng cao | Phụ thuộc dữ liệu macro và timing retest | Khá-cao | Cao |
| H1 range + Bollinger extreme + RSI divergence + VWAP reversion | Range day | Fade biên khi ADX thấp và không sát tin | RR tốt, entry đẹp | Thua nặng nếu cố fade ngày breakout thật | Trung bình | Trung bình-khá |
| BB squeeze + ADX expansion + futures depth/volume xác nhận | Breakout chọn lọc | Trade cú bung volatility sau nén, có quality filter | Bắt được cú chạy lớn | Rất dễ fakeout nếu depth/spread xấu hoặc sát tin | Trung bình | Cao nếu lọc giỏi |
| Post-CPI/NFP/FOMC retest continuation | Event day | Bỏ cú đầu, chờ phản ứng yield/USD rồi retest | Tránh phần khó nhất của tin, thường cho follow-through tốt | Tần suất thấp, đòi kỷ luật chờ | Khá | Cao |
| False-break reversal sau stop-run + reclaim vùng + spread bình thường hóa | Thin/range hoặc sau news spike | Phá vỡ giả qua mốc phiên rồi quay đầu nhanh | RR rất tốt, hợp với vàng quanh mức thanh khoản | Tỷ lệ xuất hiện ít, đòi microstructure tốt | Trung bình-thấp | Khá nếu chọn lọc |
| Prior-day high/low break + COT không quá crowding + OI/volume tăng | Trend transition | Kết hợp cấu trúc phiên với positioning/context | Tận dụng được ngày chuyển pha lớn | COT lag, không dùng được cho timing nhanh | Trung bình | Trung bình-khá |

Nếu phải chọn hai playbook mặc định để triển khai trước, tôi sẽ chọn **trend pullback có macro xác nhận** và **post-news retest continuation**. Hai playbook này ít hấp dẫn trực giác hơn so với “bắt nến đầu tin”, nhưng thường bền vững hơn vì dựa trên xác nhận đa tầng: higher timeframe, real yields/USD, và quality của liquidity. [ref](./docs/references.md)

Cuối cùng, bộ trực quan mà AI nên render kèm mỗi tín hiệu nên gồm các chart sau. Đây không chỉ là “trang trí”, mà là lớp giải thích để người dùng kiểm tra xem tín hiệu đang dựa vào **động lượng giá**, **macro**, hay **thanh khoản**.

| Biểu đồ/diagram nên có | Nội dung | Nguồn dữ liệu gợi ý |
|---|---|---|
| Multi-timeframe regime chart | XAUUSD D1/H4/H1 với EMA 50/200, AVWAP, ATR regime | Broker spot + CME GC |
| Macro companion chart | XAUUSD, 10Y real yield, 10Y nominal yield, USD broad index trên cùng timeline | Fed H.15, Treasury real yields, Fed H.10 [ref](./docs/references.md) |
| Session heatmap | Spread, depth, ATR percentile theo 15-minute bucket và theo phiên | CME depth/spread + broker spread [ref](./docs/references.md) |
| Event study strip | Các cửa sổ quanh FOMC, CPI, NFP, PCE, Retail Sales, Treasury auctions | Fed, BLS, BEA, Census, Treasury calendars [ref](./docs/references.md) |
| Positioning dashboard | COT Managed Money, OI, CVOL percentile, weekly bias | CFTC + CME [ref](./docs/references.md) |
| Benchmark window overlay | Các mốc LBMA 10:30/15:00 London và vùng phản ứng giá quanh benchmark | LBMA Gold Price [ref](./docs/references.md) |

Nếu triển khai từ đầu trong điều kiện “không ràng buộc broker/capital”, cấu hình mặc định hợp lý nhất là: **bias bằng D1/H4, setup bằng H1/M15, macro anchor bằng 10Y real yield + USD, xác nhận bằng futures depth/OI/CVOL, blackout cứng quanh FOMC/CPI/NFP/PCE và Treasury auctions lớn, rủi ro mặc định 0.5%/trade**. Đây là cấu hình không tối đa hóa số lệnh, nhưng tối đa hóa xác suất rằng tín hiệu XAUUSD xuất hiện đúng lúc thị trường thật sự có thông tin mới và có thanh khoản đủ tốt để biến thông tin đó thành edge. [ref](./docs/references.md)