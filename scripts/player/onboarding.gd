class_name Onboarding
extends Node

const DISTANCIA_FLECHA := 12.0
const DURACION_ULTIMO_PASO := 10.0
const OBJETOS_PASO_FINAL := 10

var jugador: Player
var destino_actual: Variant = null
var texto_objetivo: String = ""

var _flecha: Node3D
var _paso_visto: int = -1
var _tiempo_paso: float = 0.0
var _base_rotos: int = 0


func _ready() -> void:
	_flecha = Node3D.new()
	var material := Formas.material(GameColors.AMARILLO, 0.4, 0.0, 2.6)
	Formas.malla(_flecha, "box", Vector3(1.3, 0.5, 3.2), Vector3(0, 0, 1.4), material, false)
	var punta := Formas.malla(_flecha, "prism", Vector3(4.2, 3.0, 0.5), Vector3(0, 0, -1.4), material, false)
	punta.rotation.x = -PI * 0.5
	_flecha.visible = false
	add_child(_flecha)


func _process(delta: float) -> void:
	if jugador == null or jugador.muerto or GameState.hay_panel_abierto():
		_flecha.visible = false
		destino_actual = null
		texto_objetivo = ""
		return
	if GameState.tutorial_completo:
		_actualizar_flecha(-1)
		return
	var paso := GameState.tutorial_paso
	if paso != _paso_visto:
		_paso_visto = paso
		_tiempo_paso = 0.0
		_base_rotos = GameState.objetos_rotos
	_tiempo_paso += delta
	if _paso_cumplido(paso):
		GameState.avanzar_tutorial()
	_actualizar_flecha(paso)


func _paso_cumplido(paso: int) -> bool:
	match paso:
		0:
			return GameState.objetos_rotos >= 1
		1:
			return GameState.nivel_mejora("damage") >= 1
		2:
			return GameState.objetos_rotos - _base_rotos >= OBJETOS_PASO_FINAL
		3:
			return _tiempo_paso >= DURACION_ULTIMO_PASO
	return false


func objetivo_para(paso: int) -> Variant:
	texto_objetivo = ""
	if paso == -1:
		return _objetivo_progreso()
	match paso:
		0, 2:
			var distrito := AmbienceController.distrito_en(jugador.global_position)
			if distrito != "scrap_yard":
				return CityWorld.PUNTOS_ENTRADA["scrap_yard"]
			return _destructible_cercano()
	return null


func _objetivo_progreso() -> Variant:
	for meta in GameState.plan_de_metas():
		if GameState._meta_cumplida(meta):
			continue
		if meta[0] == "zona":
			texto_objetivo = "ABRE LA ISLA %d: VE A SU PUERTA Y PRESIONA E" % int(GameConfig.ZONAS[meta[1]]["isla"])
			var centro: Vector2 = GameConfig.ZONAS[meta[1]]["centro"]
			return Vector3(centro.x - 106.0, 0, centro.y)
		if meta[0] == "damage" or meta[0] == "attack_speed":
			if GameState.estado_mejora(meta[0])["ok"]:
				texto_objetivo = "COMPRA UNA MEJORA EN [U]"
				return null
			texto_objetivo = "ROMPE OBJETOS PARA JUNTAR CHATARRA"
			var zona := "scrap_yard"
			for id in GameConfig.ORDEN_ZONAS:
				if GameState.zona_abierta(id):
					zona = id
			return _buscar_en_zona(zona)
		if meta[0] == "coloso":
			var def: Dictionary = GameConfig.COLOSOS[int(meta[1]) - 1]
			if not GameState.zona_abierta(def["zona"]):
				texto_objetivo = "ABRE LA ISLA %d PARA RETAR AL COLOSO" % int(GameConfig.ZONAS[def["zona"]]["isla"])
				return CityWorld.PUNTOS_ENTRADA[def["zona"]]
			if GameState.rotos_en(def["zona"]) < int(def["giro_cabeza"]):
				texto_objetivo = "ROMPE OBJETOS PARA DESPERTAR AL COLOSO (%d/%d)" % [GameState.rotos_en(def["zona"]), int(def["giro_cabeza"])]
				return _buscar_en_zona(def["zona"])
			texto_objetivo = "VE CON EL COLOSO Y PRESIONA E EN SU CONSOLA"
			for c in get_tree().get_nodes_in_group("colosos"):
				if c.numero == int(meta[1]):
					return c.consola.global_position
	return null


func _buscar_en_zona(zona: String) -> Variant:
	if AmbienceController.distrito_en(jugador.global_position) != zona:
		return CityWorld.PUNTOS_ENTRADA[zona]
	return _destructible_cercano(zona)


func _destructible_cercano(zona: String = "scrap_yard") -> Variant:
	var mejor: Node3D = null
	var mejor_d := INF
	for nodo in get_tree().get_nodes_in_group("destructibles"):
		var d := nodo as Destructible
		if d == null or not d.activo or d.zona != zona:
			continue
		var dist := d.global_position.distance_to(jugador.global_position)
		if dist < mejor_d:
			mejor_d = dist
			mejor = d
	return mejor.global_position if mejor != null else null


func _actualizar_flecha(paso: int) -> void:
	var destino: Variant = objetivo_para(paso)
	destino_actual = destino
	if destino == null:
		_flecha.visible = false
		return
	var hacia: Vector3 = destino - jugador.global_position
	hacia.y = 0.0
	if hacia.length() < 20.0:
		_flecha.visible = false
		return
	var dir := hacia.normalized()
	_flecha.visible = true
	var flotar := 3.6 + 0.4 * Curvas.pulso(Time.get_ticks_msec() / 1000.0, 2.0)
	_flecha.global_position = jugador.global_position + dir * DISTANCIA_FLECHA + Vector3(0, flotar, 0)
	_flecha.rotation.y = atan2(-dir.x, -dir.z)
	_flecha.scale = Vector3.ONE * 0.8
