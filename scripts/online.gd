class_name Online
extends Node
## Baustellen übers Internet: Eine kleine Vermittlung (Ordner server) kennt zu jedem Einladungscode den Host
## und stellt die Spieler einander vor. Danach steht eine direkte WebRTC-Verbindung zwischen Gast und Host.

signal connected(peer: MultiplayerPeer) ## bereit für Net.host() oder Net.join()
signal failed(why: String)
signal opened(code: String)              ## Host: unter diesem Code erreichbar
signal busy                             ## Host: Die Baustelle ist schon bei jemand anderem offen

enum { OFF, HOSTING, JOINING }

## Kanal 1 Bewegung, Kanal 2 Stimme
const CHANNELS := [MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE]
const CODE_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var mode := OFF
var code := ""

var _socket: WebSocketPeer
var _open := false
var _target := ""
var _rtc: WebRTCMultiplayerPeer
var _links := {}                        ## id -> WebRTCPeerConnection
var _early := {}                        ## Kandidaten, die vor der Beschreibung ankamen
var _described := {}
var _ping_wait := 0.0
var _retry := 0.0


static func address() -> String:
	var own := OS.get_environment("BUILDIT_LOBBY")
	return own if own else str(ProjectSettings.get_setting("buildit/lobby", ""))


## Die Vermittlung ist eingetragen und die WebRTC-Erweiterung geladen.
static func available() -> bool:
	return address() != "" and ClassDB.class_exists("WebRTCLibPeerConnection")


## key ist die Kennung der Baustelle. Der Code entsteht aus ihr und bleibt deshalb immer gleich.
func host(key: String) -> void:
	stop()
	mode = HOSTING
	_target = key
	_connect()


func join(with: String) -> void:
	stop()
	mode = JOINING
	_target = with
	_connect()


## Eingabe vereinheitlichen: "ab c-123" wird zu "ABC123", Unbrauchbares zu ""
static func tidy(text: String) -> String:
	var out := ""
	for c in text.to_upper():
		if CODE_LETTERS.contains(c):
			out += c
	return out if out.length() == 6 else ""


func stop() -> void:
	mode = OFF
	_close()
	_rtc = null
	_links.clear()
	_early.clear()
	_described.clear()
	code = ""


## Der Gast ist drin und braucht die Vermittlung nicht mehr.
func arrived() -> void:
	if mode == JOINING:
		_close()
		mode = OFF


func _connect() -> void:
	_close()
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = 1 << 17
	_ping_wait = 0.0
	if _socket.connect_to_url(address()) != OK:
		_lost()


func _close() -> void:
	_open = false
	if _socket:
		_socket.close()
		_socket = null


func _lost() -> void:
	_socket = null
	_open = false
	_retry = 5.0
	# Wer schon hostet, spielt weiter und meldet sich später neu an.
	if mode == JOINING or mode == HOSTING and _rtc == null:
		stop()
		failed.emit("The lobby can't be reached right now")


func _process(delta: float) -> void:
	if mode == OFF:
		return
	if _socket == null:
		_retry -= delta
		if _retry <= 0.0:
			_connect()
		return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_CLOSED:
			_lost()
			return
		WebSocketPeer.STATE_OPEN:
			pass
		_:
			return
	if not _open:
		_open = true
		if mode == HOSTING:
			_send({t = "host", key = _target})
		elif mode == JOINING:
			_send({t = "join", code = _target})
	_ping_wait -= delta
	if _ping_wait <= 0.0:
		_ping_wait = 30.0
		_socket.send_text("ping")
	while _socket and _socket.get_available_packet_count() > 0:
		var text := _socket.get_packet().get_string_from_utf8()
		if text != "pong":
			var data: Variant = JSON.parse_string(text)
			if data is Dictionary:
				_receive(data)


func _send(data: Dictionary) -> void:
	if _socket and _open:
		_socket.send_text(JSON.stringify(data))


func _receive(m: Dictionary) -> void:
	match m.get("t"):
		"busy":
			# Nach einem Aussetzer kennt die Vermittlung noch die alte Verbindung von mir selbst.
			if _rtc:
				_close()
				_retry = 20.0
			else:
				stop()
				busy.emit()
		"hosting":
			code = str(m.get("code", "")).left(12)
			opened.emit(code)
			if _rtc == null:
				_rtc = WebRTCMultiplayerPeer.new()
				_rtc.create_server(CHANNELS)
				connected.emit(_rtc)
		"joined":
			_rtc = WebRTCMultiplayerPeer.new()
			_rtc.create_client(int(m.peer), CHANNELS)
			_link(1, m.get("ice", []))
			connected.emit(_rtc)
		"peer":
			var id := int(m.peer)
			if _rtc and id > 1 and not _rtc.has_peer(id):
				var link := _link(id, m.get("ice", []))
				if link:
					link.create_offer()
		"signal":
			if m.get("data") is Dictionary:
				_signal(int(m.get("peer", 0)), m.data)
		"gone":
			stop()
			failed.emit("Nobody has a site open with this code")


func _link(id: int, ice: Variant) -> WebRTCPeerConnection:
	var c := WebRTCPeerConnection.new()
	if c.initialize({iceServers = ice if ice is Array else []}) != OK:
		return null
	c.session_description_created.connect(func(type: String, sdp: String) -> void:
		c.set_local_description(type, sdp)
		_send({t = "signal", peer = id, data = {type = type, sdp = sdp}}))
	c.ice_candidate_created.connect(func(media: String, index: int, candidate: String) -> void:
		_send({t = "signal", peer = id, data = {media = media, index = index, candidate = candidate}}))
	_rtc.add_peer(c, id)
	_links[id] = c
	_early[id] = []
	_described.erase(id)
	return c


func _signal(id: int, d: Dictionary) -> void:
	var c: WebRTCPeerConnection = _links.get(id)
	if c == null:
		return
	if d.get("sdp") is String and str(d.get("type")) in ["offer", "answer"]:
		c.set_remote_description(d.type, d.sdp)
		_described[id] = true
		for e: Dictionary in _early[id]:
			_candidate(c, e)
		_early[id].clear()
	elif d.get("candidate") is String:
		if _described.has(id):
			_candidate(c, d)
		elif _early[id].size() < 40:
			_early[id].append(d)


func _candidate(c: WebRTCPeerConnection, d: Dictionary) -> void:
	c.add_ice_candidate(str(d.get("media", "")), int(d.get("index", 0)), d.candidate)


## Aufräumen, wenn ein Gast die Welt verlassen hat
func forget(id: int) -> void:
	_links.erase(id)
	_early.erase(id)
	_described.erase(id)
