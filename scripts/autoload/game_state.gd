extends Node

signal scrap_cambio(valor: int)
signal mejora_comprada(id: String, nivel: int)
signal zona_desbloqueada(id: String)
signal objeto_roto(def: Dictionary, zona: String)
signal toast(texto: String, tipo: String)
signal ajustes_cambio()
signal prompt_cambio(texto: String, progreso: float)
signal boss_estado(datos: Dictionary)
signal tutorial_cambio(paso: int)
signal panel_cambio()
signal coloso_vencido(resultado: Dictionary)
signal maestria_terminada(resultado: Dictionary)
signal juego_completado(resultado: Dictionary)
signal combo_cambio(combo: int, bono: float)

const VERSION_GUARDADO := 2

var scrap: int = 0
var mejoras: Dictionary = {}
var zonas: Array = ["scrap_yard"]
var rotos_por_zona: Dictionary = {}
var colosos: Dictionary = {}
var objetos_rotos: int = 0
var golpes: int = 0
var dano_total: float = 0.0
var scrap_total: int = 0
var tiempo_juego: float = 0.0
var completado: bool = false
var tutorial_paso: int = 0
var tutorial_completo: bool = false
var combo: int = 0
var ajustes: Dictionary = {"camera_shake": true, "damage_numbers": true, "sfx": true}

var paneles_abiertos: int = 0
var boton_wreck: bool = false
var ruta_guardado: String = "user://wreckrush_save.json"
var guardado_habilitado: bool = true
var _tiempo_autoguardado: float = 0.0
var _scrap_anterior: int = 0
var _tiempo_combo: float = 0.0


func _ready() -> void:
	reiniciar()
	if guardado_habilitado:
		cargar()


func _process(delta: float) -> void:
	if not completado:
		tiempo_juego += delta
	if combo > 0:
		_tiempo_combo += delta
		if _tiempo_combo > ventana_combo():
			combo = 0
			combo_cambio.emit(0, 0.0)
	_tiempo_autoguardado += delta
	if _tiempo_autoguardado >= GameConfig.AUTOGUARDADO_SEGUNDOS:
		_tiempo_autoguardado = 0.0
		guardar()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		guardar()


func reiniciar() -> void:
	scrap = 0
	mejoras = {}
	for id in GameConfig.ORDEN_MEJORAS:
		mejoras[id] = 0
	zonas = ["scrap_yard"]
	rotos_por_zona = {}
	for zona in GameConfig.ORDEN_ZONAS:
		rotos_por_zona[zona] = 0
	colosos = {}
	for c in GameConfig.COLOSOS:
		colosos[int(c["numero"])] = {"vencido": false, "est_tiempo": false, "est_sin_dano": false, "mejor_tiempo": 0.0}
	objetos_rotos = 0
	golpes = 0
	dano_total = 0.0
	scrap_total = 0
	tiempo_juego = 0.0
	completado = false
	tutorial_paso = 0
	tutorial_completo = false
	combo = 0
	_tiempo_combo = 0.0
	paneles_abiertos = 0
	boton_wreck = false
	_scrap_anterior = 0
	_tiempo_autoguardado = 0.0


func nivel_mejora(id: String) -> int:
	return int(mejoras.get(id, 0))


func dano_base_golpe() -> float:
	return Formulas.dano_golpe(float(GameConfig.MARTILLO["dano"]), nivel_mejora("damage"))


func vida_maxima() -> float:
	return minf(GameConfig.VIDA_INICIAL + GameConfig.VIDA_POR_NIVEL * nivel_mejora("health"), GameConfig.VIDA_JUGADOR)


func ventana_combo() -> float:
	return float(GameConfig.COMBO["ventana"]) + float(GameConfig.COMBO["ventana_por_nivel"]) * nivel_mejora("combo_time")


func bono_por_tramo() -> float:
	return float(GameConfig.COMBO["bono"]) + float(GameConfig.COMBO["bono_por_nivel"]) * nivel_mejora("combo_power")


func bono_combo_maximo() -> float:
	return float(GameConfig.COMBO["bono_max"]) + float(GameConfig.COMBO["bono_max_por_nivel"]) * nivel_mejora("combo_power")


func umbral_frenesi() -> int:
	return maxi(int(GameConfig.COMBO["frenesi"]) + int(GameConfig.COMBO["frenesi_por_nivel"]) * nivel_mejora("frenzy"), 5)


func frenesi_ataque() -> float:
	return float(GameConfig.COMBO["frenesi_ataque"]) + float(GameConfig.COMBO["frenesi_ataque_por_nivel"]) * nivel_mejora("frenzy")


