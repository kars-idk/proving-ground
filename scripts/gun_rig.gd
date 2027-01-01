class_name GunRig
extends Node3D



var body: MeshInstance3D
var bolt: MeshInstance3D
var magazine: MeshInstance3D
var handle: MeshInstance3D
var trigger: MeshInstance3D
var support: MeshInstance3D

var optic: = 0
var axis_y: = 0.07
var eye_z: = 0.18
var lens: MeshInstance3D
var lens_center: = Vector3.ZERO
var lens_half: = Vector2.ZERO
var tan_apparent: = 0.0
var muzzle: = Vector3(0, 0, -0.47)
var port: = Vector3(0.022, 0.006, -0.036)
var laser_origin: = Vector3.ZERO
var has_laser: = false
var rounds: MagRounds   # only on see-through magazines
