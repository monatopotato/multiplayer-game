import json, socket, threading, uuid
from dataclasses import dataclass, field
from typing import Optional, List, Tuple

@dataclass
class GameState:
    username: str
    state: str = "         "   # 9 chars ('X','O',' ')
    messages: List[str] = field(default_factory=list)
    winner: Optional[str] = None
    connected: bool = False

class JavaClient:
    """
    One instance per browser session. Maintains a TCP socket to the Java server,
    reads messages on a background thread, and keeps the latest GameState in memory.
    """
    def __init__(self, username: str, host: str, port: int):
        self.username = username
        self.host, self.port = host, port
        self.gs = GameState(username=username)
        self._sock = socket.create_connection((host, port), timeout=5)
        self._in = self._sock.makefile("r", encoding="utf-8")
        self._out = self._sock.makefile("w", encoding="utf-8")
        self._lock = threading.Lock()
        self.alive = True

        # Join + queue
        self._send({"type":"join","user":username,"payload":""})
        self._send({"type":"queue","user":username,"payload":""})
        self.gs.connected = True

        self._reader_thread = threading.Thread(target=self._reader, daemon=True)
        self._reader_thread.start()

    def _send(self, obj: dict):
        line = json.dumps(obj) + "\n"
        self._out.write(line); self._out.flush()

    def move(self, idx: int):
        self._send({"type":"move","user":self.username,"payload":str(idx)})

    def ai(self):
        self._send({"type":"ai_request","user":self.username,"payload":""})

    def close(self):
        try:
            self.alive = False
            self._in.close(); self._out.close(); self._sock.close()
        except Exception:
            pass

    # Background reader: update GameState from server messages
    def _reader(self):
        for line in self._in:
            try:
                m = json.loads(line)
                t = m.get("type")
                if t == "state":
                    with self._lock:
                        self.gs.state = m.get("payload","         ")
                elif t == "match_start":
                    self.gs.messages.append(m.get("payload",""))
                elif t == "info":
                    self.gs.messages.append(m.get("payload",""))
                elif t == "error":
                    self.gs.messages.append("error: " + m.get("payload",""))
                elif t == "chat":
                    self.gs.messages.append(m.get("payload",""))
                elif t == "match_end":
                    msg = m.get("payload","")
                    self.gs.messages.append(msg)
                    self.gs.winner = msg
            except Exception as e:
                self.gs.messages.append(f"parse_error: {e}")
        self.gs.connected = False
        self.alive = False
