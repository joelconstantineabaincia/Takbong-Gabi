extends Node

var record_effect: AudioEffectRecord
var recording: AudioStreamWAV

func _ready() -> void:
	var bus_idx := AudioServer.get_bus_index("Record")
	record_effect = AudioServer.get_bus_effect(bus_idx, 0) as AudioEffectRecord
	print("Hold SPACE to shout 'Tahoooo!!!', release SPACE to save.")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		record_effect.set_recording_active(true)
		print("Recording...")
	elif event.is_action_released("ui_accept"):
		record_effect.set_recording_active(false)
		recording = record_effect.get_recording()
		if recording:
			recording.save_to_wav("res://assets/taho.wav")
			print("Saved to res://assets/taho.wav!")
