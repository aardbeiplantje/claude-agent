# AGENTS.md

Notes for coding agents working on this repository. The policy that goes into the
containers is `config/claude-code/AGENTS.md`, a different file.

## Layout

- `Dockerfile`: one `base` stage, then the targets `rocm`, `bash` (basic), `dev` (full),
  `arduino`, `android`, `web`, `hailo`, `hailodfc` and `ultralytics`.
- `docker-bake.hcl`: build definitions. The `local` group is what `docker buildx bake` builds.
- `README.md`: user-facing docs for the images, `run.sh` flags and configuration. Update it
  with any change to images, flags or variables.
- `run.sh`: starts a container for the current directory. It builds the image first when it is
  missing or was built for the other architecture.
- `config/claude-code/`: copied to `/etc/claude-code/` in every image.

## Platform

- `DOCKER_PLATFORM` (environment variable) selects `linux/amd64` or `linux/arm64`. Bake
  defaults to amd64. `run.sh` defaults to the host's architecture.
- `rocm`, `android`, `hailodfc` and `ultralytics` are amd64 only. Do not give them an
  arm64 platform, and keep `run.sh` refusing arm64 for them. `run.sh --hailodfc` and
  `run.sh --ultralytics` start those images; `run.sh --hailodfc` also refuses to start
  without the wheel below.
- `hailodfc` installs `hailo_dataflow_compiler-3.34.0-py3-none-linux_x86_64.whl` from the
  repository root. That wheel is a vendor file: it is git-ignored and must never be committed.
  The build fails without it.
- `rocm` and `ultralytics` pin torch, torchvision, torchaudio and triton to the ROCm 10.2.0
  builds (`TORCH_*`, `TRITON_VERSION` in the Dockerfile, `config/pip-constraints-rocm.txt`).
  Change all of them together.
- `hailo` is arm64 only and built on `debian:trixie-slim` (the Raspberry Pi OS release
  its Hailo packages are built for, trixie). `run.sh` refuses it on amd64 and on any host whose
  device-tree model is not a Raspberry Pi 5.
- Use the existing `DOCKER_PLATFORM` name. Do not add another variable for the same thing.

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
