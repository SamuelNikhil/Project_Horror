extends AudioStreamPlayer3D


func _ready():
	var Stream = stream
	if Stream is AudioStreamOggVorbis:
		Stream.loop = true
