// Receiver-side terrain transitions. All appearances stay within a single turf.
/turf/open
	var/icon_prefix
	var/bleed_layer = 0

/// One nullspace visual per encountered material, phase, mask and render plane/layer.
/// Share it across receivers. Once initialized, never modify an attached edge.
/obj/effect/terrain_edge
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// One shared definition per logical material, including depth and rocky variants.
/datum/terrain_transition_material
	var/id
	var/priority
	var/draw_order
	var/source_icon
	var/mask_profile
	var/list/masks_to
	var/list/world_states
	var/list/sprites = list()
	var/list/visuals = list()

/datum/terrain_transition_material/New(material_id, visual_priority, legacy_icon, profile = "mask", list/receiver_masks)
	. = ..()
	id = material_id
	priority = visual_priority
	mask_profile = profile
	masks_to = receiver_masks
	if(legacy_icon)
		source_icon = legacy_icon
		return
	source_icon = '_horizon/icons/turf/open/terrain_textures.dmi'
	// Only these three materials use corner codes. Other world textures retain 8x8.
	var/frame_count = (id == "sand_0" || id == "sand_1" || id == "snow_2") ? 16 : 64
	world_states = new /list(frame_count)
	for(var/phase in 0 to (frame_count - 1))
		world_states[phase + 1] = "[id]@[phase]"

/// The vertex belongs to all four surrounding cells. Restrict intermediates
/// to exact integers on BYOND (12-bit operands, products below 2^24).
/proc/terrain_vertex_bit(key)
	key = ((key ^ (key >> 6)) * 3943) & 4095
	return (((key ^ (key >> 5)) * 3769) >> 11) & 1

/// Endpoint labels are shared at the four turfs touching a vertex. For a
/// transition, retain the label iff the donor occupies at least one of them.
/// All receivers incident on that vertex therefore make the same decision.
/// A full base keeps every label. Shape zero is reserved for that case.
/proc/terrain_contact_bits(shape)
	var/static/list/contact
	if(!contact)
		contact = new /list(256)
		contact[1] = 15
		for(var/i in 1 to 255)
			var/bits = 0
			if(i & (WEST | SOUTH | SOUTHWEST_JUNCTION))
				bits |= 1
			if(i & (EAST | SOUTH | SOUTHEAST_JUNCTION))
				bits |= 2
			if(i & (WEST | NORTH | NORTHWEST_JUNCTION))
				bits |= 4
			if(i & (EAST | NORTH | NORTHEAST_JUNCTION))
				bits |= 8
			contact[i + 1] = bits
	return contact[shape + 1]

/// Corner order matches the offline packer: SW, SE, NW, NE.
/// The 12-bit hash has only 4096 possible inputs, independent of map size.
/proc/terrain_corner_phase(world_x, world_y, shape = 0)
	var/static/list/labels
	if(!labels)
		labels = new /list(4096)
		for(var/key in 0 to 4095)
			labels[key + 1] = terrain_vertex_bit(key)
	var/west_key = ((world_x & 4095) * 1619) & 4095
	var/south_key = ((world_y & 4095) * 3137) & 4095
	var/east_key = (west_key + 1619) & 4095
	var/north_key = (south_key + 3137) & 4095
	var/sw = labels[(west_key ^ south_key) + 1]
	var/se = labels[(east_key ^ south_key) + 1]
	var/nw = labels[(west_key ^ north_key) + 1]
	var/ne = labels[(east_key ^ north_key) + 1]
	var/code = sw | (se << 1) | (nw << 2) | (ne << 3)
	return shape ? (code & terrain_contact_bits(shape)) : code

/// Shape affects only the compact donor, never the base or an 8x8 sheet.
/datum/terrain_transition_material/proc/state_at(world_x, world_y, shape = 0)
	if(!world_states)
		return id
	if(length(world_states) == 16)
		return world_states[1 + terrain_corner_phase(world_x, world_y, shape)]
	return world_states[1 + ((world_x - 1) & 7) + (((world_y - 1) & 7) << 3)]

/datum/terrain_transition_material/proc/profile_for(receiver_id)
	return masks_to?[receiver_id] || mask_profile

/// Receiver masks differ from TG's connected-floor masks. A donor side
/// already covers the adjacent donor corners; diagonal-only contacts survive.
/proc/terrain_transition_shape(mask)
	var/static/list/lut
	if(!lut)
		lut = new /list(256)
		for(var/raw in 0 to 255)
			var/shape = raw
			if(shape & NORTH)
				shape &= ~(NORTHEAST_JUNCTION | NORTHWEST_JUNCTION)
			if(shape & SOUTH)
				shape &= ~(SOUTHEAST_JUNCTION | SOUTHWEST_JUNCTION)
			if(shape & EAST)
				shape &= ~(NORTHEAST_JUNCTION | SOUTHEAST_JUNCTION)
			if(shape & WEST)
				shape &= ~(NORTHWEST_JUNCTION | SOUTHWEST_JUNCTION)
			lut[raw + 1] = shape
	return lut[mask + 1]

