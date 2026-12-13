# Project handoff: Strata on Snapdragon X / Windows ARM64

**Last updated:** 2026-12-13  
**Repository:** [Badeender/Strata-Snapdragon-X1](https://github.com/Badeender/Strata-Snapdragon-X1)  
**Working branch:** `snapdragon-x1/bringup`  
**Purpose:** durable continuation notes for a fresh ChatGPT conversation, another model, or a human contributor.

> **Read this file first when resuming the project.** Then read [SNAPDRAGON_X.md](SNAPDRAGON_X.md) for the technical investigation and the repository's current implementation constraints.

## Current state at a glance

| Area | Status | What is actually established |
| --- | --- | --- |
| Target hardware inventory | Done | Read-only inventory collected from the ASUS Zenbook A14 UX3407QA. |
| Windows ARM64 native environment | Confirmed | Windows reports native ARM64 process and native ARM64 OS. |
| Adreno OpenCL device discovery | **Passed** | The upstream llama.cpp Windows ARM64 OpenCL binary detects the Adreno X1-45. |
| Adreno model inference | Not tested yet | Device enumeration is not proof that a model can execute or that output is correct. |
| Native llama.cpp build | Not started | User has not installed the development toolchain yet. |
| Strata Windows ARM64 engine | Not implemented | The fork currently documents the investigation; it does not contain a working ARM64 Strata engine. |
| Hexagon NPU / QNN / HTP inference | Not tested | Windows PnP sees the NPU, but no inference path has been exercised. |
| Strata integration | Not started | The external-runner/adapter route is the leading prototype, not a completed integration. |

The successful Adreno enumeration is the most recent technical milestone. The project is still in bring-up, not a working Strata port.

## Target laptop and observed system

The user supplied output from the repository's read-only inventory script and later ran the upstream llama.cpp prebuilt package.

- Laptop: ASUS Zenbook A14 UX3407QA.
- SoC: Qualcomm Snapdragon X X1-26-100.
- CPU: 8 Oryon cores / 8 logical processors; reported maximum 2956 MHz.
- Memory: 15.6 GiB physical RAM.
- OS: Windows 11 Home, build 26300, native ARM64.
- GPU: Qualcomm Adreno X1-45, driver 31.0.137.0.
- NPU: Qualcomm Hexagon NPU appears as a `ComputeAccelerator` PnP device; status `OK`.
- NPU driver: 30.0.220.3000.
- Inventory found Git and Python launchers on `PATH`.
- Inventory did not find CMake, Clang, Clang-CL or Ninja on `PATH`.
- The environment variables `OPENCL_SDK_ROOT`, `HEXAGON_SDK_ROOT`, `HEXAGON_TOOLS_ROOT` and `WINDOWS_SDK_BIN` were unset at inventory time.

The last four points are limited observations from the inventory script: they do not prove that Visual Studio or SDK files are absent from every install location. The user subsequently said they have not installed the required development tools yet.

### Successful OpenCL device-discovery test

The user downloaded and extracted the upstream llama.cpp pre-release archive:

`llama-b12649-bin-win-opencl-adreno-arm64.zip`

From its extracted directory, they ran:

```powershell
.\llama-cli.exe --list-devices
```

Exact output:

```text
Available devices:
  GPUOpenCL: Qualcomm(R) Adreno(TM) X1-45 GPU (7991 MiB, 6967 MiB free)
```

**Interpretation:** the packaged llama.cpp OpenCL backend successfully enumerates this laptop's Adreno X1-45 and reports its available memory. This is strong evidence that the installed driver exposes the GPU to this OpenCL runtime.

**Not yet proven:** loading a model, successful prompt evaluation, token generation, correctness, speed, stability, thermal behaviour, or Strata compatibility. Do not describe the GPU inference path as fully validated until a real GGUF model has completed inference.

The llama.cpp OpenCL documentation lists Adreno X1-85 as a verified Snapdragon X device; it does not individually list X1-45. This laptop's successful device enumeration is a useful local result, but it is not a substitute for the model-inference test.

## GitHub repository state

### Working location

- Fork: [Badeender/Strata-Snapdragon-X1](https://github.com/Badeender/Strata-Snapdragon-X1)
- Work branch: [snapdragon-x1/bringup](https://github.com/Badeender/Strata-Snapdragon-X1/tree/snapdragon-x1/bringup)
- Technical investigation: [docs/SNAPDRAGON_X.md](SNAPDRAGON_X.md)
- Device inventory script: [tools/snapdragon/inspect-device.ps1](../tools/snapdragon/inspect-device.ps1)

Keep work on `snapdragon-x1/bringup` unless the user explicitly asks to change branches. Do not merge to the fork's default branch or open/merge an upstream PR without an explicit decision.

### Files already added or changed

1. `docs/SNAPDRAGON_X.md`
   - Records why the existing Strata ARM64 code does not constitute a Windows ARM64 inference engine.
   - Documents the target hardware, llama.cpp/OpenCL route, QNN alternative, HTP security caveat, milestones and acceptance criteria.
2. `README.md`
   - Adds Qualcomm Snapdragon X / Windows ARM64 as **experimental** and links to the investigation.
   - Explicitly says there is no Strata inference engine yet.
3. `tools/snapdragon/inspect-device.ps1`
   - Read-only system inventory script.
   - Reports OS/CPU/RAM, GPU adapters, Qualcomm NPU/GPU PnP devices and driver versions, selected tool availability and SDK environment variables.
   - It does not install software or change drivers, boot settings or system configuration.
4. `docs/HANDOFF.md`
   - This continuation record. Update it whenever a meaningful milestone, test result, branch change or implementation decision is made.

### Known commit history on the working branch

These commits were verified in the earlier project work; the last one below was re-fetched from GitHub before writing this handoff:

- `4f8f9a4311c9e7bf7ba937e9270d149dd379eda1` — initial Snapdragon X technical investigation.
- `6d9ee0d41a1f1e5b08e917f899afa0f81799e13f` — README hardware entry.
- `900bf0c382547fa2750e1190526ef96bea0d0dfb` — read-only device inventory script.
- `750c9ac93f64a82c64638787517f178c52312db2` — hardware inventory documentation refinement.
- `23b68b14982c76c7c5390b12631b9acafa2563ec` — final pre-handoff device facts and test sequence.

Additional documentation commits made while creating this handoff:

- `f8bbf30dd4cbad8641e6538994dcca20aa1d856c` — add this project handoff.
- `55af9100e7e06620a693790d869532324584aa1a` — record the successful Adreno device-discovery result and link the handoff from the technical document.
- `b3ba9e25834a6099a5d8184b0111e21546f3714f` — remove the duplicate milestone entries and make the remaining test sequence explicit.

The branch may advance again whenever this file is refreshed; check the branch page for the live head SHA.

## What has been learned about Strata's codebase

The findings below are documented in more detail in [SNAPDRAGON_X.md](SNAPDRAGON_X.md).

- Some Windows ARM64 detection already exists in `terminal/strata_control/sysinfo.py` and `targets.py`.
- ARM64 NEON quantisation code exists in `engine/src/quant/arm/`.
- These pieces do not make Strata a CPU-only inference engine. The main `strata` inference executable is currently assembled through its CUDA/HIP engine path; the NEON code does not replace the GPU attention/model kernels.
- The Windows engine/package matrix has no `windows-arm64` target. The Windows installer currently rejects native ARM64.
- The vendored ggml CPU build rejects Microsoft's ARM compiler for this target and expects Clang on ARM.
- Strata does not currently contain a Qualcomm QNN, Hexagon HTP or Adreno backend.
- Strata's server launches its engine using an internal process protocol (see `terminal/serve/server_parts/engines.py`). llama.cpp's `llama-server` instead exposes an HTTP OpenAI-compatible API. It is not a direct drop-in replacement; an adapter/proxy must be designed and tested.
- No engine matrix, installer or release metadata should claim Windows ARM64 support until a real inference path is packaged and qualified.

## Technical strategy

### First priority: prove real Adreno inference with llama.cpp

The prebuilt binary has passed device enumeration. The next runtime test is to download a small, ordinary GGUF model (start around 1–3B parameters given the laptop's 15.6 GiB total system RAM) and run inference through the prebuilt llama.cpp OpenCL build.

Record:
- exact llama.cpp build/version and model source, revision and quantisation;
- exact command line and whether GPU layers were actually offloaded;
- whether prompt processing and token generation both complete;
- tokens/second, memory use, errors, temperature/power behaviour and stability;
- CPU-only baseline versus Adreno offload, using the same model and settings where possible.

Do not begin with the large Strata Qwen packs or assume Strata's proprietary `.strata` artefacts are equivalent to ordinary GGUF. Do not use a model whose memory requirements exceed the practical system budget.

### Then: build llama.cpp natively on this machine

The user has not yet installed the development toolchain. The prior conversation's proposed initial install list was:

1. Visual Studio 2026 Community, **Desktop development with C++**, with MSVC ARM64 standard/runtime libraries and the Windows SDK/UCRT/WDK components required by the current upstream Snapdragon guide.
2. LLVM/Clang for Windows ARM64.
3. CMake.
4. Ninja.
5. PowerShell 7.
6. Git and Python are already found on PATH by the inventory, so verify versions before reinstalling.

There are two upstream llama.cpp build guides with slightly different tool/version lists:
- The Snapdragon-specific Windows guide currently names Visual Studio 2026, LLVM/Clang, CMake, Git, Python, OpenCL SDK 2.3+ and Hexagon SDK 6.7+.
- The general OpenCL Windows ARM64 guide has historically specified CMake 3.29, Clang 19, Ninja, Visual Studio 2022, PowerShell 7, Python and Git.

The earlier assistant suggested LLVM 19, CMake 3.31.12 ARM64, Ninja and PowerShell 7 alongside Visual Studio 2026. Treat that as a proposed install checklist, not as a tested toolchain. Before installing a specific version, re-check the current upstream llama.cpp guide and CMake preset that will actually be used. Prefer native ARM64 tools/installers. Clang must be used for the ARM64 ggml CPU path; do not select MSVC `cl.exe` as the compiler for that path.

After the compiler/toolchain is available:
- inspect the current upstream llama.cpp Snapdragon setup instructions and scripts before running them;
- determine whether the setup script can install the OpenCL SDK 2.3+ under `C:\Qualcomm`;
- set up the OpenCL headers/ICD loader and build using the current Windows ARM64 OpenCL preset/toolchain file;
- verify the resulting executable is native ARM64 and still lists the Adreno X1-45;
- compare actual inference against the prebuilt binary.

A prior conversation proposed the following SDK discovery commands, but they have **not** been run and must be checked against the currently cloned upstream script before execution:

```powershell
python scripts\snapdragon\setup-sdk.py --list-sdk-releases
python scripts\snapdragon\setup-sdk.py --opencl
```

The user's successful prebuilt-binary `--list-devices` result means compiler installation is not required merely to repeat device discovery. The toolchain is needed for building and modifying the runtime.

### Later: investigate Hexagon NPU / QNN separately

There are two distinct paths:
- llama.cpp Hexagon HTP backend, with its SDK and signed HTP operator catalog requirements;
- ONNX Runtime QNN Execution Provider, which can use Qualcomm HTP but requires an ONNX model with supported operations/shapes/quantisation.

Neither has been tested on this exact X1-26-100. Windows detecting the NPU and reporting an OK PnP status only establishes device presence. Do not infer full QNN certification from the driver version.

**Security constraint:** the llama.cpp Windows HTP instructions discuss creating a test certificate and enabling Windows test-signing; Secure Boot may also be implicated. Do not casually enable test-signing, disable Secure Boot, change boot configuration, or import a development certificate on the user's everyday laptop. First investigate a normally signed, supported route and explain any security impact before proposing a change. GPU/OpenCL work can proceed without taking these steps.

### Strata integration boundary

The current working hypothesis is to validate a separate llama.cpp process first, then prototype an explicit adapter between its HTTP API and Strata's engine process contract. This is a hypothesis, not a design commitment. Before writing the adapter:
- inspect Strata's engine lifecycle, stdin/stdout protocol, health/readiness checks, streaming, cancellation, tool-calling and error handling;
- inspect whether an external engine is already supported through a clean extension point;
- define a small compatibility test suite;
- preserve existing x64, CUDA and HIP paths.

A deeper native backend port should only be chosen if the sidecar/adapter route cannot meet required model compatibility, memory management or product behaviour.

## Immediate next actions

1. Help the user install and verify the native ARM64 development toolchain. Avoid reinstalling Git/Python if existing versions are adequate.
2. Clone or update upstream `ggml-org/llama.cpp` in a clean working directory; inspect its current Snapdragon Windows and OpenCL instructions.
3. Acquire a small GGUF model and run a real Adreno-offloaded inference with the existing prebuilt llama.cpp package.
4. Record complete command lines, outputs, build hashes/model metadata and performance results here and in [SNAPDRAGON_X.md](SNAPDRAGON_X.md).
5. Build llama.cpp natively with OpenCL and repeat the tests.
6. Only then prototype a Strata adapter. Keep QNN/HTP as a separate later track.

## Useful links

- [Strata Snapdragon X work branch](https://github.com/Badeender/Strata-Snapdragon-X1/tree/snapdragon-x1/bringup)
- [Strata investigation](SNAPDRAGON_X.md)
- [llama.cpp Snapdragon Windows build guide](https://github.com/ggml-org/llama.cpp/blob/master/docs/backend/snapdragon/windows.md)
- [llama.cpp OpenCL backend guide](https://github.com/ggml-org/llama.cpp/blob/master/docs/backend/OPENCL.md)
- [llama.cpp Windows ARM64 OpenCL/Adreno b12649 pre-release package](https://github.com/ggml-org/llama.cpp/releases/download/b12649/llama-b12649-bin-win-opencl-adreno-arm64.zip)
- [ONNX Runtime QNN Execution Provider](https://onnxruntime.ai/docs/execution-providers/QNN-ExecutionProvider.html)
- [Microsoft Windows ML supported execution providers](https://learn.microsoft.com/en-us/windows/ai/new-windows-ml/supported-execution-providers)

## Prompt for a future assistant

Continue the Strata Snapdragon X Windows ARM64 bring-up. First read `docs/HANDOFF.md` and `docs/SNAPDRAGON_X.md` on branch `snapdragon-x1/bringup` in `Badeender/Strata-Snapdragon-X1`. Do not ask the user to repeat the hardware inventory. The user's ASUS Zenbook A14 UX3407QA has Snapdragon X X1-26-100, 15.6 GiB RAM, Adreno X1-45 and Hexagon NPU. The important new result is that upstream llama.cpp b12649 Windows ARM64 OpenCL `llama-cli.exe --list-devices` detects `Qualcomm(R) Adreno(TM) X1-45 GPU`; actual model inference has not yet been tested. The user has not installed the development toolchain. Continue by helping install/verify native ARM64 build tools, then run a small GGUF inference test. Make actual repository changes on the working branch, keep this handoff current, and do not claim Strata ARM64 support until a real end-to-end Strata inference path is implemented and tested. Do not recommend disabling Secure Boot or enabling test-signing as routine setup.
