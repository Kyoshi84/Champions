extends Node
## Przełączanie ekranów: menu -> prolog „Upadek Hufduhofu” (plansza 1: karczma, dalej droga w bitwie) -> Koszary <-> bitwa.

var current: Node = null

func _ready() -> void:
	go("menu")

func go(ekran: String, params: Dictionary = {}) -> void:
	get_tree().paused = false
	# „wstecz” w Androidzie zamyka grę tylko z menu; w walce i karczmie nie przerywa misji, w Koszarach cofa ekran
	get_tree().set_quit_on_go_back(ekran == "menu")
	TutorialManager.odlacz()
	if not ekran in ["bitwa", "karczma"]:
		Audio.stop_ambient()
	# menu i Koszary wypełniają cały ekran przy każdych proporcjach, plansze gry trzymają 16:9
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if ekran in ["menu", "koszary"] else Window.CONTENT_SCALE_ASPECT_KEEP
	if current != null:
		current.queue_free()
		current = null
	var n: Node
	match ekran:
		"karczma":
			n = TavernScene.new()
		"bitwa":
			var b := BattleScene.new()
			b.adv_id = str(params.get("przygoda", "piwnice_carroburga"))
			b.arena_id = str(params.get("arena", ""))
			b.trudnosc = str(params.get("trudnosc", "normal"))
			b.start_plansza = int(params.get("plansza", -1))
			n = b
		"koszary":
			var k := BarracksScene.new()
			k.start = params
			n = k
		"vfx_lab":
			n = VfxLab.new()
		_:
			n = MenuScene.new()
	n.set("main", self)
	current = n
	add_child(n)

## Pełnoekranowa plansza fabularna: kolejne strony tekstu, na końcu wywołuje 'po'.
## w_ramce = każda strona w złotej ramce z przyciskiem potwierdzenia (prolog w karczmie), inaczej pełny ekran.
func opowiesc(parent: Node, tytul: String, strony: Array, po: Callable, przycisk_konca: String = "Dalej", w_ramce: bool = false) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	parent.add_child(layer)
	var idx := [0]
	var holder := [null]
	var pokaz := func(self_ref: Callable):
		if holder[0] != null:
			holder[0].queue_free()
		var ostatnia: bool = idx[0] >= strony.size() - 1
		var dalej := func():
			if ostatnia:
				layer.queue_free()
				po.call()
			else:
				idx[0] += 1
				self_ref.call(self_ref)
		var napis: String = przycisk_konca if ostatnia else "Dalej"
		var ov := UiKit.ramka(tytul, str(strony[idx[0]]), napis, dalej) if w_ramce else UiKit.overlay(tytul, str(strony[idx[0]]), [[napis, dalej]])
		holder[0] = ov
		layer.add_child(ov)
	pokaz.call(pokaz)
