extends Node
# The dedicated server. Its root node is called Main and the child Net, the same
# path as in the game, so their messages meet. net.gd is copied from ../scripts.


func _ready() -> void:
	var net = load("res://net.gd").new()
	net.name = "Net"
	net.verbose = true
	add_child(net)
	var port := int(OS.get_environment("PORT"))
	if port <= 0:
		port = 24567
	var problem: String = net.serve(port)
	if problem != "":
		printerr(problem)
		get_tree().quit(1)
		return
	Engine.max_fps = 30
	print("Proving Ground server listening on port %d" % port)
