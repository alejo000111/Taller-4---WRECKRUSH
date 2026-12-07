class_name Hud
extends CanvasLayer

signal viaje_pedido(destino: String)

var jugador: Player
var paneles: Dictionary = {}

var _dano: Label
var _ritmo: Label
var _scrap: Label
var _meta_texto: Label
var _meta_barra: ProgressBar
var _meta_panel: PanelContainer
var _meta_boton: Button
var _punto_mejoras: Panel
var _boton_mejoras: Button
var _contenedor_jefe: PanelContainer
var _jefe_nombre: Label
var _jefe_barra: ProgressBar
var _jefe_objetivo: Label
var _toasts: VBoxContainer
var _aviso: PanelContainer
var _aviso_texto: Label
var _aviso_barra: ProgressBar
var _casillas: Array[Button] = []
var _vida: ProgressBar
var _muerte: ColorRect
var _muerte_texto: Label
var _tutorial: PanelContainer
var _tutorial_titulo: Label
var _tutorial_texto: Label
var _tutorial_paso: Label
var _victoria: Control
var _victoria_insignia: TextureRect
var _victoria_titulo: Label
var _victoria_texto: Label
var _siguiente_isla: Button
var _destino_victoria: String = ""
var _fps: Label
var _filas: VBoxContainer
var _fila_texto: Array[Label] = []
var _fila_valor: Array[Label] = []
var _fila_barra: Array[ProgressBar] = []
var _combo: Label
var _combo_barra: ProgressBar
var _vida_texto: Label
var _combo_tween: Tween
var _tutorial_tween: Tween


func _ready() -> void:
	layer = 5
	_construir_perfil()
	_construir_menu()
	_construir_centro()
	_construir_inferior()
	_construir_tutorial()
	_construir_superposiciones()
	_construir_paneles()
	_construir_portada()
	GameState.scrap_cambio.connect(func(_v: int) -> void: _refrescar_recursos())
	GameState.mejora_comprada.connect(func(_i: String, _n: int) -> void: _refrescar_recursos())
	GameState.toast.connect(mostrar_toast)
	GameState.prompt_cambio.connect(_al_cambiar_prompt)
	GameState.boss_estado.connect(_al_estado_jefe)
	GameState.tutorial_cambio.connect(func(_p: int) -> void: _refrescar_tutorial())
	GameState.coloso_vencido.connect(_mostrar_coloso_vencido)
	GameState.maestria_terminada.connect(_mostrar_maestria)
	GameState.juego_completado.connect(_mostrar_final)
	_refrescar_todo()


func _process(_delta: float) -> void:
	var meta := GameState.siguiente_meta()
	_meta_texto.text = _texto_meta(meta)
	_meta_barra.value = clampf(float(meta["actual"]) / maxf(float(meta["meta"]), 1.0), 0.0, 1.0)
	_punto_mejoras.visible = GameState.hay_mejora_asequible()
	_refrescar_filas()
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if jugador != null:
		_vida.visible = not jugador.muerto
		_vida.value = jugador.salud / GameState.vida_maxima()
		_vida_texto.text = "VIDA  %d / %d" % [ceili(jugador.salud), int(GameState.vida_maxima())]
		_vida.modulate = Color(1, 0.55, 0.55) if _vida.value < 0.35 and int(Time.get_ticks_msec() / 200) % 2 == 0 else Color.WHITE
	_combo_barra.value = GameState.tiempo_combo_restante()


