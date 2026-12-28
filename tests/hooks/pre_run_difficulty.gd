## GUT pre-run hook: pins every run of the suite to Normal difficulty and to one fixed weapon loadout.
##
## SettingsState loads user://settings.cfg at boot, so a developer who last played on Hard
## would otherwise run the Normal-characterised suite on Hard. The override lives in Engine
## metadata (EnemyDifficulty.set_override), so no script reload can reset it. A test that
## needs another level sets it and restores Normal in after_each.
##
## The loadout is pinned for the same reason: LoadoutState loads user://loadout.cfg at boot
## (tests/helpers/loadout_fixture.gd). .gutconfig.json allows only one hook, so this one keeps
## its name.
extends GutHookScript

const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")


func run() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
	LoadoutFixture.pin()
