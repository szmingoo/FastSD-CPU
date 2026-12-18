# FastSD-CPU

在 **纯 CPU** 上跑 **FLUX.3 Image Klein（OpenVINO INT4，4 步）** 文本生图与图像编辑的本地部署工程。

- 引擎：[FastSD CPU](https://github.com/rupeshs/fastsdcpu)（源码已内置在 [tools/source/fastsdcpu-main](tools/source/fastsdcpu-main)，MIT 许可）
- 模型：[`rupeshs/flux3-image-klein-int4-ov`](https://huggingface.co/rupeshs/flux3-image-klein-int4-ov)，DiT 与文本编码器 INT4、VAE FP16，合计约 5.6 GB
- 接口：WebUI（Gradio）、桌面 GUI（PyQt5）、HTTP API（FastAPI）

> ⚠️ **模型权重不随本仓库分发。** 仓库里只保存脚本和源码，`models/` 已被 [.gitignore](.gitignore) 排除。请按 [下载模型](#3-下载模型) 自行拉取约 5.6 GB 的模型文件后再运行。

## 目录结构

```
FastSD-CPU/
├─ start-webui.bat                 # 启动 WebUI（双击即可）
├─ start.bat                       # 启动桌面 GUI（双击即可）
├─ models/                         # 模型权重目录（不入库，需自行下载）
│  └─ flux3-image-klein-int4-ov/
├─ tools/
│  ├─ download-model.ps1           # 分块下载 + SHA256 校验模型
│  ├─ start-api.ps1                # 启动 HTTP API（默认 127.0.0.1:8178）
│  ├─ verify-api.ps1               # API 自检：生成一张图，再编辑这张图
│  ├─ env/                         # Python 虚拟环境（不入库）
│  └─ source/fastsdcpu-main/       # FastSD CPU 源码
│     ├─ configs/openvino-lcm-models.txt   # OpenVINO 模型列表（含本地模型路径）
│     └─ results/                          # WebUI/GUI 生成的图片
└─ .gitignore
```

## 环境要求

| 项目 | 要求 |
| --- | --- |
| 系统 | Windows 10/11 64 位（本工程的启动脚本为 `.bat` / PowerShell） |
| Python | 3.10 及以上，本项目环境实测 3.11.18 |
| 内存 | 512×512、4 步约需 8–9 GB 可用内存，建议 16 GB 及以上 |
| 磁盘 | 模型约 5.6 GB + 运行环境约 2 GB + 下载临时文件（可选）约 5 GB |

## 1. 获取代码

```powershell
git clone https://github.com/szmingoo/FastSD-CPU.git
cd FastSD-CPU
```

## 2. 安装运行环境

项目约定虚拟环境固定放在 `tools\env`（启动脚本按这个路径找 Python），所以不要改名。

```powershell
# 创建虚拟环境（3.11 可换成你自己的版本）
py -3.11 -m venv tools\env

# 安装 CPU 版 PyTorch（requirements.txt 未包含，需单独安装）
tools\env\Scripts\python.exe -m pip install --upgrade pip
tools\env\Scripts\python.exe -m pip install torch --index-url https://download.pytorch.org/whl/cpu

# 安装其余依赖（openvino / diffusers / gradio / PyQt5 等）
tools\env\Scripts\python.exe -m pip install -r tools\source\fastsdcpu-main\requirements.txt
```

安装完成后验证：

```powershell
tools\env\Scripts\python.exe -c "import openvino, gradio, torch; print(openvino.__version__, gradio.__version__, torch.__version__)"
```

> 启动脚本已经把 `tools\env\Lib\site-packages\openvino\libs` 加入 `PATH`。如果你是手动调用 Python 而不是用脚本启动，需要自己设置该目录，否则会报 OpenVINO DLL 加载失败。

## 3. 下载模型

模型仓库：<https://huggingface.co/rupeshs/flux3-image-klein-int4-ov>
目标目录：`models\flux3-image-klein-int4-ov`（目录名可自定义，但要在模型设置里填对路径）

### 方式 A：官方 CLI（推荐，支持断点续传）

```powershell
tools\env\Scripts\python.exe -m pip install -U "huggingface_hub[cli]"
tools\env\Scripts\python.exe -m hf download rupeshs/flux3-image-klein-int4-ov --local-dir models\flux3-image-klein-int4-ov
```

### 方式 B：仓库自带的下载脚本

脚本固定了 revision、按 16 MB 分块并发下载、校验响应区间并用 SHA256 校验最终文件，中断后可重跑续传；临时分片放在 `tools\download-parts`（可随时删除）。

```powershell
powershell -ExecutionPolicy Bypass -File tools\download-model.ps1
```

### 下载完成后应包含

```
models/flux3-image-klein-int4-ov/
├─ flux3_ov.json                          # 采样参数（4 步、shift 3）
├─ transformer/openvino_model.bin|.xml    # DiT，约 3.37 GB
├─ text_encoder/openvino_model.bin|.xml   # Qwen3-VL 文本编码器，约 2.07 GB
├─ tokenizer/
├─ vae_decoder/openvino_model.bin|.xml    # 约 0.10 GB
├─ vae_encoder/openvino_model.bin|.xml    # 约 0.07 GB（图像编辑用）
├─ LICENSE.md                             # FLUX Kommunity License
└─ README.md
```

两个 `openvino_model.bin`（约 3.37 GB 和约 2.07 GB）是模型主体，缺任何一个都无法运行。

## 4. 启动项目

三种启动方式任选其一，都需要先完成第 2、3 步。

### WebUI（推荐）

双击 `start-webui.bat`，或：

```powershell
.\start-webui.bat
```

启动后浏览器访问 <http://127.0.0.1:7860>（端口被占用时 Gradio 会自动换端口，以控制台输出为准）。

### 桌面 GUI

```powershell
.\start.bat
```

### HTTP API

```powershell
powershell -ExecutionPolicy Bypass -File tools\start-api.ps1 -Port 8178
```

接口文档：<http://127.0.0.1:8178/api/docs>

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/info` | 设备信息（应为 `cpu`） |
| GET | `/api/models` | 可用模型列表 |
| GET | `/api/config` | 当前配置 |
| POST | `/api/generate` | 出图，返回 base64 图片、耗时、错误 |

## 5. 第一次出图（WebUI）

1. 打开 <http://127.0.0.1:7860>，左侧「模型模式」选择 **LCM-OpenVINO**。
2. 进入设置（Settings）页，在 **LCM OpenVINO model** 下拉框选择模型：
   - 已内置条目 `rupeshs/flux3-image-klein-int4-ov`（首次使用会从 Hugging Face 缓存/联网加载）；
   - 或使用本地路径条目。仓库里的 [configs/openvino-lcm-models.txt](tools/source/fastsdcpu-main/configs/openvino-lcm-models.txt) 末尾有一行 `D:/code/FastSD-CPU/models/flux3-image-klein-int4-ov`，**换机器部署时请改成你自己的绝对路径**（正斜杠或反斜杠均可，路径必须指向模型目录本身）。
3. 回到 Text to Image 页：分辨率 `512 × 512`（宽高必须是 16 的倍数），步数 `4`，guidance `1`。
4. 写**长而具体**的提示词：主体、场景、光线、风格、构图。FLUX.3 使用 Qwen3-VL 文本编码器，支持最长 4096 token，没有 77 token 限制。
5. 点 Generate。首次运行会用几十秒加载模型，之后 512×512、4 步在普通桌面 CPU 上约几十秒一张。
6. 图片默认保存到 `tools\source\fastsdcpu-main\results`。

图像编辑：切到 Edit 页上传参考图，按同样的步数/分辨率设置，用文字描述要改的地方即可（编辑比生图慢约一倍）。

> guidance scale 与负面提示词对这个 few-step 模型不起作用（无 CFG），不用调。

## 6. 通过 API 出图

先按第 4 节启动 API，再执行：

```powershell
$body = @{
    openvino_lcm_model_id = "D:/code/FastSD-CPU/models/flux3-image-klein-int4-ov"
    use_openvino          = $true
    use_offline_model     = $true
    diffusion_task        = "text_to_image"
    image_width           = 512
    image_height          = 512
    inference_steps       = 4
    guidance_scale        = 1
    number_of_images      = 1
    seed                  = 302
    use_seed              = $true
    prompt                = "A red ceramic mug centered on a clean white desk, simple product photograph, no text."
} | ConvertTo-Json -Compress

$r = Invoke-RestMethod "http://127.0.0.1:8178/api/generate" -Method Post `
    -ContentType 'application/json' -Body $body -TimeoutSec 900

if ($r.error) { throw $r.error }
[IO.File]::WriteAllBytes("out.jpg", [Convert]::FromBase64String($r.images[0]))
"$($r.latency) 秒"
```

图像编辑把 `diffusion_task` 改成 `edit_image`，并把原图的 base64 字符串（不带 `data:` 前缀）放进 `init_image`。完整可运行的例子见 [tools/verify-api.ps1](tools/verify-api.ps1)：

```powershell
powershell -ExecutionPolicy Bypass -File tools\verify-api.ps1
```

它会先文生图、再用生成的图做一次编辑，并把结果写到 `tools\smoke-test\generated.jpg` 和 `tools\smoke-test\edited.jpg`，可用于确认环境是否装好。

## 7. 常见问题

| 现象 | 处理 |
| --- | --- |
| `openvino` DLL 加载失败 | 手动运行 Python 时把 `tools\env\Lib\site-packages\openvino\libs` 加入 `PATH`；直接双击 `.bat` 不会遇到 |
| 提示模型不存在 / 下载卡住 | 检查模型目录结构是否与第 3 节一致，或在设置页把 `LCM OpenVINO model` 换成你本机的绝对路径 |
| 内存不足 / 进程被杀 | 关闭其他程序；把分辨率降到 512×512 或更低，出图数量改为 1 |
| 分辨率报错 | 宽高必须是 16 的倍数 |
| 改提示词没反应 | FLUX.3 不看 guidance / 负面提示词，请把差异写进正向描述 |
| WebUI 打不开 | 看 `start-webui.bat` 窗口里 Gradio 实际监听的端口；确认 `GRADIO_SERVER_NAME=127.0.0.1` 且端口未被占用 |
| 想换回官方模型 | 在 `configs/openvino-lcm-models.txt` 里选择其它条目，或直接在设置页下拉切换 |

## 8. 许可与来源

- `tools/source/fastsdcpu-main`：FastSD CPU，Copyright (c) 2023 Rupesh Sreeraman，MIT License，详见 [LICENSE](tools/source/fastsdcpu-main/LICENSE) 与 [THIRD-PARTY-LICENSES](tools/source/fastsdcpu-main/THIRD-PARTY-LICENSES)。
- 模型权重：基于 [FLUX.3 Image Klein Base](https://huggingface.co/black-forest-labs/flux-3-image-klein-base) + [4 步蒸馏 LoRA](https://huggingface.co/Muinez/flux3-klein-distil-4step)，以 FLUX Kommunity License 发布；文本编码器为 Apache-2.0。使用前请阅读 [模型许可](models/flux3-image-klein-int4-ov/LICENSE.md)（需先下载模型，或见 Hugging Face 仓库页面）。
- 模型权重不属于本仓库，不随代码分发。