func _anclar(c: Control, preset: int, izq: float, arr: float, der: float, aba: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = izq
	c.offset_top = arr
	c.offset_right = der
	c.offset_bottom = aba


func _refrescar_filas() -> void:
	var numero := GameState.proximo_coloso()
	if numero == 0:
		_filas.visible = false
		return
	var def: Dictionary = GameConfig.COLOSOS[numero - 1]
	var resumen := GameState.resumen_coloso(numero)
	var datos: Array = []
	if not GameState.zona_abierta(def["zona"]):
		var costo := int(GameConfig.ZONAS[def["zona"]]["costo"])
		datos.append(["Chatarra para abrir la isla", GameState.scrap, costo, Formulas.abreviar(minf(GameState.scrap, costo)), Formulas.abreviar(costo)])
	else:
		var rotos: int = resumen["rotos"]
		var umbral: int = resumen["meta_objetos"]
		datos.append(["Objetos rotos", rotos, umbral, str(rotos), str(umbral)])
	var dano: float = resumen["dano"]
	var requerido: float = resumen["dano_requerido"]
	datos.append(["Daño", dano, requerido, GameConfig.texto_dano(dano), GameConfig.texto_dano(requerido)])
	var vida_ok := GameState.vida_maxima()
	var vida_rec: float = GameConfig.VIDA_RECOMENDADA[numero - 1]
	datos.append(["Vida recomendada", vida_ok, vida_rec, str(int(vida_ok)), str(int(vida_rec))])
	_filas.visible = true
	for i in _fila_texto.size():
		var visible_ := i < datos.size()
		_fila_texto[i].get_parent().visible = visible_
		_fila_barra[i].visible = visible_
		if not visible_:
			continue
		var d: Array = datos[i]
		var completo := float(d[1]) >= float(d[2])
		_fila_texto[i].text = "%s · %s" % [def["nombre"], d[0]]
		_fila_valor[i].text = "LISTO" if completo else "%s / %s" % [d[3], d[4]]
		_fila_valor[i].add_theme_color_override("font_color", Color("#9CF0A8") if completo else GameColors.BLANCO)
		_fila_barra[i].value = clampf(float(d[1]) / maxf(float(d[2]), 1.0), 0.0, 1.0)


func _al_cambiar_combo(combo: int, bono: float) -> void:
	if combo < 3:
		_combo.visible = false
		return
	_combo.visible = true
	var texto := "COMBO x%d" % combo
	if bono > 0.0:
		texto += "\n+%d%% chatarra" % roundi(bono * 100.0)
	if GameState.en_frenesi():
		texto += "\n¡FRENESÍ!"
		_combo.add_theme_color_override("font_color", GameColors.ROJO)
	else:
		_combo.add_theme_color_override("font_color", GameColors.NARANJA)
	_combo.text = texto
	_combo.add_theme_font_size_override("font_size", mini(28 + combo, 48))
	if combo in [10, 25, 50, 100]:
		GameState.toast.emit("¡COMBO x%d!" % combo, "good")
		Fx.sacudida_camara.emit(0.5)
		Sfx.reproducir("comprar", -4.0, 1.0 + combo * 0.01)
	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo.scale = Vector2(1.18, 1.18)
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo, "scale", Vector2.ONE, 0.12)


func _texto_meta(meta: Dictionary) -> String:
	if meta["listo"]:
		return "LISTO: %s" % meta["texto"]
	return "SIGUIENTE: %s  %s/%s" % [meta["texto"], Formulas.abreviar(meta["actual"]), Formulas.abreviar(meta["meta"])]


func _construir_perfil() -> void:
	var caja := PanelContainer.new()
	caja.position = Vector2(16, 14)
	caja.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.17, 0.18, 0.21, 0.88), GameColors.NARANJA, 12, 3, 10))
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_dano = UIKit.etiqueta("", 20, GameColors.AMARILLO)
	col.add_child(UIKit.con_icono(Iconos.DANO, _dano, 30))
	_ritmo = UIKit.etiqueta("", 15, Color("#B8BDC8"))
	col.add_child(UIKit.con_icono(Iconos.VELOCIDAD, _ritmo, 24, 11))
	caja.add_child(col)
	add_child(caja)


