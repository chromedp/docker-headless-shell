<div align="center">
  <img src="https://raw.githubusercontent.com/chromedp/logo/main/chromedp.svg" alt="chromedp logo" height="120">
</div>

<div align="center">
  <a href="https://hub.docker.com/r/chromedp/headless-shell" title="Docker Hub">Docker Hub</a> |
  <a href="#tags-and-versions" title="Tags and Versions">Tags and Versions</a> |
  <a href="#running" title="Running">Running</a> |
  <a href="#zombie-processes" title="Zombie processes">Zombie processes</a> |
  <a href="#building" title="Building">Building</a> |
  <a href="#reporting-problems" title="Reporting problems">Reporting problems</a>
</div>

<br/>

The [headless-shell][headless-shell] project provides a multi-arch container
image, [`docker.io/chromedp/headless-shell`][docker-headless-shell], containing
Chrome's `headless-shell` -- a slimmed down version of Chrome that is useful
for driving, profiling, or testing web pages.

[![Docker Image Version][docker-version-status]][docker-hub]
[![Discord Discussion][discord-status]][discord]

This image has been created for the Go [`chromedp` package][chromedp], which
provides a simple and easy to use API for driving browsers compatible with the
[Chrome Debugging Protocol][devtools-protocol], but can be used with library or
application that supports the Chrome Debugging Protocol.

The version of `headless-shell` contained in the [`docker.io/chromedp/headless-shell`][docker-headless-shell]
has been modified from the original Chromium source tree, to report the same
user agent as Chrome, and has had other minor modifications made to it in order
to make it better suited for use in an embedded context.

## Tags and Versions

Multi-arch images for Chrome's `stable`, `beta`, and `dev` channels are pushed
daily to the [`docker.io/chromedp/headless-shell`][docker-headless-shell]
repository.

The image can be used via the `stable`, `beta`, or `dev` floating tags, or via
a specific version tag:

```sh
# pull latest stable
$ podman pull docker.io/chromedp/headless-shell:latest

# pull specific version
$ podman pull docker.io/chromedp/headless-shell:123.0.6312.86

# pull beta
$ podman pull docker.io/chromedp/headless-shell:beta

# pull dev
$ podman pull docker.io/chromedp/headless-shell:dev
```

## Running

The `headless-shell` container can be used in the usual way:

```sh
# run
$ podman run -d -p 9222:9222 --rm --name headless-shell docker.io/chromedp/headless-shell

# if headless-shell is crashing with a BUS_ADRERR error, pass a larger shm-size:
$ podman run -d -p 9222:9222 --rm --name headless-shell --shm-size 2G docker.io/chromedp/headless-shell

# run as an unprivileged user
$ podman run -d -p 9222:9222 --rm --name headless-shell --user nobody docker.io/chromedp/headless-shell

# pass extra flags to headless-shell after the image name
$ podman run -d -p 9222:9222 --rm --name headless-shell docker.io/chromedp/headless-shell --window-size=1920,1080
```

Do not replace the entrypoint, `/headless-shell/run.sh`. `headless-shell`
listens only on `127.0.0.1` in the container, on port 9223, and ignores
`--remote-debugging-address`. `run.sh` starts `socat`, which accepts
connections on port 9222 over IPv6 and IPv4, and forwards them to port 9223.
Without `run.sh`, the published port cannot reach `headless-shell`.

## Zombie processes

When using `docker.io/chromedp/headless-shell` (either directly or as a base
image), you could experience zombie processes problem. To reap zombie
processes, use `podman run`'s `--init` arg:

```sh
$ podman run -d -p <PORT>:<PORT> --name <your-program> --init <your-image>
```

If running Docker older than 1.13.0, use [`dumb-init`][dumb-init] or
[`tini`][tini] on your `Dockerfile`'s `ENTRYPOINT`

```Dockerfile
FROM docker.io/chromedp/headless-shell:latest
...
# Install dumb-init or tini
RUN apt install dumb-init
# or RUN apt install tini
...
ENTRYPOINT ["dumb-init", "--"]
# or ENTRYPOINT ["tini", "--"]
CMD ["/path/to/your/program"]
```

## Building

