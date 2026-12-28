extends SceneTree
## Spielt die Vermittlung aus server/ nach, um Einladungscodes ohne Cloudflare zu prüfen.
## godot --headless --path . -s tests/lobby.gd       hört auf ws://127.0.0.1:47890, beendet sich nach 90 Sekunden

var tcp := TCPServer.new()
var all: Array[Dictionary] = []
var born := Time.get_ticks_msec()


func _init() -> void:
	tcp.listen(47890, "127.0.0.1")


func send(w: Dictionary, m: Dictionary) -> void:
	w.ws.send_text(JSON.stringify(m))


func _process(_d: float) -> bool:
	while tcp.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.accept_stream(tcp.take_connection())
		all.append({"ws": ws, "role": "", "code": "", "peer": 0})
	for w in all.duplicate():
		w.ws.poll()
		if w.ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			all.erase(w)
		while w.ws.get_available_packet_count() > 0:
			var text: String = w.ws.get_packet().get_string_from_utf8()
			if text == "ping":
				w.ws.send_text("pong")
			else:
				hear(w, JSON.parse_string(text))
	return Time.get_ticks_msec() - born > 90000


func host_of(code: String) -> Dictionary:
	for w in all:
		if w.role == "host" and w.code == code:
			return w
	return {}


func hear(w: Dictionary, m: Dictionary) -> void:
	match m.t:
		"host":
			var code := ""
			for i in 6:
				code += Online.CODE_LETTERS[("buildit " + m.key).sha256_buffer()[i] % 32]
			if host_of(code):
				send(w, {"t": "busy"})
				return
			w.role = "host"
			w.code = code
			send(w, {"t": "hosting", "code": code, "ice": []})
		"join":
			var h := host_of(m.code)
			if h.is_empty():
				send(w, {"t": "gone"})
				return
			w.role = "guest"
			w.code = m.code
			w.peer = 2 + randi() % 2000000000
			send(w, {"t": "joined", "peer": w.peer, "ice": []})
			send(h, {"t": "peer", "peer": w.peer, "ice": []})
		"signal":
			if w.role == "guest":
				var h := host_of(w.code)
				if h:
					send(h, {"t": "signal", "peer": w.peer, "data": m.data})
			else:
				for g in all:
					if g.role == "guest" and g.code == w.code and g.peer == int(m.peer):
						send(g, {"t": "signal", "peer": 1, "data": m.data})