func _construir_menu() -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(16, 88)
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	_boton_mejoras = _boton_menu(col, "MEJORAS [U]", GameColors.AMARILLO.darkened(0.25), "upgrades", Iconos.MEJORAS)
	_punto_mejoras = UIKit.punto_rojo()
	_punto_mejoras.position = Vector2(-6, -6)
	_boton_mejoras.add_child(_punto_mejoras)
	_boton_menu(col, "CONFIGURACIÓN [TAB]", GameColors.CIAN.darkened(0.45), "settings", Iconos.AJUSTES)
	_boton_menu(col, "COLOSOS [B]", GameColors.NARANJA.darkened(0.35), "colossi", Iconos.JEFE)


func _boton_menu(padre: Control, texto: String, color: Color, panel: String, icono: Texture2D) -> Button:
	var b := UIKit.boton(texto, color, Vector2(184, 40), 15)
	UIKit.poner_icono(b, icono, 28)
	b.pressed.connect(func() -> void: abrir_panel(panel))
	padre.add_child(b)
	return b


func _construir_centro() -> void:
	var raiz := VBoxContainer.new()
	_anclar(raiz, Control.PRESET_CENTER_TOP, -260, 12, 260, 12)
	raiz.add_theme_constant_override("separation", 6)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)
	var recursos := HBoxContainer.new()
	recursos.alignment = BoxContainer.ALIGNMENT_CENTER
	recursos.add_theme_constant_override("separation", 12)
	recursos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrap = _pildora(recursos, "CHATARRA 0", GameColors.AMARILLO, Iconos.SCRAP)
	raiz.add_child(recursos)
	var meta := PanelContainer.new()
	_meta_panel = meta
	meta.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.17, 0.18, 0.21, 0.85), GameColors.AMARILLO.darkened(0.3), 10, 2, 6))
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var metacol := VBoxContainer.new()
	_meta_texto = UIKit.etiqueta("", 13, GameColors.AMARILLO, HORIZONTAL_ALIGNMENT_CENTER)
	metacol.add_child(UIKit.con_icono(Iconos.FLECHA, _meta_texto, 16, 4, true))
	_meta_barra = UIKit.barra(GameColors.AMARILLO, Vector2(0, 7))
	metacol.add_child(_meta_barra)
	_filas = VBoxContainer.new()
	_filas.add_theme_constant_override("separation", 2)
	_filas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var fila := HBoxContainer.new()
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nombre := UIKit.etiqueta("", 11, Color("#C9CED8"))
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var valor := UIKit.etiqueta("", 11, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_RIGHT)
		fila.add_child(nombre)
		fila.add_child(valor)
		var barra := UIKit.barra(GameColors.CIAN, Vector2(0, 4))
		_filas.add_child(fila)
		_filas.add_child(barra)
		_fila_texto.append(nombre)
		_fila_valor.append(valor)
		_fila_barra.append(barra)
	metacol.add_child(_filas)
	meta.add_child(metacol)
	# Panel de objetivos: compacto, en el costado derecho, se muestra/oculta con O.
	var lateral := VBoxContainer.new()
	_anclar(lateral, Control.PRESET_TOP_RIGHT, -250, 24, -10, 24)
	lateral.add_theme_constant_override("separation", 4)
	lateral.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lateral)
	_meta_boton = UIKit.boton("OBJETIVOS [O]", GameColors.AMARILLO.darkened(0.45), Vector2(150, 28), 13)
	_meta_boton.size_flags_horizontal = Control.SIZE_SHRINK_END
	_meta_boton.focus_mode = Control.FOCUS_NONE
	_meta_boton.pressed.connect(alternar_objetivos)
	lateral.add_child(_meta_boton)
	meta.visible = false
	meta.custom_minimum_size = Vector2(240, 0)
	lateral.add_child(meta)
	_contenedor_jefe = PanelContainer.new()
	_contenedor_jefe.visible = false
	_contenedor_jefe.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.2, 0.08, 0.08, 0.8), GameColors.ROJO, 10, 2, 5))
	_contenedor_jefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jefecol := VBoxContainer.new()
	_jefe_nombre = UIKit.etiqueta("COLOSO", 16, GameColors.ROJO, HORIZONTAL_ALIGNMENT_CENTER)
	jefecol.add_child(UIKit.con_icono(Iconos.JEFE, _jefe_nombre, 26, 6, true))
	_jefe_barra = UIKit.barra(GameColors.ROJO, Vector2(0, 12))
	jefecol.add_child(_jefe_barra)
	_jefe_objetivo = UIKit.etiqueta("", 14, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	jefecol.add_child(_jefe_objetivo)
	_contenedor_jefe.add_child(jefecol)
	raiz.add_child(_contenedor_jefe)
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 4)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(_toasts)


