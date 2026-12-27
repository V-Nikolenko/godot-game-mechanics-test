## `WreckSparks`: the bursts a wrecked gun bank throws (docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.14, §4.12). Intent tests; the
## per-ship rows are in test_carrier_phases.gd and test_heavy_gunship_phases.gd.
extends GutTest

const DT := 1.0 / 60.0


func _sparks() -> WreckSparks:
	var s := WreckSparks.new()
	add_child_autofree(s)
	s.set_process(false)  # hand-ticked
	return s


func test_off_then_on_then_off() -> void:
	var s := _sparks()
	assert_false(s.is_running(), "off by default")
	assert_false(s.emitting, "nothing emits before start()")
	s.start()
	assert_true(s.is_running())
	assert_true(s.emitting, "the first burst is immediate")
	s.stop()
	assert_false(s.is_running())
	assert_false(s.emitting)


func test_a_stopped_emitter_stays_off() -> void:
	var s := _sparks()
	s.start()
	s.stop()
	s._process(10.0)
	assert_false(s.emitting)


func test_bursts_repeat_within_the_interval() -> void:
	var s := _sparks()
	s.start()
	for i in 4:
		s.emitting = false
		var waited := 0.0
		while not s.emitting and waited < 2.0:
			s._process(DT)
			waited += DT
		assert_between(waited, WreckSparks.INTERVAL_MIN - DT, WreckSparks.INTERVAL_MAX + DT, "burst %d" % i)


func test_start_and_bursts_draw_nothing_from_the_global_stream() -> void:
	var s := _sparks()
	seed(5)
	var expected := randi()
	seed(5)
	s.start()
	for i in 200:
		s._process(DT)
	assert_eq(randi(), expected)