`headless-shell` is built nightly on an Arch Linux host by the scripts in this
repository (see [Chromium's Linux build instructions][building-linux] and the
[headless README][building-headless]). The build runs directly on the host, and
only the resulting binaries are packaged into the container image.

### Host packages

Install the following with `yay -S`:

```sh
$ yay -S --needed \
    base-devel git git-lfs python perl curl jq go bzip2 \
    aarch64-linux-gnu-binutils gperf \
    buildah podman qemu-user-static qemu-user-static-binfmt
```

- `git`, `git-lfs`, `python` and `perl` are used by the scripts, `gclient` and
  the Chromium build. `git-lfs` is required: Chromium's `third_party/litert`
  contains Git LFS files, and `gclient sync` fails without it
- `base-devel` provides the build tools used by the scripts and Chromium's
  build (`binutils`, `bison`, `flex`, `patch`, `file`, and so on). `strip` from
  `binutils` is used on the amd64 binary
- `curl`, `jq` and `bzip2` are used by the scripts to verify and package the
  build
- `aarch64-linux-gnu-binutils` provides `aarch64-linux-gnu-strip`, used on the
  arm64 binary
- `gperf`, along with `bison` and `flex`, is a build tool named in Chromium's
  `build/install-build-deps.py`. The remaining packages there are for
  packaging, tests and distro libraries, and are not needed, as Chromium's
  toolchain and sysroots are downloaded by `gclient`
- `buildah`, `podman`, `qemu-user-static` and `qemu-user-static-binfmt` are
  used to build and push the multi-arch container images
- `go` is needed to install `verhist`, which is not packaged:

  ```sh
  $ go install github.com/chromedp/verhist/cmd/verhist@latest
  ```

  and it must be on the `PATH` of the user running the build

### Running the build

```sh
# enable lingering and the timers
$ sudo loginctl enable-linger $USER
$ ./install.sh
$ systemctl enable --now --user headless-shell.timer

# run a build by hand, see all options with --help
$ ./build.sh --help
$ ./build.sh --channel stable --target amd64

# follow a build
$ journalctl --user -fu headless-shell.service
```

Pushing requires a registry token in `~/.config/headless-shell/token`.

### Failure notifications

If a build fails, `headless-shell.service` starts `headless-shell-failure.service`
(via `OnFailure=`), which runs `notify.sh` to post a message, with the tail of the
build log, to a Discord channel. Create a [webhook][discord-webhooks] for the
channel and store its URL in `~/.config/headless-shell/discord-webhook`:

```sh
$ install -m 600 /dev/null ~/.config/headless-shell/discord-webhook
$ $EDITOR ~/.config/headless-shell/discord-webhook

# test the notification
$ ./notify.sh --unit headless-shell.service
```

## Reporting problems

This repository does not accept issues or pull requests. If you have a problem
with the `headless-shell` image, start a discussion in
[`chromedp/chromedp`][chromedp-discussions]. Give the image tag, the
`headless-shell` version, the command that starts the container, and the error.

[headless-shell]: https://github.com/chromedp/docker-headless-shell
[docker-headless-shell]: https://hub.docker.com/r/chromedp/headless-shell/tags
[devtools-protocol]: https://chromedevtools.github.io/devtools-protocol/
[chromedp]: https://github.com/chromedp/chromedp
[chromedp-discussions]: https://github.com/chromedp/chromedp/discussions
[building-linux]: https://chromium.googlesource.com/chromium/src/+/main/docs/linux/build_instructions.md
[building-headless]: https://chromium.googlesource.com/chromium/src/+/main/headless/README.md
[discord-webhooks]: https://support.discord.com/hc/en-us/articles/228383668-Intro-to-Webhooks
[dumb-init]: https://github.com/Yelp/dumb-init
[tini]: https://github.com/krallin/tini

[docker-hub]: https://hub.docker.com/r/chromedp/headless-shell (Docker Hub)
[docker-version-status]: https://img.shields.io/docker/v/chromedp/headless-shell?sort=semver&label=image (Docker Image Version)
[discord]: https://discord.gg/WDWAgXwJqN "Discord Discussion"
[discord-status]: https://img.shields.io/discord/829150509658013727.svg?label=Discord&logo=Discord&colorB=7289da&style=flat-square "Discord Discussion"
