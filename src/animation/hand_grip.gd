class_name HandGrip extends SkeletonModifier3D
## Keeps the hands on the weapon as WeaponView shows it. The clips already hold it there; this removes what blending,
## shaking and additive reactions add. Only arms are bent: the weapon is the truth about the hit and never moves.

const SOCKET := &"weapon_r"
## The left hand belongs to the handle if the clip holds it this close to it, metres. It lets go gradually.
const HOLDS_WITHIN_M: float = 0.07
const FREE_FROM_M: float = 0.2
## Middle of the fist in the space of a hand bone: along the fingers.
const FIST_ALONG_M: float = 0.08

var weapon: WeaponView
## Distance between the right fist and its place on the handle after the last run, metres. For tests.
var right_gap_m: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or not is_instance_valid(weapon) or not weapon.is_inside_tree():
		return
	var socket: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(SOCKET))
	# Both are placed by hand in every rendered frame. The interpolated transform would be one tick old here.
	var held: Transform3D = skeleton.global_transform.affine_inverse() * weapon.global_transform
	var from: Vector3 = socket.basis.y.normalized()
	var to: Vector3 = -held.basis.z.normalized()
	# The roll of the blade is left out: a handle is round, and the edge may be turned half round for a cut.
	var correction := Transform3D(Basis(_arc(from, to)), held.origin)
	correction = correction * Transform3D(Basis.IDENTITY, -socket.origin)
	right_gap_m = _place(skeleton, "Right", correction, 1.0)
	_place(skeleton, "Left", correction, _left_weight(skeleton, socket.origin, from))


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	if from.dot(to) < -0.999:
		return Quaternion(from.cross(Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT).normalized(), PI)
	return Quaternion(from, to)


func _left_weight(skeleton: Skeleton3D, grip: Vector3, along: Vector3) -> float:
	var hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(&"LeftHand"))
	var fist: Vector3 = hand * Vector3(0.0, FIST_ALONG_M, 0.0) - grip
	var off: float = (fist - along * fist.dot(along)).length()
	return 1.0 - smoothstep(HOLDS_WITHIN_M, FREE_FROM_M, off)


## Moves one hand by `correction` and bends the arm after it. Returns what is missing at full stretch.
func _place(skeleton: Skeleton3D, side: String, correction: Transform3D, weight: float) -> float:
	if weight <= 0.0:
		return 0.0
	var upper: int = skeleton.find_bone(side + "UpperArm")
	var lower: int = skeleton.find_bone(side + "LowerArm")
	var hand: int = skeleton.find_bone(side + "Hand")
	var a: Transform3D = skeleton.get_bone_global_pose(upper)
	var b: Transform3D = skeleton.get_bone_global_pose(lower)
	var c: Transform3D = skeleton.get_bone_global_pose(hand)
	var wanted: Transform3D = c.interpolate_with(correction * c, weight)
	var elbow: Vector3 = _elbow(a.origin, b.origin, c.origin, wanted.origin)
	var turned_a := Transform3D(Basis(_arc((b.origin - a.origin).normalized(), (elbow - a.origin).normalized())) * a.basis,
			a.origin)
	var way: Vector3 = (wanted.origin - elbow).normalized()
	var turned_b := Transform3D(Basis(_arc((c.origin - b.origin).normalized(), way)) * b.basis, elbow)
	var reached: Vector3 = elbow + way * b.origin.distance_to(c.origin)
	skeleton.set_bone_global_pose(upper, turned_a)
	skeleton.set_bone_global_pose(lower, turned_b)
	skeleton.set_bone_global_pose(hand, Transform3D(wanted.basis, reached))
	return reached.distance_to(wanted.origin)


## Elbow for a new place of the wrist, bent the same way as before.
static func _elbow(shoulder: Vector3, elbow: Vector3, wrist: Vector3, wanted: Vector3) -> Vector3:
	var upper: float = shoulder.distance_to(elbow)
	var lower: float = elbow.distance_to(wrist)
	var way: Vector3 = wanted - shoulder
	var length: float = clampf(way.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.9995)
	var along: Vector3 = way.normalized()
	# Carry the bend along with the turn of the whole arm, otherwise it can flip near a stretched arm.
	var bend: Vector3 = _arc((wrist - shoulder).normalized(), along) * (elbow - shoulder)
	bend -= along * bend.dot(along)
	if bend.length_squared() < 0.000001:
		bend = along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP)
	var reach: float = (upper * upper + length * length - lower * lower) / (2.0 * length)
	return shoulder + along * reach + bend.normalized() * sqrt(maxf(upper * upper - reach * reach, 0.0))
