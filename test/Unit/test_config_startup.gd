extends GutTest


const MOD_ID := "test-mod1"
const PROFILE_NAME := "config-startup-test"
const PROFILE_PATH := ModLoaderUserProfile.FILE_PATH_USER_PROFILES
const SAVED_CONFIG_NAME := "custom"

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

	_config_root = "user://config-startup-test-%s" % Time.get_ticks_usec()
	ModLoaderStore.ml_options.override_path_to_configs = _config_root
	_config_path = _ModLoaderPath.get_path_to_mod_configs_dir(MOD_ID)
	var config_file := _config_path.path_join(SAVED_CONFIG_NAME + ".json")
	assert_true(_ModLoaderFile.save_dictionary_to_json_file({"enabled": true}, config_file))


func after_all() -> void:
	if _previous_mod:
		ModLoaderStore.mod_data[MOD_ID] = _previous_mod
	else:
		ModLoaderStore.mod_data.erase(MOD_ID)

	ModLoaderStore.current_user_profile = _previous_profile
	ModLoaderStore.user_profiles = _previous_profiles
	ModLoaderStore.cache = _previous_cache
	ModLoaderStore.ml_options.override_path_to_configs = _previous_config_path

	for file_name in DirAccess.get_files_at(_config_path):
		DirAccess.remove_absolute(_config_path.path_join(file_name))
	DirAccess.remove_absolute(_config_path)
	DirAccess.remove_absolute(_config_root)

	if _had_profile_file:
		var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
		file.store_buffer(_previous_profile_file)
	else:
		DirAccess.remove_absolute(PROFILE_PATH)


func test_startup_preserves_saved_config() -> void:
	_assert_startup_config(SAVED_CONFIG_NAME, SAVED_CONFIG_NAME)


func test_startup_uses_default_when_saved_config_is_missing() -> void:
	_assert_startup_config("missing", ModLoaderConfig.DEFAULT_CONFIG_NAME)


func _assert_startup_config(saved_name: String, expected_name: String) -> void:
	var mod_path := "res://mods-unpacked/" + MOD_ID
	var manifest := ModManifest.new(_ModLoaderFile.load_manifest_file(mod_path), mod_path)
	manifest.config_schema = {
		"type": "object",
		"properties": {"enabled": {"type": "boolean", "default": false}},
	}
	var mod := ModData.new(manifest, mod_path)
	ModLoaderStore.mod_data[MOD_ID] = mod

	var profile := ModUserProfile.new(PROFILE_NAME, {MOD_ID: {"current_config": saved_name}})
	ModLoaderStore.user_profiles[PROFILE_NAME] = profile
	assert_true(ModLoaderUserProfile.set_profile(profile))

	mod.load_configs()

	assert_not_null(mod.current_config)
	if mod.current_config:
		assert_eq(mod.current_config.name, expected_name, "Active config after startup")

	var saved_profiles := _ModLoaderFile.get_json_as_dict(PROFILE_PATH)
	assert_eq(
		saved_profiles.profiles[PROFILE_NAME].mod_list[MOD_ID].current_config,
		expected_name,
		"Config selection saved to the profile after startup"
	)
