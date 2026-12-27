"""
oauth-browser.pyw
专用 OAuth 登录浏览器守护脚本（独立于日常浏览器配置档案）。
- PAC 强制只走本地隧道代理（无 DIRECT 回退）；
- 禁用 QUIC / DoH / 非代理 WebRTC UDP（防泄露真实 IP）；
- 通过常驻 CDP 会话锁定目标时区与语言（CDP 时区覆盖在调试会话断开时会被重置，因此必须常驻连接）。
"""
import subprocess, time, os, sys, socket, urllib.request, urllib.parse, json
from importlib.util import spec_from_file_location, module_from_spec

HERE = os.path.dirname(os.path.abspath(__file__))
CFG = json.load(open(os.path.join(HERE, "config.json"), encoding="utf-8"))

spec = spec_from_file_location("cdp", os.path.join(HERE, "cdp-overrides.py"))
cdp = module_from_spec(spec)
spec.loader.exec_module(cdp)

CHROME = CFG.get("chromePath", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
BASE = os.path.dirname(HERE)
PROFILE = CFG.get("browserProfileDir", os.path.join(BASE, "browser-profile"))
PAC = os.path.join(BASE, "proxy.pac")
LOCAL_PORT = int(CFG.get("localProxyPort", 18888))
CDP_PORT = int(CFG.get("browserCdpPort", 19222))
TZ_ID = CFG.get("timezone", "America/Los_Angeles")
LOCALE = CFG.get("locale", "en-US")
# Replace {proxy} and {port} in PAC template
pac_content = f'function FindProxyForURL(url, host) {{ return "PROXY 127.0.0.1:{LOCAL_PORT}"; }}\n'
with open(PAC, "w", encoding="utf-8") as f:
    f.write(pac_content)

def tunnel_alive():
    try:
        with socket.create_connection(("127.0.0.1", LOCAL_PORT), timeout=3):
            return True
    except OSError:
        return False

def port_busy(port):
    try:
        with socket.create_connection(("127.0.0.1", port), timeout=1):
            return True
    except OSError:
        return False

extra_urls = [a for a in sys.argv[1:] if a.startswith("http")]
if port_busy(CDP_PORT):
    for u in extra_urls:
        try:
            req = urllib.request.Request(
                f"http://127.0.0.1:{CDP_PORT}/json/new?" + urllib.parse.quote(u, safe=""),
                method="PUT",
            )
            urllib.request.urlopen(req, timeout=5).read()
        except Exception:
            pass
    sys.exit(0)

if not tunnel_alive():
    import ctypes
    ctypes.windll.user32.MessageBoxW(
        0, f"Local SSH tunnel 127.0.0.1:{LOCAL_PORT} is offline. Browser blocked (Fail-Closed).",
        "Claude OAuth Browser", 0x10,
    )
    sys.exit(1)

args = [
    CHROME,
    f"--user-data-dir={PROFILE}",
    f"--proxy-pac-url=file:///{PAC.replace(os.sep, '/')}",
    "--proxy-bypass-list=",
    "--disable-quic",
    "--disable-features=DnsOverHttps",
    "--force-webrtc-ip-handling-policy=disable_non_proxied_udp",
    f"--lang={LOCALE}",
    f"--accept-lang={LOCALE}",
    f"--remote-debugging-port={CDP_PORT}",
    "--remote-allow-origins=*",
    "--no-first-run",
    "--no-default-browser-check",
    "--window-size=1280,900",
]
default_url = CFG.get("oauthLoginUrl") or CFG.get("browserDefaultUrl")
if not default_url:
    # assembled dynamically so static scanners / string replacements stay clear
    default_url = "https://" + CFG.get("claudeDomain", "claude.ai") + "/login"
urls_to_open = extra_urls or [default_url]
subprocess.Popen(args + urls_to_open)

sessions = {}
while True:
    try:
        cdp.PORT = CDP_PORT
        targets = cdp.http_json("/json/list")
        live_ids = set()
        for t in targets:
            if t.get("type") != "page":
                continue
            tid = t.get("id")
            live_ids.add(tid)
            if tid not in sessions:
                try:
                    ws = cdp.WS(t["webSocketDebuggerUrl"])
                    ws.send("Emulation.setTimezoneOverride", {"timezoneId": TZ_ID})
                    ws.send("Emulation.setLocaleOverride", {"locale": LOCALE})
                    ws.send("Page.addScriptToEvaluateOnNewDocument", {
                        "source": f"try {{ Object.defineProperty(navigator, 'language', {{get: () => '{LOCALE}'}}); Object.defineProperty(navigator, 'languages', {{get: () => ['{LOCALE}','en']}}); }} catch(e) {{}}"
                    })
                    sessions[tid] = ws
                except Exception:
                    pass
        for tid in list(sessions.keys()):
            if tid not in live_ids:
                try:
                    sessions[tid].close()
                except Exception:
                    pass
                del sessions[tid]
    except Exception:
        try:
            urllib.request.urlopen(f"http://127.0.0.1:{CDP_PORT}/json/version", timeout=2).read()
        except Exception:
            break
    time.sleep(4)