func frenesi_velocidad() -> float:
	return float(GameConfig.COMBO["frenesi_velocidad"]) + float(GameConfig.COMBO["frenesi_velocidad_por_nivel"]) * nivel_mejora("frenzy")


func en_frenesi() -> bool:
	return combo >= umbral_frenesi()


func tiempo_combo_restante() -> float:
	return clampf(1.0 - _tiempo_combo / ventana_combo(), 0.0, 1.0) if combo > 0 else 0.0


func romper_combo() -> void:
	if combo > 0:
		combo = 0
		combo_cambio.emit(0, 0.0)


func cooldown_ataque() -> float:
	var base := Formulas.cooldown_ataque(float(GameConfig.MARTILLO["cooldown"]), nivel_mejora("attack_speed"))
	return base * (1.0 - frenesi_ataque()) if en_frenesi() else base


func alcance_ataque() -> float:
	return float(GameConfig.MARTILLO["alcance"])


func puede_retar_coloso(numero: int) -> bool:
	return dano_base_golpe() >= GameConfig.dano_requerido(numero)


func agregar_scrap(cantidad: int) -> void:
	if cantidad <= 0:
		return
	scrap += cantidad
	scrap_total += cantidad
	scrap_cambio.emit(scrap)
	_revisar_hitos()


func gastar_scrap(cantidad: int) -> bool:
	if cantidad < 0 or scrap < cantidad:
		return false
	scrap -= cantidad
	_scrap_anterior = scrap
	scrap_cambio.emit(scrap)
	return true


func bono_combo() -> float:
	var tramos := int(combo / int(GameConfig.COMBO["cada"]))
	return minf(tramos * bono_por_tramo(), bono_combo_maximo())


func registrar_golpe(dano: float) -> void:
	golpes += 1
	dano_total += dano
	combo += 1
	_tiempo_combo = 0.0
	combo_cambio.emit(combo, bono_combo())


func registrar_objeto_roto(def: Dictionary, zona: String) -> int:
	var pago := roundi(float(def["scrap"]) * GameConfig.multiplicador_scrap(zona) * 2.0 * (1.0 + bono_combo()))
	agregar_scrap(pago)
	objetos_rotos += 1
	rotos_por_zona[zona] = int(rotos_por_zona.get(zona, 0)) + 1
	objeto_roto.emit(def, zona)
	return pago


func precio_mejora(id: String) -> int:
	var def: Dictionary = GameConfig.MEJORAS[id]
	return Formulas.precio_mejora(float(def["base"]), nivel_mejora(id) + 1, int(def["desfase"]))


func estado_mejora(id: String) -> Dictionary:
	var def: Dictionary = GameConfig.MEJORAS[id]
	if nivel_mejora(id) >= int(def["max"]):
		return {"ok": false, "razon": "AL MÁXIMO"}
	var precio := precio_mejora(id)
	if scrap < precio:
		return {"ok": false, "razon": "NO TIENES SUFICIENTE SCRAP", "precio": precio}
	return {"ok": true, "razon": "", "precio": precio}


func comprar_mejora(id: String) -> Dictionary:
	var estado := estado_mejora(id)
	if not estado["ok"]:
		toast.emit(String(estado["razon"]), "bad")
		return estado
	gastar_scrap(int(estado["precio"]))
	mejoras[id] = nivel_mejora(id) + 1
	mejora_comprada.emit(id, mejoras[id])
	return estado


func plan_compra_mejoras(id: String) -> Dictionary:
	var def: Dictionary = GameConfig.MEJORAS[id]
	var nivel := nivel_mejora(id)
	var costo := 0
	var cantidad := 0
	while nivel < int(def["max"]):
		var precio := Formulas.precio_mejora(float(def["base"]), nivel + 1, int(def["desfase"]))
		if costo + precio > scrap:
			break
		costo += precio
		cantidad += 1
		nivel += 1
	return {"niveles": cantidad, "costo": costo}


func comprar_max_mejoras(id: String) -> int:
	var compradas := 0
	for i in int(plan_compra_mejoras(id)["niveles"]):
		if not comprar_mejora(id)["ok"]:
			break
		compradas += 1
	return compradas


func hay_mejora_asequible() -> bool:
	for id in GameConfig.ORDEN_MEJORAS:
		if estado_mejora(id)["ok"]:
			return true
	return false


func zona_abierta(id: String) -> bool:
	return zonas.has(id)


