class_name ObjetivoHud
extends CanvasLayer
## Cuadro pequeño con lo que toca hacer (el texto lo calcula Onboarding junto con la flecha)
## y el indicador del dash junto a la barra inferior.

const RUTA_ICONO_DASH := "res://assets/icons/ui/icon_dash.png"

var jugador: Player
var guia: Onboarding

var _cuadro: PanelContainer
var _texto: Label
var _dash_caja: Control
var _dash_icono: TextureRect
var _dash_barra: ProgressBar


static func cargar_icono_dash() -> Texture2D:
	if ResourceLoader.exists(RUTA_ICONO_DASH):
		return load(RUTA_ICONO_DASH) as Texture2D
	var imagen := Image.load_from_file(ProjectSettings.globalize_path(RUTA_ICONO_DASH))
	if imagen != null and not imagen.is_empty():
		return ImageTexture.create_from_image(imagen)
	return null


func _ready() -> void:
	layer = 1
	_cuadro = PanelContainer.new()
	_cuadro.position = Vector2(16, 244)
	_cuadro.custom_minimum_size = Vector2(184, 0)
	_cuadro.add_theme_stylebox_override("panel", UIKit.estilo(Color(0.1, 0.16, 0.2, 0.85), GameColors.CIAN, 10, 2, 6))
	_cuadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cuadro.visible = false
	_texto = UIKit.etiqueta("", 13, GameColors.BLANCO)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.custom_minimum_size = Vector2(170, 0)
	_cuadro.add_child(_texto)
	add_child(_cuadro)
	_dash_caja = Control.new()
	_dash_caja.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dash_caja.anchor_left = 0.5
	_dash_caja.anchor_right = 0.5
	_dash_caja.offset_left = 104
	_dash_caja.offset_right = 168
	_dash_caja.offset_top = -86
	_dash_caja.offset_bottom = -16
	_dash_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := Panel.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.add_theme_stylebox_override("panel", UIKit.estilo(Color("#2B2F36"), GameColors.CIAN.darkened(0.3), 12, 3, 0))
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash_caja.add_child(fondo)
	_dash_icono = UIKit.icono(cargar_icono_dash(), 40)
	_dash_icono.position = Vector2(12, 4)
	_dash_caja.add_child(_dash_icono)
	_dash_barra = UIKit.barra(GameColors.CIAN, Vector2(48, 8))
	_dash_barra.position = Vector2(8, 54)
	_dash_barra.size = Vector2(48, 8)
	_dash_barra.max_value = 1.0
	_dash_caja.add_child(_dash_barra)
	var tecla := UIKit.etiqueta("BLOQ MAYÚS", 9, GameColors.BLANCO, HORIZONTAL_ALIGNMENT_CENTER)
	tecla.position = Vector2(0, 42)
	tecla.size = Vector2(64, 12)
	tecla.add_theme_constant_override("outline_size", 2)
	_dash_caja.add_child(tecla)
	add_child(_dash_caja)


func _process(_delta: float) -> void:
	if jugador == null or not is_instance_valid(jugador):
		return
	var carga := jugador.dash_carga()
	_dash_barra.value = carga
	_dash_icono.modulate = Color.WHITE if carga >= 1.0 else Color(0.45, 0.5, 0.55, 0.9)
	var texto := ""
	if guia != null and GameState.tutorial_completo:
		texto = guia.texto_objetivo
	_cuadro.visible = texto != "" and not jugador.muerto and not GameState.hay_panel_abierto()
	if _texto.text != texto:
		_texto.text = texto
