extends GdUnitTestSuite

var _log: LogService
var _received: Array[String] = []


func before_test() -> void:
	_log = auto_free(LogService.new())
	_log.forward_to_engine = false
	_received.clear()
	_log.message_logged.connect(
		func(_level: LogService.Level, text: String) -> void: _received.append(text)
	)


func test_messages_below_min_level_are_dropped() -> void:
	_log.min_level = LogService.Level.WARN
	_log.debug("d")
	_log.info("i")
	_log.warn("w")
	_log.error("e")
	assert_int(_received.size()).is_equal(2)
	assert_str(_received[0]).contains("WARN").contains("w")
	assert_str(_received[1]).contains("ERROR").contains("e")


func test_format_contains_level_context_and_message() -> void:
	var line := _log.format_message(LogService.Level.INFO, "hello", &"Boot")
	assert_str(line).contains("INFO").contains("[Boot]").ends_with("hello")


func test_format_without_context_has_no_brackets_for_it() -> void:
	var line := _log.format_message(LogService.Level.DEBUG, "plain")
	assert_str(line).not_contains("[]").ends_with("DEBUG plain")