func _pildora(padre: Control, texto: String, color: Color, icono: Texture2D) -> Label:
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.12, 0.13, 0.16, 0.9), color, 18, 3, 6))
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := UIKit.etiqueta(texto, 24, color)
	caja.add_child(UIKit.con_icono(icono, e, 36))
	padre.add_child(caja)
	return e


func _construir_inferior() -> void:
	var barra := HBoxContainer.new()
	_anclar(barra, Control.PRESET_CENTER_BOTTOM, -95, -86, 95, -16)
	barra.alignment = BoxContainer.ALIGNMENT_CENTER
	barra.add_theme_constant_override("separation", 8)
	add_child(barra)
	var b := UIKit.boton("", Color("#2B2F36"), Vector2(180, 66), 14)
	UIKit.poner_icono(b, Iconos.cargar(String(GameConfig.MARTILLO["icono"])), 48)
	b.disabled = false
	barra.add_child(b)
	_casillas.append(b)
	_aviso = PanelContainer.new()
	_anclar(_aviso, Control.PRESET_CENTER_BOTTOM, -190, -156, 190, -100)
	_aviso.visible = false
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.12, 0.13, 0.16, 0.92), GameColors.AMARILLO, 12, 3, 8))
	var avisocol := VBoxContainer.new()
	_aviso_texto = UIKit.etiqueta("", 20, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	avisocol.add_child(_aviso_texto)
	_aviso_barra = UIKit.barra(GameColors.AMARILLO, Vector2(0, 8))
	avisocol.add_child(_aviso_barra)
	_aviso.add_child(avisocol)
	add_child(_aviso)
	var wreck := UIKit.boton("ROMPER", GameColors.NARANJA, Vector2(140, 92), 20)
	UIKit.poner_icono(wreck, Iconos.WRECK, 52)
	wreck.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wreck.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	_anclar(wreck, Control.PRESET_BOTTOM_RIGHT, -166, -118, -26, -26)
	wreck.button_down.connect(func() -> void: GameState.boton_wreck = true)
	wreck.button_up.connect(func() -> void: GameState.boton_wreck = false)
	add_child(wreck)
	_vida = UIKit.barra(GameColors.ROJO, Vector2(260, 18))
	_anclar(_vida, Control.PRESET_BOTTOM_LEFT, 20, -44, 280, -26)
	_vida.max_value = 1.0
	_vida.visible = false
	_vida_texto = UIKit.etiqueta("", 13, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	_vida_texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vida.add_child(_vida_texto)
	add_child(_vida)
	_combo = UIKit.etiqueta("", 34, GameColors.NARANJA, HORIZONTAL_ALIGNMENT_RIGHT)
	_anclar(_combo, Control.PRESET_CENTER_RIGHT, -360, -70, -44, 70)
	_combo.pivot_offset = Vector2(316, 55)
	_combo.visible = false
	_combo_barra = UIKit.barra(GameColors.NARANJA, Vector2(0, 8))
	_combo_barra.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_combo_barra.offset_top = -8
	_combo_barra.offset_bottom = 0
	_combo.add_child(_combo_barra)
	add_child(_combo)
	GameState.combo_cambio.connect(_al_cambiar_combo)
	_fps = UIKit.etiqueta("", 13, Color("#8A909C"), HORIZONTAL_ALIGNMENT_RIGHT)
	_anclar(_fps, Control.PRESET_TOP_RIGHT, -90, 4, -8, 20)
	add_child(_fps)


func _construir_tutorial() -> void:
	_tutorial = PanelContainer.new()
	_anclar(_tutorial, Control.PRESET_CENTER_BOTTOM, -230, -250, 230, -170)
	_tutorial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.17, 0.18, 0.21, 0.9), GameColors.AMARILLO, 12, 3, 10))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_titulo = UIKit.etiqueta("", 20, GameColors.AMARILLO, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_tutorial_titulo)
	_tutorial_texto = UIKit.etiqueta("", 16, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	_tutorial_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_texto.custom_minimum_size = Vector2(400, 0)
	col.add_child(_tutorial_texto)
	_tutorial.add_child(col)
	_tutorial.visible = false
	add_child(_tutorial)


func _construir_superposiciones() -> void:
	_muerte = ColorRect.new()
	_muerte.color = Color(0.3, 0.02, 0.02, 0.55)
	_muerte.set_anchors_preset(Control.PRESET_FULL_RECT)
	_muerte.visible = false
	_muerte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_muerte_texto = UIKit.etiqueta("", 46, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	_muerte_texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_muerte_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_muerte.add_child(_muerte_texto)
	add_child(_muerte)
	_victoria = Control.new()
	_victoria.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victoria.visible = false
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.6)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victoria.add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victoria.add_child(centro)
	var tarjeta := PanelContainer.new()
	tarjeta.add_theme_stylebox_override("panel", UIKit.estilo(GameColors.GRIS_OSCURO, GameColors.AMARILLO, 18, 5, 26))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_victoria_insignia = UIKit.icono(Iconos.INSIGNIA_COLOSO, 128)
	_victoria_insignia.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_victoria_insignia)
	_victoria_titulo = UIKit.etiqueta("", 36, GameColors.AMARILLO, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_victoria_titulo)
	_victoria_texto = UIKit.etiqueta("", 22, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_victoria_texto)
	_siguiente_isla = UIKit.boton("SIGUIENTE ISLA", GameColors.CIAN.darkened(0.3), Vector2(240, 48), 20)
	_siguiente_isla.visible = false
	_siguiente_isla.pressed.connect(func() -> void:
		_victoria.visible = false
		GameState.cerrar_panel()
		viaje_pedido.emit(_destino_victoria))
	col.add_child(_siguiente_isla)
	var seguir := UIKit.boton("CONTINUAR", GameColors.NARANJA, Vector2(240, 52), 22)
	seguir.pressed.connect(func() -> void:
		_victoria.visible = false
		GameState.cerrar_panel())
	col.add_child(seguir)
	tarjeta.add_child(col)
	centro.add_child(tarjeta)
	add_child(_victoria)


