# ふたり旅 · Japan 2026
2026/12/28–31 雙人旅行規劃。全新 GitHub Pages 專案，與其他 repository 無關。

## 立即預覽
在本機以瀏覽器開啟 index.html（或 `python -m http.server 8000` 後開啟 http://localhost:8000）。未設定雲端時是本機預覽，透過右上角頭像切換「我／旅伴」；此模式僅使用 localStorage，跨裝置不會同步。沒有預填假飯店或景點。預覽資料不會自動遷移。

## GitHub Pages（前端）
1. 在 https://github.com/new 建立全新公開 repository，名稱 `japan-trip-2026`，不要選既有專案。GitHub Pages 免費公開 repo 的網站程式可公開檢視；旅行內容不放在 repository。
2. 上傳 index.html、style.css、app.js、config.js、README.md、supabase 資料夾到根目錄。
3. Settings → Pages → Build and deployment → Source: Deploy from a branch → main / (root) → Save。
4. Pages 顯示成功的網站網址後即可開啟。尚未配置後端時僅為預覽。

## 私密雙人同步（Supabase）
1. 在 https://supabase.com/dashboard 建立一個新的專案。
2. Authentication → Users：新增兩個 email / 密碼帳號，確認 email；Authentication 設定停用開放註冊。不要共用帳號。
3. SQL Editor → New query：完整執行 `supabase/schema.sql`。另開 query，執行檔案最後兩行 INSERT（移除 -- 並換成兩個實際 email 與暱稱）。檢查 members 中剛好有兩筆。
4. Project Connect/API Settings 取得 Project URL 和 publishable key（或舊版 anon key），填入 `config.js`；絕對不要放 service_role、secret key 或 Google Maps API Key。提交到新 repo。
5. 兩人開啟相同 Pages 網址，以各自 email 密碼登入。只有 members 中的兩個帳號可讀寫資料，個人評價只能由本人修改；兩人可以共同編輯提案，提案人才能刪除。每次操作後重新讀取，頁面開啟且未操作對話框時每 15 秒同步。多人同時修改同一提案可能以最後一次儲存為準。

## 自動查詢（選配 Google Maps）
不配置此步仍可使用雙人同步、手動輸入及貼上文字整理。
1. Google Cloud 建立專案並開啟 Places API (New) 與 Routes API；需要啟用帳單，可能產生 API 費用，建議限制 API 金鑰僅能使用這兩個服務，並設定配額／預算提醒。
2. 安裝 Supabase CLI 或使用 Supabase Dashboard 的 Edge Functions 功能部署 `supabase/functions/lookup/index.ts`，函式名稱 `lookup`。使用 CLI：在專案目錄執行 `supabase login`、`supabase link --project-ref YOUR_PROJECT_REF`、`supabase functions deploy lookup`、`supabase secrets set GOOGLE_MAPS_API_KEY=YOUR_KEY`。如果專案使用新版 JWT signing keys 而 gateway 驗證拒絕合法使用者，可依 Supabase 文件用 `supabase functions deploy lookup --no-verify-jwt`；本函式仍會在服務端驗證 JWT 並檢查會員。金鑰只存在 Edge Function secrets。
3. 網站新增飯店→輸入名稱／城市或可辨識的網址→自動查詢→選擇飯店→選擇 JR 候選站。系統對候選站查詢實際步行路線時間，並要求人工核對是否為 JR。Google 搜尋可能漏站或出現非 JR 車站；不可保證涵蓋所有最近站。短網址、數字 ID、部分訂房網站不能直接辨識名稱，需要補上名稱或貼上訂房頁文字。價格為手動輸入，非即時訂房報價。
4. Google Maps 資料使用須遵守 Google Maps Platform 條款與歸因要求；僅在查詢結果核對後由使用者確認輸入，正式長期使用前應確認資料保存權限。地圖與步行路線均連回 Google Maps。

## 驗收
- A 登入新增飯店，B 以不同瀏覽器登入，確認看到同一飯店。
- A 評 4 星、B 評 5 星，平均應為 4.5，雙方各自留下評語；B 不可覆寫 A 評分。
- B 新增景點並指定 12/29 10:00；A 同步後應看到行程。
- 未授權使用者即使知道 Pages URL，也不可讀取旅行資料。
- 查詢功能尚未配置或查詢失敗時，保留手動填寫；不顯示假資料。

## 參考文件
- https://supabase.com/docs/guides/functions/auth
- https://developers.google.com/maps/documentation/places/web-service/text-search
- https://developers.google.com/maps/documentation/routes/reference/rest/v2/TopLevel/computeRoutes
