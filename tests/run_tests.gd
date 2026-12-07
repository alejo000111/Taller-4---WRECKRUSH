extends Node

var _fallos: int = 0
var _total: int = 0


func _verificar(condicion: bool, nombre: String) -> void:
	_total += 1
	if condicion:
		print("  ok   ", nombre)
	else:
		_fallos += 1
		print("  FAIL ", nombre)


func _cerca(a: float, b: float, tol: float = 0.001) -> bool:
	return absf(a - b) <= tol


func _nuevo_estado() -> Node:
	var gs: Node = load("res://scripts/autoload/game_state.gd").new()
	gs.guardado_habilitado = false
	gs.reiniciar()
	return gs


func _ready() -> void:
	_test_formulas()
	_test_tablas_taller()
	_test_economia()
	_test_compra_max()
	_test_progreso()
	_test_resumen_colosos()
	_test_victoria_repetida()
	_test_guardado()
	_test_guardado_ajustes()
	_test_correcciones_estado()
	_test_dano_flotante()
	_test_seleccion()
	_test_ritmo()
	_test_camara()
	_test_ambiente()
	_test_assets()
	_test_dash_y_puas()
	await _test_coloso()
	await _test_destruccion()
	await _test_viaje_isla()
	print("\n%d pruebas, %d fallos" % [_total, _fallos])
	get_tree().quit(1 if _fallos > 0 else 0)


func _test_dash_y_puas() -> void:
	print("Dash y puas")
	var dash: Dictionary = GameConfig.DASH
	_verificar(float(dash["invulnerable"]) >= float(dash["duracion"]), "la invulnerabilidad cubre todo el dash")
	_verificar(float(dash["enfriamiento"]) > float(dash["duracion"]), "el enfriamiento es mayor que el dash")
	_verificar(float(dash["velocidad"]) > Player.VELOCIDAD * 1.4, "el dash es mas rapido que correr")
	InputSetup.registrar()
	_verificar(InputMap.has_action("dash") and InputMap.has_action("sprint"), "dash y sprint existen como acciones")
	var disco := BossSpikes.posiciones(14.0, 0.0, BossSpikes.cantidad_para(14.0, 0.0))
	var en_disco := true
	for punto in disco:
		en_disco = en_disco and punto.length() <= 14.0 + 0.001
	_verificar(disco.size() == 12 and en_disco, "disco: 12 puas, todas dentro del radio 14")
	var anillo := BossSpikes.posiciones(34.0, 11.0, BossSpikes.cantidad_para(34.0, 11.0))
	var en_anillo := true
	for punto in anillo:
		en_anillo = en_anillo and punto.length() >= 11.0 - 0.001 and punto.length() <= 34.0 + 0.001
	_verificar(anillo.size() == 65 and en_anillo, "anillo: 65 puas, todas entre los radios 11 y 34")
	_verificar(BossSpikes.cantidad_para(1000.0, 0.0) == int(GameConfig.PUAS["maximo"]), "la cantidad de puas tiene tope")
	_verificar(BossSpikes.factor_altura(-0.5) == 0.0, "puas escondidas antes de su turno")
	_verificar(_cerca(BossSpikes.factor_altura(float(GameConfig.PUAS["subida"]) * 0.5), 0.5), "a mitad de subida: altura 0.5")
	_verificar(BossSpikes.factor_altura(float(GameConfig.PUAS["subida"]) + 0.1) == 1.0, "puas arriba durante la permanencia")
	var total := float(GameConfig.PUAS["subida"]) + float(GameConfig.PUAS["permanencia"]) + float(GameConfig.PUAS["bajada"])
	_verificar(BossSpikes.factor_altura(total + 0.1) == 0.0, "puas retraidas al terminar")
	var jugador := Player.new()
	add_child(jugador)
	jugador.set_physics_process(false)
	var vida := jugador.salud
	_verificar(jugador.puede_dash(), "jugador nuevo puede hacer dash")
	_verificar(jugador.iniciar_dash(Vector3(1, 0, 0)), "iniciar_dash funciona")
	_verificar(jugador.esta_invulnerable(), "durante el dash es invulnerable")
	jugador.tomar_dano(25.0)
	_verificar(jugador.salud == vida, "invulnerable: el golpe no quita vida")
	_verificar(not jugador.iniciar_dash(Vector3(1, 0, 0)), "no se puede encadenar otro dash enseguida")
	_verificar(jugador.dash_carga() < 0.1, "el indicador queda casi vacio justo despues del dash")
	jugador._avanzar_dash(0.25)
	_verificar(not jugador.puede_dash(), "tras el dash sigue el enfriamiento")
	jugador._actualizar_temporizadores(0.4)
	jugador.tomar_dano(10.0)
	_verificar(jugador.salud == vida - 10.0, "pasada la invulnerabilidad, el golpe vuelve a doler")
	jugador._actualizar_temporizadores(1.0)
	_verificar(jugador.puede_dash() and jugador.dash_carga() == 1.0, "tras el enfriamiento se puede repetir")
	var coloso := Coloso.crear(1)
	add_child(coloso)
	coloso.jugador = jugador
	coloso.estado = Coloso.Estado.ARMADURA
	var aviso := BossWarning.mostrar(coloso, Vector3(0, 0, 30), 14.0, 0.5)
	coloso._resolver_impacto(aviso)
	var hay_puas := false
	for hijo in coloso.get_children():
		if hijo is BossSpikes:
			hay_puas = true
	_verificar(hay_puas, "al caer el golpe del coloso salen puas del suelo")
	coloso.free()
	jugador.free()