func _construir_portada() -> void:
	var portada := Control.new()
	portada.set_anchors_preset(Control.PRESET_FULL_RECT)
	portada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := TextureRect.new()
	fondo.texture = Iconos.FONDO_CARGA
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portada.add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portada.add_child(centro)
	var logo := UIKit.icono(Iconos.LOGO, 0)
	logo.custom_minimum_size = Vector2(720, 360)
	centro.add_child(logo)
	add_child(portada)
	var t := portada.create_tween()
	t.tween_interval(1.4)
	t.tween_property(portada, "modulate:a", 0.0, 0.6)
	t.tween_callback(portada.queue_free)


func _construir_paneles() -> void:
	paneles["upgrades"] = UpgradesPanel.new()
	paneles["settings"] = SettingsPanel.new()
	paneles["colossi"] = ColossiPanel.new()
	for id in ["downtown", "industrial"]:
		var panel := UnlockPanel.new()
		panel.zona = id
		paneles["unlock_" + id] = panel
	for panel in paneles.values():
		add_child(panel)


func abrir_panel(nombre: String) -> void:
	if not paneles.has(nombre):
		return
	for otro in paneles.values():
		if otro != paneles[nombre] and otro.abierto:
			otro.cerrar()
	paneles[nombre].abrir()
	if nombre == "upgrades" and GameState.tutorial_paso == 1 and not GameState.tutorial_completo:
		GameState.toast.emit("COMPRA DAÑO", "good")


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("open_upgrades"):
		_alternar("upgrades")
	elif evento.is_action_pressed("open_settings"):
		_alternar("settings")
	elif evento.is_action_pressed("open_colossi"):
		_alternar("colossi")
	elif evento.is_action_pressed("toggle_objectives") and not GameState.hay_panel_abierto():
		alternar_objetivos()


