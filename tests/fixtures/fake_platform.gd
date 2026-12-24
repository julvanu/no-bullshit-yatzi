class_name FakePlatform
extends PlatformService
## A platform that can install APKs, for tests. Records the paths it was asked to install.

var installs: PackedStringArray = []
var install_result := OK


func can_install_apk() -> bool:
	return true


func install_apk(path: String) -> Error:
	installs.append(path)
	return install_result