/// A phase is part of the state. Only build encountered state/profile/shape triples.
/datum/terrain_transition_material/proc/masked_sprite(state, shape, profile)
	var/key = "[state]|[profile]|[shape]"
	var/icon/transition = sprites[key]
	if(transition)
		return transition
	transition = icon(source_icon, state, SOUTH, 1)
	var/icon/mask = icon('_horizon/icons/turf/open/terrain_transition_masks.dmi', "[profile]_[shape]", SOUTH, 1)
	transition.AddAlphaMask(mask)
	sprites[key] = transition
	SSicon_smooth.terrain_sprite_builds++
	return transition

/datum/terrain_transition_material/proc/visual_edge(turf/open/target, receiver_id, shape)
	var/state = state_at(target.x, target.y, shape)
	var/profile = profile_for(receiver_id)
	var/key = "[state]|[profile]|[shape]|[target.plane]|[num2text(target.layer, 20)]"
	var/obj/effect/terrain_edge/visual = visuals[key]
	if(visual)
		SSicon_smooth.terrain_cache_hits++
		return visual
	var/icon/transition = masked_sprite(state, shape, profile)
	var/mutable_appearance/frill/edge = new
	edge.icon = transition
	// icon(source, state, SOUTH, 1) extracts one frame into the empty state.
	edge.icon_state = ""
	edge.dir = SOUTH
	edge.plane = target.plane
	edge.layer = target.layer + 0.001 + priority * 0.001 + draw_order * 0.00001
	edge.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	visual = new(null)
	visual.appearance = edge.appearance
	visuals[key] = visual
	return visual

/// The first two distinct materials need only scalar masks. A third is uncommon.
/// The native vis_contents sequence is also the ownership record, even for mixed edges.
/turf/open/proc/rebuild_edges(notify_plain = FALSE)
	SSicon_smooth.terrain_rebuilds++
	var/datum/terrain_transition_material/receiver
	if(istype(src, /turf/open/auto_turf))
		var/turf/open/auto_turf/terrain = src
		receiver = terrain.terrain_surface
	var/receiver_id = receiver ? receiver.id : "plain"
	var/receiver_priority = receiver ? receiver.priority : bleed_layer
	var/datum/terrain_transition_material/first_donor
	var/datum/terrain_transition_material/second_donor
	var/first_mask = 0
	var/second_mask = 0
	var/list/extras
	// Direct direction index. Diagonal direction values are not junction bits.
	var/static/list/direction_bits = list(NORTH, SOUTH, 0, EAST, NORTHEAST_JUNCTION, SOUTHEAST_JUNCTION, 0, WEST, NORTHWEST_JUNCTION, SOUTHWEST_JUNCTION)
	for(var/direction in GLOB.alldirs)
		var/turf/open/auto_turf/neighbor = get_step(src, direction)
		if(!istype(neighbor))
			if(notify_plain && isopenturf(neighbor))
				neighbor.queue_plain_terrain_edge(receiver)
			continue
		var/datum/terrain_transition_material/material = neighbor.terrain_surface
		if(!material || material == receiver || material.priority < receiver_priority)
			continue
		if(material.priority == receiver_priority && (!receiver || material.draw_order <= receiver.draw_order || !material.masks_to?[receiver_id]))
			continue
		var/bit = direction_bits[direction]
		if(material == first_donor || !first_donor)
			first_donor = material
			first_mask |= bit
		else if(material == second_donor || !second_donor)
			second_donor = material
			second_mask |= bit
		else
			if(!extras)
				extras = list()
			extras[material] = extras[material] | bit

	if(!first_donor && !length(vis_contents))
		return
	var/obj/effect/terrain_edge/first = first_donor?.visual_edge(src, receiver_id, terrain_transition_shape(first_mask))
	var/obj/effect/terrain_edge/second = second_donor?.visual_edge(src, receiver_id, terrain_transition_shape(second_mask))
	if(!extras)
		// Common stable cases with no foreign visuals need no traversal.
		if(second)
			if(length(vis_contents) == 2 && vis_contents[1] == first && vis_contents[2] == second)
				return
		else if(first && length(vis_contents) == 1 && vis_contents[1] == first)
			return
	else
		// Reuse the temporary mask table in encounter order. Never keep it on a turf.
		for(var/datum/terrain_transition_material/material as anything in extras)
			extras[material] = material.visual_edge(src, receiver_id, terrain_transition_shape(extras[material]))

	var/count = (first ? 1 : 0) + (second ? 1 : 0) + length(extras)
	var/seen = 0
	for(var/obj/effect/terrain_edge/current in vis_contents)
		seen++
		if(seen > count)
			break
		var/expected = seen == 1 ? first : (seen == 2 ? second : extras[extras[seen - 2]])
		if(current != expected)
			seen = -1
			break
	if(seen == count)
		return

	// Keep other visual objects, decals and lighting. No delayed erase or retry.
	for(var/i = length(vis_contents), i >= 1, i--)
		if(istype(vis_contents[i], /obj/effect/terrain_edge))
			vis_contents.Cut(i, i + 1)
	if(first)
		vis_contents += first
	if(second)
		vis_contents += second
	if(extras)
		for(var/datum/terrain_transition_material/material as anything in extras)
			vis_contents += extras[material]
	SSicon_smooth.terrain_overlay_changes++

