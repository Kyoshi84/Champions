extends GutHookScript
## Przed testami: samouczek wyłączony, żeby panele Odetty nie wstrzymywały scen w testach przepływu.
## Testy samouczka (test_samouczek.gd) włączają go same.

func run() -> void:
	TutorialManager.wlaczony = false