func desbloquear_zona(id: String) -> bool:
	if zona_abierta(id):
		return true
	if not gastar_scrap(int(GameConfig.ZONAS[id]["costo"])):
		toast.emit("NO TIENES SUFICIENTE SCRAP", "bad")
		return false
	zonas.append(id)
	zona_desbloqueada.emit(id)
	toast.emit("¡ISLA %d · %s DESBLOQUEADA!" % [int(GameConfig.ZONAS[id]["isla"]), GameConfig.ZONAS[id]["nombre"]], "good")
	return true


func rotos_en(zona: String) -> int:
	return int(rotos_por_zona.get(zona, 0))


func coloso_vencido_p(numero: int) -> bool:
	return bool(colosos[numero]["vencido"])


func todos_vencidos() -> bool:
	for numero in colosos:
		if not colosos[numero]["vencido"]:
			return false
	return true


func estrellas(numero: int) -> int:
	return int(bool(colosos[numero]["est_tiempo"])) + int(bool(colosos[numero]["est_sin_dano"]))


func resumen_coloso(numero: int) -> Dictionary:
	var def: Dictionary = GameConfig.COLOSOS[numero - 1]
	var entrada: Dictionary = colosos[numero]
	var estado := "REQUISITOS CUMPLIDOS"
	if not zona_abierta(def["zona"]):
		estado = "ISLA BLOQUEADA"
	elif entrada["vencido"]:
		estado = "MAESTRÍA DISPONIBLE" if todos_vencidos() else "DERROTADO · VENCE A LOS 3 PARA LA MAESTRÍA"
	elif rotos_en(def["zona"]) < int(def["giro_cabeza"]):
		estado = "ROMPE MÁS OBJETOS"
	elif not puede_retar_coloso(numero):
		estado = "SE REQUIERE MÁS DAÑO"
	return {
		"estado": estado,
		"rotos": mini(rotos_en(def["zona"]), int(def["giro_cabeza"])),
		"meta_objetos": int(def["giro_cabeza"]),
		"dano": dano_base_golpe(),
		"dano_requerido": GameConfig.dano_requerido(numero),
		"mejor_tiempo": float(entrada["mejor_tiempo"]),
		"estrellas": estrellas(numero),
		"est_tiempo": bool(entrada["est_tiempo"]),
		"est_sin_dano": bool(entrada["est_sin_dano"]),
	}


func registrar_victoria_coloso(numero: int, tiempo: float, sin_dano: bool, maestria: bool) -> Dictionary:
	var datos: Dictionary = GameConfig.COLOSOS[numero - 1]
	var entrada: Dictionary = colosos[numero]
	var resultado := {"numero": numero, "nombre": datos["nombre"], "tiempo": tiempo, "sin_dano": sin_dano, "maestria": maestria, "scrap": 0, "estrellas_nuevas": 0, "estrellas": estrellas(numero)}
	if entrada["vencido"] and not maestria:
		resultado["nuevo_record"] = false
		resultado["mejor_tiempo"] = entrada["mejor_tiempo"]
		return resultado
	resultado["nuevo_record"] = float(entrada["mejor_tiempo"]) <= 0.0 or tiempo < float(entrada["mejor_tiempo"])
	if resultado["nuevo_record"]:
		entrada["mejor_tiempo"] = tiempo
	resultado["mejor_tiempo"] = entrada["mejor_tiempo"]
	if maestria:
		var antes := estrellas(numero)
		if tiempo < float(datos["maestria_segundos"]):
			entrada["est_tiempo"] = true
		if sin_dano:
			entrada["est_sin_dano"] = true
		resultado["estrellas"] = estrellas(numero)
		resultado["estrellas_nuevas"] = estrellas(numero) - antes
		maestria_terminada.emit(resultado)
		guardar()
		return resultado
	entrada["vencido"] = true
	var premio := int(datos["recompensa"])
	if premio > 0:
		agregar_scrap(premio)
	resultado["scrap"] = premio
	coloso_vencido.emit(resultado)
	if todos_vencidos() and not completado:
		completado = true
		juego_completado.emit({"tiempo_total": tiempo_juego, "objetos_rotos": objetos_rotos, "golpes": golpes})
	guardar()
	return resultado


func proximo_coloso() -> int:
	for c in GameConfig.COLOSOS:
		if not coloso_vencido_p(int(c["numero"])):
			return int(c["numero"])
	return 0


