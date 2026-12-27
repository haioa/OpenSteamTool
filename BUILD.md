# OpenSteamTool 构建指南（Windows）

本文说明在 Windows 上构建 OpenSteamTool 所需的工具、通用步骤，以及常见坑与排查方法。项目为 C++20 + CMake 工程，不需要 .NET。

文中 `<项目根目录>` 指 OpenSteamTool 仓库根目录（即包含 `build.bat`、`src` 的目录），`<VS安装目录>`、`Windows Kits 目录` 等请以本机实际路径为准，文末给出了自动定位方法。

## 一、需要准备的工具

| 工具 | 要求 | 说明 |
| --- | --- | --- |
| Visual Studio 2022 或更新版本 | 勾选「**使用 C++ 的桌面开发**」工作负载 | 提供 MSVC x64 工具链（`cl.exe` / `link.exe`）、Windows SDK，以及自带的 CMake 与 Ninja |
| CMake | 3.20+ | VS 通常自带，无需单独下载；若自行安装独立版，请把其 `bin` 目录加入 PATH |
| Ninja | 可选但推荐 | VS 通常自带。`build.bat` 检测到 `ninja` 时使用 `Ninja Multi-Config` 生成器，否则退回到 `Visual Studio 17 2022` 生成器 |
| Git for Windows | 必须 | CMake FetchContent 通过 git 拉取第三方源码 |
| 网络 | 首次构建必须 | 需要访问 `github.com` 与 `www.lua.org`；下载内容缓存在 `<项目根目录>\.deps\`，之后可离线重新构建 |
| Steam 客户端 | 仅运行时需要 | 构建产物需复制到 Steam 安装目录才能生效 |

首次构建会自动下载并缓存 5 个依赖到 `<项目根目录>\.deps\<name>-src\`：Lua 5.5.0、Microsoft/Detours、gabime/spdlog、protocolbuffers/protobuf、marzer/tomlplusplus（具体地址与版本见 `src/cmake/` 下的同名 `.cmake` 文件）。

## 二、标准构建步骤

1. 从开始菜单打开与已装 VS 版本对应的 **Developer PowerShell for VS <版本>**（或 **x64 Native Tools Command Prompt for VS <版本>**）。**不要直接用普通 PowerShell / CMD**，否则找不到 `cmake`、`ninja`、`cl`。
2. 切换到仓库根目录：

   ```powershell
   Set-Location <项目根目录>
   ```

3. 若本机 VS 自带的 CMake 版本较新（如 4.x 且未默认启用 C++ 异常，判断方法见坑 3），先配置一次：

   ```powershell
   cmake -S src -B build -G "Ninja Multi-Config" -DCMAKE_CXX_FLAGS="/EHsc"
   ```

   若未出现坑 3 的编译错误，可跳过此步，直接运行 `build.bat`（它会自动配置）。

4. 运行仓库自带的构建脚本：

   ```powershell
   .\build.bat
   ```

   `build.bat` 默认构建 `Release` 与 `Debug` 两个配置，并额外构建 `extract_tickets` 工具。可通过环境变量调整（详见 `build.bat` 头部注释）：

   ```powershell
   $env:CONFIGS = "Release"   # 只构建 Release，默认 "Release Debug"
   $env:ARCH = "x64"          # 默认 x64
   $env:GENERATOR = "Ninja Multi-Config"  # 可留空自动检测
   .\build.bat
   ```

5. 构建产物（看到 `[OK] Build completed successfully.` 即成功）：

   - `build\Release\OpenSteamTool.dll`、`dwmapi.dll`、`xinput1_4.dll`
   - `build\Debug\` 下同名三个 DLL（带调试日志）
   - `build\tools\Release\extract_tickets.exe`（及 Debug 版）

6. 部署（可选）：把 `build\Release\` 下三个 DLL 复制到 `<Steam安装目录>`（与 `steam.exe` 同级）。`dwmapi.dll` 与 `xinput1_4.dll` 是两个注入入口，可同时放置，`OpenSteamTool.dll` 只会被加载一次。还可将 `opensteamtool.example.toml` 复制为 `opensteamtool.toml` 放在 Steam 根目录，并建立 Lua 脚本目录（具体配置见 `README.md`）。

## 三、常见坑与解决方法

### 坑 1：系统 `Path` 中含未闭合/多余的英文双引号，导致子进程找不到工具

现象（例如构建同机其他 .NET 项目时）：

```text
error MSB3073: 命令“dotnet publish ...”已退出，代码为 9009。
'dotnet' 不是内部或外部命令，也不是可运行的程序
```

原因：系统变量 `Path` 里某条路径末尾多了英文双引号 `"`。Windows 环境变量编辑器按引号配对解析，会把后面的 `;...` 全部并入同一条显示，导致 `cmd.exe` 从该引号起解析错乱，排在后面的工具目录失效。Win11 的「编辑」列表看起来像一行被拼起来，但引号通常在被吞并内容的前一条末尾，未必直接可见。

