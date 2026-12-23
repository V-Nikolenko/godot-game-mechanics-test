## GUT pre-run hook: pins every run of the suite to Normal difficulty.
##
## SettingsState loads user://settings.cfg at boot, so a developer who last played on Hard
## would otherwise run the Normal-characterised suite on Hard. The override lives in Engine
## metadata (EnemyDifficulty.set_override), so no script reload can reset it. A test that
## needs another level sets it and restores Normal in after_each.
extends GutHookScript


func run() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
