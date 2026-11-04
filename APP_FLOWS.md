# Giải thích 10 luồng nghiệp vụ của Snaf

Tài liệu đọc cùng [ARCHITECTURE.md](ARCHITECTURE.md): kiến trúc cho biết mỗi phần nằm ở đâu; tài liệu này giải thích các phần phối hợp theo thứ tự nào khi người dùng thao tác.

## Cách đọc sơ đồ

| Thành phần | Vai trò | Ví dụ dễ hiểu |
| --- | --- | --- |
| Screen / Widget | Nhận thao tác và hiển thị dữ liệu. | Form nhập cân nặng, nút Lưu. |
| Provider / Notifier | Giữ state và điều phối hành động. | Yêu cầu lưu, cập nhật dữ liệu cho UI. |
| Repository | Đọc/ghi dữ liệu qua API hoặc storage. | Gọi API cập nhật hồ sơ. |
| Model | Đối tượng biểu diễn dữ liệu được truyền qua các phần. | Hồ sơ, bữa ăn, kết quả phân tích. |
| API / Storage | Backend hoặc nơi lưu trên thiết bị. | Backend lưu hồ sơ; storage giữ token. |
| Navigation | Quyết định màn hình và điều kiện chuyển màn hình. | Đăng nhập xong vào onboarding hoặc Home. |

**Model không phải một trạm bắt buộc đứng sau Repository.** Cần phân biệt định nghĩa kiểu dữ liệu và lúc tạo một đối tượng từ kiểu đó:

```text
Ví dụ ghi dữ liệu:
UI tạo Model đầu vào → Provider → Repository
→ Model.toJson() → API
→ JSON phản hồi → Model.fromJson() → Provider → UI

Ví dụ đọc dữ liệu:
UI → Provider → Repository → API
→ JSON phản hồi → Model.fromJson() → Provider → UI
```

Tên `toJson`/`fromJson` trong sơ đồ là cách chuyển đổi thường gặp, không khẳng định mọi model đều có đủ hai hàm. Một số thao tác truyền tham số đơn giản hoặc repository tự dựng JSON, không cần model đầu vào riêng.

`ref.watch(provider)` giúp UI theo dõi state; `ref.read(provider.notifier).ham(...)` thường dùng để yêu cầu một hành động. Tầng gọi đi xuống, dữ liệu/kết quả trả ngược lên; UI cập nhật theo state đang theo dõi.

## Danh sách 10 luồng

