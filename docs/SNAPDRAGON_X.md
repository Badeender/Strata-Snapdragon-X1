# Snapdragon X / Windows ARM64 bring-up

**Status: investigation only. No Strata engine for Windows ARM64 is implemented or released by this branch yet.**

> For cross-session continuation, read [HANDOFF.md](HANDOFF.md) first. It records the current branch state, verified tests, toolchain status and next actions.

This work targets Qualcomm Snapdragon X laptops, initially the X1-26-100 (Oryon CPU, Adreno GPU and Hexagon NPU). It is deliberately separate from the existing x64 Windows and Linux ARM64 builds.

## Findings in the current Strata tree

- Windows ARM64 detection already exists in `terminal/strata_control/sysinfo.py` and `targets.py`. The tests in `terminal/tests/terminal/test_sysinfo.py` cover native ARM64 detection and x64 emulation.
- The engine has ARM64 NEON quantisation code in `engine/src/quant/arm/`, and CMake selects portable CPU kernels on non-x86 targets.
- This does **not** make Strata a CPU-only inference engine. The main `strata` inference executable is currently assembled by the CUDA/HIP engine path. The NEON work is used by CPU-side parts of that hybrid engine; it does not replace its GPU attention and model kernels.
- The Windows engine/package matrix has no `windows-arm64` target. The Windows installer currently rejects native ARM64.
- The vendored ggml CPU build explicitly rejects Microsoft's ARM compiler and asks for Clang on ARM. A Windows ARM64 build therefore needs a native Clang/LLVM toolchain, not just an architecture toggle.
- There is no Qualcomm QNN, Hexagon HTP or Adreno backend in Strata's engine today.

Do not add `windows-arm64` to the supported engine matrix until a working inference engine has been built, installed, started and tested on real hardware.

## Observed target hardware

Inventory returned by `tools/snapdragon/inspect-device.ps1` on 2026-12-13:

| Item | Observed value |
| --- | --- |
| System | ASUS Zenbook A14 UX3407QA |
| Windows | Windows 11 Home, build 26300, native ARM64 |
| CPU | Snapdragon X X1-26-100, 8 Oryon cores / 8 logical processors, reported max 2956 MHz |
| Installed memory | 15.6 GiB physical RAM |
| GPU | Adreno X1-45, driver 31.0.137.0 |
| NPU | Hexagon NPU present as a `ComputeAccelerator`, status `OK` |
| NPU driver | 30.0.220.3000 |

The PnP inventory sees both the Adreno GPU and the Hexagon NPU in an OK state. This confirms device enumeration by Windows, **not** that OpenCL or QNN can execute inference yet.

The inventory found Git and Python launchers on `PATH`; CMake, Clang, Clang-CL and Ninja were not found by the script. The four SDK environment variables (`OPENCL_SDK_ROOT`, `HEXAGON_SDK_ROOT`, `HEXAGON_TOOLS_ROOT`, `WINDOWS_SDK_BIN`) were unset. This does not prove that Visual Studio or an SDK is absent from disk; the script checks commands and environment variables, not every possible install location.

The machine has 15.6 GiB total RAM. Use a small 1–3B GGUF for initial smoke tests; do not start with Strata's large GPU-oriented packs.

### Adreno OpenCL discovery test (2026-12-13)

The upstream llama.cpp pre-release archive `llama-b12649-bin-win-opencl-adreno-arm64.zip` was extracted and run on this laptop. The user executed ` .\\llama-cli.exe --list-devices` from the extracted directory. It returned:

```text
Available devices:
  GPUOpenCL: Qualcomm(R) Adreno(TM) X1-45 GPU (7991 MiB, 6967 MiB free)
```

This confirms that this packaged llama.cpp OpenCL runtime enumerates the Adreno X1-45. It does **not** yet prove that a GGUF model can load, offload, or generate tokens. Actual inference, correctness and performance remain untested.

## Candidate implementation routes

### A. Reuse llama.cpp's Snapdragon backends

