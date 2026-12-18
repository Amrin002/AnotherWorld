extends Node

## Konfigurasi alamat Authoritative Server (FastAPI) untuk klien Godot 4.
## Saat deploy ke server online nanti, cukup ubah dua alamat di bawah ini (HTTPS & WSS).

var api_base_url: String = "http://127.0.0.1:8000/api/v1"
var ws_base_url: String = "ws://127.0.0.1:8000/ws"


func set_server_host(host_with_port: String, use_tls: bool = false) -> void:
	var http_scheme := "https" if use_tls else "http"
	var ws_scheme := "wss" if use_tls else "ws"
	var cleaned := host_with_port.strip_edges().trim_suffix("/")
	api_base_url = "%s://%s/api/v1" % [http_scheme, cleaned]
	ws_base_url = "%s://%s/ws" % [ws_scheme, cleaned]
