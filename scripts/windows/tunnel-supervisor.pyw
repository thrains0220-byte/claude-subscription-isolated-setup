"""
tunnel-supervisor.pyw
通用 Windows 守护脚本（无窗口运行）：
1) 保持本机到 VPS tinyproxy 的 SSH 隧道 127.0.0.1:<LOCAL_PORT> 常驻（供 OAuth 浏览器使用）。
2) 保持 WSL2 隔离沙箱常驻，并定期巡检沙箱内的 iptables 断网熔断规则（防 Fail-Closed 失效）。

配置方式：编辑同目录的 config.json（参考 config.example.json）。
"""
import subprocess, time, os, json, socket, datetime

HERE = os.path.dirname(os.path.abspath(__file__))
CONFIG_PATH = os.environ.get("CLAUDE_ISOLATED_CONFIG", os.path.join(HERE, "config.json"))
with open(CONFIG_PATH, encoding="utf-8") as f:
    CFG = json.load(f)

BASE = os.path.dirname(HERE)
LOG_DIR = os.path.join(BASE, "logs")
STATE_DIR = os.path.join(BASE, "state")
os.makedirs(LOG_DIR, exist_ok=True)
os.makedirs(STATE_DIR, exist_ok=True)
LOG_FILE = os.path.join(LOG_DIR, "tunnel.log")
STATE_FILE = os.path.join(STATE_DIR, "tunnel.json")

SSH = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "System32", "OpenSSH", "ssh.exe")
WSL = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "System32", "wsl.exe")
TARGET = CFG.get("sshTarget", "racknerd")
LOCAL_PORT = int(CFG.get("localProxyPort", 18888))
VPS_PROXY_PORT = int(CFG.get("vpsProxyPort", 8888))
WSL_DISTRO = CFG.get("wslDistro", "ClaudeOfficial")
CREATE_NO_WINDOW = 0x08000000

def log(msg):
    try:
        if os.path.exists(LOG_FILE) and os.path.getsize(LOG_FILE) > 1024 * 1024:
            os.replace(LOG_FILE, LOG_FILE + ".1")
        with open(LOG_FILE, "a", encoding="utf-8") as f:
            f.write(f"[{datetime.datetime.now().isoformat(timespec='seconds')}] {msg}\n")
    except Exception:
        pass

def write_state(**kw):
    st = {}
    if os.path.exists(STATE_FILE):
        try:
            st = json.load(open(STATE_FILE, encoding="utf-8"))
        except Exception:
            pass
    st.update(kw)
    st["updatedAt"] = datetime.datetime.now().isoformat(timespec="seconds")
    tmp = STATE_FILE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(st, f, ensure_ascii=False, indent=2)
    os.replace(tmp, STATE_FILE)

def port_open(host, port, timeout=2.0):
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except OSError:
        return False

def ensure_vps_tinyproxy():
    try:
        subprocess.run(
            [SSH, "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", TARGET,
             "systemctl is-active --quiet tinyproxy || sudo -n systemctl start tinyproxy"],
            capture_output=True, timeout=30, creationflags=CREATE_NO_WINDOW,
        )
    except Exception as e:
        log(f"ensure tinyproxy err: {e}")

def start_local_tunnel():
    args = [
        SSH, "-N", "-T",
        "-o", "BatchMode=yes", "-o", "ExitOnForwardFailure=yes",
        "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=20", "-o", "ServerAliveCountMax=3",
        "-L", f"127.0.0.1:{LOCAL_PORT}:127.0.0.1:{VPS_PROXY_PORT}", TARGET,
    ]
    return subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, creationflags=CREATE_NO_WINDOW)

def start_wsl_keepalive():
    return subprocess.Popen([WSL, "-d", WSL_DISTRO, "-u", "root", "--", "sleep", "infinity"],
                            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, creationflags=CREATE_NO_WINDOW)

def kick_wsl_guard():
    try:
        subprocess.run([WSL, "-d", WSL_DISTRO, "-u", "root", "--", "timeout", "8",
                        "/usr/local/sbin/claude-guard.sh"],
                       capture_output=True, timeout=15, creationflags=CREATE_NO_WINDOW)
    except Exception as e:
        log(f"wsl guard kick err: {e}")

def main():
    log("combined supervisor started")
    t_child = None
    w_child = None
    ticks = 0
    ensure_vps_tinyproxy()
    while True:
        ticks += 1
        # 1) Keep WSL sandbox alive (otherwise closing last shell stops distro & tunnel)
        if w_child is None or w_child.poll() is not None:
            log("starting WSL keepalive session")
            w_child = start_wsl_keepalive()
            time.sleep(4)
            kick_wsl_guard()
        if ticks % 15 == 0:
            kick_wsl_guard()
        write_state(wsl_keepalive_pid=w_child.pid, wsl_running=(w_child.poll() is None))

        # 2) Keep Windows tunnel for browser alive
        if t_child is not None and t_child.poll() is not None:
            log(f"local tunnel exited rc={t_child.returncode}, restarting")
            t_child = None
            time.sleep(3)
        if t_child is None:
            if not port_open("127.0.0.1", LOCAL_PORT):
                t_child = start_local_tunnel()
            time.sleep(3)
        write_state(listening=port_open("127.0.0.1", LOCAL_PORT),
                    localTunnelPid=t_child.pid if t_child else None)
        time.sleep(3)

if __name__ == "__main__":
    main()