func plan_de_metas() -> Array:
	var plan: Array = []
	for n in range(1, 7):
		plan.append(["damage", n])
	plan.append_array([["coloso", 1], ["zona", "downtown"]])
	for n in range(7, 11):
		plan.append(["damage", n])
	plan.append_array([["coloso", 2], ["attack_speed", 1], ["attack_speed", 2], ["zona", "industrial"],
			["damage", 11], ["damage", 12], ["attack_speed", 3], ["coloso", 3], ["attack_speed", 4], ["attack_speed", 5]])
	return plan


func _meta_cumplida(meta: Array) -> bool:
	match meta[0]:
		"damage", "attack_speed":
			return nivel_mejora(meta[0]) >= int(meta[1])
		"zona":
			return zona_abierta(meta[1])
		"coloso":
			return coloso_vencido_p(int(meta[1]))
	return true


func siguiente_meta() -> Dictionary:
	for meta in plan_de_metas():
		if _meta_cumplida(meta):
			continue
		match meta[0]:
			"damage", "attack_speed":
				var def: Dictionary = GameConfig.MEJORAS[meta[0]]
				var precio := Formulas.precio_mejora(float(def["base"]), int(meta[1]), int(def["desfase"]))
				return {"texto": "%s %d" % [def["nombre"], int(meta[1])], "actual": scrap, "meta": precio, "listo": false}
			"zona":
				return {"texto": "ISLA %d" % int(GameConfig.ZONAS[meta[1]]["isla"]), "actual": scrap, "meta": int(GameConfig.ZONAS[meta[1]]["costo"]), "listo": false}
			"coloso":
				var datos: Dictionary = GameConfig.COLOSOS[int(meta[1]) - 1]
				var rotos := rotos_en(datos["zona"])
				var umbral: int = datos["giro_cabeza"]
				if not zona_abierta(datos["zona"]):
					return {"texto": "ISLA %d" % int(GameConfig.ZONAS[datos["zona"]]["isla"]), "actual": scrap, "meta": int(GameConfig.ZONAS[datos["zona"]]["costo"]), "listo": false}
				if rotos < umbral:
					return {"texto": "DESPIERTA AL COLOSO %d" % int(meta[1]), "actual": rotos, "meta": umbral, "listo": false}
				if not puede_retar_coloso(int(meta[1])):
					var requerido := GameConfig.dano_requerido(int(meta[1]))
					return {"texto": "DAÑO %s" % GameConfig.texto_dano(requerido), "actual": int(dano_base_golpe()), "meta": ceili(requerido), "listo": false}
				return {"texto": "COLOSO %d" % int(meta[1]), "actual": 1, "meta": 1, "listo": true}
	var total := 0
	for numero in colosos:
		total += estrellas(numero)
	var maximo := colosos.size() * int(GameConfig.COLOSO["estrellas_maximas"])
	return {"texto": "ESTRELLAS DE MAESTRÍA", "actual": total, "meta": maximo, "listo": total >= maximo}


func _revisar_hitos() -> void:
	var antes := _scrap_anterior
	_scrap_anterior = scrap
	var meta := siguiente_meta()
	if meta["listo"] or int(meta["meta"]) <= 0:
		return
	var precio: int = meta["meta"]
	var texto: String = meta["texto"]
	if not texto.begins_with("ISLA ") and not texto.begins_with("DAÑO ") and not texto.begins_with("VELOCIDAD DE ATAQUE "):
		return
	var cortes: Array = [0.5]
	if texto == "ISLA 3":
		cortes.append(0.75)
	for corte in cortes:
		var limite := int(precio * float(corte))
		if antes < limite and scrap >= limite:
			toast.emit("SIGUIENTE %s: %s / %s" % [texto, Formulas.abreviar(scrap), Formulas.abreviar(precio)], "good")


func avanzar_tutorial() -> void:
	if tutorial_completo:
		return
	tutorial_paso += 1
	if tutorial_paso >= GameConfig.TUTORIAL.size():
		tutorial_completo = true
	tutorial_cambio.emit(tutorial_paso)


func saltar_tutorial() -> void:
	tutorial_completo = true
	tutorial_paso = GameConfig.TUTORIAL.size()
	tutorial_cambio.emit(tutorial_paso)


func abrir_panel() -> void:
	paneles_abiertos += 1
	panel_cambio.emit()


func cerrar_panel() -> void:
	paneles_abiertos = maxi(paneles_abiertos - 1, 0)
	panel_cambio.emit()


func hay_panel_abierto() -> bool:
	return paneles_abiertos > 0


func cambiar_ajuste(clave: String, valor: bool) -> void:
	ajustes[clave] = valor
	ajustes_cambio.emit()
	guardar()


