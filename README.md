# Catalina Voice Lab Models

M1 提供明月與夏目的臺灣華語、英語與日語合成。Docker 映像和加密檔案可匿名下載，部署主機只需一把既有的 age 金鑰。

[取得部署金鑰（私有）](#取得部署金鑰) · [首次啟動](#首次啟動) · [選擇角色](#選擇角色) · [驗證 API](#驗證-api) · [停止與重啟](#停止與重啟) · [映像與維護](#deployment-images)

## Milestone One (M1)

目前部署版本為 **M1.3**。它使用同一把金鑰解密執行程式和八個模型分件，支援 RTX 3080、Tesla P4 與 RX 570。M1.3 讓部署檔改用發布線 tag，之後只換映像的修補不必再改部署檔；執行程式與 M1.2 相同，角色權重和 M1.1 相同。 [M1.3 Release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/M1.3) · [模型加密分件](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-v1.1)

### 取得部署金鑰

登入有權限的 GitHub 帳號，打開私有部署金鑰文件並複製 `AGE-SECRET-KEY-…` 那一行。之後可由部署平台的秘密管理器提供 `CATALINA_MODEL_KEY`。 [私有部署金鑰文件](https://github.com/DF-wu/catalina-voice-lab/releases/download/tts-v1-keys/M1-DEPLOYMENT-KEY.md) · [原始 age 金鑰檔](https://github.com/DF-wu/catalina-voice-lab/releases/tag/tts-v1-keys)

### 首次啟動

使用 Linux amd64、Docker Engine 26.0 或更新版本，以及 Docker Compose 2.26 或更新版本。模型下載與解包約需 9 GiB 的 Docker 儲存空間，映像另計。 [Docker Engine 26.0](https://docs.docker.com/engine/release-notes/26.0/) · [Compose 2.26 磁碟區支援](https://github.com/docker/compose/blob/v2.26.0/pkg/compose/create.go#L1134)

在 Bash 下載 M1.3 部署檔，並在提示時貼上金鑰。Compose 只把金鑰交給一次性初始化容器。 [Compose 設定](deploy/compose.yaml)

```bash
git clone --branch M1.3 --depth 1 https://github.com/DF-wu/catalina-voice-lab-models.git
cd catalina-voice-lab-models/deploy
read -rsp 'M1 age identity: ' CATALINA_MODEL_KEY
printf '\n'
export CATALINA_MODEL_KEY
```

依主機選一組指令。初始化完成後，以 `unset CATALINA_MODEL_KEY` 清除目前 shell 的環境值。

#### RTX 3080 · NVIDIA Container Toolkit

安裝 NVIDIA 驅動程式和 NVIDIA Container Toolkit 後執行下列指令。預設使用第 0 張 GPU，亦可用 `CATALINA_NVIDIA_DEVICE` 指定索引或 UUID。 [Docker Compose GPU 設定](https://docs.docker.com/compose/how-tos/gpu-support/)

```bash
docker compose up --wait rtx3080
```

#### RTX 3080 · Evergarden

Evergarden 直接掛載 GPU 裝置與 NVIDIA 驅動程式庫。後續的 `up`、`logs`、`down` 沿用同一組 `-f` 參數。 [Evergarden 覆寫檔](deploy/evergarden.override.yaml)

```bash
docker compose -f compose.yaml -f evergarden.override.yaml up --wait rtx3080
```

#### Tesla P4 · NVIDIA Container Toolkit

Tesla P4 等 Pascal 卡（compute capability 6.x）使用 `service-p4`：PyTorch 的 CUDA 12.6 版，預設 FP16，顯存峰值約 2.3–2.5 GiB，可和其他 GPU 服務共用一張 8 GB 的卡。卡上沒有其他工作時，可在指令前加 `CATALINA_PRECISION=fp32`，速度約快一成，顯存需 4.3–4.7 GiB。沒有 NVIDIA Container Toolkit 的主機改加 `-f evergarden.override.yaml`。

```bash
docker compose up --wait p4
```

#### RX 570 · Vulkan

依 `/dev/dri/by-path` 確認 RX 570 的 render node。以下以 `/dev/dri/renderD128` 為例。 [Compose 設定](deploy/compose.yaml)

```bash
export CATALINA_RX570_RENDER=/dev/dri/renderD128
export CATALINA_RX570_GID=$(stat -Lc %g "$CATALINA_RX570_RENDER")
docker compose up --wait rx570
```

### 選擇角色

| `CATALINA_MODEL` | 角色 |
| --- | --- |
| `kanna`（預設） | 明月 |
| `natsume` | 夏目 |

把 `CATALINA_MODEL=natsume` 加在啟動指令前，即可改用夏目。每個部署在啟動時載入一個角色。若要同時跑兩個角色，各自使用 `docker compose -p` 指定專案名，以 `CATALINA_TTS_PORT` 設定不同主機埠。

### 驗證 API

OpenAI 相容 API 的預設 Base URL 是 `http://127.0.0.1:8000/v1`。輸入模型名稱 `tts-1`，並以 `voice: alloy` 呼叫服務。`voice` 可以省略，也可以用 `CATALINA_API_VOICE` 為部署另取名稱。若變更了主機埠或 API 名稱，請對應修改下方指令。若依賴 loopback 綁定限制存取，請使用 Docker Engine 28.0 或更新版本。 [Docker 埠發布](https://docs.docker.com/engine/network/port-publishing/)

```bash
curl --fail --silent --show-error http://127.0.0.1:8000/health
curl --fail --show-error http://127.0.0.1:8000/v1/audio/speech \
  -H 'Content-Type: application/json' \
  -d '{"model":"tts-1","voice":"alloy","locale":"zh-TW","input":"我們等雨停了再出門吧。","response_format":"wav"}' \
  --output speech.wav
```

### 停止與重啟

以下用 RTX 3080 示範。若使用 Tesla P4 或 RX 570，將兩處 `rtx3080` 改成 `p4` 或 `rx570`。重啟時請沿用原本的專案名、覆寫檔、角色、主機埠和 GPU 設定。

```bash
docker compose --profile rtx3080 down
CATALINA_MODEL_KEY= docker compose up --wait rtx3080
```

每次 `up` 都會檢查 `<元件>-M1` tag 是否已移到新的修補版，有就自動更新映像，所以主機需要能連到 GHCR。同一版部署可重用已驗證的執行程式和模型磁碟區。若確定要刪除這兩個磁碟區，在 `down` 加上 `--volumes`。下次啟動會重新下載，並再次要求金鑰。

如果首次啟動失敗，先看 `docker compose --profile rtx3080 logs bundle`。執行程式下載、雜湊校驗和解密錯誤會記在 `bundle` 容器日誌。

## Deployment images

映像都是 Linux amd64，可匿名下載。每個元件有三種 tag，部署檔使用發布線 tag：

| Tag 形式 | 例子 | 會不會變 |
| --- | --- | --- |
| `<元件>-M1` | `service-p4-M1` | 跟著 M1 的最新修補版前進。部署請用這個。 |
| `<元件>-M1.<p>` | `service-p4-M1.3` | 固定為某個修補版，用於回滾。 |
| `<元件>` | `service-p4` | master 最新建置，給開發測試用。 |

`<元件>-<commit>` 是 CI 建置時留下的紀錄。

| Tag | 用途 |
| --- | --- |
| `service-bundle` | 初始化執行程式與模型磁碟區 |
| `service-cuda` | NVIDIA CUDA TTS（RTX 20 系列以後） |
| `service-p4` | NVIDIA CUDA TTS（Tesla P4 等 Pascal 卡，預設 FP16） |
| `service-rx570` | AMD RX 570 Vulkan TTS |
| `bundle` | 下載及解密工具 |
| `rx570` | RX 570 執行依賴 |

可直接查看各映像的 tags。 [GHCR 套件](https://github.com/users/DF-wu/packages/container/package/catalina-voice-lab-models)

## Build and verify

GitHub Actions 會建置五個映像，並以測試資料驗證初始化與 CUDA 服務。初始化測試涵蓋新舊兩種流程。M1.1 測試檢查錯誤金鑰及雜湊、正常解密與重用磁碟區。CUDA 測試則掛載已初始化的唯讀磁碟區，確認 PyTorch 與 cuDNN 可載入，並執行 CPU 張量運算。 [映像工作流程](.github/workflows/images.yaml) · [M1.1 初始化測試](tests/smoke-key-deploy.sh) · [CUDA 初始化測試](tests/smoke-deployment.sh)

可對已推送的分支手動執行工作流程。`master` 的指定推送與手動執行會發布映像，其餘分支可用來驗證。發布流程先推 `<tag>-<commit>`，再更新 `<tag>`。 [GitHub CLI 手冊](https://cli.github.com/manual/gh_workflow_run)

```sh
branch=your-test-branch
gh workflow run images.yaml --ref "$branch"
```

要在 Linux amd64 主機重跑測試，從 repo 根目錄執行下列指令。腳本會清除測試用磁碟區。

```sh
docker buildx build --load --platform linux/amd64 -f images/service-bundle.Dockerfile -t catalina-ci:bundle images
docker buildx build --load --platform linux/amd64 -f images/service-cuda.Dockerfile -t catalina-ci:cuda images
bash tests/smoke-key-deploy.sh catalina-ci:bundle
bash tests/smoke-deployment.sh catalina-ci:bundle catalina-ci:cuda
```

## Dependency images

更新 `bundle.Dockerfile` 或 `rx570.Dockerfile` 後，先發布基礎映像，以 `docker buildx imagetools inspect` 查詢 commit tag 的 digest，再更新對應服務 Dockerfile 的 `FROM` 並重跑 CI。CUDA 服務直接釘選上游 PyTorch 基礎映像。

## Manual model restoration

手動還原時，從 `tts-v1.1` Release 下載八個加密分件和 SHA-256 清單。校驗分件後，依檔名順序串接，再用同一把部署金鑰解密。 [模型加密分件與校驗清單](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-v1.1)

## 版本維護與回滾

M1 的修正 PR 送到 `M1` 分支。要換映像時，在 `releases/M1.images` 把該元件改指到已在 master 發布的 commit。合併後 GitHub Actions 會把 `<元件>-M1` 移到新映像並核對結果；推送 `M1.<p>` tag 時另外發布 `<元件>-M1.<p>`。舊的 `:M1` 與 `service-bundle-M1` 指向同一個初始化映像。每個修補版從合併後的提交發布，並在 Release 記錄映像、模型及執行程式版本。 [M1 維護分支](https://github.com/DF-wu/catalina-voice-lab-models/tree/M1) · [M1 映像 tag 工作流程](.github/workflows/promote-m1.yaml)

要回到某個修補版，用該版的 checkout（`git clone --branch M1.<p>`），並把映像改成 `<元件>-M1.<p>`。M1.0 至 M1.2 的部署檔以 digest 釘選映像，照舊可用。 [M1.0 Release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/M1.0)
