extends RefCounted
# Modelos de tools/blender/make_props.py (art/props/props.glb): medusas, fusil, manos y brazos del buzo, lanza,
# estación, módulos, trofeo, vehículos, sonar y decorado del fondo. Todos comparten la paleta; las medusas usan su shader translúcido.

static var meshes := {}


static func mesh(id: String) -> Mesh:
	if meshes.is_empty():
		var palette := preload("res://art/props/palette.png")
		var solid := ShaderMaterial.new()
		solid.shader = preload("res://prop.gdshader")
		solid.set_shader_parameter("tex", palette)
		var jelly := ShaderMaterial.new()
		jelly.shader = preload("res://jelly.gdshader")
		jelly.set_shader_parameter("tex", palette)
		var swaying: ShaderMaterial = solid.duplicate()
		swaying.set_shader_parameter("sway", 1.5)
		var models := preload("res://art/props/props.glb").instantiate()
		for child in models.get_children():
			if child is MeshInstance3D:
				var model := str(child.name)
				child.mesh.surface_set_material(0, jelly if model.begins_with("jelly") else swaying if model == "kelp" else solid)
				meshes[model] = child.mesh
		models.free()
	return meshes[id]


static func add(parent: Node, id: String, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(id)
	m.position = pos
	parent.add_child(m)
	return m
