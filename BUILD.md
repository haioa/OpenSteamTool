# OpenSteamTool 构建指南（Windows）

本文记录在本机（Windows 11 + Visual Studio 18 Community 2026）实际构建 OpenSteamTool 的完整步骤、需要安装的软件，以及遇到的坑和解决方法。项目是 C++20 + CMake 工程，不需要 .NET。

## 一、需要下载/准备的工具

| 工具 | 要求 | 说明 |
| --- | --- | --- |
| Visual Studio 2022 / 2026 | 勾选「**使用 C++ 的桌面开发**」工作负载 | 提供 MSVC x64 工具链（`cl.exe` / `link.exe`）、Windows 11 SDK、CMake、Ninja。本机为 VS 18 Community 2026（MSVC 19.52、Windows SDK 10.0.26100.0） |
| CMake | 3.20+ | VS 自带 `...\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe`（本机 4.3.1-msvc1），无需另装；若单独安装需把 `bin` 加入 PATH |
| Ninja | 可选但推荐 | VS 自带 `...\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe`（本机 1.13.2）。有 Ninja 时 `build.bat` 使用 `Ninja Multi-Config`，否则退回到 `Visual Studio 17 2022` 生成器 |
| Git for Windows | 必须 | CMake FetchContent 通过 git clone 拉取第三方源码 |
| 网络 | 首次构建必须 | 需要访问 `github.com` 与 `www.lua.org`；下载内容缓存在项目根目录 `.deps\`，之后可离线重新构建 |
| Steam 客户端 | 仅运行时需要 | 构建产物需复制到 Steam 根目录才能生效 |

首次构建会自动下载 5 个依赖并缓存到 `.deps\<name>-src\`：

- Lua 5.5.0（`www.lua.org/ftp/lua-5.5.0.tar.gz`，备用 `www.tecgraf.puc-rio.br`）
- Microsoft/Detours（`main` 分支）
- gabime/spdlog（`v1.17.0`）
- protocolbuffers/protobuf（`v3.15.3`）
- marzer/tomlplusplus（`v3.4.0`）

## 二、标准构建步骤

1. 从开始菜单打开 **Developer PowerShell for VS 2026**（或 `x64 Native Tools Command Prompt for VS 2026`）。**不要直接用普通 PowerShell / CMD**，否则找不到 `cmake`、`ninja`、`cl`。
2. 进入项目目录：

   ```powershell
   Set-Location C:\Users\haiqiu\Projects\OpenSteamTool
   ```

3. 初次构建（VS 2026 + 自带 CMake 4.3 必做，原因见坑 3）：

   ```powershell
   cmake -S src -B build -G "Ninja Multi-Config" -DCMAKE_CXX_FLAGS="/EHsc"
   ```

4. 运行仓库自带的构建脚本：

   ```powershell
   .\build.bat
   ```

   `build.bat` 默认构建 `Release` 和 `Debug` 两个配置，并额外构建 `extract_tickets` 工具。可通过环境变量调整：

   ```powershell
   $env:CONFIGS = "Release"   # 只构建 Release，默认 "Release Debug"
   $env:ARCH = "x64"          # 默认 x64
   $env:GENERATOR = "Ninja Multi-Config"  # 可留空自动检测
   .\build.bat
   ```

5. 构建产物（`[OK] Build completed successfully.`）：

   - `build\Release\OpenSteamTool.dll`、`dwmapi.dll`、`xinput1_4.dll`
   - `build\Debug\` 下同名三个 DLL（带日志与完整调试信息）
   - `build\tools\Release\extract_tickets.exe`（及 Debug 版）

6. 部署：将 `build\Release\` 下的三个 DLL 复制到 Steam 根目录（与 `steam.exe` 同级）。`dwmapi.dll` 与 `xinput1_4.dll` 是两个注入入口，可同时放置，`OpenSteamTool.dll` 只会被加载一次。可选地将 `opensteamtool.example.toml` 复制为 `opensteamtool.toml` 放在 Steam 根目录，并创建 Lua 目录存放脚本。

## 三、遇到的坑与解决方法

### 坑 1：系统 `Path` 里多了英文双引号，导致子进程找不到 `dotnet`（MSB3073 / 9009）

现象（构建 Fluent-Steam-Lua 时先遇到，会波及所有经 `cmd.exe` 调用子命令的构建）：

```text
error MSB3073: 命令“dotnet publish ... Updater.csproj ...”已退出，代码为 9009。
'dotnet' 不是内部或外部命令，也不是可运行的程序
```

原因：系统变量 `Path` 中 `C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit"` 末尾多了一个英文双引号。Win11 环境变量编辑器按引号配对解析，于是把后面的 `;C:\Program Files\dotnet\;C:\Program Files\Sunshine;...` 合并成同一条显示，导致 `cmd.exe` 从该引号起解析错乱，排在后面的 `dotnet` 目录失效。

解决：

- 永久修复：`Win+R` → `sysdm.cpl` → 高级 → 环境变量 → 系统变量 `Path` → 点「**编辑**」（不要点「编辑文本」）→ 删除 `Windows Performance Toolkit"` 末尾的 `"`，确定后重开 PowerShell 与 VS。
- 或用管理员 PowerShell 一次性清除所有多余引号：

  ```powershell
  $p = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name Path).Path
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name Path -Value ($p -replace '"', '')
  ```

