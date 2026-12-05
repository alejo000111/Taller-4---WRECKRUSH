class_name UpgradesPanel
extends BasePanel

var _lista: VBoxContainer


func _init() -> void:
	super._init("MEJORAS", GameColors.AMARILLO, 780.0, Iconos.MEJORAS)


func construir() -> void:
	var desplazable := ScrollContainer.new()
	desplazable.custom_minimum_size = Vector2(0, 470)
	desplazable.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	contenido.add_child(desplazable)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 8)
	desplazable.add_child(_lista)
	GameState.scrap_cambio.connect(func(_v: int) -> void: if abierto: refrescar())


func refrescar() -> void:
	limpiar(_lista)
	_lista.add_child(UIKit.con_icono(Iconos.SCRAP, UIKit.etiqueta("CHATARRA  %s" % Formulas.abreviar(GameState.scrap), 22, GameColors.AMARILLO), 32))
	var ayuda := UIKit.etiqueta("DAÑO y VELOCIDAD: rompes más rápido. VIDA: aguantas los golpes de los colosos. TIEMPO y BONO DE COMBO: la racha dura más y paga más. FRENESÍ: se activa antes y te hace más veloz.", 15, Color("#B8BDC8"))
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.custom_minimum_size = Vector2(600, 0)
	_lista.add_child(ayuda)
	for id in GameConfig.ORDEN_MEJORAS:
		_lista.add_child(_tarjeta(id, GameConfig.MEJORAS[id]))
	var requisito := "Los colosos requieren DAÑO 25 / 35 / 40 (niveles 6 / 10 / 12)."
	_lista.add_child(UIKit.etiqueta(requisito, 15, Color("#8A909C")))
	if abierto:
		enfocar()


func _valor_texto(id: String, nivel: int) -> String:
	match id:
		"combo_time":
			return "%.1f s entre golpes" % (float(GameConfig.COMBO["ventana"]) + float(GameConfig.COMBO["ventana_por_nivel"]) * nivel)
		"combo_power":
			var por_tramo := (float(GameConfig.COMBO["bono"]) + float(GameConfig.COMBO["bono_por_nivel"]) * nivel) * 100.0
			var tope := (float(GameConfig.COMBO["bono_max"]) + float(GameConfig.COMBO["bono_max_por_nivel"]) * nivel) * 100.0
			return "+%d%% cada 5 golpes (tope +%d%%)" % [roundi(por_tramo), roundi(tope)]
		"frenzy":
			return "frenesí con %d golpes" % maxi(int(GameConfig.COMBO["frenesi"]) + int(GameConfig.COMBO["frenesi_por_nivel"]) * nivel, 5)
	if id == "health":
		return "%d de vida" % int(minf(GameConfig.VIDA_INICIAL + GameConfig.VIDA_POR_NIVEL * nivel, GameConfig.VIDA_JUGADOR))
	if id == "damage":
		return "%s por golpe" % GameConfig.texto_dano(Formulas.dano_golpe(float(GameConfig.MARTILLO["dano"]), nivel))
	return "cada %.3fs" % Formulas.cooldown_ataque(float(GameConfig.MARTILLO["cooldown"]), nivel)


func _tarjeta(id: String, def: Dictionary) -> Control:
	var nivel := GameState.nivel_mejora(id)
	var estado := GameState.estado_mejora(id)
	var tarjeta := UIKit.tarjeta()
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	tarjeta.add_child(fila)
	var icono := PanelContainer.new()
	icono.custom_minimum_size = Vector2(64, 64)
	icono.add_theme_stylebox_override("panel", UIKit.estilo(GameColors.AMARILLO.darkened(0.55), GameColors.AMARILLO, 12, 3, 4))
	icono.add_child(UIKit.icono(Iconos.cargar(String(def["icono"])), 56))
	fila.add_child(icono)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UIKit.etiqueta("%s   LV %d/%d" % [def["nombre"], nivel, int(def["max"])], 20))
	var siguiente := _valor_texto(id, nivel + 1) if nivel < int(def["max"]) else "MÁX"
	info.add_child(UIKit.etiqueta("%s  >  %s" % [_valor_texto(id, nivel), siguiente], 16, Color("#B8BDC8")))
	if nivel < int(def["max"]) and not estado["ok"]:
		var falta := GameState.precio_mejora(id) - GameState.scrap
		info.add_child(UIKit.etiqueta("FALTAN %d DE SCRAP" % falta, 14, Color("#FF9A9A")))
	fila.add_child(info)
	var acciones := VBoxContainer.new()
	fila.add_child(acciones)
	var comprar: Button
	if nivel >= int(def["max"]):
		comprar = UIKit.boton("AL MÁXIMO", Color("#5A5F6A"), Vector2(190, 48), 16)
		UIKit.poner_icono(comprar, Iconos.OK, 26)
		comprar.disabled = true
	else:
		comprar = UIKit.boton("COMPRAR  %s" % Formulas.abreviar(GameState.precio_mejora(id)), GameColors.AMARILLO.darkened(0.25), Vector2(190, 48), 16)
		UIKit.poner_icono(comprar, Iconos.SCRAP, 30)
		comprar.disabled = not estado["ok"]
		comprar.pressed.connect(func() -> void: _comprar(id))
	acciones.add_child(comprar)
	if nivel < int(def["max"]):
		var plan := GameState.plan_compra_mejoras(id)
		var maximo := UIKit.boton("GASTARME TODA LA LUKA (+%d)" % int(plan["niveles"]), GameColors.CIAN.darkened(0.45), Vector2(190, 40), 15)
		maximo.disabled = int(plan["niveles"]) == 0
		maximo.tooltip_text = "%d NIVELES · %d SCRAP" % [int(plan["niveles"]), int(plan["costo"])]
		maximo.pressed.connect(func() -> void: _comprar_max(id))
		acciones.add_child(maximo)
	return tarjeta


func _comprar(id: String) -> void:
	if GameState.comprar_mejora(id)["ok"]:
		Sfx.reproducir("comprar")
	else:
		Sfx.reproducir("error")
	refrescar()


func _comprar_max(id: String) -> void:
	var cantidad := GameState.comprar_max_mejoras(id)
	if cantidad > 0:
		Sfx.reproducir("comprar")
		GameState.toast.emit("%s +%d NIVELES" % [GameConfig.MEJORAS[id]["nombre"], cantidad], "good")
	else:
		Sfx.reproducir("error")
	refrescar()