func _test_formulas() -> void:
	print("Formulas")
	var esperados := [38, 56, 84, 127, 190, 285, 427, 641, 961, 1442, 2162, 3244]
	var ok := true
	var suma := 0
	for n in range(1, 13):
		var precio := Formulas.precio_mejora(25.0, n)
		suma += precio
		ok = ok and precio == esperados[n - 1]
	_verificar(ok, "precios de DAMAGE niveles 1 a 12 (38 ... 3,244)")
	_verificar(suma == 9657, "los 12 niveles de daño suman 9,657 Scrap")
	var velocidades := [600, 900, 1350, 2025, 3038]
	ok = true
	for m in range(1, 6):
		ok = ok and Formulas.precio_mejora(600.0, m, -1) == velocidades[m - 1]
	_verificar(ok, "precios de ATTACK SPEED 600, 900, 1350, 2025, 3038")
	_verificar(Formulas.dano_golpe(10.0, 1) == 12.5, "DAÑO 1 = 12.5")
	_verificar(Formulas.dano_golpe(10.0, 8) == 30.0, "DAÑO 8 = 30")
	_verificar(Formulas.dano_golpe(10.0, 10) == 35.0, "DAÑO 10 = 35")
	_verificar(Formulas.dano_golpe(10.0, 12) == 40.0, "DAÑO 12 = 40")
	_verificar(_cerca(Formulas.cooldown_ataque(0.45, 3), 0.381, 0.001), "velocidad 3 = golpe cada 0.381 s")
	_verificar(_cerca(Formulas.cooldown_ataque(0.45, 5), 0.346, 0.001), "velocidad 5 = golpe cada 0.346 s")
	_verificar(Formulas.golpes_para_romper(30.0, 10.0) == 3 and _cerca(Formulas.segundos_para_romper(3, 0.45), 0.9), "barril: 3 golpes, 0.9 s")
	_verificar(Formulas.golpes_para_romper(300.0, 10.0) == 30 and _cerca(Formulas.segundos_para_romper(30, 0.45), 13.05), "coche: 30 golpes, 13.05 s")
	_verificar(Formulas.golpes_para_romper(1200.0, 10.0) == 120 and _cerca(Formulas.segundos_para_romper(120, 0.45), 53.55), "contenedor: 120 golpes, 53.55 s")
	_verificar(Formulas.golpes_para_romper(4800.0, 30.0) == 160 and _cerca(Formulas.segundos_para_romper(160, 0.45), 71.55), "kiosco con daño 30: 160 golpes, 71.55 s")
	_verificar(Formulas.vida_placa(1) == 500.0 and Formulas.vida_placa(2) == 650.0 and Formulas.vida_placa(3) == 800.0, "placas 500 / 650 / 800")
	_verificar(Formulas.vida_nucleo(1) == 500.0 and Formulas.vida_nucleo(3) == 700.0, "núcleos 500 / 600 / 700")
	_verificar(Formulas.intervalo_golpe_suelo(1) == 6.0 and Formulas.intervalo_golpe_suelo(3) == 4.0, "golpe al suelo cada 6 / 5 / 4 s")
	var altura := GameConfig.SALTO_ALTURA_METROS / GameConfig.METROS_POR_STUD
	var v := Formulas.velocidad_salto(altura, GameConfig.SALTO_TIEMPO_AIRE)
	var g := Formulas.gravedad_salto(altura, GameConfig.SALTO_TIEMPO_AIRE)
	_verificar(_cerca(2.0 * v / g, GameConfig.SALTO_TIEMPO_AIRE) and _cerca(v * v / (2.0 * g), altura), "salto: altura y duración coinciden con la configuración")
	_verificar(_cerca(Player.VELOCIDAD_SALTO, v, 0.05) and _cerca(Player.GRAVEDAD, g, 0.05), "el jugador usa esos valores de salto")
	_verificar(_cerca(Formulas.studs_a_metros(Player.VELOCIDAD), 8.4, 0.05), "caminar = 8.4 m/s")
	_verificar(_cerca(Formulas.studs_a_metros(GameState_alcance()), 3.0, 0.1), "alcance del golpe = 3 m")
	_verificar(_cerca(Formulas.studs_a_metros(195.0), 55.0, 0.5), "spawn a Scrap Yard = 55 m")
	_verificar(Formulas.abreviar(1500) == "1.5K" and Formulas.abreviar(6000) == "6K" and Formulas.abreviar(999) == "999", "abreviar")
	_verificar(Formulas.formato_tiempo(125.0) == "2:05", "formato_tiempo")
	_verificar(_cerca(Curvas.suavizado(5.0, 0.5), 0.918, 0.001), "suavizado(5, 0.5) = 0.918")


func GameState_alcance() -> float:
	return float(GameConfig.MARTILLO["alcance"])


func _test_tablas_taller() -> void:
	print("Tablas de los talleres")
	_verificar(GameConfig.total_objetos("scrap_yard") == 29, "Isla 1: 29 objetos")
	_verificar(GameConfig.total_objetos("downtown") == 24, "Isla 2: 24 objetos")
	_verificar(GameConfig.total_objetos("industrial") == 24, "Isla 3: 24 objetos")
	_verificar(GameConfig.scrap_por_vuelta("scrap_yard") == 1631, "Isla 1: una vuelta paga 1,631 Scrap")
	_verificar(GameConfig.scrap_por_vuelta("downtown") == 6396, "Isla 2: una vuelta paga 6,396 Scrap")
	_verificar(GameConfig.scrap_por_vuelta("industrial") == 11664, "Isla 3: una vuelta paga 11,664 Scrap")
	var barril := GameConfig.objeto_por_id("scrap_yard", "scrap_barrel")
	_verificar(barril["scrap"] == 12 and barril["cantidad"] == 8 and barril["respawn"] == 5, "barril: 12 Scrap, 8 en el mapa, vuelve en 5 s")
	var contenedor := GameConfig.objeto_por_id("scrap_yard", "rusty_container")
	_verificar(contenedor["vida"] == 1200 and contenedor["scrap"] == 360 and contenedor["cantidad"] == 1, "contenedor: 1,200 vida, 360 Scrap, 1 en el mapa")
	var ok := true
	for zona in GameConfig.ORDEN_ZONAS:
		for def in GameConfig.OBJETOS[zona]:
			ok = ok and def["respawn"] >= 5 and def["respawn"] <= 35
	_verificar(ok, "reaparicion entre 5 y 35 s")
	_verificar(GameConfig.ZONAS["downtown"]["costo"] == 1500 and GameConfig.ZONAS["industrial"]["costo"] == 6000, "puertas: 1,500 y 6,000 Scrap")
	_verificar(GameConfig.COLOSO["aviso"] >= 1.0 and GameConfig.COLOSO["dano"] == 25.0 and GameConfig.VIDA_JUGADOR == 100.0, "aviso 1.5 s, daño 25, vida 100")
	_verificar(GameConfig.COLOSO["ventana_expuesta"] == 16.0, "nucleo expuesto 16 s")
	_verificar(GameConfig.COLOSOS[0]["recompensa"] == 1500 and GameConfig.COLOSOS[1]["recompensa"] == 3600 and GameConfig.COLOSOS[2]["recompensa"] == 0, "premios de colosos 1,500 / 3,600 / 0")
	_verificar(GameConfig.COLOSOS[0]["maestria_segundos"] == 50.0 and GameConfig.COLOSOS[2]["maestria_segundos"] == 70.0, "maestria 50 / 60 / 70 s")


