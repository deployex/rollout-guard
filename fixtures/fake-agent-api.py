#!/usr/bin/env python3
"""Stands in for a DeployEx Agent API during the self-test.

Reads STATE_FILE fresh on every request, so a test step can change what the
next poll sees by overwriting that file - no server restart needed, which is
what lets the self-test exercise a version actually becoming running mid-poll,
not just the two terminal states.

STATE_FILE holds:
  {"app": "myphoenixapp", "replicas": 1,
   "instances": [{"version": "1.0.0", "status": "running"}],
   "ghosted_versions": []}

EXPECTED_TOKEN and PORT come from the environment, matching real DeployEx:
a wrong or missing bearer token gets 401, same shape as DeployexWeb.AgentApi.Auth.
"""

import json
import os
from http.server import BaseHTTPRequestHandler, HTTPServer

EXPECTED_TOKEN = os.environ["EXPECTED_TOKEN"]
STATE_FILE = os.environ["STATE_FILE"]
PORT = int(os.environ["PORT"])


class Handler(BaseHTTPRequestHandler):
    def _send_json(self, status, payload):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.headers.get("Authorization") != f"Bearer {EXPECTED_TOKEN}":
            self._send_json(401, {"errors": {"detail": "Unauthorized"}})
            return

        prefix = "/v1/apps/"
        if not self.path.startswith(prefix):
            self._send_json(404, {"errors": {"detail": "Not Found"}})
            return

        with open(STATE_FILE) as f:
            state = json.load(f)

        if self.path[len(prefix):] != state["app"]:
            self._send_json(404, {"errors": {"detail": "Not Found"}})
            return

        self._send_json(200, {
            "name": state["app"],
            "replicas": state["replicas"],
            "instances": state["instances"],
            "ghosted_versions": state["ghosted_versions"],
        })

    def log_message(self, format, *args):
        pass  # keep the job log readable; the test asserts on the action's own output


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
