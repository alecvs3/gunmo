extends GutTest
## Tests for BossRehearsal presets, best-time / best-act persistence, and Defeat-screen label.

const TEST_PATH: String = "user://test_boss_records.cfg"


func before_each() -> void:
	_clean()


func after_each() -> void:
	_clean()


func _clean() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_presets_and_records_persist_fastest_time_only() -> void:
	var p3: Dictionary = BossRehearsal.preset_for(3)
	assert_eq(p3["name"], "The Understudy")
	assert_eq(p3["wave"], 25)
	assert_eq(BossRehearsal.best_time(3, TEST_PATH), -1.0)

	assert_true(BossRehearsal.record_clear(3, 195.0, 1, TEST_PATH))
	assert_false(BossRehearsal.record_clear(3, 220.0, 2, TEST_PATH), "slower does not overwrite")
	assert_almost_eq(BossRehearsal.best_time(3, TEST_PATH), 195.0, 0.01)
	assert_true(BossRehearsal.record_clear(3, 172.0, 0, TEST_PATH))
	assert_almost_eq(BossRehearsal.best_time(3, TEST_PATH), 172.0, 0.01)
	assert_eq(BossRehearsal.format_time(172.0), "2:52")


func test_attempt_records_best_act_and_defeat_button_label() -> void:
	BossRehearsal.record_attempt(2, 3, 0.24, TEST_PATH)
	BossRehearsal.record_attempt(2, 1, 0.60, TEST_PATH)
	assert_eq(BossRehearsal.best_act(2, TEST_PATH), 3)
	assert_eq(BossRehearsal.defeat_rehearse_label(2), "Rehearse The Listener")
