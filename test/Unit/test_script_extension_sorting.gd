extends GutTest


#var order_before_357_correct := [
#	"res://mods-unpacked/test-mod3/extensions/script_extension_sorting/script_b.gd",
#	"res://mods-unpacked/test-mod2/extensions/script_extension_sorting/script_c.gd",
#	"res://mods-unpacked/test-mod1/extensions/script_extension_sorting/script_c.gd",
#	"res://mods-unpacked/test-mod3/extensions/script_extension_sorting/script_d.gd"
#]

# https://github.com/GodotModding/godot-mod-loader/pull/357
var order_after_357_correct := [
	"res://mods-unpacked/test-mod3/extensions/script_extension_sorting/script_b.gd",
	"res://mods-unpacked/test-mod1/extensions/script_extension_sorting/script_c.gd",
	"res://mods-unpacked/test-mod2/extensions/script_extension_sorting/script_c.gd",
	"res://mods-unpacked/test-mod3/extensions/script_extension_sorting/script_d.gd"
]


func test_handle_script_extensions():
	var extension_paths := [
		"res://mods-unpacked/test-mod1/extensions/script_extension_sorting/script_c.gd",
		"res://mods-unpacked/test-mod2/extensions/script_extension_sorting/script_c.gd",
		"res://mods-unpacked/test-mod3/extensions/script_extension_sorting/script_b.gd",
		"res://mods-unpacked/test-mod3/extensions/script_extension_sorting/script_d.gd"
	]

	_ModLoaderScriptExtension.InheritanceSorting.new(extension_paths)

	assert_true(extension_paths == order_after_357_correct, "Expected %s but was %s instead" % [JSON.stringify(order_after_357_correct, "\t"), JSON.stringify(extension_paths, "\t")])


func test_reload_vanilla_child_classes_skips_missing_scripts():
	var extender_script: Script = load("res://mods-unpacked/test-mod3/extensions/script_extension_sorting/script_b.gd")
	var base_path: String = extender_script.get_base_script().resource_path
	var classes := [
		{"class": &"TestBaseScript", "base": &"Node", "path": base_path},
		{"class": &"MissingStrippedChild", "base": &"TestBaseScript", "path": "res://tests/partial_doubles/missing_child.gd"},
		{"class": &"ExistingChildScript", "base": &"TestBaseScript", "path": "res://script_extension_sorting/script_c.gd"},
	]

	_ModLoaderScriptExtension._reload_vanilla_child_classes_for(extender_script, classes)
	pass_test("Reloaded existing child class and skipped missing child class without error")