排查与解决：

- 检查系统 `Path` 里是否存在 `"`：

  ```powershell
  (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name Path).Path -split ';' |
      Where-Object { $_.Contains('"') }
  ```

- 永久修复：`Win+R` → `sysdm.cpl` → 高级 → 环境变量 → 系统变量 `Path` → 点「**编辑**」（不要点「编辑文本」）→ 删除多余引号，确定后重开终端与 VS。
- 或用管理员 PowerShell 清除所有多余引号（会修改系统环境变量，请先确认上面列出的条目确实都是误加的）：

  ```powershell
  $p = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name Path).Path
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name Path -Value ($p -replace '"', '')
  ```

- 临时绕过（仅当前会话）：`$env:PATH = ($env:PATH -replace '"', '')`

### 坑 2：普通 PowerShell / CMD 中找不到 `cmake` / `cl` / `ninja`

现象：`cmake : 无法将“cmake”项识别为 cmdlet...`，或 CMake 报 `No CMAKE_C_COMPILER could be found`、`The C compiler ... is not able to compile a simple test program`。

原因：这些工具只在 VS 开发者终端的环境中注册，默认不在系统 PATH 中。

解决：改用 VS 的 **Developer PowerShell** / **x64 Native Tools Command Prompt**；或在 PowerShell 中初始化（`<VS安装目录>` 见文末定位方法）：

```powershell
$vs = '<VS安装目录>'
Import-Module "$vs\Common7\Tools\Microsoft.VisualStudio.DevShell.dll"
Enter-VsDevShell -VsInstallPath $vs -DevCmdArguments '-arch=x64' -SkipAutomaticLocation
```

### 坑 3：CMake 默认未启用 C++ 异常，toml++ 编译报错

现象（构建主 DLL 时）：

```text
src\Utils\Config\Config.cpp: error C2039: "what": 不是 "toml::v3::noex::parse_error" 的成员
src\Utils\SteamMetadata\IPCLoader.cpp: error C2593: “operator =”不明确
  （尝试匹配参数列表“(toml::v3::table, toml::v3::noex::parse_result)”）
```

原因：toml++ 根据编译器是否开启异常自动选择 `ex` 或 `noex` 命名空间。若 CMake 生成的编译命令中没有 `/EHsc`，toml++ 进入无异常模式：`parse_error` 没有 `what()`，`toml::parse()` 返回 `parse_result` 而非 `table`，与项目源码中的 `try/catch` 用法冲突。某些 VS / CMake 组合（如 VS 2026 自带的 CMake 4.3）会遇到该问题，其他版本则正常。

判断方法：打开 `build\CMakeFiles\impl-Release.ninja`（或对应生成文件），查看 CXX 的 `FLAGS` 是否含 `/EHsc`。

解决：首次配置时显式加上 `/EHsc`，再运行 `build.bat`（CMAKE_CXX_FLAGS 会写入缓存，之后无需重复）：

```powershell
cmake -S src -B build -G "Ninja Multi-Config" -DCMAKE_CXX_FLAGS="/EHsc"
.\build.bat
```

也可在全新配置前设置 `$env:CXXFLAGS = "/EHsc"` 再运行 `build.bat`。

### 坑 4：首次拉取依赖失败 / 网络超时

现象：CMake Configure 阶段卡住，或报 `FetchContent` 下载失败、`lua-5.5.0.tar.gz` 获取失败、代理隧道 504 等。

解决：