func _test_economia() -> void:
	print("Economia")
	var gs := _nuevo_estado()
	gs.registrar_objeto_roto(GameConfig.objeto_por_id("scrap_yard", "scrap_barrel"), "scrap_yard")
	gs.registrar_objeto_roto(GameConfig.objeto_por_id("scrap_yard", "wooden_crate"), "scrap_yard")
	_verificar(gs.scrap == 60, "barril + caja = 60 de chatarra")
	gs.gastar_scrap(30)
	_verificar(not gs.estado_mejora("damage")["ok"] and gs.precio_mejora("damage") == 38, "DAÑO 1 cuesta 38 y aun no alcanza")
	gs.agregar_scrap(8)
	gs.comprar_mejora("damage")
	_verificar(gs.scrap == 0 and gs.dano_base_golpe() == 12.5, "comprar DAMAGE 1 cobra 38 y sube a 12.5")
	_verificar(gs.precio_mejora("damage") == 56, "DAÑO 2 cuesta 56")
	_verificar(gs.precio_mejora("attack_speed") == 600, "VELOCIDAD DE ATAQUE 1 cuesta 600")
	_verificar(not gs.desbloquear_zona("downtown"), "Downtown bloqueada sin Scrap")
	gs.agregar_scrap(1500)
	_verificar(gs.desbloquear_zona("downtown") and gs.zona_abierta("downtown") and gs.scrap == 0, "Downtown se paga con 1,500 y queda abierta")
	_verificar(gs.rotos_en("scrap_yard") == 2, "se cuentan los objetos rotos por isla")
	gs.mejoras["damage"] = 12
	_verificar(gs.estado_mejora("damage")["razon"] == "AL MÁXIMO" and gs.puede_retar_coloso(3), "DAMAGE 12 = 40: tope y permite retar al coloso 3")
	gs.free()


func _test_compra_max() -> void:
	print("Compra de varias mejoras")
	var gs := _nuevo_estado()
	_verificar(gs.comprar_max_mejoras("damage") == 0 and gs.scrap == 0, "BUY MAX sin Scrap no compra niveles")
	gs.agregar_scrap(200)
	var plan: Dictionary = gs.plan_compra_mejoras("damage")
	_verificar(plan["niveles"] == 3 and plan["costo"] == 178 and gs.nivel_mejora("damage") == 0 and gs.scrap == 200, "vista previa calcula 38 + 56 + 84 sin gastar")
	_verificar(gs.comprar_max_mejoras("damage") == 3 and gs.nivel_mejora("damage") == 3 and gs.scrap == 22, "BUY MAX compra tres niveles y conserva el sobrante")
	gs.reiniciar()
	gs.agregar_scrap(38)
	_verificar(gs.comprar_max_mejoras("damage") == 1 and gs.scrap == 0, "BUY MAX permite comprar con el saldo exacto")
	gs.reiniciar()
	gs.agregar_scrap(100000)
	_verificar(gs.comprar_max_mejoras("damage") == 12 and gs.nivel_mejora("damage") == 12 and gs.scrap == 90343, "BUY MAX respeta el tope de daño y cobra 9657")
	_verificar(gs.comprar_max_mejoras("damage") == 0 and gs.scrap == 90343, "mejora al maximo no vuelve a cobrar")
	gs.reiniciar()
	gs.mejoras["attack_speed"] = 4
	gs.agregar_scrap(4000)
	_verificar(gs.comprar_max_mejoras("attack_speed") == 1 and gs.scrap == 962 and gs.nivel_mejora("attack_speed") == 5, "velocidad usa su precio de 3038 y su propio limite")
	var panel := UpgradesPanel.new()
	_verificar(panel._valor_texto("damage", 1) == "12.5 por golpe", "panel muestra el daño decimal completo")
	panel.free()
	gs.free()


