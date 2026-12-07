class_name Player
extends CharacterBody3D

signal murio
signal salud_cambio(salud: float, maxima: float)
signal recibio_dano
signal dash_usado

const ACELERACION := 110.0
const FRICCION := 100.0
const VELOCIDAD := 30.0
const VELOCIDAD_SALTO := 4.0 * GameConfig.SALTO_ALTURA_METROS / GameConfig.METROS_POR_STUD / GameConfig.SALTO_TIEMPO_AIRE
const GRAVEDAD := 8.0 * GameConfig.SALTO_ALTURA_METROS / GameConfig.METROS_POR_STUD / (GameConfig.SALTO_TIEMPO_AIRE * GameConfig.SALTO_TIEMPO_AIRE)
const ALTURA_CAPSULA := 5.0
const RADIO_CAPSULA := 1.0
const INTERVALO_PUNTO_SEGURO := 0.5
const POSE_DESCANSO := 0.87
const POSE_PREPARADO := 2.1
const POSE_GOLPE := -0.35
const VELOCIDAD_GIRO := 3.0
const VELOCIDAD_GIRO_GOLPE := 9.0
const FACTOR_RETROCESO := 0.8
const ESPERA_REGENERACION := 6.0
const REGENERACION_POR_SEGUNDO := 8.0

var camara: CameraController
var salud: float = GameConfig.VIDA_INICIAL
var muerto: bool = false
var ultimo_punto_seguro: Vector3 = Vector3(0, 3, 55)

var _modelo: Node3D
var _pivote_martillo: Node3D
var _cabeza_martillo: MeshInstance3D
var _material_cuerpo: StandardMaterial3D
var _tween_golpe: Tween
var _tiempo_punto_seguro: float = 0.0
var _sin_dano: float = 0.0
var _yaw_golpe: float = 0.0
var _girando_a_golpe: bool = false
var _dash_restante: float = 0.0
var _dash_enfriamiento: float = 0.0
var _invulnerable_restante: float = 0.0
var _dash_direccion: Vector3 = Vector3.ZERO
var _tween_dash: Tween


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	salud = GameState.vida_maxima()
	GameState.mejora_comprada.connect(_al_comprar_mejora)
	var colision := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = RADIO_CAPSULA
	capsula.height = ALTURA_CAPSULA
	colision.shape = capsula
	colision.position = Vector3(0, ALTURA_CAPSULA * 0.5, 0)
	add_child(colision)
	_construir_modelo()


static func direccion_adelante(yaw_modelo: float) -> Vector2:
	return Vector2(-sin(yaw_modelo), -cos(yaw_modelo))


func yaw_mirada() -> float:
	return _modelo.rotation.y


func _construir_modelo() -> void:
	_modelo = Node3D.new()
	add_child(_modelo)
	_material_cuerpo = Formas.material(GameColors.NARANJA, 0.7)
	Formas.malla(_modelo, "cyl", Vector3(1.8, 2.6, 1.8), Vector3(0, 2.4, 0), _material_cuerpo)
	Formas.malla(_modelo, "box", Vector3(0.8, 2.0, 0.8), Vector3(-0.5, 0.9, 0), Formas.material(GameColors.GRIS_OSCURO))
	Formas.malla(_modelo, "box", Vector3(0.8, 2.0, 0.8), Vector3(0.5, 0.9, 0), Formas.material(GameColors.GRIS_OSCURO))
	Formas.malla(_modelo, "sph", Vector3(1.5, 1.5, 1.5), Vector3(0, 4.2, 0), Formas.material(Color("#E8C9A0")))
	Formas.malla(_modelo, "box", Vector3(1.6, 0.5, 1.6), Vector3(0, 4.9, 0), Formas.material(GameColors.AMARILLO, 0.6))
	_pivote_martillo = Node3D.new()
	_pivote_martillo.position = Vector3(1.3, 2.8, -0.3)
	_modelo.add_child(_pivote_martillo)
	var martillo := Modelos.instanciar(String(GameConfig.MARTILLO["modelo"]))
	if martillo != null:
		var soporte := Node3D.new()
		soporte.rotation.x = -PI * 0.5
		_pivote_martillo.add_child(soporte)
		soporte.add_child(martillo)
		var l := Modelos.limites(martillo)
		var escala := 4.9 / l.size.y
		martillo.scale = Vector3.ONE * escala
		martillo.position = Vector3(-l.get_center().x * escala, -l.position.y * escala - 0.4, -l.get_center().z * escala)
	else:
		Formas.malla(_pivote_martillo, "box", Vector3(0.35, 0.35, 3.4), Vector3(0, 0, -1.7), Formas.material(Color("#6B4A2A")))
		_cabeza_martillo = Formas.malla(_pivote_martillo, "box", Vector3(1.5, 1.5, 2.4), Vector3(0, 0, -3.6), Formas.material(GameConfig.MARTILLO["color"], 0.4, 0.8))
	_pivote_martillo.rotation.x = POSE_DESCANSO


