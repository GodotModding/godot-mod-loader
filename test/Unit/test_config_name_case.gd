extends GutTest


const MOD_ID := "test-mod1"
const PROFILE_NAME := "config-name-case-test"
const PROFILE_PATH := ModLoaderUserProfile.FILE_PATH_USER_PROFILES
const CONFIG_NAME := "MyConfig"

var _previous_mod: ModData
var _previous_profile: ModUserProfile
var _previous_profiles: Dictionary
var _previous_cache: Dictionary
var _previous_config_path: String
var _previous_profile_file: PackedByteArray
var _had_profile_file: bool
var _config_root: String
var _config_path: String


func before_all() -> void:
	_previous_mod = ModLoaderStore.mod_data.get(MOD_ID)
	_previous_profile = ModLoaderStore.current_user_profile
	_previous_profiles = ModLoaderStore.user_profiles.duplicate()
	_previous_cache = ModLoaderStore.cache.duplicate(true)
	_previous_config_path = ModLoaderStore.ml_options.override_path_to_configs
	_had_profile_file = FileAccess.file_exists(PROFILE_PATH)
	if _had_profile_file:
		_previous_profile_file = FileAccess.get_file_as_bytes(PROFILE_PATH)


func after_all() -> void:
	if _previous_mod:
		ModLoaderStore.mod_data[MOD_ID] = _previous_mod
	else:
		ModLoaderStore.mod_data.erase(MOD_ID)

	ModLoaderStore.current_user_profile = _previous_profile
	ModLoaderStore.user_profiles = _previous_profiles
	ModLoaderStore.cache = _previous_cache
	ModLoaderStore.ml_options.override_path_to_configs = _previous_config_path

	if _had_profile_file:
		var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
		file.store_buffer(_previous_profile_file)
	else:
		DirAccess.remove_absolute(PROFILE_PATH)


func before_each() -> void:
	_config_root = "user://config-name-case-test-%s" % Time.get_ticks_usec()
	ModLoaderStore.ml_options.override_path_to_configs = _config_root
	_config_path = _ModLoaderPath.get_path_to_mod_configs_dir(MOD_ID)


func after_each() -> void:
	for file_name in DirAccess.get_files_at(_config_path):
		DirAccess.remove_absolute(_config_path.path_join(file_name))
	DirAccess.remove_absolute(_config_path)
	DirAccess.remove_absolute(_config_root)


func test_mixed_case_config_survives_reload() -> void:
	_load_mod()
	var created := ModLoaderConfig.create_config(MOD_ID, CONFIG_NAME, {"enabled": true})
	assert_not_null(created, "Config is created")
	assert_not_null(ModLoaderConfig.get_config(MOD_ID, CONFIG_NAME), "Lookup before reload")

	_load_mod()

	var configs := ModLoaderConfig.get_configs(MOD_ID)
	assert_has(configs, CONFIG_NAME, "Reload keeps the exact config name")
	assert_does_not_have(configs, CONFIG_NAME.to_lower(), "Reload adds no lowercased duplicate")
	var reloaded := ModLoaderConfig.get_config(MOD_ID, CONFIG_NAME)
	assert_not_null(reloaded, "Lookup after reload")
	if reloaded:
		assert_eq(reloaded.name, CONFIG_NAME)
		assert_eq(reloaded.data, {"enabled": true})


func test_profile_with_legacy_lowercase_name_selects_config() -> void:
	_save_config_file(CONFIG_NAME)
	_load_mod()

	var profile := ModUserProfile.new(PROFILE_NAME, {MOD_ID: {"current_config": CONFIG_NAME.to_lower()}})
	ModLoaderStore.user_profiles[PROFILE_NAME] = profile
	assert_true(ModLoaderUserProfile.set_profile(profile))

	var current := ModLoaderConfig.get_current_config(MOD_ID)
	assert_not_null(current, "Legacy lowercase profile entry resolves")
	if current:
		assert_eq(current.name, CONFIG_NAME)


func test_legacy_lowercase_lookup_requires_unique_match() -> void:
	var mod := _load_mod()
	var config := ModConfig.new(MOD_ID, {"enabled": true}, _config_path.path_join(CONFIG_NAME + ".json"))
	var other := ModConfig.new(MOD_ID, {"enabled": false}, _config_path.path_join("MYCONFIG.json"))
	mod.configs[config.name] = config

	assert_eq(ModLoaderConfig.get_config(MOD_ID, "myconfig"), config, "Unique legacy match")
	assert_null(ModLoaderConfig.get_config(MOD_ID, "MYCONFIG"), "Only lowercase legacy names fall back")

	mod.configs[other.name] = other
	assert_null(ModLoaderConfig.get_config(MOD_ID, "myconfig"), "Ambiguous legacy match")


func _load_mod() -> ModData:
	var mod_path := "res://mods-unpacked/" + MOD_ID
	var manifest := ModManifest.new(_ModLoaderFile.load_manifest_file(mod_path), mod_path)
	manifest.config_schema = {
		"type": "object",
		"properties": {"enabled": {"type": "boolean", "default": false}},
	}
	var mod := ModData.new(manifest, mod_path)
	ModLoaderStore.mod_data[MOD_ID] = mod
	mod.load_configs()
	return mod


func _save_config_file(config_name: String) -> void:
	var config_file := _config_path.path_join(config_name + ".json")
	assert_true(_ModLoaderFile.save_dictionary_to_json_file({"enabled": true}, config_file))