func _test_progreso() -> void:
	print("Progreso y metas")
	var gs := _nuevo_estado()
	_verificar(gs.siguiente_meta()["texto"] == "DAÑO 1" and gs.siguiente_meta()["meta"] == 38, "primera meta: DAMAGE 1 = 38")
	for n in 6:
		gs.mejoras["damage"] = n + 1
	_verificar(gs.siguiente_meta()["texto"] == "DESPIERTA AL COLOSO 1", "con daño 25 (nivel 6) toca despertar al coloso 1")
	gs.rotos_por_zona["scrap_yard"] = 29
	_verificar(gs.siguiente_meta()["texto"] == "COLOSO 1" and gs.siguiente_meta()["listo"], "con 29 objetos rotos el coloso 1 esta listo")
	var r1: Dictionary = gs.registrar_victoria_coloso(1, 62.0, false, false)
	_verificar(r1["scrap"] == 1500 and gs.scrap == 1500 and gs.coloso_vencido_p(1), "coloso 1: premio 1,500 Scrap")
	_verificar(_cerca(float(gs.colosos[1]["mejor_tiempo"]), 62.0), "primera victoria registra el mejor tiempo")
	_verificar(r1["nuevo_record"] and _cerca(float(r1["mejor_tiempo"]), 62.0), "primera victoria envia su record a la interfaz")
	var r1b: Dictionary = gs.registrar_victoria_coloso(1, 45.0, true, true)
	_verificar(r1b["estrellas"] == 2 and gs.scrap == 1500 and r1b["scrap"] == 0, "maestria: 2 estrellas, sin Scrap")
	_verificar(_cerca(float(gs.colosos[1]["mejor_tiempo"]), 45.0), "maestria mas rapida actualiza el mejor tiempo")
	_verificar(r1b["nuevo_record"] and _cerca(float(r1b["mejor_tiempo"]), 45.0), "maestria mas rapida anuncia un nuevo record")
	var repeticion: Dictionary = gs.registrar_victoria_coloso(1, 55.0, false, true)
	_verificar(not repeticion["nuevo_record"] and _cerca(float(repeticion["mejor_tiempo"]), 45.0), "pelea mas lenta envia el record sin anunciar uno nuevo")
	var empate: Dictionary = gs.registrar_victoria_coloso(1, 45.0, false, true)
	_verificar(not empate["nuevo_record"], "igualar el tiempo no anuncia un nuevo record")
	_verificar(_cerca(float(gs.colosos[1]["mejor_tiempo"]), 45.0), "maestria mas lenta conserva el record anterior")
	var copia := _nuevo_estado()
	copia.desde_diccionario(JSON.parse_string(JSON.stringify(gs.a_diccionario())))
	_verificar(_cerca(float(copia.colosos[1]["mejor_tiempo"]), 45.0), "record de maestria persiste al convertir a JSON y cargar")
	copia.free()
	_verificar(gs.siguiente_meta()["texto"] == "ISLA 2" and gs.siguiente_meta()["meta"] == 1500, "tras el coloso 1 la meta es la puerta de 1,500 y su premio la paga")
	gs.zonas.append("downtown")
	gs.mejoras["damage"] = 10
	gs.rotos_por_zona["downtown"] = 24
	_verificar(gs.siguiente_meta()["texto"] == "COLOSO 2" and gs.siguiente_meta()["listo"], "con daño 35 y 24 objetos el coloso 2 esta listo")
	_verificar(not gs.completado, "no hay final hasta vencer a los 3")
	var r2: Dictionary = gs.registrar_victoria_coloso(2, 76.0, false, false)
	_verificar(r2["scrap"] == 3600, "coloso 2: premio 3,600 Scrap")
	var final: Array = []
	gs.juego_completado.connect(func(r: Dictionary) -> void: final.append(r))
	gs.registrar_victoria_coloso(3, 82.0, false, false)
	_verificar(gs.completado and final.size() == 1 and gs.scrap == 5100, "coloso 3 completa el juego (1,500 + 3,600 = 5,100)")
	var lento: Dictionary = gs.registrar_victoria_coloso(2, 61.0, false, true)
	_verificar(lento["estrellas"] == 0, "maestria sin cumplir condiciones: 0 estrellas")
	var rapido: Dictionary = gs.registrar_victoria_coloso(2, 59.0, false, true)
	_verificar(rapido["estrellas"] == 1 and rapido["estrellas_nuevas"] == 1, "coloso 2 en menos de 60 s: 1 estrella")
	var sin_dano: Dictionary = gs.registrar_victoria_coloso(2, 90.0, true, true)
	_verificar(sin_dano["estrellas"] == 2, "las estrellas se acumulan (tiempo + sin daño)")
	gs.free()
	var m := _nuevo_estado()
	var avisos: Array = []
	m.toast.connect(func(t: String, _tipo: String) -> void: avisos.append(t))
	m.agregar_scrap(19)
	m.agregar_scrap(20)
	_verificar(avisos.size() == 1, "aviso al llegar a la mitad de la meta (19 de 38)")
	m.free()


func _test_resumen_colosos() -> void:
	print("Panel de progreso de colosos")
	var gs := _nuevo_estado()
	_verificar(gs.resumen_coloso(2)["estado"] == "ISLA BLOQUEADA", "resumen indica isla bloqueada")
	_verificar(gs.resumen_coloso(1)["estado"] == "ROMPE MÁS OBJETOS", "resumen indica que faltan objetos")
	gs.rotos_por_zona["scrap_yard"] = 100
	var resumen: Dictionary = gs.resumen_coloso(1)
	_verificar(resumen["rotos"] == 2 and resumen["estado"] == "SE REQUIERE MÁS DAÑO", "barra limita los objetos a la meta actual de 2 y avisa que falta daño")
	gs.mejoras["damage"] = 6
	_verificar(gs.resumen_coloso(1)["estado"] == "REQUISITOS CUMPLIDOS", "requisitos completos permiten ir a la consola")
	gs.registrar_victoria_coloso(1, 62.0, false, false)
	resumen = gs.resumen_coloso(1)
	_verificar(resumen["estado"] == "DERROTADO · VENCE A LOS 3 PARA LA MAESTRÍA" and _cerca(resumen["mejor_tiempo"], 62.0), "victoria muestra record y explica el bloqueo de maestria")
	gs.zonas.append("downtown")
	gs.zonas.append("industrial")
	gs.registrar_victoria_coloso(2, 80.0, false, false)
	gs.registrar_victoria_coloso(3, 90.0, false, false)
	_verificar(gs.resumen_coloso(1)["estado"] == "MAESTRÍA DISPONIBLE", "vencer los tres habilita maestria en el resumen")
	gs.registrar_victoria_coloso(1, 49.0, false, true)
	resumen = gs.resumen_coloso(1)
	_verificar(resumen["est_tiempo"] and not resumen["est_sin_dano"] and resumen["estrellas"] == 1, "resumen distingue la estrella de tiempo de la de no recibir daño")
	gs.registrar_victoria_coloso(1, 60.0, true, true)
	resumen = gs.resumen_coloso(1)
	_verificar(resumen["estrellas"] == 2 and resumen["est_sin_dano"] and _cerca(resumen["mejor_tiempo"], 49.0), "resumen conserva el record al completar la segunda estrella")
	gs.free()


