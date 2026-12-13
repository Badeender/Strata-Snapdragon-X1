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

This is the strongest starting point for a hardware proof-of-concept. It is not a drop-in replacement for Strata: Strata has its own execution engine, model preparation, memory planner and custom kernels. We would need to determine whether to:
1. launch an external `llama-server` as an alternate model runner and connect it to Strata's API/UI; or
2. adapt the relevant ggml/llama.cpp backend pieces into Strata's engine.

The external-runner route is likely the smaller first experiment, provided the chosen model architecture and file format are supported by llama.cpp.

**HTP caveat:** the llama.cpp Windows guide says its Hexagon HTP operator libraries need a signed catalog. Its documented development flow uses test-signing setup. This is a machine security-policy change, not a normal install step; do not enable test-signing or alter Secure Boot as part of routine bring-up. First establish whether the normal Qualcomm driver/QNN route is sufficient on the target laptop.

### B. Use ONNX Runtime's QNN Execution Provider

[ONNX Runtime's QNN Execution Provider](https://onnxruntime.ai/docs/execution-providers/QNN-ExecutionProvider.html) has Windows ARM64 packages for Qualcomm NPU inference and documents testing on Snapdragon X SoCs.

This route requires an ONNX graph. Strata currently loads its own model packs/GGUF-oriented artifacts and executes a custom graph; QNN EP cannot directly consume those files. A model export/translation path and validation of the operations, dynamic shapes, cache handling and expert routing would be needed.

Microsoft's current Windows ML provider table explicitly lists Snapdragon X Elite and X Plus for its certified QNN provider. The base X1-26-100 is not named in that table, so support through that specific Windows ML distribution must be verified on-device rather than assumed. This is distinct from ONNX Runtime's broader QNN support claims.

## Milestones

1. **Device/runtime inventory.** Record Windows build, RAM, Adreno driver, Hexagon NPU presence and driver version, and whether the official QNN runtime can enumerate the NPU.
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
- [ONNX Runtime QNN Execution Provider](https://onnxruntime.ai/docs/execution-providers/QNN-ExecutionProvider.html)
- [Qualcomm AI Engine Direct SDK](https://www.qualcomm.com/developer/software/qualcomm-ai-engine-direct-sdk)
- [Microsoft Windows ML supported execution providers](https://learn.microsoft.com/en-us/windows/ai/new-windows-ml/supported-execution-providers)