/// Only called for non-AutoTurf open neighbours. An old edge may need removal.
/turf/open/proc/queue_plain_terrain_edge(datum/terrain_transition_material/donor)
	if((donor && donor.priority > bleed_layer) || (length(vis_contents) && (locate(/obj/effect/terrain_edge) in vis_contents)))
		SSicon_smooth.queue_terrain_transition(src)

/// Preserve immediate notification on a material change, including during deferred smoothing.
/turf/open/auto_turf/proc/update_neighbors()
	for(var/direction in GLOB.alldirs)
		var/turf/open/neighbor = get_step(src, direction)
		if(istype(neighbor) && !istype(neighbor, /turf/open/auto_turf))
			neighbor.queue_plain_terrain_edge(terrain_surface)

/// A ChangeTurf can remove the donor entirely (including replacement by a wall).
/// Queue after construction rather than rebuilding from an incomplete map.
/turf/proc/invalidate_terrain_transitions(old_type)
	if(ispath(old_type, /turf/open/auto_turf))
		for(var/direction in GLOB.alldirs)
			var/turf/open/neighbor = get_step(src, direction)
			if(!istype(neighbor))
				continue
			if(istype(neighbor, /turf/open/auto_turf))
				QUEUE_SMOOTH(neighbor)
			else if(length(neighbor.vis_contents) && (locate(/obj/effect/terrain_edge) in neighbor.vis_contents))
				SSicon_smooth.queue_terrain_transition(neighbor)
	if(isopenturf(src) && !istype(src, /turf/open/auto_turf))
		SSicon_smooth.queue_terrain_transition(src)

// MARK: AUTO-TURF (Sand/Snow)
/turf/open/auto_turf
	name = "auto-sand"
	icon = '_horizon/icons/turf/open/auto_sand.dmi'
	icon_state = "sand_1" //editor icon
	icon_prefix = "sand"
	bleed_layer = 1
	var/variant = 0
	var/variant_prefix_name = ""
	smoothing_flags = SMOOTH_BITMASK_CARDINALS
	smoothing_groups = null
	canSmoothWith = null

	/// Optional map/runtime visual override. Null follows the physical turf's legacy state.
	var/terrain_material_id
	var/datum/terrain_transition_material/terrain_surface

/turf/open/auto_turf/proc/terrain_depth_name()
	switch(bleed_layer)
		if(0)
			return "layer 1"
		if(1)
			return "layer2"
		if(2)
			return "layer 3"
		if(3)
			return "layer 4"
		if(4)
			return "layer 5"

/turf/open/auto_turf/Initialize(mapload)
	. = ..()
	refresh_terrain_surface()

/turf/open/auto_turf/proc/refresh_terrain_surface()
	var/list/catalog = terrain_material_catalog()
	var/default_id = "[icon_prefix]_[bleed_layer]"
	if(variant && bleed_layer == initial(bleed_layer))
		default_id += "_[variant]"
	terrain_surface = catalog[terrain_material_id] || catalog[default_id]
	if(!terrain_surface)
		icon = initial(icon)
		icon_state = default_id
		return
	icon = terrain_surface.source_icon
	icon_state = terrain_surface.state_at(x, y)
	if(terrain_surface.world_states)
		dir = SOUTH

/// Pass null to resume following the physical turf. Reject unknown overrides atomically.
/turf/open/auto_turf/proc/set_terrain_material(material_id)
	var/list/catalog = terrain_material_catalog()
	if(!isnull(material_id) && (!istext(material_id) || !catalog[material_id]))
		return FALSE
	if(terrain_material_id != material_id)
		terrain_material_id = material_id
		update_icon()
	return TRUE

/// copyTurf copies the source icon_state verbatim. Re-anchor it at the destination.
/turf/open/auto_turf/copyTurf(turf/copy_to_turf, copy_air = FALSE, flags = null)
	. = ..()
	if(istype(copy_to_turf, /turf/open/auto_turf))
		var/turf/open/auto_turf/target = copy_to_turf
		target.terrain_material_id = terrain_material_id
		target.update_icon()

/turf/open/auto_turf/smooth_icon()
	smoothing_flags &= ~SMOOTH_QUEUED
	rebuild_edges(TRUE)

/turf/open/auto_turf/update_icon()
	var/datum/terrain_transition_material/previous_surface = terrain_surface
	. = ..()
	refresh_terrain_surface()

	var/name_to_set = terrain_depth_name()
	if(bleed_layer == initial(bleed_layer))
		name = variant_prefix_name + " " + name_to_set
	else
		name = name_to_set
	if(previous_surface != terrain_surface && (flags_1 & INITIALIZED_1))
		QUEUE_SMOOTH(src)
		QUEUE_SMOOTH_NEIGHBORS(src)
		update_neighbors()

/turf/open/auto_turf/setDir()
	SHOULD_CALL_PARENT(FALSE)
	dir = terrain_surface?.world_states ? SOUTH : pick(NORTH, SOUTH, EAST, WEST, NORTHEAST, NORTHWEST, SOUTHEAST, SOUTHWEST)