The upstream [llama.cpp Snapdragon Windows guide](https://github.com/ggml-org/llama.cpp/blob/master/docs/backend/snapdragon/windows.md) documents native Windows ARM64 builds for CPU, Adreno OpenCL and Hexagon HTP. The current [OpenCL backend matrix](https://github.com/ggml-org/llama.cpp/blob/master/docs/backend/OPENCL.md) explicitly lists Windows 11 ARM64 / Snapdragon X Elite and Adreno X1-85 as verified; X1-45 is not individually listed. The same page describes broader A6x support when a recent driver/compiler is available, but we should treat X1-45 as unverified until a local device test passes.

Upstream publishes a native [Windows ARM64 OpenCL/Adreno package](https://github.com/ggml-org/llama.cpp/releases/download/b12649/llama-b12649-bin-win-opencl-adreno-arm64.zip) as well as a Windows ARM64 CPU package. This gives us a no-compiler smoke-test route. The linked b12649 asset is a pre-release build; record its exact version when testing.

Importantly, the current upstream llama.cpp tree now recognises **Qwen3.8-Flash-Next** (including its Qwen4Exp conversion/model path) and Qwen3.6. That gives us a plausible same-model reference runtime, rather than needing to invent the model architecture and every operator from scratch. This is support in upstream llama.cpp, not proof that every Strata-specific pack or quantisation works there.

The best initial experiment is a normal GGUF distribution of Qwen3.8-Flash-Next, run by the upstream `llama-server` and exposed through its OpenAI-compatible API. Do not assume Strata's own `.strata` packs or custom quantised artifacts are interchangeable with ordinary GGUF. The upstream OpenCL documentation currently records Windows validation on Snapdragon X Elite / Adreno X1-85, not specifically the base X1-26-100 in this laptop. Adreno acceleration therefore still needs an on-device check.

This is not yet a Strata integration: Strata's server drives its own engine using an internal process protocol, while `llama-server` exposes an HTTP API. The likely sequence is to validate a standalone sidecar first, then implement a deliberate adapter/proxy if it can preserve the required chat, tool-call and streaming behaviour. Copying the GPU/NPU backend files into Strata would be a much larger and riskier port.

**HTP caveat:** the llama.cpp Windows guide says its Hexagon HTP operator libraries need a signed catalog. Its documented development flow creates a test certificate and enables Windows test-signing; Secure Boot may need to be disabled. That changes the laptop's security posture. Do not enable test-signing, disable Secure Boot, or import a test certificate as part of routine bring-up. First inventory the installed NPU driver and establish whether a supported, normally signed route exists.

### B. Use ONNX Runtime's QNN Execution Provider

[ONNX Runtime's QNN Execution Provider](https://onnxruntime.ai/docs/execution-providers/QNN-ExecutionProvider.html) has Windows ARM64 packages for Qualcomm NPU inference and documents testing on Snapdragon X SoCs.

This route requires an ONNX graph. Strata currently loads its own model packs/GGUF-oriented artifacts and executes a custom graph; QNN EP cannot directly consume those files. A model export/translation path and validation of the operations, dynamic shapes, cache handling and expert routing would be needed.

ONNX Runtime's QNN provider documentation says its Windows ARM64 package targets local Qualcomm NPU inference and that it has been built/tested with Snapdragon X SoCs. Microsoft's separate Windows ML provider table names Snapdragon X Elite (X1E...) and X Plus (X1P...) with Hexagon driver 30.0.140.0 or later; it does not explicitly name the base X1-26-100. We should therefore verify the actual driver and runtime enumeration on this machine instead of assuming Windows ML's packaged provider qualifies this exact SKU.

## Milestones

1. **Device/runtime inventory.** Done for the ASUS X1-26-100; details are recorded above.
2. **CPU/OpenCL smoke test.** Run the upstream Windows ARM64 OpenCL/Adreno release package and list its devices. Then use a small 1–3B GGUF to compare CPU-only and Adreno-offloaded inference. This directly tests whether the X1-45 driver/compiler works despite the current verification table naming X1-85.
3. **NPU runtime smoke test.** Separately probe ONNX Runtime QNN EP on this native ARM64 installation. The prebuilt Windows ARM64 package bundles its QNN dependencies; the docs describe Snapdragon X testing. Verify provider availability and HTP execution on this exact X1-26-100. The current Windows ML support table explicitly lists X1E (Elite) and X1P (Plus), not X1-26, so do not infer Windows ML certification from the installed driver version alone.
4. **Model compatibility.** Verify an ONNX model that exercises QNN HTP and separately verify a normal GGUF model under llama.cpp. Do not assume Strata's custom `.strata` packs or all GGUF operators transfer to QNN.
5. **Choose the integration boundary.** Prototype an external OpenAI-compatible runner first; only pursue a native Strata backend if it is justified by model support, performance or Strata-specific memory features.
6. **Package and qualify.** Add an ARM64 Terminal/engine target only after the runtime works end-to-end. Keep x64 and existing GPU builds unchanged.
3. **Model compatibility.** Verify a model architecture and quantisation that both Strata and the candidate Snapdragon runner can consume. Do not assume Strata's custom packs are interchangeable with ordinary GGUF.
4. **Choose the integration boundary.** Prototype an external OpenAI-compatible runner first; only pursue a native Strata backend if it is justified by model support, performance or Strata-specific memory features.
5. **Package and qualify.** Add an ARM64 Terminal/engine target only after the runtime works end-to-end. Keep x64 and existing GPU builds unchanged.

## Acceptance criteria

- Native ARM64 process and native ARM64 dependencies (no x64 emulation in the inference path).
- Device discovery distinguishes CPU, Adreno and Hexagon backends and reports the backend actually selected.
- At least one real supported model completes prompt ingestion and token generation on the selected accelerator.
- CPU fallback remains functional when an accelerator or operator is unavailable.
- Model output correctness, memory use, sustained throughput and thermal behaviour are recorded on the X1-26-100.
- Installer and updater do not claim support before the matching engine component and its dependencies are published.

## References

- [Strata engine CMake](../engine/CMakeLists.txt)
- [Strata platform/backend matrix](../terminal/strata_control/targets.py)
- [Strata ARM quantisation CMake](../engine/cmake/backends/quant.cmake)
- [llama.cpp Snapdragon Windows guide](https://github.com/ggml-org/llama.cpp/blob/master/docs/backend/snapdragon/windows.md)
- [llama.cpp Adreno OpenCL support and verified devices](https://github.com/ggml-org/llama.cpp/blob/master/docs/backend/OPENCL.md)
- [llama.cpp Qwen3.8-Flash-Next conversion path](https://github.com/ggml-org/llama.cpp/blob/master/conversion/qwen4exp.py)
- [Read-only device inventory script](../tools/snapdragon/inspect-device.ps1)
- [ONNX Runtime QNN Execution Provider](https://onnxruntime.ai/docs/execution-providers/QNN-ExecutionProvider.html)
- [llama.cpp Windows ARM64 OpenCL/Adreno release asset (b12649 pre-release)](https://github.com/ggml-org/llama.cpp/releases/download/b12649/llama-b12649-bin-win-opencl-adreno-arm64.zip)
- [Qualcomm AI Engine Direct SDK](https://www.qualcomm.com/developer/software/qualcomm-ai-engine-direct-sdk)
- [Microsoft Windows ML supported execution providers](https://learn.microsoft.com/en-us/windows/ai/new-windows-ml/supported-execution-providers)
