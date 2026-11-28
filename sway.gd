extends RefCounted
# Muelle amortiguado para balanceos (fusil, sonar, casco): x sigue al objetivo con algo de retraso y un rebote leve.

var x := Vector3.ZERO
var v := Vector3.ZERO


func step(target: Vector3, delta: float, stiffness := 60.0, damping := 12.0) -> Vector3:
	delta = minf(delta, 1.0 / 30.0)  # un tirón de fotogramas no lo dispara
	v += ((target - x) * stiffness - v * damping) * delta
	x += v * delta
	return x


func reset() -> void:
	x = Vector3.ZERO
	v = Vector3.ZERO