func alternar_objetivos() -> void:
	_meta_panel.visible = not _meta_panel.visible
	_meta_boton.text = "OCULTAR [O]" if _meta_panel.visible else "OBJETIVOS [O]"


func _alternar(nombre: String) -> void:
	if paneles[nombre].abierto:
		paneles[nombre].cerrar()
	else:
		abrir_panel(nombre)


func mostrar_toast(texto: String, tipo: String = "neutral") -> void:
	var color := GameColors.BLANCO
	var borde := Color("#8A909C")
	if tipo == "good":
		color = Color("#9CF0A8")
		borde = Color("#4C8A5A")
	elif tipo == "bad":
		color = Color("#FF9A9A")
		borde = GameColors.ROJO
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.1, 0.11, 0.14, 0.92), borde, 10, 2, 6))
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var etiqueta := UIKit.etiqueta(texto, 20, color, HORIZONTAL_ALIGNMENT_CENTER)
	if tipo == "good":
		caja.add_child(UIKit.con_icono(Iconos.OK, etiqueta, 22, 6, true))
	elif tipo == "bad":
		caja.add_child(UIKit.con_icono(Iconos.CERRAR, etiqueta, 18, 6, true))
	else:
		caja.add_child(etiqueta)
	_toasts.add_child(caja)
	while _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
		_toasts.remove_child(_toasts.get_child(0))
	var t := caja.create_tween()
	t.tween_interval(2.0)
	t.tween_property(caja, "modulate:a", 0.0, 0.5)
	t.tween_callback(caja.queue_free)


func _refrescar_todo() -> void:
	_refrescar_recursos()
	_refrescar_casillas()
	_refrescar_tutorial()


func _refrescar_recursos() -> void:
	_scrap.text = "CHATARRA %s" % Formulas.abreviar(GameState.scrap)
	_dano.text = "DAÑO %s" % GameConfig.texto_dano(GameState.dano_base_golpe())
	_ritmo.text = "GOLPE CADA %.2fs" % GameState.cooldown_ataque()


func _refrescar_casillas() -> void:
	_casillas[0].text = "1\n%s" % GameConfig.MARTILLO["nombre"]
	_casillas[0].add_theme_stylebox_override("normal", UIKit.estilo(Color("#2B2F36"), GameColors.AMARILLO, 10, 4))


func _al_cambiar_prompt(texto: String, progreso: float) -> void:
	_aviso.visible = texto != ""
	_aviso_texto.text = "[E]  " + texto
	_aviso_barra.visible = progreso > 0.0
	_aviso_barra.value = progreso


func _al_estado_jefe(datos: Dictionary) -> void:
	_contenedor_jefe.visible = datos["activo"]
	if not _contenedor_jefe.visible:
		return
	_jefe_nombre.text = datos["nombre"]
	_jefe_barra.value = datos["proporcion"]
	_jefe_objetivo.text = datos["objetivo"]