1. [Xác thực](#1-xác-thực)
2. [Thiết lập ban đầu](#2-thiết-lập-ban-đầu)
3. [Trang chủ](#3-trang-chủ)
4. [Phân tích món ăn](#4-phân-tích-món-ăn)
5. [Nhật ký và thống kê](#5-nhật-ký-và-thống-kê)
6. [Gợi ý món ăn](#6-gợi-ý-món-ăn)
7. [AI Coach](#7-ai-coach)
8. [Hồ sơ và tài khoản](#8-hồ-sơ-và-tài-khoản)
9. [Nâng cấp Pro](#9-nâng-cấp-pro)
10. [Đánh giá Snaf](#10-đánh-giá-snaf)

## 1. Xác thực

**Người dùng làm gì?** Đăng ký, xác minh OTP, đăng nhập bằng mật khẩu/Google hoặc khôi phục mật khẩu.

### Luồng đăng nhập bằng mật khẩu

```text
LoginScreen: nhập email/password, kiểm tra form
  → AuthNotifier.login(email, password)
  → AuthRepository.login(...)
  → POST /auth/login, body JSON từ các tham số
  ← JSON phản hồi
  → TokenResponse.fromJson(...): tạo Model token
  → TokenStorage lưu token/email
  ← Provider cập nhật trạng thái đăng nhập
  → Router xét onboarding/profile → màn hình phù hợp
```

**Model xuất hiện lúc nào?** Đầu vào là email/password, không cần một request model riêng. Sau response, repository mới tạo `TokenResponse`. Auth provider giữ trạng thái dạng `AsyncValue<bool>`, không giữ một `AuthUser` làm auth state.

### Các nhánh khác

| Thao tác | Các bước chính |
| --- | --- |
| Đăng ký | Form → `register(...)` → repository gửi thông tin → bước xác minh OTP. |
| Xác minh/gửi lại OTP | `verifyOtp(...)` hoặc `resendOtp(...)` → repository → backend; không tự coi các bước này là đã login. |
| Google | `loginWithGoogle()` lấy Google ID token → đổi qua `/auth/google` → parse `TokenResponse` → lưu session. |
| Quên mật khẩu | `forgotPassword(...)` → backend xử lý yêu cầu khôi phục. |
| Đặt lại mật khẩu | `resetPassword(...)` → backend → UI thông báo/chuyển theo kết quả; không tự đặt auth thành true. Gửi lại mã trong nhánh này gọi `forgotPassword()`. |

Register/OTP/forgot/reset dùng tham số đơn giản và JSON map; không phải thao tác nào cũng có model đầu vào riêng. UI chịu trách nhiệm hiển thị lỗi form/API và điều phối màn xác minh/reset.

**Phiên đăng nhập:** `ApiClient` gắn Bearer token, xử lý refresh/retry khi gặp 401. Khởi động app kiểm tra có token, không tự xác minh hạn JWT tại bước `isAuthenticated()`. Logout đưa người dùng về `/auth/welcome`, không mặc định về màn Login.

**File cần đọc:**
- `lib/screens/auth/`: các form và chuyển bước.
- `lib/providers/auth_provider.dart`: các hành động và auth state.
- `lib/data/repositories/auth_repository.dart`, `lib/data/models/token_response.dart`.
- `lib/data/token_storage.dart`, `lib/data/api_client.dart`.
- `lib/navigation/auth_flow.dart`, `lib/navigation/redirect_logic.dart`.

## 2. Thiết lập ban đầu

**Người dùng làm gì?** Sau đăng nhập, hoàn tất onboarding rồi nhập hồ sơ sức khỏe trước khi dùng app đầy đủ.

### Bước A: hoàn tất onboarding — dữ liệu local

```text
OnboardingScreen: hoàn tất hướng dẫn
  → OnboardingNotifier.complete()
  → SharedPrefsOnboardingRepository.markCompleted()
  → SharedPreferences: hasCompletedOnboarding = true
  ← Provider cập nhật state
  → Router kiểm tra hồ sơ
```

Bước này không gọi API, không tạo model hồ sơ. Cờ onboarding lưu theo cài đặt app, không phân theo tài khoản.

### Bước B: lưu hồ sơ — dữ liệu backend

```text
ProfileFormScreen: nhập thông tin, kiểm tra form
  → UI tạo Model ProfileUpdateInput
  → ProfileNotifier.save(input)
  → ProfileRepository.updateProfile(input)
  → input.toJson() → PUT /profile
  ← JSON hồ sơ + mục tiêu dinh dưỡng
  → HealthProfile.fromJson(...)
  ← Provider đặt state = AsyncData(updated)
  → Form hiển thị updated.targets
  → Người dùng tiếp tục → Home
```

**Model xuất hiện lúc nào?** `ProfileUpdateInput` được tạo **trước khi gọi provider** để gom dữ liệu nhập. `HealthProfile` và `NutritionTargets` được tạo **sau response** để biểu diễn hồ sơ/mục tiêu server trả về.

**Điều hướng:** router đợi auth/onboarding ổn định, xét bảo trì, đăng nhập, onboarding rồi hồ sơ. Hồ sơ chưa hoàn thiện dẫn tới setup; lỗi tải profile không mặc định khóa người dùng tại setup. Lưu thành công vẫn có bước hiển thị targets, không nhất thiết tự nhảy ngay về Home.

**Lưu ý:** `ProfileNotifier.save()` cập nhật profile state nhưng không tự invalidate toàn bộ Home/Stats/tháng trong hàm này.

**File cần đọc:** `lib/providers/onboarding_provider.dart`, `lib/data/repositories/onboarding_repository.dart`, `lib/screens/onboarding/onboarding_screen.dart`, `lib/screens/profile/profile_form_screen.dart`, `lib/providers/profile_provider.dart`, `lib/data/repositories/profile_repository.dart`, `lib/data/models/health_profile.dart`, `lib/navigation/redirect_logic.dart`.

## 3. Trang chủ

**Người dùng làm gì?** Xem tổng quan hôm nay, nhiệm vụ, streak, huy hiệu; thêm nhanh món quen hoặc mở tính năng khác.

### Tải dữ liệu

```text
HomeScreen watch homeSummaryProvider
  → HomeRepository.getSummary(today)
  → GET /home?date=yyyy-MM-dd
  ← JSON → HomeSummary.fromJson(...)
  ← Provider cung cấp model → UI hiển thị
```

Các nguồn bổ sung được tải khi thành phần UI tương ứng theo dõi:

| Provider | Repository / API | Dữ liệu nhận |
| --- | --- | --- |
| `homeTodayDayProvider` | `getDayData(today)` → `GET /nutrition?date=...` | `NutritionDayData`: chi tiết ngày. |
| `frequentFoodsProvider` | `getFrequentFoods()` → `GET /meals/frequent?limit=6` | Danh sách `FrequentFood`. |
| `homeDayMapProvider` | `getMonthData()` cho tháng trước và hiện tại | `NutritionMonthData`, gom thành map ngày. |

Hai provider hôm nay/món quen chờ summary hợp lệ trước khi tải. Dữ liệu summary có `today`, `streak`, `points`, `missions`, `achievements`, `insight`. Điểm/nhiệm vụ/huy hiệu là dữ liệu backend trả về; UI tính tỷ lệ hiển thị, không tự cộng điểm bằng một API “claim” riêng trong luồng hiện tại.

### Thêm nhanh món quen

```text
UI chọn bữa + chạm FrequentFood
  → food.toInput(): tạo MealItemInput
  → MealSaveOperation.save(...)
  → NutritionActions.addMealItems(...)
  → Repository: POST /meals, source = QUICK_ADD
  ← JSON → MealEntry
  → toast thành công → refreshAfterChange(today)
```

**Model xuất hiện lúc nào?** `FrequentFood` đến từ response tải trước đó; UI đổi nó thành `MealItemInput` trước khi gửi lệnh lưu. Repository serialize input và parse `MealEntry` sau response. `MealSaveOperation` giữ idempotency key cho cùng ý định lưu khi thử lại; UI chặn thêm đồng thời.

**UI/lỗi/điều hướng:**
- Chưa có dữ liệu: skeleton; lỗi lần đầu: thông báo và retry; refresh có thể giữ dữ liệu cũ.
- Kéo làm mới tải lại summary và invalidate lịch sử Home; các nguồn phụ thuộc tải lại theo.
- Nút camera mở `/main/camera`; xem nhật ký tới `/main/stats`; gợi ý mở bottom sheet.
- Insight có thể đặt `coachDraftProvider` rồi tới `/main/messages`: chỉ điền sẵn nội dung, **không tự gửi tin**.

**File cần đọc:** `lib/screens/main/home_screen.dart`, `lib/providers/home_provider.dart`, `lib/data/repositories/home_repository.dart`, `lib/data/models/home_summary.dart`, `lib/widgets/home/home_content.dart`, `lib/widgets/home/home_quick_add.dart`, `lib/providers/nutrition_actions.dart`.

## 4. Phân tích món ăn

**Người dùng làm gì?** Chụp/chọn ảnh, nhận kết quả phân tích, sửa món/khẩu phần rồi lưu bữa ăn.

### Phân tích ảnh

```text
CameraScreen: chụp hoặc chọn ảnh → xác nhận ảnh
  → mở NutritionResultScreen
  → NutritionResultNotifier.analyze()
  → AnalysisJobNotifier.start()
  → nén ảnh → NutritionRepository.analyzeImage(...)
  → multipart POST /meals/analyze
  ← JSON → FoodAnalysisResult
  → EditableMealItem.fromAnalysis(...)
  ← Provider cập nhật kết quả → UI hiển thị món và dinh dưỡng
```

Đầu vào ban đầu là ảnh/note, không phải một model bữa ăn đã lưu. `FoodAnalysisResult` xuất hiện khi repository parse response. Sau đó kết quả được đổi sang dữ liệu có thể chỉnh sửa `EditableMealItem` cho màn kết quả.

### Chỉnh món, chấm lại và lưu

```text
Người dùng sửa tên/khẩu phần/thành phần
  → chuyển dữ liệu chỉnh sửa thành MealItemInput
  → debounce → NutritionActions.scoreMeal()
  → POST /meals/score → cập nhật điểm

Người dùng bấm Lưu
  → NutritionResultNotifier điều phối
  → MealSaveOperation → NutritionActions.addMealItems(...)
  → POST /meals, source = AI, kèm imageKey/flags/aiQuality
  ← JSON → MealEntry
  → refresh Home/ngày/tháng → ghi nhận điều kiện nhắc review
  → clear job → Home
```

**Model xuất hiện nhiều lần:** response phân tích → model kết quả → model chỉnh sửa → `MealItemInput` gửi score/save → `MealEntry` trả về sau lưu. Không có thứ tự cố định “provider rồi mới model”.

**State/lỗi:**
- Job được giữ trong provider không autoDispose để có thể rời màn hình khi đang xử lý. Đây là state trong bộ nhớ, **không phải** background service hoặc job sống qua kill process.
- Rescore có debounce; lỗi có thể giữ score cũ thay vì xóa toàn bộ kết quả.
- Retry phân tích dùng note đã lưu trong job; nhánh không nhận diện được đồ ăn có bước trở về chỉnh input.
- Lưu retry cùng payload giữ idempotency key. Ghi đã thành công nhưng refresh lỗi vẫn được coi là đã lưu, tránh báo sai rồi người dùng lưu trùng.

**File cần đọc:** `lib/screens/main/camera_screen.dart`, `lib/screens/main/nutrition_result_screen.dart`, `lib/providers/analysis_job_provider.dart`, `lib/providers/nutrition_result_provider.dart`, `lib/data/repositories/nutrition_repository.dart`, `lib/data/models/food_analysis.dart`, `lib/data/models/meal_entry.dart`, `lib/utils/meal_save_operation.dart`.

## 5. Nhật ký và thống kê

**Người dùng làm gì?** Chọn ngày/tháng để xem dinh dưỡng, thêm/sửa/xóa món, ghi cân nặng.

### Đọc ngày và tháng

```text
StatsScreen watch nutritionDayNotifierProvider
  → NutritionDayNotifier.build()
  → NutritionRepository.getDayData(today)
  → GET /nutrition?date=...
  ← JSON → NutritionDayData
  → NutritionDayState(selectedDate, dayData, isSwitching)
  → UI hiển thị tổng ngày và danh sách bữa/món
```

`NutritionDayData` chứa tổng dinh dưỡng, `List<MealEntry>`, targets và cân nặng. Đây là ví dụ **provider yêu cầu tải trước, model kết quả được tạo sau khi API trả JSON**.

Khi chọn ngày, `selectDate(date)` đổi ngày chọn, dùng cache nếu có rồi tải mới. Nếu chưa có cache, giữ dữ liệu ngày trước nhưng bật `isSwitching`; UI làm mờ/khóa thao tác gắn với ngày. Sequence chặn response cũ ghi đè lựa chọn mới, và provider prefetch hai ngày kề.

Ở chế độ tháng, `nutritionMonthProvider(month)` gọi `getMonthData(month)` → `GET /nutrition/month?month=yyyy-MM` → `NutritionMonthData`. Chọn ngày trên lịch quay lại chế độ ngày. Ngày bị khóa theo quyền lợi có thể mở paywall; server vẫn có quyền trả `pro_required`.

### Thêm, sửa, xóa món

```text
StatsScreen mở form món
  → Form tạo MealItemInput từ dữ liệu nhập
  → NutritionDayNotifier nhận lệnh
  → NutritionRepository gửi HTTP
  ← JSON → MealEntry
  → tải lại ngày + invalidate dữ liệu tổng quan liên quan
  → UI hiển thị số liệu mới
```

| Thao tác | Hàm provider | API |
| --- | --- | --- |
| Thêm món | `addMealItem(...)` | `POST /meals`, thông qua `addMealItems()`. |
| Sửa món | `updateMealItem(...)` | `PUT /meals/{mealId}/items/{itemId}`, input dùng `toJson()`. |
| Xóa món | `deleteMealItem(...)` | `DELETE /meals/{mealId}/items/{itemId}`. |

Thêm dùng `MealSaveOperation` và chờ refresh. Sửa/xóa gửi xong có thể đóng sheet trước khi tải lại ngày hoàn tất. Form lỗi thì hiện toast và giữ dữ liệu nhập. Provider tải lại số liệu ngày thay vì chỉ sửa cục bộ totals từ response ghi.

### Ghi cân nặng

```text
UI nhập số → parse/kiểm tra 30–300 kg
  → NutritionActions.updateWeight(date, kg)
  → ProfileRepository.updateWeight(...)
  → PUT /weights/yyyy-MM-dd, body {weightKg}
  ← JSON → WeightLogEntry
  → refresh profile + refreshAfterChange(date)
  → UI đọc lại dinh dưỡng/cân nặng
```

Đầu vào cân nặng là ngày và số, không cần request model. `WeightLogEntry` chỉ được tạo sau response. Home cũng dùng action cập nhật cân nặng này.

**Phạm vi thực tế:** UI đang nối CRUD **món**, không nên gọi thành CRUD đầy đủ cả bữa. Repository có `updateMeal()`/`deleteMeal()` nhưng chưa thấy caller UI/provider trong khảo sát; cân nặng có đọc/upsert, chưa thấy xóa.

**Đồng bộ:** `refreshSelectedDate()` cập nhật ngày đang xem và invalidate Home/tháng. `NutritionActions.refreshAfterChange(date)` điều phối chung; ngày bị thay đổi khác ngày đang xem thì cache của ngày đó được bỏ để tải lại khi cần.

**File cần đọc:** `lib/screens/main/stats_screen.dart`, `lib/providers/nutrition_provider.dart`, `lib/providers/nutrition_actions.dart`, `lib/widgets/nutrition/meal_item_form_sheet.dart`, `lib/data/repositories/nutrition_repository.dart`, `lib/data/repositories/profile_repository.dart`, `lib/data/models/daily_nutrition.dart`, `lib/data/models/meal_entry.dart`, `lib/data/models/health_profile.dart`.

## 6. Gợi ý món ăn

**Người dùng làm gì?** Mở gợi ý ở Home/Stats, chọn bữa, xem gợi ý khác hoặc thêm món vào nhật ký.

### Tải gợi ý

```text
Home/Stats → showSuggestionsSheet(date)
  → SuggestionsSheet._load()
  → NutritionActions.getSuggestions(...)
  → NutritionRepository.getSuggestions(...)
  → GET /nutrition/suggestions?date=...&mealType=...
  ← JSON → SuggestionsResult, chứa List<NutritionSuggestion>
  → widget setState → hiển thị card gợi ý
```

**Điểm khác:** không có suggestions notifier riêng giữ kết quả. `_status`, `_result`, bữa được chọn và trạng thái đang thêm nằm trong `SuggestionsSheet`. `nutritionActionsProvider` cung cấp hành động gọi repository, không giữ danh sách gợi ý làm state.

Chọn “Gợi ý khác” gửi thêm `refresh=true`; đổi bữa tải theo bữa mới. Kết quả có thông tin dinh dưỡng còn lại, quota/cache và các bữa đã ghi. Kết quả không lấy từ cache sẽ kích hoạt refresh entitlements.

### Thêm món được gợi ý

```text
UI chọn NutritionSuggestion s
  → s.toInput(): tạo MealItemInput, bỏ phần reason
  → MealSaveOperation
  → NutritionActions.addMealItems(items: [...])
  → Repository: POST /meals
  ← JSON → MealEntry
  → refreshAfterChange(date)
  → đánh dấu đã thêm + toast; vẫn ở sheet
```

Ở đây **model gợi ý đã tồn tại từ lần tải trước**, rồi UI tạo model đầu vào trước action lưu. Nhánh này không truyền `source: AI`, imageKey/flags như nhánh lưu kết quả ảnh.

**Lỗi/quota:** thiếu profile thì đóng sheet, mở `/profile/edit`; hết quota thì CTA mở paywall; lỗi tải khác cho retry. Lỗi thêm món cho thử lại và giữ idempotency key nếu payload không đổi. Widget chặn thêm đồng thời và chặn tên đã thêm trong đợt gợi ý hiện tại, không phải chống trùng vĩnh viễn.

**File cần đọc:** `lib/widgets/nutrition/suggestions_sheet.dart`, `lib/widgets/nutrition/suggestions/`, `lib/providers/nutrition_actions.dart`, `lib/data/repositories/nutrition_repository.dart`, `lib/data/models/suggestion.dart`, `lib/data/models/meal_entry.dart`.

## 7. AI Coach

**Người dùng làm gì?** Xem hội thoại, tải tin cũ, gửi câu hỏi, gửi lại tin lỗi và xóa lịch sử.

### Đọc lịch sử

```text
AiCoachScreen watch coachChatNotifierProvider
  → CoachChatNotifier.build()
  → CoachRepository.getMessages(limit: 30)
  → GET /coach/messages?limit=30
  ← JSON → CoachMessagesPage, chứa CoachMessage
  → CoachChatState → UI hiển thị hội thoại
```

Cuộn tới tin cũ gọi `loadMore()` với `before: oldestId`; provider ghép tin cũ vào danh sách. Lỗi trang đầu có retry; lỗi tải thêm giữ tin đang có.

### Gửi câu hỏi — model xuất hiện cả trước và sau HTTP

```text
UI nhập content → CoachChatNotifier.send(content)
  → Provider tạo CoachMessage local, pending = true
  → UI hiện bubble ngay và trạng thái đang gửi
  → Repository POST /coach/messages, body {content}
  ← JSON → SendCoachMessageResult
       chứa userMessage + assistantMessage từ server
  → bỏ bubble local, thay bằng model thật, cập nhật quota
  → UI hiển thị câu trả lời
```

**Ví dụ rõ nhất về thứ tự Model:**
1. Provider được gọi với chuỗi `content`.
2. Provider **tự tạo Model tạm** để UI phản hồi ngay.
3. Repository gọi API; không gửi nguyên `CoachMessage`, chỉ gửi `{content}`.
4. Repository parse **Model server** sau response rồi trả về provider.

`pending`/`failed` là cờ local, không phải trường server phải trả về. `CoachChatState` giữ danh sách tin và các cờ gửi/tải thêm/quota.

### Gửi lại và xóa

- Gửi lỗi: bubble chuyển `failed`, tắt trạng thái sending.
- `retry(failedMessage)` bỏ bubble lỗi rồi gọi lại `send(content)`. Đây là **request gửi mới**, không có idempotency key như lưu món; không khẳng định chống gửi trùng phía server.
- Hết quota: đánh dấu quota hết và mở paywall. Đổi plan có bước tải lại thông tin hội thoại phù hợp.
- Xóa lịch sử: dialog xác nhận → `clearHistory()` → `DELETE /coach/messages` → thành công mới xóa danh sách local. Lỗi giữ state; xóa không reset quota. Chưa có luồng xóa từng tin.
- Draft từ Home chỉ điền nội dung, người dùng vẫn cần bấm Gửi.

**File cần đọc:** `lib/screens/main/ai_coach_screen.dart`, `lib/providers/coach_provider.dart`, `lib/data/repositories/coach_repository.dart`, `lib/data/models/coach_message.dart`, `lib/widgets/coach/`.

## 8. Hồ sơ và tài khoản

**Người dùng làm gì?** Xem/sửa thông tin, đổi mật khẩu hoặc đăng xuất. Khác luồng 2 ở chỗ đây là thao tác với tài khoản đã dùng app, không phải thiết lập lần đầu.

### Xem và sửa hồ sơ

```text
UI theo dõi ProfileNotifier
  → kiểm tra auth → ProfileRepository.getProfile()
  → GET /profile
  ← JSON → HealthProfile → Provider → UI

Mở form sửa → tạo ProfileUpdateInput
  → ProfileNotifier.save(input)
  → input.toJson() → PUT /profile
  ← JSON → HealthProfile mới
  → state = AsyncData(updated) → UI cập nhật
```

Tên lấy từ profile/fallback email; email header có nguồn secure storage qua `currentUserEmailProvider`. BMI được tính local, còn targets dinh dưỡng đến từ hồ sơ backend.

Khi auth đổi, profile provider tải lại và xóa state cũ trước để không hiển thị hồ sơ tài khoản trước. Hàm save cập nhật profile state nhưng không mặc định refresh mọi màn khác.

### Đổi mật khẩu và đăng xuất

```text
Form đổi mật khẩu → AuthNotifier.changePassword(...)
  → AuthRepository → backend xác nhận
  → logout()
  → xóa session và state liên quan
  → Router đưa về /auth/welcome
```

Nút Logout cũng vào luồng dọn session này: clear job phân tích, invalidate Coach, reset review prompt và clear pending checkout. Không chỉ đơn thuần chuyển màn hình rồi giữ nguyên token.

**Model:** xem hồ sơ là tải API rồi mới tạo `HealthProfile`; sửa là tạo `ProfileUpdateInput` trước khi gọi provider. Đổi mật khẩu dùng tham số/JSON map, không bắt buộc tạo model riêng.

**File cần đọc:** `lib/screens/main/profile_screen.dart`, `lib/widgets/profile/profile_header.dart`, `lib/widgets/profile/profile_body.dart`, `lib/screens/profile/profile_form_screen.dart`, `lib/screens/profile/change_password_screen.dart`, `lib/providers/profile_provider.dart`, `lib/providers/auth_provider.dart`, `lib/data/repositories/profile_repository.dart`, `lib/data/models/health_profile.dart`.

## 9. Nâng cấp Pro

**Người dùng làm gì?** Xem gói/quyền lợi, tạo checkout, chuyển khoản QR, chờ backend xác nhận và xem kết quả.

### Bảng giá và quyền lợi

```text
UI theo dõi provider subscription
  → Repository.getPlans() / getEntitlements()
  → API → JSON
  → Model PlanPricing/PlanPrice và Entitlements
  → UI hiển thị giá, quyền lợi, quota
```

Giá được tải từ `/billing/plans`, có fallback khi lỗi. Hiện `PaymentMethod.available()` chỉ cho `bankQr`; MoMo/VNPay có trong enum không có nghĩa đã cho chọn/thanh toán.

### Checkout và thanh toán

```text
UI chọn gói/chu kỳ/phương thức
  → CheckoutNotifier → Repository.createCheckout(...)
  → POST /billing/checkout
  ← JSON → CheckoutSession
  → lưu pending checkout theo tài khoản
  → mở /pro/payment
  → kiểm tra đơn với server trước khi hiện hướng dẫn QR
  → PaymentFlow gọi getCheckoutStatus() định kỳ
  ← CheckoutStatus
  → server xác nhận paid → refresh entitlements → màn thành công
```

**Model tham gia ở đâu?** Model bảng giá có từ lần tải đầu. `CheckoutSession` được tạo sau response tạo đơn, sau đó còn dùng `toJson/fromJson` ở **biên lưu trữ local**, không chỉ biên API. `CheckoutStatus` biểu diễn lần kiểm tra trạng thái từ server; không phải đồng hồ UI tự quyết định đã thanh toán.

### Khôi phục, timer và lỗi

- `pending_checkout_store.dart` lưu pending theo account, serialize thao tác ghi/xóa và loại dữ liệu quá cũ.
- `pending_checkout_restore_provider.dart` lấy route extra hoặc storage rồi kiểm tra server khi vào payment route. Không tự mở payment sau mọi cold start.
- `payment_flow_provider.dart` poll mỗi 3 giây, tick countdown mỗi giây, kiểm tra ngay khi resume; có grace 2 phút sau deadline và dừng timer khi dispose.
- “Tôi đã thanh toán” yêu cầu kiểm tra server, không tự kích hoạt Pro.
- Hủy qua `cancelCheckout()`; lỗi/billing không khả dụng cần hiển thị đúng trạng thái, không giả định đơn đã trả tiền.
- Frontend có HTTP implementation; khả năng backend thực tế phải kiểm chứng riêng, không dựa comment cũ.

**File cần đọc:** `lib/screens/pro/`, `lib/providers/subscription_provider.dart`, `lib/providers/checkout_provider.dart`, `lib/providers/payment_flow_provider.dart`, `lib/providers/pending_checkout_restore_provider.dart`, `lib/data/pending_checkout_store.dart`, `lib/data/repositories/subscription_repository.dart`, `lib/data/models/billing.dart`, `lib/data/models/entitlements.dart`.

## 10. Đánh giá Snaf

**Người dùng làm gì?** Mở sheet đánh giá, chọn sao, nhập nhận xét, đính kèm ảnh rồi gửi/cập nhật.

### Mở form và đọc đánh giá hiện có

```text
Profile mở thủ công hoặc review prompt ở Home
  → ReviewSheet / ReviewSheetNotifier
  → đọc review qua cache provider chung
  → Repository: GET /reviews/me nếu cần tải
  ← JSON → AppReview.tryParse(...)
  → điền dữ liệu lên form
```

Lời nhắc tự động dựa điều kiện local theo email, đồng thời kiểm tra server chưa có review. Trong khảo sát, nhánh lưu bữa **AI** gọi `recordMealSaved()`; không nên cho rằng mọi lần manual/quick-add đều tăng bộ đếm này.

### Đính kèm ảnh và gửi

```text
Chọn ảnh
  → ReviewAttachments giữ state local
  → ReviewSheetNotifier.uploadImage(...)
  → POST /reviews/me/images
  ← JSON → ReviewImage.tryParse(...) → giữ image key

Bấm Gửi
  → ReviewSheetNotifier
  → Repository: PUT /reviews/me
       body map: rating, comment, imageKeys, platform
  ← JSON → AppReview.tryParse(...)
  → cập nhật myReviewProvider, markReviewed theo email
  → UI hiển thị kết quả
```

**Model/lưu trữ:** ảnh được upload ngay khi chọn; lúc PUT review mới gắn imageKeys. Parser thật là `tryParse`, không phải mọi model đều dùng `fromJson`. Khi request lưu thành công nhưng response review null, code có thể dựng `AppReview` fallback để cập nhật cache.

**Lưu ý:**
- `ReviewAttachments` là ChangeNotifier local, không phải toàn bộ state đều trong Riverpod.
- Xóa attachment sửa danh sách local; chưa thấy request DELETE ảnh trong nhánh này.
- Body hiện ghi `platform: android`.
- Đây là **review nội bộ gửi backend**, không phải Google Play in-app review. Điều kiện prompt local và nội dung review server là hai loại dữ liệu khác nhau.

**File cần đọc:** `lib/widgets/review/review_sheet.dart`, `lib/widgets/review/review_images.dart`, `lib/widgets/review/review_prompt_host.dart`, `lib/providers/review_sheet_provider.dart`, `lib/providers/review_provider.dart`, `lib/data/repositories/review_repository.dart`, `lib/data/models/app_review.dart`, `lib/utils/review_prompt.dart`.

## Tổng kết: lúc nào tạo Model?

| Trường hợp | Thứ tự đáng chú ý |
| --- | --- |
| Tải profile/Home/nhật ký | Provider → Repository → API → tạo model từ JSON. |
| Lưu form hồ sơ/món | UI tạo model input → Provider/Action → Repository → JSON gửi API. |
| Coach gửi tin | Provider tạo model local trước HTTP; Repository tạo model server sau response. |
| Gợi ý món | Model gợi ý tải về → UI đổi sang model input → action lưu. |
| Phân tích ảnh | Ảnh → model phân tích → model chỉnh sửa → model input lưu → model bữa đã lưu. |
| Checkout restore | JSON trong storage → model session → xác minh API → model status. |
| Onboarding | Provider → repository → cờ bool local; không cần model nghiệp vụ riêng. |

**Cách lần theo code:** tìm sự kiện ở UI → hàm provider/action → hàm repository → chỗ dựng request/parse response → state trả về → widget theo dõi state → bước điều hướng nếu có.

## Phạm vi xác minh

Tài liệu được tổng hợp từ việc đọc mã nguồn. Luồng HTTP có trong frontend không chứng minh backend tương ứng đang hoạt động; không suy luận kết quả deploy, test hoặc thao tác trên thiết bị từ sơ đồ này.