func _test_victoria_repetida() -> void:
	print("Victorias repetidas")
	var gs := _nuevo_estado()
	var avisos: Array = []
	gs.coloso_vencido.connect(func(r: Dictionary) -> void: avisos.append(r))
	gs.registrar_victoria_coloso(1, 62.0, false, false)
	var repetida: Dictionary = gs.registrar_victoria_coloso(1, 40.0, true, false)
	_verificar(gs.scrap == 1500 and gs.scrap_total == 1500, "victoria normal repetida no vuelve a pagar Scrap")
	_verificar(repetida["scrap"] == 0 and avisos.size() == 1, "victoria repetida no vuelve a anunciar premio")
	_verificar(not repetida["nuevo_record"] and _cerca(float(gs.colosos[1]["mejor_tiempo"]), 62.0), "victoria repetida no modifica el record")
	var copia := _nuevo_estado()
	copia.desde_diccionario(JSON.parse_string(JSON.stringify(gs.a_diccionario())))
	copia.registrar_victoria_coloso(1, 40.0, true, false)
	_verificar(copia.scrap == 1500, "cargar la partida no permite cobrar otra vez el premio")
	var maestria: Dictionary = copia.registrar_victoria_coloso(1, 40.0, true, true)
	_verificar(maestria["nuevo_record"] and maestria["estrellas"] == 2 and copia.scrap == 1500, "maestria sigue actualizando record y estrellas sin pagar Scrap")
	gs.free()
	copia.free()


func _test_guardado() -> void:
	print("Guardado")
	var gs := _nuevo_estado()
	gs.agregar_scrap(777)
	gs.mejoras["damage"] = 3
	gs.zonas.append("downtown")
	gs.rotos_por_zona["downtown"] = 12
	gs.colosos[1]["vencido"] = true
	gs.colosos[1]["est_tiempo"] = true
	gs.ajustes["sfx"] = false
	var datos: Dictionary = JSON.parse_string(JSON.stringify(gs.a_diccionario()))
	var otro := _nuevo_estado()
	otro.desde_diccionario(datos)
	_verificar(otro.scrap == 777 and otro.nivel_mejora("damage") == 3, "ida y vuelta por JSON")
	_verificar(otro.zona_abierta("downtown") and otro.rotos_en("downtown") == 12, "zonas y objetos rotos persisten")
	_verificar(otro.coloso_vencido_p(1) and otro.estrellas(1) == 1 and not otro.coloso_vencido_p(2), "colosos y estrellas persisten")
	_verificar(otro.ajustes["sfx"] == false, "ajustes persisten")
	otro.desde_diccionario({"mejoras": {"damage": 9999, "attack_speed": -4}, "zonas": ["fantasma"]})
	_verificar(otro.nivel_mejora("damage") == 12 and otro.nivel_mejora("attack_speed") == 0 and otro.zona_abierta("scrap_yard"), "guardado corrupto se sanea")
	gs.free()
	otro.free()


func _test_guardado_ajustes() -> void:
	print("Guardado inmediato de ajustes")
	var gs := _nuevo_estado()
	gs.ruta_guardado = "user://wreckrush_test_ajustes_%d.json" % Time.get_ticks_usec()
	gs.guardado_habilitado = true
	gs.agregar_scrap(777)
	gs.mejoras["damage"] = 3
	gs.cambiar_ajuste("sfx", false)
	gs.cambiar_ajuste("camera_shake", false)
	gs.cambiar_ajuste("damage_numbers", false)
	var copia := _nuevo_estado()
	copia.ruta_guardado = gs.ruta_guardado
	_verificar(copia.cargar(), "cambiar ajustes crea un archivo que se puede cargar")
	_verificar(not copia.ajustes["sfx"] and not copia.ajustes["camera_shake"] and not copia.ajustes["damage_numbers"], "los tres ajustes se recuperan sin esperar al autoguardado")
	_verificar(copia.scrap == 777 and copia.nivel_mejora("damage") == 3, "guardar ajustes conserva tambien el progreso actual")
	gs.cambiar_ajuste("sfx", true)
	copia.cargar()
	_verificar(copia.ajustes["sfx"] and not copia.ajustes["camera_shake"], "reactivar sonido se guarda y conserva los demas ajustes")
	gs.borrar_guardado()
	gs.free()
	copia.free()


