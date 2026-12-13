# Snapdragon X / Windows ARM64 bring-up

**Status: investigation only. No Strata engine for Windows ARM64 is implemented or released by this branch yet.**

This work targets Qualcomm Snapdragon X laptops, initially the X1-26-100 (Oryon CPU, Adreno GPU and Hexagon NPU). It is deliberately separate from the existing x64 Windows and Linux ARM64 builds.

## Findings in the current Strata tree

- Windows ARM64 detection already exists in `terminal/strata_control/sysinfo.py` and `targets.py`. The tests in `terminal/tests/terminal/test_sysinfo.py` cover native ARM64 detection and x64 emulation.
- The engine has ARM64 NEON quantisation code in `engine/src/quant/arm/`, and CMake selects portable CPU kernels on non-x86 targets.
- This does **not** make Strata a CPU-only inference engine. The main `strata` inference executable is currently assembled by the CUDA/HIP engine path. The NEON work is used by CPU-side parts of that hybrid engine; it does not replace its GPU attention and model kernels.
- The Windows engine/package matrix has no `windows-arm64` target. The Windows installer currently rejects native ARM64.
- The vendored ggml CPU build explicitly rejects Microsoft's ARM compiler and asks for Clang on ARM. A Windows ARM64 build therefore needs a native Clang/LLVM toolchain, not just an architecture toggle.
- There is no Qualcomm QNN, Hexagon HTP or Adreno backend in Strata's engine today.

Do not add `windows-arm64` to the supported engine matrix until a working inference engine has been built, installed, started and tested on real hardware.

## Candidate implementation routes

### A. Reuse llama.cpp's Snapdragon backends

The upstream [llama.cpp Snapdragon Windows guide](https://github.com/ggml-org/llama.cpp/blob/master/docs/backend/snapdragon/windows.md) documents native Windows ARM64 builds for CPU, Adreno OpenCL and Hexagon HTP. It provides a concrete reference for compiler setup, SDK discovery, device enumeration and backend validation.

Importantly, the current upstream llama.cpp tree now recognises **Qwen3.8-Flash-Next** (including its Qwen4Exp conversion/model path) and Qwen3.6. That gives us a plausible same-model reference runtime, rather than needing to invent the model architecture and every operator from scratch. This is support in upstream llama.cpp, not proof that every Strata-specific pack or quantisation works there.

The best initial experiment is a normal GGUF distribution of Qwen3.8-Flash-Next, run by the upstream `llama-server` and exposed through its OpenAI-compatible API. Do not assume Strata's own `.strata` packs or custom quantised artifacts are interchangeable with ordinary GGUF. The upstream OpenCL documentation currently records Windows validation on Snapdragon X Elite / Adreno X1-85, not specifically the base X1-26-100 in this laptop. Adreno acceleration therefore still needs an on-device check.

This is not yet a Strata integration: Strata's server drives its own engine using an internal process protocol, while `llama-server` exposes an HTTP API. The likely sequence is to validate a standalone sidecar first, then implement a deliberate adapter/proxy if it can preserve the required chat, tool-call and streaming behaviour. Copying the GPU/NPU backend files into Strata would be a much larger and riskier port.

**HTP caveat:** the llama.cpp Windows guide says its Hexagon HTP operator libraries need a signed catalog. Its documented development flow creates a test certificate and enables Windows test-signing; Secure Boot may need to be disabled. That changes the laptop's security posture. Do not enable test-signing, disable Secure Boot, or import a test certificate as part of routine bring-up. First inventory the installed NPU driver and establish whether a supported, normally signed route exists.

### B. Use ONNX Runtime's QNN Execution Provider

[ONNX Runtime's QNN Execution Provider](https://onnxruntime.ai/docs/execution-providers/QNN-ExecutionProvider.html) has Windows ARM64 packages for Qualcomm NPU inference and documents testing on Snapdragon X SoCs.

This route requires an ONNX graph. Strata currently loads its own model packs/GGUF-oriented artifacts and executes a custom graph; QNN EP cannot directly consume those files. A model export/translation path and validation of the operations, dynamic shapes, cache handling and expert routing would be needed.

ONNX Runtime's QNN provider documentation says its Windows ARM64 package targets local Qualcomm NPU inference and that it has been built/tested with Snapdragon X SoCs. Microsoft's separate Windows ML provider table names Snapdragon X Elite (X1E...) and X Plus (X1P...) with Hexagon driver 30.0.140.0 or later; it does not explicitly name the base X1-26-100. We should therefore verify the actual driver and runtime enumeration on this machine instead of assuming Windows ML's packaged provider qualifies this exact SKU.

## Milestones

1. **Device/runtime inventory.** Run the read-only `tools/snapdragon/inspect-device.ps1` script from PowerShell. It reports Windows build, RAM, CPU, display adapters, matching Qualcomm NPU/GPU devices and driver versions, installed build tools, and SDK environment paths. It does not install or change anything.
2. **Baseline on the laptop.** Build or run the upstream Snapdragon llama.cpp path and compare CPU, Adreno and HTP with the same small model. This establishes whether the machine's drivers and SDKs expose each accelerator.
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
- [Qualcomm AI Engine Direct SDK](https://www.qualcomm.com/developer/software/qualcomm-ai-engine-direct-sdk)
- [Microsoft Windows ML supported execution providers](https://learn.microsoft.com/en-us/windows/ai/new-windows-ml/supported-execution-providers)
