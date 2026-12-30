set -e
node build.cjs
port=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
python3 ~/.codex/tools/preview_server.py run --port "$port" -- python3 -m http.server "$port" --bind 127.0.0.1 ::: node check.cjs "http://127.0.0.1:$port"
