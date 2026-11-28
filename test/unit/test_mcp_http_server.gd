extends "res://addons/gut/test.gd"

var _http_server: RefCounted = null

func before_each():
	_http_server = load("res://addons/godot_mcp/native_mcp/mcp_http_server.gd").new()

func after_each():
	if _http_server and _http_server.is_running():
		_http_server.stop()
	_http_server = null

func test_parse_http_request_post():
	var raw: String = "POST /mcp HTTP/1.1\r\nContent-Type: application/json\r\nContent-Length: 42\r\n\r\n{\"jsonrpc\":\"2.0\",\"method\":\"initialize\",\"id\":1}"
	var result: Dictionary = _http_server._parse_http_request(raw)
	assert_eq(result["method"], "POST", "Method should be POST")
	assert_eq(result["path"], "/mcp", "Path should be /mcp")
	assert_eq(result["version"], "HTTP/1.1", "Version should be HTTP/1.1")

func test_parse_http_request_headers():
	var raw: String = "POST /mcp HTTP/1.1\r\nContent-Type: application/json\r\nAuthorization: Bearer test123\r\n\r\n{}"
	var result: Dictionary = _http_server._parse_http_request(raw)
	assert_eq(result["headers"].get("content-type"), "application/json", "Content-Type should be parsed")
	assert_eq(result["headers"].get("authorization"), "Bearer test123", "Authorization should be parsed")

func test_parse_http_request_headers_case_insensitive():
	var raw: String = "POST /mcp HTTP/1.1\r\nContent-Type: application/json\r\n\r\n{}"
	var result: Dictionary = _http_server._parse_http_request(raw)
	assert_true(result["headers"].has("content-type"), "Header names should be lowercased")

func test_parse_http_request_body():
	var body: String = '{"jsonrpc":"2.0","method":"initialize","id":1}'
	var raw: String = "POST /mcp HTTP/1.1\r\nContent-Length: " + str(body.length()) + "\r\n\r\n" + body
	var result: Dictionary = _http_server._parse_http_request(raw)
	assert_true(result["body"].length() > 0, "Should have body content")

func test_parse_http_get_request():
	var raw: String = "GET /mcp HTTP/1.1\r\nAccept: text/event-stream\r\n\r\n"
	var result: Dictionary = _http_server._parse_http_request(raw)
	assert_eq(result["method"], "GET", "Method should be GET")
	assert_eq(result["path"], "/mcp", "Path should be /mcp")

func test_parse_http_options_request():
	var raw: String = "OPTIONS /mcp HTTP/1.1\r\nOrigin: http://localhost:3000\r\n\r\n"
	var result: Dictionary = _http_server._parse_http_request(raw)
	assert_eq(result["method"], "OPTIONS", "Method should be OPTIONS")

func test_generate_session_id():
	var id1: String = _http_server._generate_session_id()
	var id2: String = _http_server._generate_session_id()
	assert_eq(id1.length(), 32, "Session ID should be 32 characters")
	assert_ne(id1, id2, "Session IDs should be unique")

func test_generate_session_id_characters():
	var session_id: String = _http_server._generate_session_id()
	var valid_chars: String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	for ch in session_id:
		assert_true(valid_chars.contains(ch), "Session ID should only contain alphanumeric characters")

func test_check_port_conflict_returns_string():
	var result: String = _http_server._check_port_conflict(9999)
	assert_true(result is String, "Should return a string on any platform")

func test_check_port_conflict_windows_method_exists():
	assert_true(_http_server.has_method("_check_port_conflict_windows"), "Should have Windows-specific method")

func test_check_port_conflict_linux_method_exists():
	assert_true(_http_server.has_method("_check_port_conflict_linux"), "Should have Linux-specific method")

func test_check_port_conflict_macos_method_exists():
	assert_true(_http_server.has_method("_check_port_conflict_macos"), "Should have macOS-specific method")

func test_set_port():
	_http_server.set_port(9999)
	assert_eq(_http_server._port, 9999, "Port should be set to 9999")

func test_set_port_while_running():
	_http_server._port = 9080
	assert_eq(_http_server._port, 9080, "Default port should be 9080")

func test_is_running_initially():
	assert_false(_http_server.is_running(), "Should not be running initially")

func test_set_auth_manager():
	var auth: RefCounted = load("res://addons/godot_mcp/native_mcp/mcp_auth_manager.gd").new()
	_http_server.set_auth_manager(auth)
	assert_ne(_http_server._auth_manager, null, "Auth manager should be set")

func test_set_remote_config():
	_http_server.set_remote_config(true, "http://localhost:3000")
	assert_eq(_http_server._allow_remote, true, "Allow remote should be true")
	assert_eq(_http_server._cors_origin, "http://localhost:3000", "CORS origin should be set")

func test_max_request_size_constant():
	assert_eq(_http_server.MAX_REQUEST_SIZE, 1024 * 1024, "Max request size should be 1MB")