func _physics_process(delta: float) -> void:
	if muerto:
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= GRAVEDAD * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	_actualizar_temporizadores(delta)
	var giro := 0.0
	var avance := 0.0
	var quiere_dash := false
	if not GameState.hay_panel_abierto():
		giro = Input.get_axis("move_left", "move_right")
		avance = Input.get_axis("move_back", "move_forward")
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = VELOCIDAD_SALTO
		quiere_dash = Input.is_action_just_pressed("dash")
	if absf(giro) > 0.01:
		_girando_a_golpe = false
	_modelo.rotation.y -= giro * VELOCIDAD_GIRO * delta
	if _girando_a_golpe:
		var diferencia := angle_difference(_modelo.rotation.y, _yaw_golpe)
		var paso := clampf(diferencia, -VELOCIDAD_GIRO_GOLPE * delta, VELOCIDAD_GIRO_GOLPE * delta)
		_modelo.rotation.y += paso
		if absf(diferencia) < 0.02:
			_girando_a_golpe = false
	if quiere_dash:
		var sentido := -1.0 if avance < -0.01 else 1.0
		var adelante := direccion_adelante(_modelo.rotation.y) * sentido
		iniciar_dash(Vector3(adelante.x, 0.0, adelante.y))
	if _dash_restante > 0.0:
		_avanzar_dash(delta)
		return
	var horizontal := Vector2(velocity.x, velocity.z)
	if absf(avance) > 0.01:
		var factor := 1.0 if avance > 0.0 else FACTOR_RETROCESO
		if Input.is_action_pressed("sprint"):
			factor *= 1.4
		if GameState.en_frenesi():
			factor *= GameState.frenesi_velocidad()
		var meta := direccion_adelante(_modelo.rotation.y) * avance * VELOCIDAD * factor
		horizontal = horizontal.move_toward(meta, ACELERACION * delta)
	else:
		horizontal = horizontal.move_toward(Vector2.ZERO, FRICCION * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	move_and_slide()
	_vigilar_caida(delta)
	_regenerar(delta)


func _al_comprar_mejora(id: String, _nivel: int) -> void:
	if id == "health" and not muerto:
		salud = GameState.vida_maxima()
		salud_cambio.emit(salud, GameState.vida_maxima())


func _regenerar(delta: float) -> void:
	_sin_dano += delta
	if _sin_dano >= ESPERA_REGENERACION and salud < GameState.vida_maxima():
		salud = minf(salud + REGENERACION_POR_SEGUNDO * delta, GameState.vida_maxima())
		salud_cambio.emit(salud, GameState.vida_maxima())


func _vigilar_caida(delta: float) -> void:
	_tiempo_punto_seguro += delta
	if is_on_floor() and _tiempo_punto_seguro >= INTERVALO_PUNTO_SEGURO:
		_tiempo_punto_seguro = 0.0
		ultimo_punto_seguro = global_position + Vector3(0, 1.0, 0)
	if global_position.y < GameConfig.ALTURA_CAIDA:
		teletransportar(ultimo_punto_seguro)
	var limite := GameConfig.LIMITE_MAPA + 4.0
	if absf(global_position.x) < 1000.0 and absf(global_position.z) < 1000.0:
		if absf(global_position.x) > limite or absf(global_position.z) > limite:
			teletransportar(ultimo_punto_seguro)


func teletransportar(destino: Vector3) -> void:
	global_position = destino
	velocity = Vector3.ZERO
	if camara != null:
		camara.saltar_a(destino)


func animar_golpe(hacia: Vector3) -> void:
	var plano := Vector3(hacia.x - global_position.x, 0, hacia.z - global_position.z)
	if plano.length() > 0.1:
		_yaw_golpe = atan2(-plano.x, -plano.z)
		_girando_a_golpe = true
	if _tween_golpe != null and _tween_golpe.is_valid():
		_tween_golpe.kill()
	_pivote_martillo.rotation.x = POSE_PREPARADO
	_tween_golpe = create_tween()
	_tween_golpe.tween_property(_pivote_martillo, "rotation:x", POSE_GOLPE, 0.07).set_ease(Tween.EASE_IN)
	_tween_golpe.tween_property(_pivote_martillo, "rotation:x", POSE_DESCANSO, 0.2)


func esta_en_el_aire() -> bool:
	return not is_on_floor()


func _actualizar_temporizadores(delta: float) -> void:
	_dash_enfriamiento = maxf(_dash_enfriamiento - delta, 0.0)
	_invulnerable_restante = maxf(_invulnerable_restante - delta, 0.0)


func puede_dash() -> bool:
	return not muerto and _dash_restante <= 0.0 and _dash_enfriamiento <= 0.0


## 0 = recién usado, 1 = listo para otro dash.
func dash_carga() -> float:
	var total: float = GameConfig.DASH["enfriamiento"]
	return clampf(1.0 - _dash_enfriamiento / maxf(total, 0.01), 0.0, 1.0)


func esta_invulnerable() -> bool:
	return _invulnerable_restante > 0.0


func iniciar_dash(direccion: Vector3) -> bool:
	if not puede_dash():
		return false
	var plano := Vector3(direccion.x, 0.0, direccion.z)
	if plano.length() < 0.01:
		plano = Vector3(-sin(_modelo.rotation.y), 0.0, -cos(_modelo.rotation.y))
	_dash_direccion = plano.normalized()
	_dash_restante = float(GameConfig.DASH["duracion"])
	_dash_enfriamiento = float(GameConfig.DASH["enfriamiento"])
	_invulnerable_restante = float(GameConfig.DASH["invulnerable"])
	Sfx.reproducir("aviso", -6.0, 1.8)
	_efecto_dash()
	dash_usado.emit()
	return true


func _avanzar_dash(delta: float) -> void:
	_dash_restante -= delta
	var rapidez := float(GameConfig.DASH["velocidad"])
	if _dash_restante <= 0.0:
		rapidez = VELOCIDAD
	velocity.x = _dash_direccion.x * rapidez
	velocity.z = _dash_direccion.z * rapidez
	move_and_slide()
	_vigilar_caida(delta)


func _efecto_dash() -> void:
	if _tween_dash != null and _tween_dash.is_valid():
		_tween_dash.kill()
	_modelo.scale = Vector3(0.85, 0.85, 1.35)
	_material_cuerpo.albedo_color = GameColors.CIAN
	_tween_dash = create_tween()
	_tween_dash.set_parallel(true)
	_tween_dash.tween_property(_modelo, "scale", Vector3.ONE, float(GameConfig.DASH["duracion"]) * 1.5)
	_tween_dash.tween_property(_material_cuerpo, "albedo_color", GameColors.NARANJA, float(GameConfig.DASH["invulnerable"]))


func tomar_dano(cantidad: float) -> void:
	if muerto or esta_invulnerable():
		return
	salud = maxf(salud - cantidad, 0.0)
	GameState.romper_combo()
	_sin_dano = 0.0
	recibio_dano.emit()
	salud_cambio.emit(salud, GameState.vida_maxima())
	var parpadeo := create_tween()
	_material_cuerpo.albedo_color = GameColors.ROJO
	parpadeo.tween_property(_material_cuerpo, "albedo_color", GameColors.NARANJA, 0.35)
	if salud <= 0.0:
		muerto = true
		murio.emit()


func revivir(posicion: Vector3) -> void:
	muerto = false
	_dash_restante = 0.0
	_invulnerable_restante = 0.0
	_sin_dano = 0.0
	salud = GameState.vida_maxima()
	salud_cambio.emit(salud, GameState.vida_maxima())
	teletransportar(posicion)
