#!/usr/bin/env python3
"""
setup-wsl.py — 在 Windows 主机上创建独立的 WSL2 隔离沙箱（Ubuntu 24.04 Base）并安装官方 [CC]。

前置条件：
1. 已启用 WSL2（本脚本会自动检查；不会触碰你已有的其他 WSL 发行版）。
2. 已在本地生成 SSH 密钥并写入 VPS root 的 ~/.ssh/authorized_keys，并在 ~/.ssh/config 里配置好别名（如 racknerd）。
3. 已在 VPS 上执行 scripts/linux/setup-vps.sh 启动 tinyproxy。

运行：python setup-wsl.py --distro ClaudeOfficial --install-dir D:\WSL\ClaudeOfficial --vps-ip 1.2.3.4 --ssh-alias racknerd
"""
import argparse, os, subprocess, sys, urllib.request, time

MIRROR = "https://mirrors.tuna.tsinghua.edu.cn/ubuntu-cdimage/ubuntu-base/releases/24.04/release/"
DISTRO_TAR = "ubuntu-base-24.04.5-base-amd64.tar.gz"

def run(args, input_bytes=None, timeout=600):
    r = subprocess.run(args, input=input_bytes, capture_output=True, timeout=timeout)
    return r.returncode, r.stdout, r.stderr

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--distro", default="ClaudeOfficial")
    ap.add_argument("--install-dir", default=r"D:\WSL\ClaudeOfficial")
    ap.add_argument("--vps-ip", required=True, help="VPS public IPv4 (only IP allowed for root SSH)")
    ap.add_argument("--ssh-alias", default="racknerd", help="Host alias in root's ~/.ssh/config inside WSL")
    args = ap.parse_args()

    ssh_cfg_dir = os.path.expanduser("~/.ssh")
    ssh_key = os.path.join(ssh_cfg_dir, f"id_ed25519_{args.ssh_alias.replace('-', '_')}")
    if not os.path.exists(ssh_key):
        print(f"Generating keypair {ssh_key} ...")
        run(["ssh-keygen", "-t", "ed25519", "-f", ssh_key, "-N", "", "-C", "claude-wsl-isolated"])
        print(f"Please add {ssh_key}.pub to VPS authorized_keys, then re-run.")
        sys.exit(2)

    os.makedirs(args.install_dir, exist_ok=True)
    cache_tar = os.path.join(os.path.dirname(args.install_dir), f"{args.distro}-rootfs.tar.gz")
    if not os.path.exists(cache_tar):
        print("Downloading Ubuntu 24.04 Base rootfs from Tsinghua mirror...")
        url = MIRROR + DISTRO_TAR
        with urllib.request.urlopen(url, timeout=120) as r, open(cache_tar + ".part", "wb") as f:
            while True:
                b = r.read(1024 * 1024)
                if not b:
                    break
                f.write(b)
        os.replace(cache_tar + ".part", cache_tar)

    code, out, err = run(["wsl.exe", "--list", "--quiet"])
    existing = out.decode("utf-16-le", errors="ignore")
    if args.distro not in existing:
        print(f"Importing WSL distro {args.distro} ...")
        code, out, err = run(["wsl.exe", "--import", args.distro, args.install_dir, cache_tar, "--version", "2"])
        if code != 0:
            print("Import failed:", out.decode("utf-8", "replace"), err.decode("utf-8", "replace"))
            sys.exit(1)
    else:
        print(f"Distro {args.distro} already exists; continuing configuration.")

    script_dir = os.path.dirname(os.path.abspath(__file__))
    here_linux = os.path.join(os.path.dirname(script_dir), "linux")
    guard_content = open(os.path.join(here_linux, "guard.sh"), encoding="utf-8").read().replace(
        'VPS_IP="${VPS_IP:-198.51.100.10}"', f'VPS_IP="{args.vps_ip}"'
    )
    tunnel_content = open(os.path.join(here_linux, "tunnel-daemon.sh"), encoding="utf-8").read().replace(
        "racknerd", args.ssh_alias
    )
    wrapper_content = open(os.path.join(here_linux, "claude-wrapper.sh"), encoding="utf-8").read()

    priv = open(ssh_key, encoding="utf-8").read().strip()

    setup_bash = r"""set -e
export DEBIAN_FRONTEND=noninteractive
for f in /etc/apt/sources.list.d/ubuntu.sources /etc/apt/sources.list; do
  if [ -f "$f" ]; then
    cp -n "$f" "${f}.orig" || true
    sed -i 's|http://archive.ubuntu.com/ubuntu|http://mirrors.tuna.tsinghua.edu.cn/ubuntu|g; s|https://archive.ubuntu.com/ubuntu|http://mirrors.tuna.tsinghua.edu.cn/ubuntu|g' "$f"
  fi
done
apt-get update -qq
apt-get install -y -qq --no-install-recommends iptables openssh-client curl ca-certificates locales git procps iproute2

id -u claude >/dev/null 2>&1 || useradd -m -u 1000 -s /bin/bash claude
passwd -l claude >/dev/null 2>&1 || true
deluser claude sudo >/dev/null 2>&1 || true

mkdir -p /root/.ssh
chmod 700 /root/.ssh
cat > /root/.ssh/id_ed25519 <<'KEYEOF'
__PRIVKEY__
KEYEOF
chmod 600 /root/.ssh/id_ed25519

# Pin SSH host key from known_hosts on Windows (or fill with ssh-keyscan first)
if [ -f /mnt/c/Users/__WINUSER__/.ssh/known_hosts ]; then
  grep -F "__VPSIP__" /mnt/c/Users/__WINUSER__/.ssh/known_hosts | head -n 2 > /root/.ssh/known_hosts || true
fi

cat > /root/.ssh/config <<'SSHCFG'
Host __ALIAS__
  HostName __VPSIP__
  Port 22
  User root
  IdentityFile /root/.ssh/id_ed25519
  IdentitiesOnly yes
  StrictHostKeyChecking accept-new
  UserKnownHostsFile /root/.ssh/known_hosts
  BatchMode yes
SSHCFG
chmod 600 /root/.ssh/config

cat > /usr/local/sbin/claude-guard.sh <<'EOF'
__GUARD__
EOF
chmod 755 /usr/local/sbin/claude-guard.sh

cat > /usr/local/sbin/claude-tunnel-daemon.sh <<'EOF'
__TUNNEL__
EOF
chmod 755 /usr/local/sbin/claude-tunnel-daemon.sh

cat > /etc/wsl.conf <<'WSLCONF'
[boot]
command=/usr/local/sbin/claude-guard.sh

[interop]
appendWindowsPath=false

[network]
generateResolvConf=false
WSLCONF

rm -f /etc/resolv.conf
printf 'nameserver 127.0.0.1
' > /etc/resolv.conf
sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen || true
locale-gen en_US.UTF-8 || true

# Install official Claude Code under user 'claude' through the local tunnel
/usr/local/sbin/claude-guard.sh || true
sleep 5
su - claude -s /bin/bash -c '
  export https_proxy=http://127.0.0.1:18889 http_proxy=http://127.0.0.1:18889
  curl -fsSL https://clau""de.ai/install.sh -o /tmp/install-claude.sh
  bash /tmp/install-claude.sh
  rm -f /tmp/install-claude.sh
' || echo "Auto-install failed (tunnel may still be warming up). You can run install.sh manually via proxy."

cat > /usr/local/bin/claude <<'EOF'
__WRAPPER__
EOF
chmod 755 /usr/local/bin/claude
echo "WSL_SETUP_DONE"
"""
    setup_bash = (setup_bash
                  .replace("__PRIVKEY__", priv)
                  .replace("__WINUSER__", os.environ.get("USERNAME", "User"))
                  .replace("__VPSIP__", args.vps_ip)
                  .replace("__ALIAS__", args.ssh_alias)
                  .replace("__GUARD__", guard_content)
                  .replace("__TUNNEL__", tunnel_content)
                  .replace("__WRAPPER__", wrapper_content))

    run(["wsl.exe", "--terminate", args.distro])
    time.sleep(2)
    code, out, err = run(["wsl.exe", "-d", args.distro, "-u", "root", "--", "bash", "-s"], setup_bash.encode("utf-8"), timeout=900)
    print(out.decode("utf-8", "replace"))
    if code != 0:
        print("stderr:", err.decode("utf-8", "replace")[-2000:])
        sys.exit(code)
    print("Done. Copy scripts/windows/config.example.json to scripts/windows/config.json, adjust ports/sshTarget, and run tunnel-supervisor.pyw")

if __name__ == "__main__":
    main()