- 确保网络可访问 `github.com` 与 `www.lua.org`；需要代理时配置系统代理或 `HTTP_PROXY`/`HTTPS_PROXY`。Lua 主站 5xx 时 CMake 会自动尝试备用镜像。
- 成功下载一次后源码缓存于 `<项目根目录>\.deps\<name>-src\`，`src/cmake/FetchCache.cmake` 会自动复用，后续构建不再联网；删除 `build\` 目录不会丢失 `.deps\`。

### 坑 5：受限环境中 `reg.exe` 被禁用导致找不到 Windows SDK

现象：VS DevShell 无法自动探测 Windows SDK，依次出现：

```text
RC Pass 1: command "rc ..." failed ... no such file or directory
LINK : fatal error LNK1104: 无法打开文件“kernel32.lib”
LINK : fatal error LNK1104: 无法打开文件“MSVCRTD.lib”
```

原因：VS DevShell 依赖 `reg.exe` 查询 SDK 安装路径；在安全沙箱或策略禁用 `reg.exe` 时，SDK 的 `bin`、`Include`、`Lib` 不会进入环境变量。**普通用户本机的 VS 开发者终端通常不会遇到此问题。**

解决：允许 `reg.exe`；或在当前会话手动追加本机 Windows SDK 路径（注意用 `+=` 追加，不要覆盖 MSVC 自带的 `INCLUDE` / `LIB`，`<SDK版本>` 见文末定位方法）：

```powershell
$sdk = '<Windows Kits 目录>\10'
$v = '<SDK版本>'   # 例如 10.0.26100.0，以本机实际目录为准
$env:PATH    += ";$sdk\bin\$v\x64"
$env:INCLUDE += ";$sdk\Include\$v\um;$sdk\Include\$v\ucrt;$sdk\Include\$v\shared;$sdk\Include\$v\winrt;$sdk\Include\$v\cppwinrt"
$env:LIB     += ";$sdk\Lib\$v\um\x64;$sdk\Lib\$v\ucrt\x64"
```

## 四、定位本机路径

```powershell
# 查找已安装的 Visual Studio（含版本与安装目录）
& "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -all -products * `
    -property displayName -property installationPath

# 查找 VS 自带的 cmake.exe / ninja.exe（将 <VS安装目录> 替换为上一步结果）
Get-ChildItem '<VS安装目录>' -Recurse -Include cmake.exe,ninja.exe -ErrorAction SilentlyContinue |
    Select-Object -ExpandProperty FullName

# 查找 Windows SDK 版本目录（取版本号最大的即可）
Get-ChildItem '<Windows Kits 目录>\10\bin' -Directory | Select-Object -ExpandProperty Name
```

`<Windows Kits 目录>` 通常为 `C:\Program Files (x86)\Windows Kits`；若安装 VS 时改过位置，以实际路径为准。

## 五、常用命令速查

```powershell
# 在仓库根目录执行；首次若需要 /EHsc
cmake -S src -B build -G "Ninja Multi-Config" -DCMAKE_CXX_FLAGS="/EHsc"

# 只构建单个配置
cmake --build build --config Release
cmake --build build --config Release --target extract_tickets

# 完整构建（两个配置 + extract_tickets）
.\build.bat
```

## 六、一键构建并打包

仓库根目录的 `build-package.bat` 只负责打包（不执行构建），直接取 `build\Release\` 与 `build\Debug\` 里已有的三个 DLL，按传入 tag 生成两个压缩包（默认输出到 `dist\`，可用 `OUT_DIR` 覆盖）：

```powershell
.\build-package.bat 1.6.0
```

生成：

- `dist\OpenSteamTool-1.6.0-Release.zip` — 含 `dwmapi.dll`、`OpenSteamTool.dll`、`xinput1_4.dll`
- `dist\OpenSteamTool-1.6.0-Debug.zip` — 含同名三个 DLL 的 Debug 版

不传参数直接运行会提示输入 tag；若 `build\Release\` 或 `build\Debug\` 缺少任一 DLL 会直接报错。打包使用 Windows 自带的 `%SystemRoot%\System32\tar.exe`（`-a` 按 `.zip` 扩展名生成 zip），避免被 Git 的 GNU tar 抢先。

> **批处理编码提示**：`cmd.exe` 默认按系统 ANSI 代码页（中文 Windows 通常为 GBK）读取 `.bat`。若自行修改 `.bat` 并写入中文注释/提示，UTF-8 无 BOM 文件会导致命令解析错乱；保持 `.bat` 内容为纯 ASCII，或另存为带 BOM 的 UTF-8 并在首行加 `chcp 65001 >nul`。
