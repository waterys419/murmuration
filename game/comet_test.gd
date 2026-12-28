extends "res://round_test.gd"
## Reuse the round-flight camera measurements and actual pilot/landing ticks.
var garden: Node

func plunge(n: Vector3,fast: bool,fps: int,finish := true) -> void:
	var dt := 1.0/fps
	var way := n.cross(Vector3.RIGHT if absf(n.x)<0.8 else Vector3.FORWARD).normalized()
	start(Pilot.ICE_COMET,n,way,g.radius(n)+(32 if fast else 8))
	p.pitch = -PI/2
	p.speed = 18 if fast else 4.5
	m._chase_camera(1)
	var before: int = garden.hits
	var plucks: int = w.ear.heard.pluck
	for i in fps*5:
		tick(dt,Vector2(0,-1),fast)
		w.actors.write(dt)
		garden.step(dt)
		w.ear.step(dt)
		if garden.hits>before: break
	check(garden.hits==before+1 and w.ear.heard.pluck==plucks+3,"crash and chord "+str(n))
	if garden.hits==before or garden.sites.is_empty(): return
	var site: Dictionary = garden.sites.back()
	check(site.buds.size()>=3 and site.buds.size()<=7,"crystal count")
	check(garden.strength>0.7 if fast else garden.strength<0.6,"impact scale")
	for s in garden.reserved:
		check(site.point.distance_to(Vector3(s.x,s.y,s.z))>=site.radius+s.w,"protected surface")
	for b in site.buds:
		check(absf(g.clearance(b.foot))<0.005 and b.note<12,"anchored and tuned")
	if not finish: return
	var split := false
	for i in (fps*2+5):
		tick(dt,Vector2(-0.5,-1),fast)
		w.actors.write(dt)
		garden.step(dt)
		w.ear.step(dt)
		if w.actors.ice.whole<0.1: split = true
		check(garden.sites.size()<=13 and garden.batch.visible_instance_count<=91,"bounded")
	check(split and w.actors.ice.whole>0.99 and p.yaw>0 and garden.hits==before+1,"reassembly and steering")

func run(test: Node) -> void:
	t = test
	m = t.m
	m.auto_evening = false
	if m.menu.visible: m.toggle_menu()
	m.set_place(m.MOON)
	w = m.moon
	g = w.flight
	p = m.pilot
	garden = w.garden
	var seam := Vector3(155, sqrt(160*160-155*155),0).normalized()
	var dirs := [Vector3.UP,Vector3.DOWN,seam,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK,
		Vector3(1,-1,1).normalized(),Vector3(-1,-1,-1).normalized()]
	for fps in [30,60]:
		worst = 0
		jump = 0
		for fast in [false,true]:
			for n in dirs: plunge(n,fast,fps)
		t._p("crashes @%d max turn %.3f rad/s step %.3f m roll %.6f" % [fps,worst*fps,jump,roll])
		check(worst*fps<1.5 and jump*fps<60 and roll<0.0005 and minimum > -0.005,"impact camera and clearance")
	var nodes: int = w.root.get_child_count()
	var pool: RID = garden.batch.get_rid()
	# Drain queued audio and renderer commands before each sample.
	await t._wait(0.35)
	var before: Array = t._memory()
	var initial: int = garden.hits
	var first: Dictionary = garden.sites.back()
	for i in 40:
		plunge(Vector3.RIGHT.rotated(Vector3.UP,2.39996*i),i%2==0,30)
	check(garden.hits==initial+40 and garden.sites.size()==12 and not first in garden.sites,"oldest melted")
	await t._wait(0.35)
	var after: Array = t._memory()
	t._p("40 consecutive impacts memory %s -> %s" % [before,after])
	check(after[0]-before[0]<512*1024 and after[2]<=before[2] and after[3]==before[3],"stable resources")
	check(pool==garden.batch.get_rid() and w.root.get_child_count()==nodes,"same pool and nodes")
	var bud: Dictionary = garden.sites.back().buds[0]
	for kind in ALL:
		m.start_flying(kind)
		check(p.mode==kind,"switch to "+str(kind))
		p.pos = C+Vector3.UP*240
		garden.step(0.5)
		var count: int = w.ear.heard.sing
		p.pos = bud.foot+bud.axes.y*4
		garden.step(0.1)
		check(w.ear.heard.sing==count+1,"play as "+str(kind))
	m.start_flying(Pilot.ICE_COMET)
	start(Pilot.ICE_COMET,Vector3.LEFT,Vector3.BACK,193)
	var prior: int = garden.hits
	var calm: bool = m.calm.less_motion
	m.calm.less_motion = true
	m.fly_override = {"steer":Vector2(0,-1),"faster":1.0}
	var peak := 0.0
	for i in 240:
		m._fly(1.0/60)
		peak = maxf(peak,p.speed)
		if garden.hits>prior: break
	m.fly_override = {}
	m.calm.less_motion = calm
	check(peak>18 and garden.hits==prior+1,"controlled dive accelerates and strikes")
	var hits: int = garden.hits
	start(Pilot.ICE_COMET,Vector3.LEFT,Vector3.BACK,185)
	m._land_button()
	for i in 360: p.step(1.0/60,Vector2.ZERO,0,0,false,false,w.ground)
	check(p.landing.state==p.landing.REST and hits==garden.hits,"soft landing")
	start(Pilot.ICE_COMET,Vector3.DOWN,Vector3.BACK,g.radius(Vector3.DOWN)+1.92)
	p.pitch = -0.15
	for i in 45:
		tick(1.0/60,Vector2(0,-0.3),false)
		if hits<garden.hits: break
	check(garden.hits==hits+1 and garden.skid>0,"grazing skid")
	m.start_flying(Pilot.STAR)
	check(garden.age==garden.RECOVERY and not w.actors.ice.visible and garden.sites.size()>0,"switch mid-crash")
	m.start_flying(Pilot.ICE_COMET)
	plunge(Vector3.DOWN,true,30,false)
	m.set_place(m.MARSH)
	check(garden.sites.is_empty() and garden.batch.visible_instance_count==0 and garden.age==garden.RECOVERY,"leave mid-crash")
	t._p("ice hits %d played %d" % [garden.hits,garden.played])
