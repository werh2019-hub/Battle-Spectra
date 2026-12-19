extends RefCounted
static var ground_texture
# Smooth stylized 3D surfaces; primitive normals preserve rounded silhouettes.
var vertices = PackedVector3Array()
var colors = PackedColorArray()
var normals = PackedVector3Array()

func tri(a,b,c,color):
	var n = (b-a).cross(c-a).normalized()
	for v in [a,c,b]:
		vertices.append(v)
		normals.append(n)
		colors.append(Color(color))

func smooth_tri(a,b,c,na,nb,nc,color):
	for pair in [[a,na],[c,nc],[b,nb]]:
		vertices.append(pair[0])
		normals.append(pair[1].normalized())
		colors.append(Color(color))

func smooth_quad(p,n,color):
	smooth_tri(p[0],p[1],p[2],n[0],n[1],n[2],color)
	smooth_tri(p[0],p[2],p[3],n[0],n[2],n[3],color)

func quad(a,b,c,d,color):
	tri(a,b,c,color)
	tri(a,c,d,color)

func box(at,size,color,rotation=Vector3.ZERO):
	var first=vertices.size()
	bevel(Vector3.ZERO,size,color,0.12)
	var basis=Basis.from_euler(rotation)
	for i in range(first,vertices.size()):
		vertices[i]=at+basis*vertices[i]
		normals[i]=basis*normals[i]

func tube(a,b,bottom,top,color,sides=6):
	sides=maxi(sides,12)
	var delta=b-a
	if delta.length()<0.00001:
		return
	var basis=Basis(Quaternion(Vector3.UP,delta.normalized()))
	var slope=(bottom-top)/delta.length()
	for i in sides:
		var t=float(i)/sides*TAU
		var u=float(i+1)/sides*TAU
		var x=basis*Vector3(cos(t),0,sin(t))
		var y=basis*Vector3(cos(u),0,sin(u))
		var nx=basis*Vector3(cos(t),slope,sin(t)).normalized()
		var ny=basis*Vector3(cos(u),slope,sin(u)).normalized()
		smooth_quad([a+x*bottom,b+x*top,b+y*top,a+y*bottom],[nx,nx,ny,ny],color)
		tri(a,a+x*bottom,a+y*bottom,color)
		tri(b,b+y*top,b+x*top,color)

func oval(at,size,color,sides=8,rings=4):
	sides=maxi(sides,16)
	rings=maxi(rings,8)
	for j in rings:
		var a=-PI*0.5+PI*j/rings
		var b=-PI*0.5+PI*(j+1)/rings
		for i in sides:
			var t=TAU*i/sides
			var u=TAU*(i+1)/sides
			var raw=[Vector3(cos(a)*cos(t),sin(a),cos(a)*sin(t)),Vector3(cos(b)*cos(t),sin(b),cos(b)*sin(t)),Vector3(cos(b)*cos(u),sin(b),cos(b)*sin(u)),Vector3(cos(a)*cos(u),sin(a),cos(a)*sin(u))]
			var points=[]
			var dirs=[]
			for v in raw:
				points.append(at+v*size)
				dirs.append((v/size).normalized())
			smooth_quad(points,dirs,color)

func bevel(at,size,color,cut=0.18):
	# Rounded box built from a subdivided cube projected onto a filleted surface.
	var half=size.abs()*0.5
	var radius=maxf(0.001,minf(half.x,minf(half.y,half.z))*clampf(cut*2.7,0.12,0.85))
	var inner=(half-Vector3.ONE*radius).max(Vector3.ZERO)
	var count=4
	for axis in 3:
		for sign_value in [-1,1]:
			var u=(axis+1)%3
			var v=(axis+2)%3
			for y in count:
				for x in count:
					var points=[]
					var dirs=[]
					for uv in [Vector2(x,y),Vector2(x+1,y),Vector2(x+1,y+1),Vector2(x,y+1)]:
						var point=Vector3.ZERO
						point[axis]=sign_value*half[axis]
						point[u]=lerpf(-half[u],half[u],uv.x/count)
						point[v]=lerpf(-half[v],half[v],uv.y/count)
						var nearest=point.clamp(-inner,inner)
						var normal=(point-nearest).normalized()
						points.append(at+nearest+normal*radius)
						dirs.append(normal)
					smooth_quad(points,dirs,color)

func drape(a,b,c,d,bulge,color):
	var count=6
	for y in count:
		for x in count:
			var points=[]
			var dirs=[]
			for uv in [Vector2(x,y),Vector2(x+1,y),Vector2(x+1,y+1),Vector2(x,y+1)]:
				var u=uv.x/count
				var v=uv.y/count
				points.append(a.lerp(b,u).lerp(d.lerp(c,u),v)+bulge*sin(u*PI)*sin(v*PI))
				var du=(b-a).lerp(c-d,v)+bulge*PI*cos(u*PI)*sin(v*PI)
				var dv=(d-a).lerp(c-b,u)+bulge*sin(u*PI)*PI*cos(v*PI)
				dirs.append(du.cross(dv).normalized())
			smooth_quad(points,dirs,color)

func ring(at,radius,color):
	for i in 24:
		var t=TAU*i/24
		var u=TAU*(i+1)/24
		var x=Vector3(cos(t),0,sin(t))
		var y=Vector3(cos(u),0,sin(u))
		quad(at+x*(radius-0.025),at+y*(radius-0.025),at+y*radius,at+x*radius,color)

func finish(parent,ground=false):
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	if ground:
		var uv=PackedVector2Array()
		for vertex in vertices:
			uv.append(Vector2(vertex.x,vertex.z)*0.32)
		arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat=StandardMaterial3D.new()
	if ground:
		if ground_texture==null:
			var tex=NoiseTexture2D.new()
			tex.width=256
			tex.height=256
			tex.seamless=true
			tex.generate_mipmaps=true
			var noise=FastNoiseLite.new()
			noise.seed=1452
			noise.frequency=0.11
			noise.fractal_octaves=3
			tex.noise=noise
			var ramp=Gradient.new()
			ramp.set_color(0,Color(0.73,0.79,0.66))
			ramp.set_color(1,Color(0.98,1.0,0.94))
			tex.color_ramp=ramp
			ground_texture=tex
		mat.albedo_texture=ground_texture
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.78
	mat.specular_mode=BaseMaterial3D.SPECULAR_SCHLICK_GGX
	var instance=MeshInstance3D.new()
	instance.set_meta("visual_style","smooth_3d")
	instance.mesh=mesh
	instance.material_override=mat
	parent.add_child(instance)
	return instance
