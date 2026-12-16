---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: 9f3d7249bacac4923999ceda47b8083c_a17e7e5af8b311f191f5525400f8a581
    ReservedCode1: av+Dj/EpcVjZZkqApLyBwbbijRMpC5SEnjmdHyUohbLUwaqz8rpgruI6M7PK9lyhC/xc4vhfWJsSGJo8KPnCc0z1rhSxsRJLLyIJfjh/B5I1YZ8QxMyQUpAU8T/2pnmzcaJ0B2R8dqACdV2jehKh5lGXwLA5R/rZNWHT0noMa6Az1Zkq6QC8Eu7MnsI=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: 9f3d7249bacac4923999ceda47b8083c_a17e7e5af8b311f191f5525400f8a581
    ReservedCode2: av+Dj/EpcVjZZkqApLyBwbbijRMpC5SEnjmdHyUohbLUwaqz8rpgruI6M7PK9lyhC/xc4vhfWJsSGJo8KPnCc0z1rhSxsRJLLyIJfjh/B5I1YZ8QxMyQUpAU8T/2pnmzcaJ0B2R8dqACdV2jehKh5lGXwLA5R/rZNWHT0noMa6Az1Zkq6QC8Eu7MnsI=
---

# Release 签名与 AAB 构建说明（SmartStock）

本文档说明如何为 Android release 包配置签名、构建 AAB，以及签名相关的注意事项。
**仓库中不包含任何真实 keystore 或密码**，签名材料需由构建者本地生成并自行保管。

---

## 1. 当前签名机制

`android/app/build.gradle.kts` 中的 release 签名是**可选**的：

| `android/key.properties` 状态 | release 使用的签名 |
| --- | --- |
| 存在且四个字段均已填写 | `signingConfigs.release`（你自己的上传密钥） |
| 不存在，或有字段留空 | `signingConfigs.debug`（兜底，仅用于本地验证构建） |

- `key.properties` 通过 `rootProject.file("key.properties")` 读取，即 `android/key.properties`。
- 字段缺失时**不会报错**，构建照常进行，只是签名回退为 debug key。
- **警告**：debug 签名的产物不能上传 Google Play，也不能作为正式分发版本。Play Console 会拒绝或将其视为不同应用。
- `.gitignore` 已包含 `key.properties`、`*.jks`、`*.keystore`，请勿提交签名材料。

---

## 2. 生成 keystore（命令模板）

在自己电脑的**安全目录**（不要放进仓库目录）执行 keytool。Windows 上 keytool 通常位于 JDK 的 `bin` 目录，例如
`C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe`，若已加入 PATH 可直接用 `keytool`。

```bash
keytool -genkeypair -v \
  -keystore upload-keystore.jks \
  -storetype JKS \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload \
  -dname "CN=SmartStock, OU=Group22, O=CSS3453, L=Hong Kong, ST=Hong Kong, C=HK"
```

Windows PowerShell 单行写法（续行符为反引号）：

```powershell
keytool -genkeypair -v -keystore upload-keystore.jks -storetype JKS `
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload `
  -dname "CN=SmartStock, OU=Group22, O=CSS3453, L=Hong Kong, ST=Hong Kong, C=HK"
```

参数说明：

| 参数 | 含义 |
| --- | --- |
| `-keystore upload-keystore.jks` | 生成的密钥库文件名 |
| `-storetype JKS` | 密钥库格式（`PKCS12` 亦可，两者都能被 Gradle 读取） |
| `-keyalg RSA -keysize 2048` | 密钥算法与长度 |
| `-validity 10000` | 有效期约 27 年，Google Play 要求密钥有效期覆盖应用生命周期 |
| `-alias upload` | 密钥别名，需与 `key.properties` 的 `keyAlias` 一致 |
| `-dname` | 证书主体信息（示例值，按实际情况替换） |

执行过程中会提示输入 **keystore 密码**（storePassword）与 **key 密码**（keyPassword）。
两者可以相同（JKS 默认行为），但必须牢牢记住。

---

## 3. 填写 `android/key.properties`

复制模板：

```bash
# 在 android/ 目录下
cp key.properties.example key.properties
```

（PowerShell：`Copy-Item android\key.properties.example android\key.properties`）

然后填写四个字段：

```properties
storePassword=你的_keystore_密码
keyPassword=你的_key_密码
keyAlias=upload
storeFile=C:/Users/你的用户名/keys/upload-keystore.jks
```

| 字段 | 填什么 |
| --- | --- |
| `storePassword` | 第 2 步设置的 keystore 密码 |
| `keyPassword` | 第 2 步设置的 key 密码（若与 keystore 密码相同则填同一值） |
| `keyAlias` | 第 2 步 `-alias` 的值，例如 `upload` |
| `storeFile` | keystore 文件路径。可用绝对路径（推荐），或相对 `android/` 目录的路径，例如 `app/upload-keystore.jks` |

注意：

- `key.properties` 与 keystore 文件本身都**不要**提交到 Git / 打包进提交 zip。
- Windows 路径在 properties 文件中建议用正斜杠 `/` 或双反斜杠 `\\`，避免转义问题。

---

## 4. 构建命令

仍按项目既有方式用 `--dart-define` 注入 Supabase 与后端地址（见 `lib/config/app_config.dart` 与 README）：

```bash
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY \
  --dart-define=API_BASE_URL=https://your-api.example
```

本地验证 APK（可选）：

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY \
  --dart-define=API_BASE_URL=https://your-api.example
```

产物位置：

- AAB：`build/app/outputs/bundle/release/app-release.aab`
- APK：`build/app/outputs/flutter-apk/app-release.apk`

**校验是否使用了正式签名**（有 `key.properties` 时应显示你的证书主体，而不是 `CN=Android Debug`）：

```bash
keytool -printcert -jarfile build/app/outputs/flutter-apk/app-release.apk
```

---

## 5. 风险警示：keystore 丢失 = 无法更新应用

> **务必长期备份 keystore 文件与其密码（离线 + 云盘多份）。**

- Google Play 用**签名证书**识别应用身份。keystore 丢失或密码遗忘，就无法再签出被 Play 认可的新版本，也就**无法更新已上架的应用**。
- 若启用了 Play App Signing（推荐，默认开启），上传用的密钥（upload key）丢失可向 Google 申请重置，但仍需能证明账号所有权；而**如果自行管理并禁用了 Play App Signing，密钥丢失通常意味着必须用新包名重新发布，原应用与用户、评论、安装量全部作废**。
- 因此：
  1. 生成 keystore 后立即备份 `.jks` 文件与密码（密码管理器 / 加密存储）；
  2. 备份不要只放一处，也不要放进 Git 仓库或提交材料；
  3. 推荐启用 Google Play App Signing，让 Google 持有一部分密钥托管能力；
  4. 团队成员交接时必须一并交接签名材料，否则后续版本无法发布。
- 本项目仓库中**不存在**任何真实 keystore 或密码；请勿将本地生成的真实签名材料纳入版本库或作业提交包。

---

## 6. 相关文件

| 文件 | 作用 |
| --- | --- |
| `android/app/build.gradle.kts` | 读取 `key.properties`，配置 release 签名与 debug 兜底 |
| `android/key.properties.example` | 四字段占位模板（可提交） |
| `android/key.properties` | 真实签名配置（**禁止提交**，已被 `.gitignore` 忽略） |
| `.gitignore` | 已忽略 `key.properties`、`*.jks`、`*.keystore` |
*（内容由AI生成，仅供参考）*