func _test_correcciones_estado() -> void:
	print("Correcciones de progreso y guardado")
	var gs := _nuevo_estado()
	gs.mejoras = {"damage": 12, "attack_speed": 5}
	gs.zonas = ["scrap_yard", "downtown", "industrial"]
	for numero in gs.colosos:
		gs.colosos[numero]["vencido"] = true
	gs.colosos[1]["est_tiempo"] = true
	var meta: Dictionary = gs.siguiente_meta()
	_verificar(meta["actual"] == 1 and meta["meta"] == 6 and not meta["listo"], "maestria refleja una estrella de seis y no se marca terminada")
	for numero in gs.colosos:
		gs.colosos[numero]["est_tiempo"] = true
		gs.colosos[numero]["est_sin_dano"] = true
	_verificar(gs.siguiente_meta()["actual"] == 6 and gs.siguiente_meta()["listo"], "seis estrellas completan la meta")
	gs.tiempo_juego = 125.0
	gs.completado = true
	gs._process(10.0)
	_verificar(_cerca(gs.tiempo_juego, 125.0), "el tiempo final no aumenta despues de completar el juego")
	var cargado := _nuevo_estado()
	cargado.desde_diccionario(JSON.parse_string(JSON.stringify(gs.a_diccionario())))
	cargado._process(5.0)
	_verificar(cargado.completado and _cerca(cargado.tiempo_juego, 125.0), "cargar una partida terminada conserva el tiempo final")
	cargado.free()
	gs.reiniciar()
	gs._process(1.5)
	_verificar(_cerca(gs.tiempo_juego, 1.5), "el reloj sigue funcionando en partidas sin terminar")
	gs.mejoras["damage"] = 6
	var avisos: Array = []
	gs.toast.connect(func(t: String, _tipo: String) -> void: avisos.append(t))
	gs.agregar_scrap(20)
	_verificar(avisos.is_empty(), "ganar moneda no anuncia progreso de una meta de objetos")
	gs.desde_diccionario({"scrap": 777, "mejoras": [], "zonas": null, "rotos_por_zona": false, "colosos": {"1": []}, "ajustes": [], "tiempo_juego": -20, "tutorial_paso": 999, "golpes": "error"})
	_verificar(gs.scrap == 777 and gs.nivel_mejora("damage") == 0 and gs.zona_abierta("scrap_yard"), "campos de tipo incorrecto no interrumpen la carga")
	_verificar(gs.tiempo_juego == 0.0 and gs.golpes == 0 and gs.tutorial_paso <= GameConfig.TUTORIAL.size(), "numeros dañados se restauran dentro de sus limites")
	gs.free()


func _test_dano_flotante() -> void:
	var objetivo := Node3D.new()
	add_child(objetivo)
	get_node("/root/Fx").golpe(objetivo, 12.5, false)
	var encontrado := false
	for hijo in get_children():
		if hijo is Label3D and hijo.text == "12.5":
			encontrado = true
	_verificar(encontrado, "numero de daño flotante conserva el decimal")
	objetivo.queue_free()


func _test_seleccion() -> void:
	print("Combate")
	var lista := [{"id": 1, "distancia": 9.0}, {"id": 2, "distancia": 2.0}, {"id": 3, "distancia": 5.0}]
	var elegidos := HammerController.seleccionar(lista, 1)
	_verificar(elegidos.size() == 1 and elegidos[0]["id"] == 2, "elige el objetivo mas cercano")
	_verificar(HammerController.seleccionar(lista, 3).size() == 3, "se puede pedir mas de un objetivo")


func _test_ritmo() -> void:
	print("Ritmo (islas y colosos)")
	var gs := _nuevo_estado()
	var barril := GameConfig.objeto_por_id("scrap_yard", "scrap_barrel")
	var buzon := GameConfig.objeto_por_id("downtown", "mailbox")
	var tuberia := GameConfig.objeto_por_id("industrial", "pipe_stack")
	_verificar(gs.registrar_objeto_roto(barril, "scrap_yard") == 24, "isla 1 paga 24 con el bono de ritmo")
	_verificar(gs.registrar_objeto_roto(buzon, "downtown") == 192, "isla 2 paga 192 con el bono de ritmo")
	_verificar(gs.registrar_objeto_roto(tuberia, "industrial") == 432, "isla 3 paga 432 con el bono de ritmo")
	_verificar(gs.scrap == 24 + 192 + 432, "el Scrap suma lo que pago cada objeto")
	_verificar(GameConfig.scrap_por_vuelta("downtown") == 6396, "las tablas del taller no cambian (6,396 por vuelta en la isla 2)")
	gs.mejoras["damage"] = 5
	_verificar(not gs.puede_retar_coloso(1), "con daño 22.5 aun no se puede retar al coloso 1")
	gs.mejoras["damage"] = 6
	_verificar(gs.puede_retar_coloso(1) and not gs.puede_retar_coloso(2), "con daño 25 si al coloso 1, no al 2")
	gs.mejoras["damage"] = 10
	_verificar(gs.puede_retar_coloso(2) and not gs.puede_retar_coloso(3), "con daño 35 si al coloso 2, no al 3")
	gs.mejoras["damage"] = 12
	_verificar(gs.puede_retar_coloso(3), "con daño 40 se puede retar a los tres")
	_verificar(GameConfig.texto_dano(25.0) == "25" and GameConfig.texto_dano(32.5) == "32.5", "el texto del daño no muestra decimales de mas")
	gs.free()


