# 🍎 → 🥕 SymbolicAI + llama.cpp (CPU-only) Demo

Run [SymbolicAI](https://github.com/ExtensityAI/symbolicai) `1.8.3` against a
**local** GGUF model served by `llama-cpp-python`, entirely on CPU — no API keys,
no GPU, no external calls.

The demo transforms a list of symbols:

```python
S = Symbol(['apple', 'banana', 'cherry', 'cat', 'dog'])
print(S.map('convert all fruits to vegetables').value)
# -> ['carrot', 'broccoli', 'spinach', 'cat', 'dog']   (fruits swapped, animals kept)
```

---

## 🏗️ Architecture at a glance

SymbolicAI's llama.cpp backend in `1.8.3` does **not** load the GGUF in-process.
It talks to a running HTTP server over the OpenAI-compatible API:

```
┌──────────────────┐     /v1/chat/completions     ┌───────────────────────┐
│  symai_demo.py   │ ───────────────────────────▶ │  symserver            │
│  Symbol().map()  │                              │  (llama_cpp.server)   │
│  LlamaCppEngine  │ ◀─────────────────────────── │  serves your .gguf    │
└──────────────────┘        JSON response         └───────────────────────┘
       host process                                   background process
```

`symserver` is SymbolicAI's launcher; under the hood it runs
`python3 -m llama_cpp.server`. The engine activates automatically when the
config's `NEUROSYMBOLIC_ENGINE_MODEL` starts with `"llama"` **and** a server is
live.

---

## 📦 Prerequisites

- Docker
- A `.env` file in the project root (sourced by `start_bash.sh`)
- ~6 GB free disk for a 7B Q4 model (the 1B/3B are smaller)
- At least ~8 GB RAM available to the container (the run script caps it at 14 GB)

---

## 🚀 Quick start

Run these in order, from the project root on the host unless noted.

### 1. Build the image

```bash
docker build -t cpu_only .
```

Compiles `llama.cpp` (native, for benchmarks), builds `llama-cpp-python` with
AVX2 + OpenMP, and installs SymbolicAI with the llama.cpp extra. First build
takes a while — it compiles C++ from source.

### 2. Launch an interactive container

```bash
./scripts/start_bash.sh
```

Drops you into a bash shell **inside** the container at `/workdir`. Everything
below this point runs *inside* that shell. The container mounts your local
`./scripts`, `./src`, `./models`, and `./benchmarks` directories.

### 3. Download a model

```bash
./scripts/download_llamacpp_models.sh
```

Pulls a GGUF model from Hugging Face. **See [Where models live](#-where-models-live) below.**

### 4. Write the SymbolicAI config

```bash
./scripts/set_config_files.sh
```

Creates the `symai.config.json` files that tell SymbolicAI to use the local
llama.cpp engine (`NEUROSYMBOLIC_ENGINE_MODEL: "llama"`, empty API key).

### 5. Start the model server (background)

```bash
./scripts/start_llama_server.sh
```

Launches `symserver` in the background, waits until `/v1/models` responds, and
prints **`Server is ready at http://127.0.0.1:8080`**. Logs stream to
`/workdir/symserver.log`; the PID is saved to `/workdir/symserver.pid`.

Override defaults via env vars, e.g.:

```bash
MODEL_PATH=/workdir/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf ./scripts/start_llama_server.sh
PORT=8081 ./scripts/start_llama_server.sh
```

### 6. Run the demo 🎉

```bash
python3 /workdir/src/symai_demo.py
```

Expected output (varies by model — bigger models give cleaner results):

```
['carrot', 'broccoli', 'spinach', 'cat', 'dog']
```

### 7. Stop the server

```bash
./scripts/stop_llama_server.sh
```

Reads the PID file, shuts the server down gracefully (SIGKILL fallback), and
sweeps the port to catch the `llama_cpp.server` child process.

---

## 📁 Where models live

Models are stored on the **host** and mounted into the container, so they
survive container restarts (the container filesystem itself is ephemeral —
`docker run --rm`).

| Location | What it is |
|---|---|
| `./models` (host) | Your project's model dir, mounted to **`/workdir/models`** in the container |
| `/workdir/models` (container) | Where `download_llamacpp_models.sh` saves GGUF files and where the server reads them |
| `./models` ↔ `/workdir/models` | Same directory — host and container see the same files |
| `/models` (container) | A separate read-only mount of the host's `/llms` dir, for pre-existing model libraries |

So after step 3, your model sits at **`/workdir/models/<model>.gguf`** inside the
container, which is **`./models/<model>.gguf`** on your host. The default the
server and demo expect is:

```
/workdir/models/Qwen2.5-3B-Instruct-Q4_K_M.gguf
```

If you download a different model, point the server at it with `MODEL_PATH=...`
(step 5) and update `src/symai_demo.py` if you've hard-coded a name.

---

## ⚠️ The one gotcha you must know

SymbolicAI's argument pipeline injects an **empty-string stop sequence**
(`"stop": ""`) into every request by default. `llama_cpp.server` matches the
empty string immediately, so generation halts at the **first token** and returns
an empty result — no error, just `''`.

**The fix:** pass `stop=None` on every call. It's already baked into
`src/symai_demo.py`:

```python
S.map('convert all fruits to vegetables', max_tokens=256, stop=None)
#                                                          ^^^^^^^^^ required
```

If you write your own SymbolicAI calls against this backend, **always pass
`stop=None`** (or a stop value that won't match early). Forget it, and you'll get
silent empty output.

---

## 🎛️ Tuning the output

The demo's result quality depends mostly on model size:

| Model | Behavior on `map('convert fruits to vegetables')` |
|---|---|
| Llama-3.2-1B | Often weak / inconsistent instruction-following |
| Qwen2.5-3B | Decent — real vegetables, may repeat (e.g. `carrot, carrot`) |
| Qwen2.5-7B | Clean, diverse substitutions |

Prompt levers (all passed as kwargs to `.map()` / `.query()`):

- **Diversity:** phrase it explicitly — `'convert each fruit to a *different* vegetable, no repeats'`
- **Variety:** raise `temperature` (e.g. `temperature=0.9`) — adds spread but also noise
- **Length:** `max_tokens=256` is plenty for small lists; raise for bigger inputs

---

## 🩺 Troubleshooting

**Empty output (`''`)** → You forgot `stop=None`. See [the gotcha](#️-the-one-gotcha-you-must-know).

**`server endpoint is not started`** → `symserver` isn't running, or it's on a
different port than the engine expects. Restart with `./scripts/start_llama_server.sh`
and confirm `curl -s http://127.0.0.1:8080/v1/models` returns the model.

**`The mandatory neuro-symbolic engine is not initialized`** → The config wasn't
found. Run `./scripts/set_config_files.sh`, and run the demo from `/workdir` (or
ensure `/root/.symai/symai.config.json` exists). Verify with:
```bash
python3 -c "from symai.backend.settings import SYMAI_CONFIG; print(SYMAI_CONFIG)"
```

**`ImportError: libGL.so.1`** → Missing system OpenGL libs. The Dockerfile
installs `libgl1` + `libglib2.0-0` and uses `opencv-python-headless` to avoid
this; if you hit it, rebuild the image.

**`ModuleNotFoundError: No module named 'uvicorn'`** → The `llama-cpp-python`
server extra is missing. The Dockerfile installs `llama-cpp-python[server]`;
rebuild, or `pip3 install "llama-cpp-python[server]"` inside the container.

**Server won't stop / port stuck** → `./scripts/stop_llama_server.sh` sweeps the
port. To check it's free: `ss -lptn 'sport = :8080' || echo free`.

---

## 🗂️ Project layout

```
.
├── Dockerfile
├── .env                          # sourced by start_bash.sh
├── README.md                     # you are here
├── scripts/
│   ├── start_bash.sh             # build/run helper → interactive container
│   ├── download_llamacpp_models.sh
│   ├── set_config_files.sh       # writes symai.config.json
│   ├── start_llama_server.sh     # symserver in background + readiness wait
│   └── stop_llama_server.sh      # graceful stop + port sweep
├── src/
│   └── symai_demo.py             # the demo (Symbol().map())
├── models/                       # GGUF files (mounted to /workdir/models)
└── benchmarks/
```

---

## 📝 Notes

- The container is `--rm`: it disappears on exit, and so does anything written
  outside the mounted dirs. Models (`./models`), scripts, and source persist
  because they're host-mounted.
- The native `/opt/llama.cpp` build is for standalone benchmarking; the demo path
  uses `llama-cpp-python` via `symserver`, a separate binary.
- No API keys or network calls are needed at runtime — everything is local CPU.