func test_request_timeout_constant():
	assert_eq(_http_server.REQUEST_TIMEOUT, 30.0, "Request timeout should be 30 seconds")

func test_auth_header_constants():
	assert_eq(_http_server.AUTH_HEADER, "authorization", "Auth header should be 'authorization'")
	assert_eq(_http_server.AUTH_SCHEME, "Bearer", "Auth scheme should be 'Bearer'")

func test_http_server_has_send_raw_message():
	assert_true(_http_server.has_method("send_raw_message"), "HTTP server should have send_raw_message method")

func test_http_server_send_raw_message_logs():
	var test_message: Dictionary = {"jsonrpc": "2.0", "method": "notifications/tools/list_changed", "params": {}}
	_http_server.send_raw_message(test_message)
	assert_true(true, "send_raw_message should not crash when no SSE connections")

# ---- access policy: loopback by default, token for remote, no web pages ----

const _TEST_TOKEN: String = "1234567890abcdef"

func _auth_with_token() -> RefCounted:
	var auth: RefCounted = load("res://addons/godot_mcp/native_mcp/mcp_auth_manager.gd").new()
	auth.set_token(_TEST_TOKEN)
	auth.set_enabled(true)
	return auth

func test_access_loopback_allowed_by_default():
	assert_true(_http_server._check_access(true, {"host": "localhost:9080"}).is_empty(), "Local request should be allowed")
	assert_true(_http_server._check_access(true, {"host": "127.0.0.1:9080"}).is_empty(), "Local request by IP should be allowed")
	assert_true(_http_server._check_access(true, {}).is_empty(), "Local request without Host should be allowed")

func test_access_remote_denied_by_default():
	var denial: Dictionary = _http_server._check_access(false, {"authorization": "Bearer " + _TEST_TOKEN})
	assert_eq(denial.get("status"), 403, "Remote request should be refused when allow_remote is off")

func test_access_remote_denied_without_configured_token():
	_http_server.set_remote_config(true, "*")
	var denial: Dictionary = _http_server._check_access(false, {})
	assert_eq(denial.get("status"), 403, "Remote request should be refused when no token is configured")

func test_access_remote_requires_valid_token():
	_http_server.set_remote_config(true, "*")
	_http_server.set_auth_manager(_auth_with_token())
	assert_eq(_http_server._check_access(false, {}).get("status"), 401, "Remote request without token should be 401")
	assert_eq(_http_server._check_access(false, {"authorization": "Bearer wrongtoken123456"}).get("status"), 401, "Remote request with wrong token should be 401")
	assert_true(_http_server._check_access(false, {"authorization": "Bearer " + _TEST_TOKEN}).is_empty(), "Remote request with the token should be allowed")

func test_access_rejects_foreign_host_header_on_loopback():
	var denial: Dictionary = _http_server._check_access(true, {"host": "evil.example:9080"})
	assert_eq(denial.get("status"), 403, "DNS-rebinding style Host should be refused")

func test_access_rejects_foreign_web_origin():
	var denial: Dictionary = _http_server._check_access(true, {"host": "localhost:9080", "origin": "https://evil.example"})
	assert_eq(denial.get("status"), 403, "Requests from a web page should be refused")
	assert_eq(_http_server._check_access(true, {"origin": "null"}).get("status"), 403, "Opaque origins should be refused")

func test_access_allows_local_and_configured_origins():
	assert_true(_http_server._check_access(true, {"origin": "http://localhost:3000"}).is_empty(), "Local page should be allowed")
	assert_true(_http_server._check_access(true, {"origin": "http://127.0.0.1:6274"}).is_empty(), "Local page by IP should be allowed")
	assert_eq(_http_server._check_access(true, {"origin": "http://localhost.evil.example"}).get("status"), 403, "Look-alike host should be refused")
	_http_server.set_remote_config(false, "https://tools.example")
	assert_true(_http_server._check_access(true, {"origin": "https://tools.example"}).is_empty(), "Configured cors_origin should be allowed")

func test_loopback_host_parsing():
	assert_true(_http_server._is_loopback_host("LOCALHOST:9080"), "Host names are case-insensitive")
	assert_true(_http_server._is_loopback_host("[::1]:9080"), "IPv6 loopback with port")
	assert_false(_http_server._is_loopback_host("192.168.1.10:9080"), "LAN address is not loopback")

func test_start_binds_loopback_by_default():
	_http_server.set_port(19473)
	assert_true(_http_server.start(), "Server should start")
	var local: StreamPeerTCP = StreamPeerTCP.new()
	assert_eq(local.connect_to_host("127.0.0.1", 19473), OK, "Loopback connect should begin")
	for address in IP.get_local_addresses():
		if address.begins_with("127.") or address.contains(":"):
			continue
		var remote: StreamPeerTCP = StreamPeerTCP.new()
		remote.connect_to_host(address, 19473)
		for i in range(20):
			remote.poll()
			OS.delay_msec(10)
		assert_ne(remote.get_status(), StreamPeerTCP.STATUS_CONNECTED, "Should not accept connections on " + address)
