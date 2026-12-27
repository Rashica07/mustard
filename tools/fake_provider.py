#!/usr/bin/env python3
"""A stand-in for Gemini and OmniRoute on this computer, for tests. It talks to nobody.

usage: tools/fake_provider.py [port]     prints the port it listens on

The model name picks what happens: echo, slow, cut, broken, limit, down, pay, anything else is "no such model".
The key "test-key" is the only one Gemini accepts, and the only one the /keyed/v1 addresses (any OpenAI-style service) accept. GET /last returns what was asked last.
"""
import json, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LAST = {}
MODELS = ["echo", "slow", "cut", "broken", "limit", "down", "pay"]


def said(body, shape):
    """The text of the last thing the person wrote, and how many files came with it."""
    if shape == "gemini":
        parts = body["input"][-1]["content"]
        return " ".join(p["text"] for p in parts if p["type"] == "text"), sum(p["type"] != "text" for p in parts)
    content = body["messages"][-1]["content"]
    if isinstance(content, str): return content, 0
    return " ".join(p["text"] for p in content if p["type"] == "text"), sum(p["type"] != "text" for p in content)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def send(self, status, value, extra=()):
        data = json.dumps(value).encode()
        self.send_response(status)
        for k, v in (("Content-Type", "application/json"), ("Content-Length", str(len(data))), *extra): self.send_header(k, v)
        self.end_headers(); self.wfile.write(data)

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/last": return self.send(200, LAST)
        if path == "/v1beta/models":
            if self.headers.get("x-goog-api-key") != "test-key": return self.send(400, {"error": {"code": 400, "message": "API key not valid."}})
            rows = [{"name": "models/gemini-" + m, "displayName": "Stand-in " + m, "supportedGenerationMethods": ["generateContent"]} for m in MODELS]
            rows.append({"name": "models/gemini-embedding-1", "displayName": "Not for chat", "supportedGenerationMethods": ["embedContent"]})
            return self.send(200, {"models": rows})
        if path == "/keyed/v1/models": return self.send(200, {"object": "list", "data": [{"id": "maker/" + m} for m in MODELS] + [{"id": "maker/text-embed-1"}]})
        if path == "/v1/models": return self.send(200, {"object": "list", "data": [{"id": "free/" + m} for m in MODELS]})
        self.send(404, {"error": {"message": "not found"}})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        LAST.clear(); LAST.update(path=self.path, headers={k.lower(): v for k, v in self.headers.items()}, body=body)
        if self.path == "/v1beta/interactions": shape = "gemini"
        elif self.path == "/v1/chat/completions": shape = "openai"
        elif self.path == "/keyed/v1/chat/completions":
            if self.headers.get("Authorization") != "Bearer test-key": return self.send(401, {"error": {"message": "Unauthorized"}})
            shape = "openai"
        else: return self.send(404, {"error": {"message": "not found"}})
        if shape == "gemini" and self.headers.get("x-goog-api-key") != "test-key": return self.send(400, {"error": {"code": 400, "message": "API key not valid."}})
        model = body["model"].replace("gemini-", "").replace("free/", "").replace("maker/", "")
        if model == "limit": return self.send(429, {"error": {"code": 429, "message": "Too many requests"}})
        if model == "pay": return self.send(402, {"error": {"code": "payment_required", "message": "Add credit to go on."}})
        if model == "down": return self.send(503, {"error": {"code": 503, "message": "Unavailable"}})
        if model not in MODELS: return self.send(404, {"error": {"code": 404, "message": "model not found"}})

        words, files = said(body, shape)
        reply = f"You said: {words}" + (f" (with {files} file)" if files else "") + " 🌿 done."
        if model == "slow": reply = " ".join(f"word{i}" for i in range(200))
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        if shape == "openai": self.send_header("x-omniroute-provider", "stand-in"); self.send_header("x-omniroute-model", model)
        self.end_headers()

        def out(value, event=""):
            line = (f"event: {event}\n" if event else "") + "data: " + (value if isinstance(value, str) else json.dumps(value, ensure_ascii=False)) + "\n\n"
            data = line.encode()
            cut = data.find("🌿".encode())
            # The leaf arrives in two halves, as it can over a real connection.
            for piece in ([data[:cut + 2], data[cut + 2:]] if cut >= 0 else [data]):
                self.wfile.write(piece); self.wfile.flush(); time.sleep(0.01)

        def text(t):
            if shape == "gemini": out({"index": 0, "delta": {"type": "text", "text": t}}, "step.delta")
            else: out({"choices": [{"index": 0, "delta": {"content": t}, "finish_reason": None}]})

        try:
            pieces = [w + " " for w in reply.split(" ")]
            pieces[-1] = pieces[-1].rstrip()
            for i, piece in enumerate(pieces):
                if model in ("cut", "broken") and i == 2: break
                text(piece)
                if model == "slow": time.sleep(0.1)
            if model == "cut": return
            if model == "broken": return out('{"index": 0, "delta": {"type": "te')
            if shape == "gemini":
                out({"interaction": {"id": "x", "status": "completed", "usage": {"total_input_tokens": 7, "total_output_tokens": len(pieces)}}}, "interaction.completed")
            else:
                out({"choices": [{"index": 0, "delta": {}, "finish_reason": "stop"}]})
                out({"choices": [], "usage": {"prompt_tokens": 7, "completion_tokens": len(pieces)}})
            out("[DONE]", "done" if shape == "gemini" else "")
        except (BrokenPipeError, ConnectionResetError):
            pass  # The app pressed stop.


if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 0), Handler)
    server.daemon_threads = True
    print(server.server_address[1], flush=True)
    server.serve_forever()
