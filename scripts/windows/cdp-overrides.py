import json, socket, base64, os, struct, urllib.request, urllib.parse

HOST = "127.0.0.1"
PORT = 19222

def http_json(path):
    with urllib.request.urlopen(f"http://{HOST}:{PORT}{path}", timeout=3) as r:
        return json.loads(r.read().decode("utf-8"))

class WS:
    def __init__(self, ws_url):
        u = urllib.parse.urlparse(ws_url)
        self.sock = socket.create_connection((u.hostname, u.port), timeout=8)
        key = base64.b64encode(os.urandom(16)).decode()
        req = (f"GET {u.path} HTTP/1.1\r\nHost: {u.hostname}:{u.port}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
               f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n")
        self.sock.sendall(req.encode())
        buf = b""
        while b"\r\n\r\n" not in buf:
            chunk = self.sock.recv(4096)
            if not chunk: raise RuntimeError("ws handshake closed")
            buf += chunk
        self.buf = buf.split(b"\r\n\r\n", 1)[1]
        self.mid = 0

    def _read_exact(self, n):
        while len(self.buf) < n:
            c = self.sock.recv(65536)
            if not c: raise RuntimeError("ws closed")
            self.buf += c
        out, self.buf = self.buf[:n], self.buf[n:]
        return out

    def send(self, method, params=None):
        self.mid += 1
        mid = self.mid
        payload = json.dumps({"id": mid, "method": method, "params": params or {}}).encode()
        mask = os.urandom(4)
        header = bytearray([0x81])
        L = len(payload)
        if L < 126: header.append(0x80 | L)
        elif L < 65536: header.append(0x80 | 126); header.extend(struct.pack(">H", L))
        else: header.append(0x80 | 127); header.extend(struct.pack(">Q", L))
        header.extend(mask)
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        self.sock.sendall(bytes(header) + masked)
        while True:
            b1, b2 = self._read_exact(2)
            opcode = b1 & 0x0f
            length = b2 & 0x7f
            if length == 126: length = struct.unpack(">H", self._read_exact(2))[0]
            elif length == 127: length = struct.unpack(">Q", self._read_exact(8))[0]
            data = self._read_exact(length)
            if opcode != 1: continue
            msg = json.loads(data.decode("utf-8"))
            if msg.get("id") == mid:
                return msg
        return {}

    def close(self):
        try: self.sock.close()
        except Exception: pass

def apply_on_page(page):
    ws = WS(page["webSocketDebuggerUrl"])
    try:
        ws.send("Emulation.setTimezoneOverride", {"timezoneId": "America/Los_Angeles"})
        ws.send("Emulation.setLocaleOverride", {"locale": "en-US"})
        # set document language/locale via override script for new documents
        ws.send("Page.addScriptToEvaluateOnNewDocument", {"source": "Object.defineProperty(navigator, 'language', {get: () => 'en-US'}); Object.defineProperty(navigator, 'languages', {get: () => ['en-US', 'en']});"})
        return True
    finally:
        ws.close()

if __name__ == "__main__":
    targets = http_json("/json/list")
    for t in targets:
        if t.get("type") == "page":
            apply_on_page(t)
    print("applied on", sum(1 for t in targets if t.get("type")=="page"), "pages")