func _test_camara() -> void:
	print("Camara y control")
	var adelante0 := Player.direccion_adelante(0.0)
	_verificar(_cerca(adelante0.x, 0.0) and _cerca(adelante0.y, -1.0), "con yaw 0 el jugador avanza hacia -Z")
	_verificar(_cerca(Player.direccion_adelante(PI * 0.5).x, -1.0), "con yaw +90 grados avanza hacia -X (su izquierda)")
	var cam := CameraController.new()
	for i in 60:
		cam.seguir_jugador(1.5, 0.1)
	_verificar(_cerca(cam.yaw, 1.5, 0.02), "la camara termina detras del jugador cuando este se voltea")
	cam.yaw = 0.0
	var yaw_jugador := 0.0
	var max_desfase := 0.0
	for i in 60:
		yaw_jugador -= Player.VELOCIDAD_GIRO / 60.0
		cam.seguir_jugador(yaw_jugador, 1.0 / 60.0)
		max_desfase = maxf(max_desfase, absf(angle_difference(cam.yaw, yaw_jugador)))
	_verificar(max_desfase < 0.6, "si el jugador gira 1 s seguido, la camara va casi pegada a el")
	cam.yaw = 0.0
	cam.girar_a_mano(1.0)
	_verificar(_cerca(cam.yaw, 1.0), "girar a mano mueve la camara al instante")
	for i in 10:
		cam.seguir_jugador(0.0, 0.1)
	_verificar(absf(cam.yaw - 1.0) < 0.05, "durante la pausa la camara se queda donde la dejaste")
	for i in 60:
		cam.seguir_jugador(0.0, 0.1)
	_verificar(absf(cam.yaw) < 0.05, "despues de la pausa vuelve sola detras del jugador")
	cam.yaw = 1.0
	var atras := Vector2(cam.desfase_actual().x, cam.desfase_actual().z).normalized()
	_verificar(_cerca(atras.dot(Player.direccion_adelante(1.0)), -1.0), "con el mismo yaw, la camara queda detras de la direccion de avance")
	cam.free()
	print("Menus con teclado")
	var panel := Control.new()
	var cerrar := UIKit.boton("X")
	cerrar.set_meta("sin_foco_inicial", true)
	var comprar := UIKit.boton("BUY")
	panel.add_child(cerrar)
	panel.add_child(comprar)
	add_child(panel)
	UIKit.activar_foco(panel)
	_verificar(comprar.focus_mode == Control.FOCUS_ALL and cerrar.focus_mode == Control.FOCUS_ALL, "los botones del menu se pueden enfocar con el teclado")
	_verificar(comprar.has_focus(), "el foco inicial va al primer boton util, no a cerrar")
	comprar.disabled = true
	UIKit.activar_foco(panel)
	_verificar(cerrar.has_focus(), "si no hay nada que comprar, el foco queda en cerrar")
	panel.queue_free()


func _test_ambiente() -> void:
	print("Ambiente")
	_verificar(AmbienceController.distrito_en(Vector3(0, 0, 0)) == "plaza", "centro = plaza")
	_verificar(AmbienceController.distrito_en(Vector3(0, 0, -240)) == "scrap_yard", "(0,-240) = isla 1")
	_verificar(AmbienceController.distrito_en(Vector3(240, 0, -240)) == "downtown", "(240,-240) = isla 2")
	_verificar(AmbienceController.distrito_en(Vector3(240, 0, 0)) == "industrial", "(240,0) = isla 3")
	_verificar(Formulas.elevacion_sol(GameConfig.HORA_ARENA) > Formulas.elevacion_sol(GameConfig.HORA_CIUDAD), "sol mas alto en la arena del coloso")


func _test_assets() -> void:
	print("Assets")
	var faltan: Array = []
	for zona in GameConfig.OBJETOS:
		for def in GameConfig.OBJETOS[zona]:
			if def.has("modelo") and not Modelos.existe(String(def["modelo"])):
				faltan.append(def["modelo"])
	for c in GameConfig.COLOSOS:
		if not Modelos.existe(String(c["modelo"])):
			faltan.append(c["modelo"])
	for m in [GameConfig.COLOSO["modelo_placa"], GameConfig.COLOSO["modelo_nucleo"], GameConfig.MARTILLO["modelo"]]:
		if not Modelos.existe(String(m)):
			faltan.append(m)
	_verificar(faltan.is_empty(), "todos los modelos de GameConfig existen %s" % [faltan])
	var iconos_ok := true
	for id in GameConfig.ZONAS:
		iconos_ok = iconos_ok and Iconos.zona(id) != null
	for id in GameConfig.MEJORAS:
		iconos_ok = iconos_ok and Iconos.cargar(String(GameConfig.MEJORAS[id]["icono"])) != null
	_verificar(iconos_ok, "iconos de zonas y mejoras cargan")
	var barril := Modelos.instanciar("ScrapBarrel", true)
	var tipos_ok := barril != null and Modelos.es_superficie(Modelos.material_de(barril, "Body")) and Modelos.material_de(barril, "Body").albedo_texture != null
	_verificar(tipos_ok, "el modelo trae su atlas de color y material de superficie")
	var caja := Vector3(2.7, 3.5, 2.7)
	Modelos.encajar(barril, caja)
	var l := Modelos.limites(barril)
	var escalado := AABB(l.position * barril.scale + barril.position, l.size * barril.scale)
	_verificar(escalado.size.x <= caja.x + 0.01 and escalado.size.y <= caja.y + 0.01 and absf(escalado.position.y) < 0.01, "el modelo encaja en su caja con la base en el suelo")
	barril.free()
	_verificar(AmbienceController.cubemap_cielo().get_layers() == 6, "el cielo del atardecer arma las 6 caras")


