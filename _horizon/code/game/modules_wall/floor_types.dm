// Sand
/turf/open/auto_turf/sand
	layer_name = list("red dirt", "sand", "rocky sand", "this layer does not exist", "call a coder")

/turf/open/auto_turf/sand/layer0
	icon_state = "sand_0"
	bleed_layer = 0

/turf/open/auto_turf/sand/layer1
	icon_state = "sand_1"
	bleed_layer = 1

/turf/open/auto_turf/sand/layer2
	icon_state = "sand_1_1"
	bleed_layer = 1
	variant = 1
	variant_prefix_name = "rocky"

/turf/open/auto_turf/sand_white
	layer_name = list("aged igneous", "wind swept dunes", "warn a coder", "warn a coder", "warn a coder")
	icon_state = "varadero_1"
	icon_prefix = "varadero"

//Ice
/turf/open/auto_turf/snow
	name = "auto-snow"
	icon = '_horizon/icons/turf/open/snow2.dmi'
	icon_state = "snow_0"
	icon_prefix = "snow"
	layer_name = list("icy dirt", "shallow snow", "deep snow", "very deep snow", "rock filled snow")

/turf/open/auto_turf/snow/layer0
	icon_state = "snow_0"
	bleed_layer = 0

/turf/open/auto_turf/snow/layer1
	icon_state = "snow_1"
	bleed_layer = 1

/turf/open/auto_turf/snow/layer2
	icon_state = "snow_2"
	bleed_layer = 2

/turf/open/auto_turf/snow/layer3
	icon_state = "snow_3"
	bleed_layer = 3

/turf/open/auto_turf/snow/layer4
	icon_state = "snow_4"
	bleed_layer = 4

/turf/open/chasm/orbital
    name = "Ты высоко"
    desc = "Трудно смотреть вниз. Лучше не пытаться."
    initial_gas_mix = OPENTURF_DEFAULT_ATMOS
    planetary_atmos = TRUE
    icon = 'icons/turf/floors.dmi'
    color = LIGHT_COLOR_ORANGE
    icon_state = "invisible"
    light_color = LIGHT_COLOR_ORANGE
    light_power = 0.4
    light_range = 2
    slowdown = 2

    plane = PLANE_SPACE
    layer = SPACE_LAYER

/turf/open/chasm/orbital/proc/object_enter(datum/source, atom/movable/mover)
    if(is_safe())
        return FALSE
    return TRUE

/turf/open/chasm/orbital/proc/is_safe()
    var/list/safeties = typecacheof(list(/obj/structure/catwalk, /obj/structure/lattice))
    var/list/found_safeties = typecache_filter_list(contents, safeties)
    return LAZYLEN(found_safeties)