func a_diccionario() -> Dictionary:
	var datos_colosos := {}
	for numero in colosos:
		datos_colosos[str(numero)] = colosos[numero]
	return {
		"version": VERSION_GUARDADO,
		"scrap": scrap,
		"mejoras": mejoras,
		"zonas": zonas,
		"rotos_por_zona": rotos_por_zona,
		"colosos": datos_colosos,
		"objetos_rotos": objetos_rotos,
		"golpes": golpes,
		"dano_total": dano_total,
		"scrap_total": scrap_total,
		"tiempo_juego": tiempo_juego,
		"completado": completado,
		"tutorial_paso": tutorial_paso,
		"tutorial_completo": tutorial_completo,
		"ajustes": ajustes,
	}


func _diccionario_guardado(valor: Variant) -> Dictionary:
	return valor if valor is Dictionary else {}


func _numero_guardado(valor: Variant, defecto: float = 0.0) -> float:
	if not (valor is int or valor is float):
		return defecto
	var numero := float(valor)
	return maxf(numero, 0.0) if is_finite(numero) else defecto


func _booleano_guardado(valor: Variant, defecto: bool = false) -> bool:
	return valor if valor is bool else defecto


func desde_diccionario(datos: Dictionary) -> void:
	reiniciar()
	scrap = int(_numero_guardado(datos.get("scrap")))
	var guardadas := _diccionario_guardado(datos.get("mejoras"))
	for id in GameConfig.ORDEN_MEJORAS:
		mejoras[id] = int(minf(_numero_guardado(guardadas.get(id)), float(GameConfig.MEJORAS[id]["max"])))
	zonas = []
	var zonas_guardadas: Variant = datos.get("zonas", [])
	if not zonas_guardadas is Array:
		zonas_guardadas = []
	for id in zonas_guardadas:
		if id is String and GameConfig.ZONAS.has(id) and id != "plaza" and not zonas.has(id):
			zonas.append(String(id))
	if not zonas.has("scrap_yard"):
		zonas.append("scrap_yard")
	var rotos := _diccionario_guardado(datos.get("rotos_por_zona"))
	for zona in GameConfig.ORDEN_ZONAS:
		rotos_por_zona[zona] = int(_numero_guardado(rotos.get(zona)))
	var guardados := _diccionario_guardado(datos.get("colosos"))
	for numero in colosos:
		var e := _diccionario_guardado(guardados.get(str(numero)))
		for clave in ["vencido", "est_tiempo", "est_sin_dano"]:
			colosos[numero][clave] = _booleano_guardado(e.get(clave))
		colosos[numero]["mejor_tiempo"] = _numero_guardado(e.get("mejor_tiempo"))
	objetos_rotos = int(_numero_guardado(datos.get("objetos_rotos")))
	golpes = int(_numero_guardado(datos.get("golpes")))
	dano_total = _numero_guardado(datos.get("dano_total"))
	scrap_total = int(_numero_guardado(datos.get("scrap_total")))
	tiempo_juego = _numero_guardado(datos.get("tiempo_juego"))
	completado = todos_vencidos()
	tutorial_paso = int(minf(_numero_guardado(datos.get("tutorial_paso")), GameConfig.TUTORIAL.size()))
	tutorial_completo = _booleano_guardado(datos.get("tutorial_completo")) or tutorial_paso == GameConfig.TUTORIAL.size()
	var ajustes_guardados := _diccionario_guardado(datos.get("ajustes"))
	for clave in ajustes.keys():
		ajustes[clave] = _booleano_guardado(ajustes_guardados.get(clave), ajustes[clave])
	_scrap_anterior = scrap


func guardar() -> bool:
	if not guardado_habilitado:
		return false
	var archivo := FileAccess.open(ruta_guardado, FileAccess.WRITE)
	if archivo == null:
		push_warning("No se pudo guardar: %s" % error_string(FileAccess.get_open_error()))
		return false
	archivo.store_string(JSON.stringify(a_diccionario()))
	return true


func cargar() -> bool:
	if not FileAccess.file_exists(ruta_guardado):
		return false
	var archivo := FileAccess.open(ruta_guardado, FileAccess.READ)
	if archivo == null:
		return false
	var datos: Variant = JSON.parse_string(archivo.get_as_text())
	if typeof(datos) != TYPE_DICTIONARY:
		push_warning("Guardado corrupto, se ignora")
		return false
	desde_diccionario(datos)
	return true


func borrar_guardado() -> void:
	if FileAccess.file_exists(ruta_guardado):
		DirAccess.remove_absolute(ruta_guardado)