func _test_coloso() -> void:
	print("Coloso")
	var gs: Node = get_node("/root/GameState")
	gs.guardado_habilitado = false
	gs.reiniciar()
	var c := Coloso.crear(3)
	add_child(c)
	await get_tree().process_frame
	_verificar(c.placas.size() == 4 and c.placas[0].vida_max == 800.0 and c.nucleo.vida_max == 700.0, "coloso 3: placas de 800 y núcleo de 700")
	_verificar(c.estado == Coloso.Estado.INACTIVO and not c.esta_encendido(), "empieza dormido")
	_verificar(c._texto_consola().begins_with("El coloso está tirando motoso"), "consola apagada hasta romper 18 objetos")
	c._intentar_retar()
	_verificar(c.estado == Coloso.Estado.INACTIVO, "dormido no se puede retar")
	gs.rotos_por_zona["industrial"] = 6
	c.refrescar_aspecto()
	_verificar(c.esta_encendido() and c._material_ojos.albedo_color == GameColors.ROJO, "ojos rojos al despertar aunque el umbral de ojos sea mayor")
	c.actualizar(0.2)
	_verificar(c._cabeza.position.y > Coloso.ALTURA_PEDESTAL + 1.5, "el coloso despierto tiene movimiento de reposo")
	gs.rotos_por_zona["industrial"] = 9
	c.refrescar_aspecto()
	_verificar(c._material_ojos.albedo_color == GameColors.ROJO, "con 9 objetos rotos los ojos se ponen rojos")
	gs.rotos_por_zona["industrial"] = 18
	_verificar(c.esta_encendido() and c._texto_consola() == "DAÑO 40 REQUERIDO", "con 18 objetos se enciende, pero pide daño 40")
	c._intentar_retar()
	_verificar(c.estado == Coloso.Estado.INACTIVO, "con daño menor a 40 la consola no deja retar")
	gs.mejoras["damage"] = 12
	_verificar(c.nucleo.distancia_a(c.nucleo.global_position + Vector3(0, 0, 20)) > 11.0, "alcance medido desde la superficie")
	c.nucleo.recibir_golpe(100.0)
	_verificar(c.nucleo.vida == c.nucleo.vida_max, "nucleo protegido sin pelea")
	c._intentar_retar()
	_verificar(c.estado == Coloso.Estado.INTRO, "con daño 40 empieza la intro")
	c.actualizar(GameConfig.COLOSO["duracion_intro"] + 0.1)
	_verificar(c.estado == Coloso.Estado.ARMADURA, "pasa a ARMADURA")
	c.nucleo.recibir_golpe(100.0)
	_verificar(c.nucleo.vida == c.nucleo.vida_max, "nucleo inmune con placas")
	c.placas[0].recibir_golpe(40.0)
	_verificar(c.placas[0].vida == 760.0, "cada golpe quita el daño completo (sin tope)")
	for placa in c.placas:
		while not placa.roto:
			placa.recibir_golpe(40.0)
	_verificar(c.estado == Coloso.Estado.EXPUESTO, "4 placas rotas: nucleo expuesto")
	_verificar(c._material_ojos.albedo_color == GameColors.AMARILLO, "ojos amarillos indican núcleo expuesto")
	c.actualizar(16.1)
	_verificar(c.estado == Coloso.Estado.ARMADURA and c.placas_restantes() == 4, "a los 16 s vuelven las placas")
	for placa in c.placas:
		while not placa.roto:
			placa.recibir_golpe(40.0)
	while not c.nucleo.roto:
		c.nucleo.recibir_golpe(40.0)
	_verificar(c.estado == Coloso.Estado.DERROTADO and gs.coloso_vencido_p(3), "nucleo roto: victoria registrada")
	_verificar(c._material_ojos.albedo_color == Coloso.COLOR_OJO_VERDE, "al vencerlo los ojos pasan a verde")
	c.reiniciar()
	_verificar(c._texto_consola().begins_with("DAÑO") == false and c._texto_consola().find("derrotado") >= 0, "vencido y sin los otros 2: no se puede repetir")
	gs.colosos[1]["vencido"] = true
	gs.colosos[2]["vencido"] = true
	_verificar(c._texto_consola().begins_with("Maestría"), "con los 3 vencidos se habilita la maestria")
	c.iniciar_pelea(true)
	c.actualizar(GameConfig.COLOSO["duracion_intro"] + 0.1)
	var aviso_pendiente := BossWarning.mostrar(c, Vector3.ZERO, 14.0, 1.5)
	c.actualizar(GameConfig.COLOSO["inactividad_reinicio"] + 0.1)
	_verificar(c.estado == Coloso.Estado.INACTIVO, "60 s sin actividad reinicia la pelea")
	_verificar(aviso_pendiente != null and aviso_pendiente.is_queued_for_deletion(), "reiniciar el jefe elimina los ataques pendientes")
	c.queue_free()


func _test_destruccion() -> void:
	var gs: Node = get_node("/root/GameState")
	gs.reiniciar()
	var def := GameConfig.objeto_por_id("scrap_yard", "scrap_barrel").duplicate(true)
	def["respawn"] = 0.7
	var objeto := Destructible.crear(def, "scrap_yard")
	add_child(objeto)
	objeto.recibir_golpe(100.0)
	var pago: int = gs.scrap
	objeto.recibir_golpe(100.0)
	_verificar(not objeto.activo and gs.objetos_rotos == 1 and gs.scrap == pago, "romper paga una vez aunque se vuelva a golpear")
	_verificar(get_tree().get_nodes_in_group("fragmentos").size() > 0, "al romper aparecen bloques separados")
	await get_tree().create_timer(1.5).timeout
	_verificar(objeto.activo and objeto.vida == objeto.vida_max and objeto._raiz_visual.visible, "el objeto reaparece con vida y modelo restaurados")
	_verificar(get_tree().get_nodes_in_group("fragmentos").is_empty(), "los bloques temporales se eliminan")
	objeto.queue_free()


func _test_viaje_isla() -> void:
	var gs: Node = get_node("/root/GameState")
	gs.reiniciar()
	gs.saltar_tutorial()
	var escena = load("res://scenes/main.tscn").instantiate()
	add_child(escena)
	await get_tree().process_frame
	var inicio: Vector3 = escena.jugador.global_position
	escena.viajar_a("downtown")
	var panel: UnlockPanel = escena.hud.paneles["unlock_downtown"]
	_verificar(panel.abierto and not gs.zona_abierta("downtown"), "viajar a isla bloqueada muestra la compra")
	panel._confirmar.pressed.emit()
	_verificar(not gs.zona_abierta("downtown") and escena.jugador.global_position == inicio, "sin chatarra no se desbloquea ni viaja")
	gs.agregar_scrap(1500)
	panel._confirmar.pressed.emit()
	_verificar(gs.zona_abierta("downtown") and gs.scrap == 0 and not panel.abierto, "la compra cobra una vez y cierra el panel")
	_verificar(escena.jugador.global_position == CityWorld.PUNTOS_ENTRADA["downtown"], "comprar la isla lleva al jugador a la entrada")
	escena.viajar_a("downtown")
	_verificar(gs.scrap == 0 and not panel.abierto, "volver a una isla abierta no vuelve a cobrar")
	escena.queue_free()
	await get_tree().process_frame
