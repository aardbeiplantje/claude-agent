# claude-agent

Claude Code in a container, in independent images built from one Dockerfile:

| Image                  | Base                           | Adds                                   |
|------------------------|--------------------------------|-----------------------------------------|
| `claude-agent:rocm`    | `rocm/dev-ubuntu-24.04:10.2.0-full` (pinned by digest) | Everything `dev` has (Go, rtl-sdr, v4l-utils, ffmpeg, mpv, Node.js/npm, Playwright with Firefox, fonts, Perl auth modules, JSON::XS, WWW::Curl, qrencode, qemu-system-arm), Rust (rustup), libjpeg-turbo8, libjpeg-dev, libpng16-16t64 and libpng-dev, Python venv `~/venv` (torch/torchvision/torchaudio ROCm wheels from TheRock, pinned by `config/pip-constraints-rocm.txt` so no CUDA build can replace them; transformers, diffusers, accelerate, matplotlib, tensorboard, kagglehub, pybind11, pyarrow, soundfile, Pillow, numpy), Claude Code |
| `claude-agent:bash`    | `ubuntu:24.04`                 | Claude Code (basic: the general dev tools only) |
| `claude-agent:dev`     | `ubuntu:24.04`                 | Rust (rustup), Node.js LTS (npm), Go, rtl-sdr, v4l-utils, ffmpeg, mpv, qemu-system-arm (amd64 only), Playwright with Firefox, fonts, Perl auth modules (Net::SSLeay, Crypt::OpenSSL::RSA, Authen::PAM), JSON::XS, WWW::Curl, qrencode, Claude Code |
| `claude-agent:arduino` | `ubuntu:24.04`                 | arduino-cli, ESP32 core, usb_logger, Claude Code |
| `claude-agent:espidf`  | `ubuntu:24.04`                 | ESP-IDF v6.0.3 (`idf.py`, toolchains for `esp32` and `esp32s3`, cloned and installed at build time), Claude Code (amd64 only) |
| `claude-agent:android` | `ubuntu:24.04`                 | JDK 17, Android SDK (platform, build-tools, adb), Gradle, Claude Code |
| `claude-agent:hailo`   | `debian:trixie-slim`           | Raspberry Pi 5 + Hailo-8 runtime: HailoRT, TAPPAS, GStreamer, libcamera, Claude Code (arm64 only) |
| `claude-agent:hailodfc` | `rocm/dev-ubuntu-24.04:10.2.0-full` (pinned by digest) | Hailo Dataflow Compiler 3.34.0 (ONNX to `.hef`), from the vendor wheel in this directory (git-ignored), with onnxslim (onnx pinned to the compiler's 1.16.0) and Claude Code |
| `claude-agent:ultralytics` | `rocm` (`rocm-python` stage) | YOLO training on the ROCm GPU: ultralytics, timm, OpenCV, ONNX export tools (onnx, onnxsim, onnxslim), Claude Code |

Platforms: `rocm`, `espidf`, `android`, `hailodfc` and `ultralytics` are amd64 only. `hailo` is arm64 only. `bash`, `dev` and `arduino` build for amd64 and arm64. A build uses the host's architecture (`DOCKER_PLATFORM` overrides it), so an arm64 machine builds only arm64 images and an amd64 machine only amd64 ones.

None depends on the others. All include python3 (pip, venv, pipx, `python` alias), perl, lua 5.4 / luajit (luarocks), gcc/g++, clang (clang-format, clang-tidy, lld), cmake, ninja, make, autotools, ccache, bear, gdb, valgrind, strace, common -dev libraries (openssl, zlib, ffi, sqlite), ripgrep, fd, shellcheck, shfmt, git-lfs and basic network tools. The `rocm` and `dev` images both have Rust (`rustc`, `cargo`, `clippy`, `rustfmt`, stable via rustup), Go, rtl-sdr, v4l-utils, ffmpeg and mpv (Ubuntu packages), Node.js/npm (official tarball), and Playwright with Firefox, and qemu-system-arm on amd64 only (not installed on arm64). `ultralytics` builds on the `rocm` Python stage, so it does not get the dev tools. Both run as a non-root user that matches your host
UID/GID, so files they write in your workspace stay yours.

## Usage

```sh
cd ~/rocm-hip.git
~/claude-agent/run.sh             # claude in the ROCm image (builds it on first run)
~/claude-agent/run.sh --bash      # claude in the basic image (general dev tools, no Rust/Node/Go)
~/claude-agent/run.sh --dev       # claude in the full dev image (Rust, Node.js, Go, rtl-sdr, qemu-system-arm)
~/claude-agent/run.sh --arduino   # claude in the arduino image
~/claude-agent/run.sh --espidf    # claude in the ESP-IDF image (amd64)
~/claude-agent/run.sh --android   # claude in the android image
~/claude-agent/run.sh --web       # same as --dev (the dev image has the web UI tools)
~/claude-agent/run.sh --hailodfc    # claude in the Hailo Dataflow Compiler image (amd64; needs the wheel here)
~/claude-agent/run.sh --ultralytics # claude in the YOLO training image (ROCm GPU, amd64)
```

- The current directory is mounted at `/work/<dirname>` (a trailing `.git` is dropped).
- `--rocm` (default), `--bash`, `--dev`, `--arduino`, `--espidf`, `--android`, `--hailo`, `--hailodfc` or `--ultralytics` selects the image. `--web` is an alias for `--dev`.
- `--build` rebuilds the selected image, reusing the build cache.
- `--update` pulls a fresh base image and reinstalls the latest Claude Code. If the base didn't change, only the Claude Code layer is rebuilt. `run.sh` sets `DISABLE_AUTOUPDATER=1` in every container, so Claude Code's own updater is off and the version is whatever the image was built with.
- After those options, arguments starting with `-` go to `claude` (`./run.sh --continue`). Anything else runs as a command (`./run.sh --arduino bash`).

### Options

All options come before the arguments above and can be given in any order. Defaults are for when neither the flag nor its environment variable is set.

| Option | Effect |
|--------|--------|
| `--build` / `--update` | Rebuild the image (cache kept) / pull a fresh base, reinstall Claude Code, rebuild |
| `--ssh-agent` / `--no-ssh-agent` | Share your ssh-agent (default: shared) |
| `--serial` / `--no-serial` | Allow USB serial boards (default: on for `--arduino` and `--espidf`) |
| `--usb` / `--no-usb` | Allow USB power meters (default: off) |
| `--rtlsdr` / `--no-rtlsdr` | Allow RTL-SDR dongles (default: off; implies `--usb`) |
| `--nrf-sniffer` / `--no-nrf-sniffer` | Allow nRF52840 dongles (default: off; implies `--usb`) |
| `--ev3` / `--no-ev3` | Allow a LEGO EV3 brick (`/dev/ev3`) and mount the host's `/media/$USER` for its UF2 drive (default: off) |
| `--bluetooth` / `--no-bluetooth` | Bluetooth HCI access with host networking (default: on for `--dev` and `--arduino`) |
| `--camera` / `--no-camera` | Pass the camera nodes for libcamera (default: on for `--hailo`) |
| `--port N` | Publish container port N on `127.0.0.1`; repeatable. Not usable with `--hailo`, or with Bluetooth on (see below) |
| `--restart POLICY` | Keep the container across reboots: `no`, `always`, `unless-stopped`, `on-failure[:N]`. Runs detached (`-d`), without `--rm` |
| `--force` | Replace the existing container of this project with the one started now. `~/.claude` and the workspace are kept |

`--port` and Bluetooth conflict: Bluetooth uses host networking, and Docker refuses `-p` with it, so `run.sh --dev --port 8080` (Bluetooth on by default) fails. Use `--no-bluetooth` (or `BLUETOOTH=0`) with `--port`. This hasn't been tested on a Docker host.

Every container is named after its project (`NAME`), so only one runs per project directory; `--force` replaces it.

## Building

The build is defined in `docker-bake.hcl`. `run.sh` builds the image it needs, or run bake directly:

```sh
export AGENT_UID=$(id -u) AGENT_GID=$(id -g)
docker buildx bake                                   # all images ("local" group), into your local images
docker buildx bake rocm                              # just one
CLAUDE_REFRESH=$(date +%s) docker buildx bake --pull # fresh bases + latest Claude Code
DOCKER_PLATFORM=linux/arm64 docker buildx bake bash dev arduino   # arm64 set (see Platform below)
docker buildx bake --print                           # show the resolved config
```

Overridable variables: `DOCKER_PLATFORM` (`linux/amd64` in bake; `run.sh` uses the host's), `IMAGE_REPO`, `ROCM_IMAGE`, `UBUNTU_IMAGE`, `AGENT_USER`,
`AGENT_UID`, `AGENT_GID`, `CLAUDE_REFRESH`, `ARDUINO_CLI_VERSION`, `ARDUINO_BOARD_URLS`,
`TORCH_INDEX`, `TORCH_VERSION`, `TORCHVISION_VERSION` and `TORCHAUDIO_VERSION` and `TRITON_VERSION` (the rocm
and ultralytics images' ROCm 10.2.0 wheels, from `TORCH_INDEX`; change them together with
`config/pip-constraints-rocm.txt`),
`ARDUINO_CORES` (e.g. `"esp32:esp32 arduino:avr"`), `ESP_IDF_VERSION` (the ESP-IDF
release tag, e.g. `v6.0.3`) and `ESP_IDF_TARGETS` (chips whose toolchains are installed,
comma-separated, default `esp32,esp32s3`), `USB_METER_VERSION` (the
`usb-multimeter` release on PyPI), and for the android image `ANDROID_CMDLINE_TOOLS` (the
build number in the command-line tools zip), `ANDROID_PLATFORM`, `ANDROID_BUILD_TOOLS` and
`GRADLE_VERSION`. Set
`ROCM_IMAGE=rocm/dev-ubuntu-24.04@sha256:...` (or a ROCm version tag) to pin the base.

Both `run.sh` and a plain `docker buildx bake` use your active builder (`BUILDER=<name>`
overrides it for `run.sh`), so they share one build cache. Plain `bake` builds with UID/GID 1000
unless `AGENT_UID`/`AGENT_GID` are exported; if your ids differ, export them in your shell
profile, or the two will build separate user layers.

**Platform:** `DOCKER_PLATFORM` picks the architecture for both `run.sh` and plain `bake`:
`linux/amd64` (bake's default) or `linux/arm64`. When it is unset, `run.sh` uses the host's
architecture, and plain `bake` builds amd64. It is an environment variable, so one setting covers
every project on that machine. On a Raspberry Pi 5 (or any arm64 machine), put
`export DOCKER_PLATFORM=linux/arm64` in your shell profile, then `docker buildx bake --pull bash`
builds the arm64 image. To use a different platform for one project only, set it with direnv
(`.envrc`) or on the command line. Building arm64 on an amd64 host needs binfmt/qemu and is slow.
`rocm`, `espidf`, `android`, `hailodfc` and `ultralytics` are amd64 only, `hailo` is arm64 only, and `run.sh` refuses them on the other architecture.

With a `docker-container` builder, every build exports the image as a tarball and loads it
into Docker, and the builder keeps its own cache that BuildKit garbage-collects. The ROCm
base is tens of GB, so with the default GC limits the cache can be evicted between builds.
Either raise the builder's GC limits (`buildkitd.toml`), or build with the `default` builder
(docker driver), which builds straight into the local image store with no export step:

```sh
docker buildx bake --builder default
```

## What `run.sh` sets up

- **Hailo image:** `/dev/hailo0` is passed through with its group, and the container gets `IPC_LOCK` and `SYS_PTRACE`, unconfined seccomp, host network and IPC, and `--shm-size=8g`. Host network means `--port` is refused with `--hailo`. These were passed by hand through `DOCKER_ARGS` before. Drop the isolation by changing `run.sh` if you don't want it.
- **ROCm and ultralytics images:** `/dev/kfd` and `/dev/dri/*` are passed through, and the groups that own them on your host are added automatically. It keeps the ROCm flags from the old `docker run`: `--ipc=host`, unconfined seccomp, unlimited memlock and a large stack.
- **Serial boards** (default for `--arduino` and `--espidf`, opt-in with `--serial` for ROCm): a device cgroup rule allows all `ttyUSB*` (major 188) and `ttyACM*` (major 166) devices, and the entrypoint creates `/dev/ttyUSB0..7` and `/dev/ttyACM0..7` (group `dialout`) inside the container. Boards plugged in, or renumbered after a reset, while the container runs work without a restart. Nothing from the host's `/dev` is mounted. The nodes always exist, so use `arduino-cli board list` (which reads `/sys`) to see what's actually connected. A node with no board behind it fails to open with "No such device or address". `/dev/serial/by-id` doesn't exist (no udev). Turn it off with `--no-serial` or `SERIAL=0`.
- **USB power meters** (opt-in with `--usb` or `USB=1`, any image): a device cgroup rule allows USB char major 189, and the entrypoint mknods `/dev/bus/usb/<bus>/<dev>` for each supported meter, owned by the container's `dialout` group, the same way it makes the serial nodes. Nothing from the host's `/dev` is mounted. A meter replugged while the container runs needs `usb-meter-nodes` run again. The rule lets the container open every USB device on the host, which is why it's opt-in. See [USB power meters](#usb-power-meters-jt-um120-fnirsi).
- **RTL-SDR dongles** (opt-in with `--rtlsdr` or `RTLSDR=1`, any image; the tools are installed in `--dev` and `--arduino`): this implies `--usb`, and adds the RTL2832U IDs (`0bda:2838` NESDR SMArt, `0bda:2832` NESDR) to the list `usb-meter-nodes` creates nodes for. Use `rtl_test` or `rtl_sdr` in the container to check it. The host's `dvb_usb_rtl28xxu` kernel driver may claim the dongle first; librtlsdr detaches it from inside the container, and if that fails, blacklist the module on the host with `/etc/modprobe.d/rtlsdr.conf` (`blacklist dvb_usb_rtl28xxu`). Override the IDs with `RTLSDR_IDS="vid:pid ..."`.
- **nRF52840 sniffer dongle** (opt-in with `--nrf-sniffer` or `NRF_SNIFFER=1`, arduino image): implies `--usb`, and adds the Nordic dongle IDs `1915:521f` (DFU bootloader) and `1915:522a` (running sniffer firmware) to the list `usb-meter-nodes` creates nodes for. The arduino image has Nordic's `nrfutil` (pinned by sha256, then self-upgraded to the latest release) in `~/.local/bin`, with the `device` (2.17.5) command and the latest `ble-sniffer` command, installed at build time. The sniffer firmware (4.1.1) comes with `ble-sniffer`, under `~/.nrfutil/share/nrfutil-ble-sniffer/firmware/` in the container. Once it runs, the dongle appears as `/dev/ttyACM*`, which `--serial` already allows. Override the bootloader ID with `NRF_IDS="vid:pid ..."`.

  The dongle already runs the sniffer firmware (it enumerates as `1915:522a`), so flashing is only needed to re-flash it. If you do, it needs the bootloader ID `1915:521f` visible:

  ```sh
  nrfutil device list
  nrfutil device program --traits nordicDfu \
      --firmware ~/.nrfutil/share/nrfutil-ble-sniffer/firmware/sniffer_nrf52840dongle_nrf52840_4.1.1.zip
  ```

  Sniff BLE into a pcap file in the current directory, then read it with `tshark` (installed in the arduino image):

  ```sh
  nrfutil ble-sniffer sniff --port /dev/ttyACM0
  tshark -r <capture>.pcap
  ```

  Not tested on hardware yet.
- **LEGO EV3** (opt-in with `--ev3` or `EV3=1`, any image): the brick (`0694:0005`) is a HID device. A device cgroup rule allows the hidraw char major, which the kernel assigns at boot, so `run.sh` reads it from the host's `/proc/devices`. The entrypoint then mknods `/dev/hidrawN` for the brick only (group `plugdev`, mode 0660), with a stable `/dev/ev3` symlink. A background loop runs `hidraw-nodes` every 2 s, so replugging the brick, or plugging it in after start, works without a restart. The loop also removes nodes whose device is gone, since hidraw numbers are reused. Nothing from the host's `/dev` is mounted, and the host needs no udev rule for the container. The rule lets the container open every hidraw device on the host, keyboards included, which is why it's opt-in; only the brick gets a node, but the agent has sudo. Override the IDs with `EV3_IDS="vid:pid ..."`.
  The UF2 drive (MakeCode) is not passed as a block device: mounting it in the container would need `CAP_SYS_ADMIN`, and writing it raw would clash with the host's own mount of the same FAT. Let the host mount it (udisks mounts it as your user), and `run.sh` bind-mounts the host's `/media/$USER` at `/media/host` with `rslave` propagation, so a drive mounted after start shows up there. A UF2 drop test is `cp prog.uf2 /media/host/<LABEL>/ && sync`. Set `EV3_MEDIA` to another host directory, or empty to skip the mount. `run.sh` warns when the directory doesn't exist, which is the case on a host that has never mounted a drive.
- **Bluetooth** (on by default for `--dev` and `--arduino`; `--bluetooth` or `BLUETOOTH=1` for any image, `--no-bluetooth` or `BLUETOOTH=0` to turn it off): HCI adapters such as `hci0` exist only in the host's network namespace, so the container runs with `--network host`. That drops its network isolation. It also gets `NET_ADMIN` and `NET_RAW` for raw HCI sockets, `seccomp=unconfined` in case Docker's default profile blocks `AF_BLUETOOTH`, and the `bluetooth` group (GID 109 on the machine this was written on; `run.sh` hard-codes it, so check yours with `getent group bluetooth`). `bluetoothd` must run on the host, and the host needs its Bluetooth firmware: on Ubuntu that's the `linux-firmware` package, and without it the adapter (for example an MT7925) binds but never comes up. `run.sh` warns at start when no controller is up, and says where to look (`btmgmt info`, `dmesg`). Because of host networking, `--port` can't be used with Bluetooth on (see [Options](#options)).
- **Proxy** (any image, whenever the variables are set): `ALL_PROXY`, `HTTP_PROXY`, `HTTPS_PROXY`, `NO_PROXY` and their lowercase forms are passed into the container, so `curl`, `pip` and `apt` (through `http_proxy`/`https_proxy`) use them. The same values go into the image build as build args, so `apt-get` and `pip` inside the Dockerfile use the proxy too. The build reads them from your environment, not from `run.sh` flags. A proxy on `127.0.0.1` or `localhost` is rewritten to `host.docker.internal` for the container, which `run.sh` maps to the host (not with `--network host`, from `--bluetooth` or `--hailo`, where it's left as is). `apt` only reads the lowercase `http_proxy` and `https_proxy`: when `ALL_PROXY` is an `http://` or `https://` proxy and those are unset, they take its value (both for the build and the container). A `socks5://` proxy isn't used for them, since apt can't use SOCKS; set `http_proxy`/`https_proxy` yourself for that case. Build args stay in the image history, so don't put credentials in the URL.
- **Cameras** (`--camera` or `CAMERA=1`; on by default for `--hailo`): passes `/dev/video*`, `/dev/media*`, `/dev/v4l-subdev*` and `/dev/dma_heap/*`, and mounts the host's `/run/udev` read-only, since libcamera reads camera properties from the udev database there. Set `CAMERA_DEBUG=1` to turn on libcamera's log when a camera isn't found.
- **Both:** Claude's login and settings persist in the shared Docker volume `claude-agent-claude` (`CLAUDE_CONFIG_DIR=/home/agent/.claude`), so you log in once. That includes `settings.json`, so permissions you save as user settings with `/permissions` stick across runs (project-level ones go to `.claude/` in the workspace, which is your own directory). Set `CLAUDE_VOLUME=$HOME/.claude-agent` (an absolute path) to use a host directory instead, so you can edit the settings from the host. `/tmp` and `/var/tmp` are tmpfs. Your `~/.gitconfig` is mounted read-only if present, and `ANTHROPIC_API_KEY` is passed through if set.
- **ssh-agent:** if `SSH_AUTH_SOCK` is set, the agent's socket is mounted (not your keys), so `git` and `ssh` inside can use your keys. `GIT_SSH_COMMAND` is set to `ssh -o StrictHostKeyChecking=accept-new` (override by exporting your own) so new hosts are accepted without a prompt (a changed host key still fails). Your host `known_hosts` is deliberately not mounted, because one stale entry there would block every push; set `SSH_KNOWN_HOSTS=1` to mount it read-only anyway. Turn it off with `--no-ssh-agent` or `SSH_AGENT=0`. This is Linux-only: on Docker Desktop for Mac the host socket path can't be mounted.

The user has passwordless `sudo` inside the containers.

## Configuration

| Variable        | Default                                 |
|-----------------|-----------------------------------------|
| `WORKSPACE`     | `$PWD`                                  |
| `IMAGE_REPO`    | `claude-agent`                          |
| `IMAGE`         | `$IMAGE_REPO:rocm`, `:bash`, `:dev`, `:arduino`, `:espidf`, `:android`, `:hailo`, `:hailodfc`, `:ultralytics` |
| `TZ`            | this host's timezone (from `TZ`, `/etc/localtime` or `/etc/timezone`); passed into the container so its clock matches the host |
| `DOCKER_PLATFORM` | this host's `linux/amd64` or `linux/arm64` (`rocm`, `espidf`, `android`, `hailodfc` and `ultralytics` refuse arm64; `hailo` refuses amd64) |
| `PORTS`         | none (space-separated ports to publish on `127.0.0.1`; `--port N` does one) |
| `NAME`          | `claude-agent-<workspace>`              |
| `CLAUDE_VOLUME` | `claude-agent-claude`                   |
| `AGENT_USER`    | `agent`                                 |
| `SSH_AGENT`     | `1` (share `$SSH_AUTH_SOCK`)            |
| `SSH_KNOWN_HOSTS` | `0` (`1` mounts your known_hosts)     |
| `SERIAL`        | `1` for arduino and espidf, `0` for rocm |
| `SERIAL_MAX`    | `8` nodes per serial type               |
| `USB`           | `0` (`1` allows USB power meters)       |
| `BLUETOOTH`     | `1` for dev and arduino, `0` otherwise (`1` gives Bluetooth access with host networking) |
| `CAMERA`        | `1` for hailo, `0` otherwise (`1` passes the camera nodes) |
| `CAMERA_DEBUG`  | `0` (`1` turns on libcamera's log)      |
| `RTLSDR`        | `0` (`1` allows RTL-SDR dongles; implies `USB`) |
| `RTLSDR_IDS`    | `0bda:2838 0bda:2832` (RTL2832U vid:pid list) |
| `NRF_SNIFFER`   | `0` (`1` allows nRF52840 dongles; implies `USB`) |
| `NRF_IDS`       | `1915:521f 1915:522a` (nRF52840 bootloader and sniffer vid:pid list) |
| `EV3`           | `0` (`1` allows a LEGO EV3 brick)       |
| `EV3_IDS`       | `0694:0005` (EV3 vid:pid list)          |
| `ALL_PROXY`, `HTTP_PROXY`, `HTTPS_PROXY`, `NO_PROXY` (and lowercase) | unset: no proxy (passed into the container and used for the image build) |
| `EV3_MEDIA`     | `/media/$USER` (host directory mounted at `/media/host`; empty: none) |
| `BUILDER`       | active buildx builder                   |
| `DOCKER_ARGS`   | extra `docker run` arguments            |

## Example: build and flash an ESP-IDF project

The espidf image is amd64 only. Serial boards are allowed by default, as for arduino:

```sh
./run.sh --espidf
idf.py set-target esp32s3        # in a project directory; the shell has export.sh sourced
idf.py build
idf.py -p /dev/ttyUSB0 flash monitor
```

## Example: compile and flash an ESP32 sketch

```sh
./run.sh --arduino arduino-cli compile --fqbn esp32:esp32:esp32 MySketch
./run.sh --arduino arduino-cli upload -p /dev/ttyUSB0 --fqbn esp32:esp32:esp32 MySketch
```

## USB power meters (JT-UM120, FNIRSI)

The arduino image has `usb_logger` from [rsfzi/JT-UM120-usb-power-data-logger](https://github.com/rsfzi/JT-UM120-usb-power-data-logger)
(PyPI `usb-multimeter`), for the JT-UM120 (`2e3c:5558`, the Joy-IT meter), FNIRSI FNB48, FNB48S, C1 and FNB58.
The meters are HID devices, not serial ports, so they need `--usb`:

```sh
./run.sh --arduino --usb
usb_logger device list
usb_logger device show --id 2e3c:5558
usb_logger log --id 2e3c:5558 --duration 60s -o power.csv
```

- **No host setup.** The container makes its own node for the meter, the same way it makes
  the serial ones, so the host's permissions on the device don't matter and the project's
  udev rule isn't needed. `usb-meter-nodes` finds each supported meter in `/sys` and mknods
  `/dev/bus/usb/<bus>/<dev>` (char 189, minor `(bus-1)*128 + (dev-1)`, group `dialout`). It
  runs at container start. After replugging a meter, run `usb-meter-nodes` again.
  `USB_METER_IDS` (read inside the container; `run.sh` doesn't pass it, so add it with `DOCKER_ARGS="-e USB_METER_IDS=vid:pid"`, one ID with no spaces) changes which meters it looks for.
- The kernel's `usb-storage` and `FAT` driver also claim the FNB58's mass-storage interface.
  That's the meter's built-in log (CFN format), not the data `usb_logger` reads, and it's
  unrelated to the container.
- Tested on one host with a JT-UM120 (`2e3c:5558`): after a container restart, `usb_logger
  device list`, `device show` and a 5-second `log` all work as the agent user, with no sudo.
  Only the JT-UM120 has been tried. The FNB48, FNB48S, C1 and FNB58 IDs are in the default
  list but untested. Other hosts and container runtimes (rootless Docker, podman) are untested
  too: they need device cgroup rules and `CAP_MKNOD`.

## Web UI development

The dev image has Node.js LTS (`node`, `npm`, `npx`), Playwright and Firefox. It has
no Chromium or WebKit. Firefox is Playwright's own build, in `/opt/ms-playwright`, and
the Playwright package is installed globally, so `require('playwright')` works from any
directory. Node.js and Playwright versions are pinned in `docker-bake.hcl` (`NODE_VERSION`,
`PLAYWRIGHT_VERSION`).

Claude can check a page by writing a short script that takes a screenshot at a given
size, or by reading the DOM and console. Save screenshots in the workspace or in
`/tmp`, not in the image. Example:

```js
const { firefox } = require('playwright');
(async () => {
  const browser = await firefox.launch();
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
  await page.goto('http://127.0.0.1:5173');
  await page.screenshot({ path: 'mobile.png', fullPage: true });
  await browser.close();
})();
```

To open a dev server from the host, publish its port and have it listen on `0.0.0.0`:

```sh
./run.sh --dev --port 5173              # or PORTS="5173 8080" ./run.sh --dev
npm run dev -- --host 0.0.0.0           # Vite; other servers have a similar flag
```

The dev image sets `--shm-size=1g`, since Firefox needs more than Docker's 64 MB
default `/dev/shm`. The ports are bound to `127.0.0.1` on the host only.

Claude Code can also drive Firefox with the Playwright MCP server. It isn't set up
in the image, since the `~/.claude` volume holds the MCP config. To add it once:
`claude mcp add playwright -- npx -y @playwright/mcp@latest --browser firefox`.

## Hailo compile and YOLO training

The `ultralytics` image trains YOLO models on the ROCm GPU. The `hailodfc` image
(amd64 only) compiles an exported ONNX model to a Hailo `.hef` for the Hailo-8 on a
Raspberry Pi 5, which runs the `hailo` image. The `hailodfc` image needs the vendor wheel
`hailo_dataflow_compiler-3.34.0-py3-none-linux_x86_64.whl` in this directory. It is
git-ignored and must not be committed. `run.sh --hailodfc` refuses to start without it.

The chip target for the compiler is `hailo8` (the Hailo-8 on the Pi board).

## Android development

The android image has JDK 17, the Android SDK command-line tools with `android-35` and
build-tools `35.0.0` (set with `ANDROID_PLATFORM` and `ANDROID_BUILD_TOOLS`), `adb`, and
Gradle 8.14.6. The SDK lives in `~/android-sdk` and Gradle in `~/gradle-8.14.6`, both on
`PATH`, so `sdkmanager` can add platforms without root:

```sh
./run.sh --android
sdkmanager "platforms;android-36"       # any other platform, from inside the container
```

Phones aren't passed through over USB, so use wireless debugging: on the phone, enable
Developer options, then Wireless debugging, and use the IP and ports it shows:

```sh
adb pair 192.168.1.50:37123             # pairing code from the phone
adb connect 192.168.1.50:41234          # the connect port, which differs from the pairing port
adb devices
```

The container is on Docker's bridge network, so the phone has to be on a network the host
can reach. `adb`'s mDNS discovery doesn't work from a bridge network, so use the IP and port.

## Possible future: custom 2.4 GHz protocols on the nRF52840

Not added yet. The nRF52840 radio can run a custom protocol on the 2.4 GHz band, using
GFSK at 1 or 2 Mbps, with packet format, addressing and channel set chosen in firmware.
Nordic's Enhanced ShockBurst library (in the nRF5 and nRF Connect SDKs) gives ACKs and
retries. The limits are fixed GFSK modulation (no OFDM or DSSS), one channel at a time,
and national transmit power and duty-cycle rules for the 2.4 GHz ISM band. Firmware is
flashed with a signing key via `nrfutil`, and the SDK toolchain would go in a separate
image.
