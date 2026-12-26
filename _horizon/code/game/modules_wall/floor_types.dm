// Sand
/turf/open/auto_turf/sand/terrain_depth_name()
	switch(bleed_layer)
		if(0)
			return "red dirt"
		if(1)
			return "sand"
		if(2)
			return "rocky sand"
		if(3)
			return "this layer does not exist"
		if(4)
			return "call a coder"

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
	icon_state = "varadero_1"
	icon_prefix = "varadero"

/turf/open/auto_turf/sand_white/terrain_depth_name()
	switch(bleed_layer)
		if(0)
			return "aged igneous"
		if(1)
			return "wind swept dunes"
		if(2, 3, 4)
			return "warn a coder"

//Ice
/turf/open/auto_turf/snow
	name = "auto-snow"
	icon = '_horizon/icons/turf/open/snow2.dmi'
	icon_state = "snow_0"
	icon_prefix = "snow"

/turf/open/auto_turf/snow/terrain_depth_name()
	switch(bleed_layer)
		if(0)
			return "icy dirt"
		if(1)
			return "shallow snow"
		if(2)
			return "deep snow"
		if(3)
			return "very deep snow"
		if(4)
			return "rock filled snow"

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

// A null source selects the shared world atlas. Legacy states keep their original DMI.
// At equal priority a later entry may paint an earlier one only via an explicit pair.
/proc/terrain_material_catalog()
	var/static/list/catalog
	if(!catalog)
		var/list/definitions = list(
			new /datum/terrain_transition_material("sand_0", 0),
			new /datum/terrain_transition_material("varadero_0", 0, '_horizon/icons/turf/open/auto_sand.dmi'),
			new /datum/terrain_transition_material("snow_0", 0, '_horizon/icons/turf/open/snow2.dmi'),
			new /datum/terrain_transition_material("sand_1", 1, null, "sand"),
			new /datum/terrain_transition_material("sand_1_1", 1, '_horizon/icons/turf/open/auto_sand.dmi', "sand"),
			new /datum/terrain_transition_material("varadero_1", 1, '_horizon/icons/turf/open/auto_sand.dmi'),
			new /datum/terrain_transition_material("snow_1", 1, null, "snow", list("sand_1" = "snow_sand")),
			new /datum/terrain_transition_material("snow_2", 2, null, "snow", list("sand_1" = "snow_sand")),
			new /datum/terrain_transition_material("snow_3", 3, '_horizon/icons/turf/open/snow2.dmi', "snow"),
			new /datum/terrain_transition_material("snow_4", 4, '_horizon/icons/turf/open/snow2.dmi', "snow"),
		)
		catalog = list()
		for(var/datum/terrain_transition_material/material as anything in definitions)
			material.draw_order = length(catalog) + 1
			catalog[material.id] = material
	return catalog
