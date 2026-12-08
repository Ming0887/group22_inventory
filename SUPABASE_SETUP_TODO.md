# Smart Inventory & Expiration Tracker — Supabase 待办清单

## 已完成

- [x] 创建免费 Supabase 项目：`smart-inventory-expiration-tracker`
- [x] 在 SQL Editor 执行 `supabase/schema.sql`
- [x] 创建 `profiles` 与 `products` 表
- [x] 创建 `product-images` Storage bucket
- [x] 建立 Row Level Security（每位用户只能存取自己的资料、产品与图片）
- [x] Flutter 项目已加入 `supabase_flutter`、认证、产品 CRUD、图片上传与 SQLite 离线缓存代码
- [x] 在 **Authentication > Sign In / Providers > Email** 开启 Email 登录；课堂演示可关闭 **Confirm email**

## 现在要做

### 1. 取得 Publishable Key

1. 在 Supabase Dashboard 顶部点击 **Connect**。
2. 选择 **Framework**。
3. 找到：

   ```text
   NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
   ```

4. 复制等号右边完整的 `sb_publishable_...` 内容。
5. **不要复制** `service_role`、secret key 或数据库密码。

### 2. 启动 Flutter App

在 Android Studio Terminal、项目根目录执行：

```powershell
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://phfksyfhiucxdmzhugdm.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=贴上完整的sb_publishable_key
```

> 每次以 Supabase 模式启动都要带上这两个 `--dart-define` 参数。不要把 key 写死在 Git 或 `lib/` 源码。

## 功能测试清单

### a) Secure Authentication

- [ ] App 点击 **Create account** 注册测试帐号。
- [ ] 注册后可登录并进入 Dashboard。
- [ ] 重启 App，确认仍保持登录 session。
- [ ] Profile 点击 Logout，确认回到 Login 页面。
- [ ] Supabase **Authentication > Users** 刷新后确认新用户出现。

### b) MVVM / Reactive Dashboard

- [ ] 登录后 Dashboard 正常显示库存统计。
- [ ] 新增产品后 Dashboard、Inventory 与 Alerts 会立即更新。
- [ ] 重启 App，确认从 Supabase 拉取该用户的产品。

### c) GPS / Nearest Facility

- [ ] 点击 **Nearby**。
- [ ] 允许 Location 权限。
- [ ] 显示当前位置、地图和附近店铺。

### d) Camera / Gallery Data Submission

- [ ] 点击 **Add**。
- [ ] 使用 Camera 或 Gallery 选择图片。
- [ ] 填写名称、类别、数量、最低库存与有效期。
- [ ] 故意留空/输入负数，展示表单验证。
- [ ] 保存产品。
- [ ] 在 Supabase **Table Editor > products** 确认记录出现。
- [ ] 在 Supabase **Storage > product-images** 确认图片出现。

### e) Offline Cache

- [ ] 新增至少一个产品。
- [ ] 关闭 App 后重新开启，确认产品仍显示。
- [ ] 开启飞行模式，确认已有库存资料仍可读取。

### f) Notifications

- [ ] 首次开启 App 时允许通知权限。
- [ ] 新增低库存或七天内到期产品。
- [ ] 确认收到 SmartStock 本地通知。
- [ ] 打开 **Smart alerts** 查看对应警报。

## 课堂演示建议

1. 先展示 Supabase **Users**、`products` 表与 `product-images` bucket 为空。
2. 在 Flutter 注册帐号、登录、新增带图片的快过期/低库存产品。
3. 展示 Dashboard 数字与 Alert 更新。
4. 回 Supabase 刷新 Users、Table Editor、Storage，展示真实云端数据。
5. 开飞行模式，展示 SQLite 已缓存的产品。
6. 开 Nearby 展示 GPS、地图和最近门店。

## 遇到错误时

- 认证失败：确认两个 `--dart-define` 参数完整、没有多余引号或换行。
- 注册后要求验证 Email：回 Supabase 关闭 **Confirm email**，或完成邮件验证后再登录。
- 产品无法上传：确认已执行 `supabase/schema.sql`，并且用户已登录。
- 图片无法出现：确认 Storage bucket 名为 `product-images`，并检查设备网络。
- 请保存 Android Studio Terminal 的完整错误信息，再交给 Codex 检查。
