/// Arena-only adaptation of shaw's Orbital Stratosphere cloud palette.
/// Source: 72921964e5b2fb789f76cd43594e120da938fc9c, code/_onclick/hud/parallax/parallax.dm.
/// The shared space-plane whitifier masks these layers to the rooftop's chasm turfs.
/area/arena/orbital
	name = "Skyscraper"

/atom/movable/screen/parallax_home/proc/generate_arena_orbital_layer(index)
	switch(index)
		if(1)
			return new /atom/movable/screen/parallax_layer/arena_orbital/horizon(null, null, src)
		if(2)
			return new /atom/movable/screen/parallax_layer/arena_orbital/clouds1(null, null, src)
		if(3)
			return new /atom/movable/screen/parallax_layer/arena_orbital/clouds2(null, null, src)
		if(4)
			return new /atom/movable/screen/parallax_layer/arena_orbital/clouds3(null, null, src)

// Keep shaw's icon states, depth, speeds and cruise opacity; no shuttle transition dependencies.
/atom/movable/screen/parallax_layer/arena_orbital
	icon = '_horizon/icons/parallax.dmi'
	icon_state = null
	blend_mode = BLEND_OVERLAY
	speed = 0.6
	layer = 5
	alpha = 180

/atom/movable/screen/parallax_layer/arena_orbital/horizon
	icon_state = "layeniahorizon"
	speed = 0.3
	alpha = 255

/atom/movable/screen/parallax_layer/arena_orbital/clouds1
	icon_state = "layenia1"
	layer = 6

/atom/movable/screen/parallax_layer/arena_orbital/clouds2
	icon_state = "layenia2"
	speed = 1
	layer = 7
	alpha = 145

/atom/movable/screen/parallax_layer/arena_orbital/clouds3
	icon_state = "layenia3"
	speed = 1.4
	layer = 8
	alpha = 80
