# AGENTS.md

Notes for coding agents working on this repository. The policy that goes into the
containers is `config/claude-code/AGENTS.md`, a different file.

## Layout

- `Dockerfile`: one `base` stage, then the targets `rocm` (the dev tools + the ROCm stack; the
  dev-tool steps are copied from `dev`, keep them in sync), `bash` (basic), `dev` (full, with the
  web UI tools), `arduino`, `espidf`, `android`, `hailo`, `hailodfc` and `ultralytics`.
- `docker-bake.hcl`: build definitions. The `local` group is what `docker buildx bake` builds.
- `README.md`: user-facing docs for the images, `run.sh` flags and configuration. Update it
  with any change to images, flags or variables.
- `run.sh`: starts a container for the current directory. It builds the image first when it is
  missing or was built for the other architecture.
- `config/claude-code/`: copied to `/etc/claude-code/` in every image.
- `entrypoint.sh`, `usb-meter-nodes.sh`, `hidraw-nodes.sh`: create device nodes inside the
  container for `--serial`, `--usb` and `--ev3`. Nothing from the host's `/dev` is mounted.
  `hidraw-nodes` makes nodes only for the IDs in `HIDRAW_IDS` and removes stale ones, since a
  node for a reused hidraw number could expose a keyboard.

## Platform

- `DOCKER_PLATFORM` (environment variable) selects `linux/amd64` or `linux/arm64`. Bake
  defaults to amd64. `run.sh` defaults to the host's architecture.
- `rocm`, `espidf`, `android`, `hailodfc` and `ultralytics` are amd64 only. Do not give them an
  arm64 platform, and keep `run.sh` refusing arm64 for them. `run.sh --hailodfc` and
  `run.sh --ultralytics` start those images; `run.sh --hailodfc` also refuses to start
  without the wheel below.
- `hailodfc` installs `hailo_dataflow_compiler-3.34.0-py3-none-linux_x86_64.whl` from the
  repository root. That wheel is a vendor file: it is git-ignored and must never be committed.
  The build fails without it.
- `rocm` and `ultralytics` pin torch, torchvision, torchaudio and triton to the ROCm 10.2.0
  builds (`TORCH_*`, `TRITON_VERSION` in the Dockerfile, `config/pip-constraints-rocm.txt`).
  Change all of them together. The gfx1151 kernels come from `amd-torch-device-gfx1151` and
  `amd-torchvision-device-gfx1151`, named explicitly. The `torch[gfx1151]` extras did not
  install them, and torch then fails with `hipErrorInvalidKernelFile`.
- `timm` needs torch and torchvision, so it goes only in the `ultralytics` image. `hailodfc`
  has no torch, and installing timm there would pull PyPI's CUDA build.
- `hailodfc` installs `onnxslim` with the compiler wheel, pinning `onnx==1.16.0`, and runs
  `pip check`. `onnxslim` depends on an unpinned `onnx`, so it must not be installed alone.
- `hailo` is arm64 only and built on `debian:trixie-slim` (the Raspberry Pi OS release
  its Hailo packages are built for, trixie). `run.sh` refuses it on amd64 and on any host whose
  device-tree model is not a Raspberry Pi 5.
- Use the existing `DOCKER_PLATFORM` name. Do not add another variable for the same thing.

## Hailo and YOLO pipeline

Goal: train YOLO models on the Strix Halo (`ultralytics` image), compile them to `.hef`
with the Dataflow Compiler (`hailodfc` image), and run them on a Raspberry Pi 5 (`hailo`
image) with its Hailo-8.

- **Target hardware:** the Pi's accelerator is a Hailo-8 (`hailortcli fw-control identify`
  reports `Board Name: Hailo-8`, `Device Architecture: HAILO8`). Compile with
  `hw_arch="hailo8"`, not `hailo8l`.
- **Runtime versions:** the Pi has HailoRT 4.23.0 (`hailortcli --version`) and firmware
  4.23.0. The compiler in the `hailodfc` image is 3.34.0. Whether 3.34.0 pairs with HailoRT
  4.23 is not confirmed. The first end-to-end test is to compile a small model and load the
  `.hef` on the Pi.
- **Compiler dependencies** (from the wheel's metadata): TensorFlow 2.18.0 (with Keras 3.5.0
  and tensorflow-probability 0.20.1), JAX 0.5.3, ONNX 1.16.0, onnxruntime 1.18.0, onnxsim
  0.6.3 and onnx-tf. It pins `numpy==1.26.4`, `protobuf==3.20.3` and `onnx==1.16.0`. PyTorch
  is not a dependency, so `hailodfc` has no torch. Export runs in the `ultralytics` image
  (PyTorch to ONNX); compile runs in `hailodfc` on the `.onnx` file. Keep the two venvs
  separate, since their numpy and ONNX pins differ.
- **Compute:** the compiler's TensorFlow and JAX are standard CPU builds, so compile and
  quantization run on the CPU. Training dominates the pipeline time. Keep the calibration
  set small (a few hundred representative images) and time the first compile before
  deciding whether the GPU is worth adding to `hailodfc`. These are expectations, not
  measurements.
- **Open items:** confirm the DFC 3.34.0 and HailoRT 4.23 pairing; check which YOLO versions
  the Model Zoo supports for `hailo8`; validate the quantized `.hef` on held-out images on
  the Pi.

## Checks

- After editing `run.sh`, run `bash -n run.sh`.
- After editing `docker-bake.hcl`, check that it parses as HCL. Run `docker buildx bake --print`
  when Docker is available.
- Docker is not always available in the sandbox. Say so when a build was not run.

## Git

- Commit to the checked-out branch. Do not create or switch branches unless the user asks.
- Do not put a model name or identifier in commit messages, PR titles or bodies, code
  comments, or anything else pushed to the repository. This includes a `Co-Authored-By`
  trailer that names a model. Keep model names to chat replies only.