func _refrescar_tutorial() -> void:
	if _tutorial_tween != null and _tutorial_tween.is_valid():
		_tutorial_tween.kill()
	if GameState.tutorial_completo:
		_tutorial.visible = false
		return
	var paso := mini(GameState.tutorial_paso, GameConfig.TUTORIAL.size() - 1)
	var datos: Dictionary = GameConfig.TUTORIAL[paso]
	_tutorial_titulo.text = "%s  (%d/%d)" % [datos["titulo"], paso + 1, GameConfig.TUTORIAL.size()]
	_tutorial_texto.text = datos["texto"]
	_tutorial.modulate.a = 1.0
	_tutorial.visible = true
	_tutorial_tween = create_tween()
	_tutorial_tween.tween_interval(6.0)
	_tutorial_tween.tween_property(_tutorial, "modulate:a", 0.0, 0.6)
	_tutorial_tween.tween_callback(func() -> void: _tutorial.visible = false)


func mostrar_muerte(restante: float) -> void:
	_muerte.visible = true
	_muerte_texto.text = "CREÍAS QUE PODÍAS DESAFIAR AL ESTADO?\nVUELVES A LA PATRIA MILAGRO EN: %d" % int(ceil(restante))


func ocultar_muerte() -> void:
	_muerte.visible = false


func _mostrar_coloso_vencido(r: Dictionary) -> void:
	await get_tree().create_timer(1.2).timeout
	_victoria_insignia.texture = Iconos.INSIGNIA_COLOSO
	_victoria_titulo.text = "%s DERROTADO" % r["nombre"]
	var lineas := "TIEMPO DE PELEA %s" % Formulas.formato_tiempo(r["tiempo"])
	lineas += "\nMEJOR TIEMPO %s" % Formulas.formato_tiempo(r["mejor_tiempo"])
	if r["nuevo_record"]:
		lineas += "\n¡NUEVO RÉCORD!"
	if int(r["scrap"]) > 0:
		lineas = "+%s CHATARRA\n" % Formulas.abreviar(r["scrap"]) + lineas
	lineas += "\nSus ojos se vuelven verdes."
	if int(r["numero"]) < GameConfig.COLOSOS.size():
		lineas += "\nSIGUIENTE ISLA: revisa el costo o viaja si ya está abierta."
	_mostrar_tarjeta(lineas)
	if int(r["numero"]) < GameConfig.COLOSOS.size():
		_destino_victoria = String(GameConfig.COLOSOS[int(r["numero"])]["zona"])
		_siguiente_isla.visible = true


func _mostrar_maestria(r: Dictionary) -> void:
	await get_tree().create_timer(1.2).timeout
	_victoria_insignia.texture = Iconos.INSIGNIA_COLOSO
	_victoria_titulo.text = "MAESTRÍA · %s" % r["nombre"]
	var lineas := "TIEMPO DE PELEA %s\n%s\nESTRELLAS %d / %d" % [Formulas.formato_tiempo(r["tiempo"]), "SIN RECIBIR DAÑO" if r["sin_dano"] else "RECIBISTE DAÑO", int(r["estrellas"]), int(GameConfig.COLOSO["estrellas_maximas"])]
	lineas += "\nMEJOR TIEMPO %s" % Formulas.formato_tiempo(r["mejor_tiempo"])
	if r["nuevo_record"]:
		lineas += "\n¡NUEVO RÉCORD!"
	_mostrar_tarjeta(lineas)


func _mostrar_final(r: Dictionary) -> void:
	await get_tree().create_timer(2.5).timeout
	_victoria_insignia.texture = Iconos.INSIGNIA_LEYENDA
	_victoria_titulo.text = "TODOS LOS COLOSOS DERROTADOS"
	_mostrar_tarjeta("TIEMPO TOTAL %s\nOBJETOS ROTOS %d\n\nVuelve a cualquier consola para el modo MAESTRÍA:\nvence al coloso rápido o sin recibir daño." % [Formulas.formato_tiempo(r["tiempo_total"]), int(r["objetos_rotos"])])


func _mostrar_tarjeta(texto: String) -> void:
	_siguiente_isla.visible = false
	_victoria_texto.text = texto
	if not _victoria.visible:
		GameState.abrir_panel()
	_victoria.visible = true
	UIKit.activar_foco(_victoria)
