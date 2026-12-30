class_name Shatter
extends RefCounted

static func soup(mesh: Mesh, surface: int, xf: Transform3D) -> Array:
    var a: = mesh.surface_get_arrays(surface)
    var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var n = a[Mesh.ARRAY_NORMAL]
    var u = a[Mesh.ARRAY_TEX_UV]
    var idx = a[Mesh.ARRAY_INDEX]
    var count: int = idx.size() if idx != null and idx.size() > 0 else v.size()
    var P: = PackedVector3Array(); var N: = PackedVector3Array(); var U: = PackedVector2Array()
    P.resize(count); N.resize(count); U.resize(count)
    var nb: = xf.basis.inverse().transposed()
    for i in count:
        var j: int = idx[i] if idx != null and idx.size() > 0 else i
        P[i] = xf * v[j]
        N[i] = (nb * n[j]).normalized() if n != null and n.size() > 0 else Vector3.UP
        U[i] = u[j] if u != null and u.size() > 0 else Vector2.ZERO
    return [P, N, U]

static func clip(s: Array, d: Vector3, w: float) -> Array:
    var P: PackedVector3Array = s[0]; var N: PackedVector3Array = s[1]; var U: PackedVector2Array = s[2]
    var oP: = PackedVector3Array(); var oN: = PackedVector3Array(); var oU: = PackedVector2Array()
    for t in range(0, P.size(), 3):
        var k: = [d.dot(P[t]) - w, d.dot(P[t + 1]) - w, d.dot(P[t + 2]) - w]
        if k[0] <= 0.0 and k[1] <= 0.0 and k[2] <= 0.0:
            for i in 3:
                oP.append(P[t + i]); oN.append(N[t + i]); oU.append(U[t + i])
            continue
        if k[0] > 0.0 and k[1] > 0.0 and k[2] > 0.0:
            continue
        var qp: = []; var qn: = []; var qu: = []
        for i in 3:
            var j: = (i + 1) % 3
            if k[i] <= 0.0:
                qp.append(P[t + i]); qn.append(N[t + i]); qu.append(U[t + i])
            if (k[i] <= 0.0) !=(k[j] <= 0.0):
                var f: float = k[i] / (k[i] - k[j])
                qp.append(P[t + i].lerp(P[t + j], f)); qn.append(N[t + i].lerp(N[t + j], f)); qu.append(U[t + i].lerp(U[t + j], f))
        for i in range(1, qp.size() - 1):
            for j in [0, i, i + 1]:
                oP.append(qp[j]); oN.append(qn[j]); oU.append(qu[j])
    return [oP, oN, oU]

static func cells(s: Array, seeds: Array) -> Array:
    var out: = []
    for i in seeds.size():
        var c: = s
        for j in seeds.size():
            if j == i:
                continue
            var d: Vector3 = seeds[j] - seeds[i]
            c = clip(c, d, d.dot((seeds[i] + seeds[j]) * 0.5))
            if c[0].is_empty():
                break
        if c[0].size() < 9:
            continue
        out.append(piece(c))
    return out

static func piece(c: Array) -> Dictionary:
    var box: = AABB(c[0][0], Vector3.ZERO)
    for p in c[0]:
        box = box.expand(p)
    var mid: = box.get_center()
    var P: = PackedVector3Array(); P.resize(c[0].size())
    for i in P.size():
        P[i] = c[0][i] - mid
    var a: = []; a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = c[1]; a[Mesh.ARRAY_TEX_UV] = c[2]
    var m: = ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
    return {"mesh": m, "center": mid, "box": box}

static var _inside: StandardMaterial3D

static func inside() -> Material:
    if _inside == null:
        _inside = StandardMaterial3D.new()
        _inside.albedo_color = Color(0.12, 0.105, 0.1)
        _inside.roughness = 1.0
        _inside.cull_mode = BaseMaterial3D.CULL_FRONT
    return _inside