- 临时绕过（当前会话）：`$env:PATH = ($env:PATH -replace '"', '')`

### 坑 2：普通 PowerShell 中找不到 `cmake` / `cl` / `ninja`

现象：`cmake : 无法将“cmake”项识别为 cmdlet...`，或 CMake 报 `No CMAKE_C_COMPILER could be found`、`The C compiler ... is not able to compile a simple test program`。

原因：这些工具只在 VS 开发者终端的环境中注册，不在系统 PATH 里。

解决：改用 **Developer PowerShell for VS 2026** / **x64 Native Tools Command Prompt for VS 2026**；或在 PowerShell 中初始化：

```powershell
$vs = 'C:\Program Files\Microsoft Visual Studio\18\Community'
Import-Module "$vs\Common7\Tools\Microsoft.VisualStudio.DevShell.dll"
Enter-VsDevShell -VsInstallPath $vs -DevCmdArguments '-arch=x64' -SkipAutomaticLocation
```

### 坑 3：VS 2026 自带的 CMake 4.3.1 默认不加 `/EHsc`，toml++ 编译报错

现象（约 288/311 时失败）：

```text
src\Utils\Config\Config.cpp(252): error C2039: "what": 不是 "toml::v3::noex::parse_error" 的成员
src\Utils\SteamMetadata\IPCLoader.cpp(202): error C2593: “operator =”不明确
  （尝试匹配参数列表“(toml::v3::table, toml::v3::noex::parse_result)”）
```

原因：toml++ 根据 `_CPPUNWIND` 自动决定启用异常（`ex` 命名空间）还是无异常（`noex` 命名空间）。VS 2026 自带 CMake 4.3.1 生成的编译命令中没有 `/EHsc`，于是 toml++ 进入 `noex` 模式：`parse_error` 不继承 `std::runtime_error`（没有 `what()`），`toml::parse()` 返回 `parse_result` 而非 `table`，与项目源码中的 `try/catch` 写法冲突。

解决：在首次配置时显式加入 `/EHsc`（本机已这样配置并缓存，后续直接 `.\build.bat` 即可）：

```powershell
cmake -S src -B build -G "Ninja Multi-Config" -DCMAKE_CXX_FLAGS="/EHsc"
.\build.bat
```

也可在全新配置前设置 `$env:CXXFLAGS = "/EHsc"` 再运行 `build.bat`。

### 坑 4：首次拉取依赖失败 / 网络超时

现象：CMake Configure 阶段卡住或报 `FetchContent` 下载失败、`lua-5.5.0.tar.gz` 获取失败、代理隧道 504 等。

解决：

- 确保网络可访问 `github.com` 与 `www.lua.org`（需要代理时配置系统代理或 `HTTP_PROXY`/`HTTPS_PROXY`）；Lua 主站返回 5xx 时 CMake 会自动尝试备用镜像。
- 成功一次后源码会缓存到 `.deps\<name>-src\`，`src/cmake/FetchCache.cmake` 会自动复用缓存，后续构建不再联网；删除 `build\` 目录不会丢失 `.deps\`。

### 坑 5：自动化/受限环境中 `reg.exe` 被禁用导致找不到 Windows SDK

现象：VS DevShell 无法自动探测 Windows SDK，依次出现：

```text
RC Pass 1: command "rc ..." failed ... no such file or directory
LINK : fatal error LNK1104: 无法打开文件“kernel32.lib”
LINK : fatal error LNK1104: 无法打开文件“MSVCRTD.lib”
```

原因：VS DevShell 依赖 `reg.exe` 查询 SDK 安装路径；在安全沙箱禁用 `reg.exe` 时，SDK 的 `bin`、`Include`、`Lib` 不会进入环境变量。**普通用户本机的 VS 开发者终端不会遇到此问题。**

解决：允许 `reg.exe`，或在当前会话手动追加 SDK 路径（注意是 `+=` 追加，不要覆盖 MSVC 自带的 `INCLUDE`/`LIB`）：

```powershell
$sdk = 'C:\Program Files (x86)\Windows Kits\10'
$env:PATH    += ";$sdk\bin\10.0.26100.0\x64"
$env:INCLUDE += ";$sdk\Include\10.0.26100.0\um;$sdk\Include\10.0.26100.0\ucrt;$sdk\Include\10.0.26100.0\shared;$sdk\Include\10.0.26100.0\winrt;$sdk\Include\10.0.26100.0\cppwinrt"
$env:LIB     += ";$sdk\Lib\10.0.26100.0\um\x64;$sdk\Lib\10.0.26100.0\ucrt\x64"
```

## 四、常用命令速查

```powershell
# 重新配置（依赖已缓存，约 1 秒）
cmake -S src -B build -G "Ninja Multi-Config" -DCMAKE_CXX_FLAGS="/EHsc"

# 只构建单个配置
cmake --build build --config Release
cmake --build build --config Release --target extract_tickets

# 完整构建（含两个配置与 extract_tickets）
.\build.bat
```
