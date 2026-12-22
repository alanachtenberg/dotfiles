# Manual Application Installations (Linux)

Some applications cannot be installed cleanly via Homebrew on Linux or standard system repositories (`dnf` / `apt`), or require manual setup. This document covers instructions for those tools on Linux.

---

## 1. JetBrains Toolbox
JetBrains Toolbox is not packaged in official Fedora (`dnf`), Debian/Ubuntu (`apt`), or Linuxbrew repositories.

Please refer to the official JetBrains documentation for the latest installation instructions and prerequisites (including FUSE requirements — e.g. `sudo dnf install -y fuse-libs` on Fedora if needed):
👉 **[JetBrains Toolbox App Installation Guide](https://www.jetbrains.com/help/toolbox-app/installation.html)**

1. Download the official Linux archive from [JetBrains Toolbox](https://www.jetbrains.com/toolbox-app/).
2. Follow the instructions in the link above to extract and run the application.
3. Sign in to your JetBrains account and install your preferred IDEs (IntelliJ IDEA, WebStorm, PyCharm, etc.).

---

## 2. Ghostty Terminal

`./scripts/install-linux-apps.sh` installs Ghostty automatically on Fedora (via COPR) and Ubuntu (via `apt` or PPA). On Debian it only tries the distribution package and skips the Ubuntu PPA. If you need to install it manually:

### Fedora (`dnf5` + COPR)
```bash
sudo dnf install -y 'dnf5-command(copr)'
sudo dnf copr enable -y scottames/ghostty
sudo dnf install -y ghostty
```

### Debian / Ubuntu
Ghostty is available in official `apt` repositories on Ubuntu 26.04 and newer (`sudo apt-get install -y ghostty`). On Ubuntu 24.04 LTS, Debian, or derivatives:

#### Option A: Community PPA (Ubuntu)
```bash
sudo add-apt-repository -y ppa:mkasberg/ghostty-ubuntu
sudo apt-get update
sudo apt-get install -y ghostty
```

#### Option B: Snap Store
```bash
sudo snap install ghostty --classic
```

#### Option C: Official Releases
Consult the [Ghostty Installation Documentation](https://ghostty.org/docs/install) for distribution packages and build instructions.

---

## 3. Remote access

Linux installs include [Herdr Core](https://herdr.dev/core/) (`hc`). To enable [Tailscale SSH](https://tailscale.com/kb/1193/tailscale-ssh), install with `--tailscale` and run `sudo tailscale up --ssh`.

For local Windows access to WSL, configure OpenSSH in WSL with `Port 2222` and `ListenAddress 127.0.0.1`. Connect from Windows using `ssh -p 2222 <linux-user>@127.0.0.1`.
