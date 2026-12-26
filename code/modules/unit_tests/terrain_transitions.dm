// [HORIZON-ADD] World-aligned terrain materials
/// Verify the shared alpha masks, not the unrelated TG connection atlas.
/datum/unit_test/terrain_transition_masks/Run()
	var/list/shapes = list()
	var/list/states = icon_states('_horizon/icons/turf/open/terrain_transition_masks.dmi')
	for(var/mask in 0 to 255)
		var/shape = terrain_transition_shape(mask)
		TEST_ASSERT_EQUAL(terrain_transition_shape(shape), shape, "Receiver mask normalization is not idempotent")
		TEST_ASSERT("mask_[shape]" in states, "Missing shared mask [shape]")
		shapes |= shape
	TEST_ASSERT_EQUAL(length(shapes), 47, "Expected 47 shapes including empty")
	TEST_ASSERT_EQUAL(terrain_transition_shape(NORTHEAST_JUNCTION), NORTHEAST_JUNCTION, "Diagonal-only contact was lost")
	TEST_ASSERT_EQUAL(terrain_transition_shape(NORTH | EAST | NORTHEAST_JUNCTION), NORTH | EAST, "Adjacent corner must be covered by the sides")

	var/list/catalog = terrain_material_catalog()
	for(var/id in catalog)
		var/datum/terrain_transition_material/definition = catalog[id]
		var/list/profiles = list(definition.mask_profile)
		for(var/target in definition.masks_to)
			TEST_ASSERT(target == "plain" || catalog[target], "Unknown target [target] for [id]")
			profiles |= definition.masks_to[target]
		for(var/profile in profiles)
			for(var/shape in shapes)
				TEST_ASSERT("[profile]_[shape]" in states, "Missing [profile] shape [shape]")
		var/list/frames = icon_states(definition.source_icon)
		var/list/unique = list()
		var/compact = id == "sand_0" || id == "sand_1" || id == "snow_2"
		for(var/x in 1 to 8)
			for(var/y in 1 to 8)
				var/state = definition.state_at(x, y)
				TEST_ASSERT(state in frames, "Missing texture [state]")
				if(compact)
					var/phase = terrain_corner_phase(x, y)
					TEST_ASSERT_EQUAL(state, "[id]@[phase]", "Wrong corner state")
				else
					TEST_ASSERT_EQUAL(state, definition.state_at(x + 8, y), "Wrong horizontal repeat")
					TEST_ASSERT_EQUAL(state, definition.state_at(x, y + 8), "Wrong vertical repeat")
					if(definition.world_states)
						var/expected_phase = ((x - 1) % 8) + ((y - 1) % 8) * 8
						TEST_ASSERT_EQUAL(state, "[id]@[expected_phase]", "Wrong destination frame for [id]")
						TEST_ASSERT_EQUAL(state, definition.state_at(x - 16, y - 16), "Negative wrap")
				unique |= state
		TEST_ASSERT_EQUAL(length(unique), (definition.world_states ? (compact ? 16 : 64) : 1), "Incorrect frame count for [id]")

	var/datum/terrain_transition_material/material = catalog["sand_1"]
	TEST_ASSERT_EQUAL(material.state_at(1, 1), "sand_1@15", "SW/SE/NW/NE bit order")
	TEST_ASSERT_EQUAL(material.state_at(-1, -6), "sand_1@3", "Negative vertex key")
	TEST_ASSERT_EQUAL(material.state_at(4095, 4095), "sand_1@5", "Key rollover")
	var/repeated = 0
	for(var/x in -8 to 16)
		for(var/y in -8 to 16)
			var/code = terrain_corner_phase(x, y)
			var/right_code = terrain_corner_phase(x + 1, y)
			var/top_code = terrain_corner_phase(x, y + 1)
			TEST_ASSERT_EQUAL((code >> 1) & 5, right_code & 5, "Different labels at vertical join")
			TEST_ASSERT_EQUAL(code >> 2, top_code & 3, "Different labels at horizontal join")
			if(code == terrain_corner_phase(x + 4, y))
				repeated++
	TEST_ASSERT(repeated < 100, "The old four-cell repeat returned")
	// Map raw neighbours to SW, SE, NW and NE independently of the canonical LUT.
	var/list/vertices = list(12, 3, 10, 5, 8, 2, 1, 4)
	var/variants = 0
	for(var/raw in 1 to 255)
		var/expected_bits = 0
		for(var/bit in 1 to 8)
			if(raw & (1 << (bit - 1)))
				expected_bits |= vertices[bit]
		var/shape = terrain_transition_shape(raw)
		TEST_ASSERT_EQUAL(terrain_contact_bits(shape), expected_bits, "Lost a corner on mask [raw]")
		TEST_ASSERT_EQUAL(material.state_at(1, 1, shape), "sand_1@[expected_bits]", "Wrong edge state on [raw]")
		if(raw == shape)
			var/choices = 1
			for(var/b in 0 to 3)
				if(expected_bits & (1 << b))
					choices *= 2
			variants += choices
	TEST_ASSERT_EQUAL(variants, 432, "Wrong maximum number of compact transitions per profile")
	TEST_ASSERT_EQUAL(material.state_at(1, 1), "sand_1@15", "Base labels changed")
	TEST_ASSERT_EQUAL(material.state_at(1, 1, NORTH), "sand_1@12", "Outside labels not cleared")
	TEST_ASSERT_EQUAL(material.state_at(1, 1, NORTH | SOUTH), "sand_1@15", "Opposite sides lost labels")
	TEST_ASSERT_EQUAL(material.state_at(1, 1, NORTHEAST_JUNCTION), "sand_1@8", "Isolated NE contact changed")
	var/datum/terrain_transition_material/shallow_snow = catalog["snow_1"]
	TEST_ASSERT_EQUAL(shallow_snow.state_at(8, 8, NORTH), "snow_1@63", "Snow edge phase changed")
	TEST_ASSERT_EQUAL(shallow_snow.state_at(8, 8), "snow_1@63", "Lost original snow sheet")
	TEST_ASSERT_EQUAL(shallow_snow.state_at(9, 8), "snow_1@56", "Snow east wrap")
	TEST_ASSERT_EQUAL(shallow_snow.state_at(8, 9), "snow_1@7", "Snow north wrap")
	TEST_ASSERT_EQUAL(shallow_snow.profile_for("sand_1"), "snow_sand", "Shallow snow on sand")
	TEST_ASSERT_EQUAL(shallow_snow.profile_for("plain"), "snow", "Shallow snow on plain")
	var/texture = material.state_at(8, 8)
	var/icon/base = icon(material.source_icon, texture, SOUTH, 1)
	var/icon/edge = material.masked_sprite(texture, NORTH, "sand")
	TEST_ASSERT_EQUAL(edge.Width(), 32, "Unexpected transition width")
	TEST_ASSERT_EQUAL(edge.Height(), 32, "Unexpected transition height")
	var/list/edge_states = icon_states(edge)
	var/list/base_states = icon_states(base)
	TEST_ASSERT_EQUAL(edge_states[1], "", "BYOND single-frame extraction changed")
	TEST_ASSERT_EQUAL(length(edge_states), 1, "Transition should contain a single frame state")
	TEST_ASSERT(!edge.GetPixel(16, 1, edge_states[1]), "North transition must be transparent at south edge")
	TEST_ASSERT_EQUAL(edge.GetPixel(16, 32, edge_states[1]), base.GetPixel(16, 32, base_states[1]), "Mask changed an opaque source pixel")
	TEST_ASSERT_EQUAL(edge, material.masked_sprite(texture, NORTH, "sand"), "Sprite was not reused")
	TEST_ASSERT(edge != material.masked_sprite(material.state_at(1, 8), NORTH, "sand"), "Aliased two phases")
	var/datum/terrain_transition_material/snow = catalog["snow_2"]
	TEST_ASSERT_EQUAL(snow.profile_for("plain"), "snow", "Missing default profile")
	TEST_ASSERT_EQUAL(snow.profile_for("sand_1"), "snow_sand", "Missing snow on sand profile")
	var/snow_state = snow.state_at(3, 5)
	TEST_ASSERT(snow.masked_sprite(snow_state, NORTH, "snow") != snow.masked_sprite(snow_state, NORTH, "snow_sand"), "Aliased two profiles")
// [/HORIZON-ADD]

/// BYOND 516 normalizes dir SOUTH to 0 when adding an overlay to an atom or image.
/// Use the same engine conversion for visibility checks. Keep raw owner equality tests separate.
/proc/terrain_test_edges(turf/receiver)
	// Snapshot only for tests. The live receiver stores no receipt.
	var/obj/effect/terrain_edge/one
	var/list/parts
	for(var/obj/effect/terrain_edge/part in receiver.vis_contents)
		if(!one)
			one = part
		else
			if(!parts)
				parts = list(one)
			parts += part
	if(parts)
		return parts
	return one

/proc/terrain_test_overlay_index(turf/receiver, expected)
	if(istype(expected, /obj/effect/terrain_edge))
		return receiver.vis_contents.Find(expected)
	var/image/probe = image('icons/testing/greyscale_error.dmi')
	probe.overlays += list(expected)
	return receiver.overlays.Find(probe.overlays[1])

/// A real three-by-three turf neighbourhood exercises shared appearances and
/// removal. Restore the unit-test arena when the test ends.
/datum/unit_test/terrain_transition_runtime
	var/list/original_types = list()

/datum/unit_test/terrain_transition_runtime/Run()
	var/turf/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	TEST_ASSERT_NOTNULL(center, "Missing test center")
	for(var/turf/tile as anything in block(locate(center.x - 1, center.y - 1, center.z), locate(center.x + 1, center.y + 1, center.z)))
		original_types[tile] = tile.type
		tile.ChangeTurf(/turf/open/auto_turf/sand/layer0)
	var/turf/open/auto_turf/receiver = center
	var/turf/north = get_step(center, NORTH)
	var/turf/south = get_step(center, SOUTH)
	north.ChangeTurf(/turf/open/auto_turf/sand/layer1)
	south.ChangeTurf(/turf/open/auto_turf/sand/layer1)
	receiver.rebuild_edges()
	TEST_ASSERT(terrain_test_edges(receiver) && !islist(terrain_test_edges(receiver)), "Two sides of the same donor must use one overlay")
	// [HORIZON-ADD] World-aligned terrain materials
	var/list/catalog = terrain_material_catalog()
	var/datum/terrain_transition_material/sand = catalog["sand_1"]
	var/obj/effect/terrain_edge/piece = terrain_test_edges(receiver)
	var/expected_state = sand.state_at(receiver.x, receiver.y)
	var/icon/actual = icon(piece.icon, piece.icon_state, SOUTH, 1)
	var/icon/expected = sand.masked_sprite(expected_state, NORTH | SOUTH, "sand")
	var/list/actual_states = icon_states(actual)
	var/list/expected_states = icon_states(expected)
	for(var/px in 1 to 32)
		for(var/py in 1 to 32)
			TEST_ASSERT_EQUAL(actual.GetPixel(px, py, actual_states[1]), expected.GetPixel(px, py, expected_states[1]), "Wrong destination pixel at [px], [py]")
	// [/HORIZON-ADD]
	var/previous = terrain_test_edges(receiver)
	receiver.rebuild_edges()
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), previous, "Stable transition unnecessarily replaced its owned appearance")
	south.ChangeTurf(/turf/open/auto_turf/snow/layer2)
	receiver.rebuild_edges()
	TEST_ASSERT(islist(terrain_test_edges(receiver)) && length(terrain_test_edges(receiver)) == 2, "Mixed donors require separate overlays")
	north.ChangeTurf(/turf/closed/wall)
	south.ChangeTurf(/turf/open/auto_turf/sand/layer0)
	receiver.rebuild_edges()
	TEST_ASSERT_NULL(terrain_test_edges(receiver), "Removed donors left stale graphics")

	// [HORIZON-ADD] World-aligned terrain materials
	north.ChangeTurf(/turf/open/auto_turf/snow/layer1)
	var/turf/open/auto_turf/snow_tile = north
	var/datum/terrain_transition_material/snow = catalog["snow_1"]
	var/original_state = receiver.icon_state
	TEST_ASSERT(receiver.set_terrain_material("sand_1"), "Material assignment failed")
	TEST_ASSERT_EQUAL(receiver.type, /turf/open/auto_turf/sand/layer0, "Visual assignment changed turf type")
	TEST_ASSERT_EQUAL(receiver.bleed_layer, 0, "Visual assignment changed physical depth")
	TEST_ASSERT_EQUAL(receiver.icon_state, expected_state, "Base sampled the wrong phase")
	receiver.rebuild_edges()
	TEST_ASSERT(terrain_test_edges(receiver) && !islist(terrain_test_edges(receiver)), "Missing explicit same-priority transition")
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), snow.visual_edge(receiver, "sand_1", NORTH), "Wrong pair appearance")
	TEST_ASSERT(terrain_test_edges(receiver) != snow.visual_edge(receiver, "plain", NORTH), "Appearance cache lost receiver profile")
	snow_tile.rebuild_edges()
	TEST_ASSERT_NULL(terrain_test_edges(snow_tile), "Reverse edge should not be painted")
	TEST_ASSERT(!receiver.set_terrain_material("invalid-terrain"), "Accepted unknown material")
	TEST_ASSERT_EQUAL(receiver.icon_state, expected_state, "Invalid override changed the tile")
	receiver.copyTurf(south)
	TEST_ASSERT_EQUAL(south.icon_state, sand.state_at(south.x, south.y), "copyTurf copied a foreign phase")
	receiver.set_terrain_material("sand_1_1")
	TEST_ASSERT_EQUAL(receiver.icon_state, "sand_1_1", "Lost legacy rocky texture")
	receiver.set_terrain_material(null)
	TEST_ASSERT_EQUAL(receiver.icon_state, original_state, "Clearing override failed")

	// Independently map bits to positions, including both diagonals adjacent to a side.
	var/list/contacts = list(NORTH, SOUTH, EAST, WEST, NORTHEAST, SOUTHEAST, SOUTHWEST, NORTHWEST)
	for(var/raw in 0 to 255)
		for(var/index in 1 to 8)
			var/turf/open/auto_turf/contact = get_step(receiver, contacts[index])
			contact.set_terrain_material((raw & (1 << (index - 1))) ? "sand_1" : "sand_0")
		receiver.rebuild_edges()
		if(!raw)
			TEST_ASSERT_NULL(terrain_test_edges(receiver), "Empty mask has an owner")
			continue
		var/expected_edge = sand.visual_edge(receiver, "sand_0", terrain_transition_shape(raw))
		var/obj/effect/terrain_edge/attached = terrain_test_edges(receiver)
		TEST_ASSERT_EQUAL(attached.icon_state, "", "Extracted edge did not use the default state")
		TEST_ASSERT_EQUAL(attached, expected_edge, "Incorrect single-owner mask [raw]")
		TEST_ASSERT(terrain_test_overlay_index(receiver, expected_edge), "Missing actual edge for mask [raw]")
	// [/HORIZON-ADD]

/datum/unit_test/terrain_transition_runtime/Destroy()
	for(var/turf/tile as anything in original_types)
		tile.ChangeTurf(original_types[tile])
	original_types = null
	return ..()

/// Run through real turf hooks and SSicon_smooth. Never drain the global queue by hand.
/datum/unit_test/terrain_transition_lifecycle
	var/list/original_types = list()
	var/list/original_bases = list()

/datum/unit_test/terrain_transition_lifecycle/Destroy()
	for(var/turf/tile as anything in original_types)
		tile.ChangeTurf(original_types[tile], original_bases[tile], CHANGETURF_FORCEOP)
	original_types = null
	original_bases = null
	return ..()

/datum/unit_test/terrain_transition_lifecycle/proc/settled()
	var/deadline = world.time + 10 SECONDS
	while(world.time < deadline)
		var/pending = FALSE
		for(var/turf/tile as anything in original_types)
			if((tile.smoothing_flags & SMOOTH_QUEUED) || SSicon_smooth.terrain_transition_queue[tile])
				pending = TRUE
				break
		if(!pending)
			return TRUE
		sleep(1)
	return FALSE

/datum/unit_test/terrain_transition_lifecycle/Run()
	var/turf/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	TEST_ASSERT_NOTNULL(center, "Missing terrain test center")
	for(var/turf/tile as anything in block(locate(center.x - 1, center.y - 1, center.z), locate(center.x + 1, center.y + 1, center.z)))
		original_types[tile] = tile.type
		original_bases[tile] = tile.baseturfs
		tile.ChangeTurf(/turf/open/auto_turf/sand/layer0)
	var/turf/open/receiver = center.ChangeTurf(/turf/open/floor/plating)
	var/turf/open/auto_turf/north = get_step(center, NORTH)
	var/turf/open/auto_turf/south = get_step(center, SOUTH)
	var/turf/open/auto_turf/east = get_step(center, EAST)
	var/list/catalog = terrain_material_catalog()
	var/datum/terrain_transition_material/sand = catalog["sand_1"]
	var/datum/terrain_transition_material/snow = catalog["snow_2"]
	TEST_ASSERT(settled(), "Initial terrain smoothing timed out")
	TEST_ASSERT_NULL(terrain_test_edges(receiver), "Unexpected initial edge")
	var/mutable_appearance/marker = mutable_appearance('icons/testing/greyscale_error.dmi')
	var/foreign = marker.appearance
	receiver.add_overlay(foreign)
	var/obj/effect/other = new(null)
	receiver.vis_contents += other
	north.set_terrain_material("sand_1")
	TEST_ASSERT(settled(), "Setter did not drain")
	var/one = sand.visual_edge(receiver, "plain", NORTH)
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), one, "Single donor did not use the shared appearance")
	TEST_ASSERT(terrain_test_overlay_index(receiver, one) && terrain_test_overlay_index(receiver, foreign), "Missing single or unrelated overlay")
	south.set_terrain_material("snow_2")
	east.set_terrain_material("sand_1")
	TEST_ASSERT(settled(), "Mixed smoothing did not drain")
	var/first = sand.visual_edge(receiver, "plain", NORTH | EAST)
	var/second = snow.visual_edge(receiver, "plain", SOUTH)
	var/list/mixed = terrain_test_edges(receiver)
	TEST_ASSERT(islist(mixed) && length(mixed) == 2, "Expected two mixed edges")
	TEST_ASSERT_EQUAL(mixed[1], first, "Lost repeating donor or changed insertion order")
	TEST_ASSERT_EQUAL(mixed[2], second, "Wrong second donor")
	TEST_ASSERT(!terrain_test_overlay_index(receiver, one) && terrain_test_overlay_index(receiver, foreign), "Single replacement damaged unrelated overlays")
	TEST_ASSERT(terrain_test_overlay_index(receiver, first) && terrain_test_overlay_index(receiver, first) < terrain_test_overlay_index(receiver, second), "Mixed draw order differs")
	// An unrelated visual inserted after the terrain must not move on a no-op rebuild.
	receiver.vis_contents -= other
	receiver.vis_contents += other
	var/before = receiver.vis_contents.Find(other)
	QUEUE_SMOOTH(north)
	TEST_ASSERT(settled(), "Repeat did not drain")
	TEST_ASSERT_EQUAL(receiver.vis_contents.Find(other), before, "No-op rebuild churned visuals")
	TEST_ASSERT((first in receiver.vis_contents) && (second in receiver.vis_contents), "Stable edges missing")
	TEST_ASSERT(!(one in receiver.vis_contents), "Stale single edge")
	var/obj/effect/terrain_edge/first_visual = first
	TEST_ASSERT(!first_visual.loc && (receiver in first_visual.vis_locs), "Edge is not a shared nullspace visual")
	TEST_ASSERT_EQUAL(first_visual.mouse_opacity, MOUSE_OPACITY_TRANSPARENT, "Visual intercepts clicks")

	// Exercise two more distinct donors and a repeat of the third.
	var/turf/open/auto_turf/west = get_step(receiver, WEST)
	var/turf/open/auto_turf/ne = get_step(receiver, NORTHEAST)
	var/turf/open/auto_turf/nw = get_step(receiver, NORTHWEST)
	west.set_terrain_material("snow_1")
	ne.set_terrain_material("sand_1_1")
	nw.set_terrain_material("snow_1")
	TEST_ASSERT(settled(), "Extra donors did not drain")
	var/list/four = terrain_test_edges(receiver)
	TEST_ASSERT(islist(four) && length(four) == 4, "Lost mixed donors")
	var/datum/terrain_transition_material/ice = catalog["snow_1"]
	var/datum/terrain_transition_material/rock = catalog["sand_1_1"]
	TEST_ASSERT_EQUAL(four[1], first, "First donor shifted")
	TEST_ASSERT_EQUAL(four[2], second, "Second donor shifted")
	TEST_ASSERT_EQUAL(four[3], ice.visual_edge(receiver, "plain", WEST), "Third donor corner was not masked")
	TEST_ASSERT_EQUAL(four[4], rock.visual_edge(receiver, "plain", NORTHEAST_JUNCTION), "Fourth donor was not retained")
	TEST_ASSERT((other in receiver.vis_contents) && terrain_test_overlay_index(receiver, foreign), "Lost unrelated visuals")
	west.set_terrain_material(null)
	ne.set_terrain_material(null)
	nw.set_terrain_material(null)
	south.set_terrain_material(null)
	east.set_terrain_material(null)
	TEST_ASSERT(settled(), "Mixed removal timed out")
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), one, "Mixed to single failed")
	TEST_ASSERT(!(receiver in first_visual.vis_locs), "Detached edge retained a receiver")
	TEST_ASSERT(terrain_test_overlay_index(receiver, one) && !terrain_test_overlay_index(receiver, first) && !terrain_test_overlay_index(receiver, second) && terrain_test_overlay_index(receiver, foreign), "Stale mixed edges")
	north.ChangeTurf(/turf/closed/wall)
	TEST_ASSERT(settled(), "Wall replacement timed out")
	TEST_ASSERT_NULL(terrain_test_edges(receiver), "Last donor removal left ownership")
	TEST_ASSERT(!terrain_test_overlay_index(receiver, one) && terrain_test_overlay_index(receiver, foreign), "Last donor removal damaged unrelated overlays")

	south.set_terrain_material("sand_1")
	south.copyTurf(east)
	TEST_ASSERT(settled(), "copyTurf timed out")
	TEST_ASSERT_EQUAL(east.icon_state, sand.state_at(east.x, east.y), "copyTurf did not re-anchor")
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), sand.visual_edge(receiver, "plain", SOUTH | EAST), "Copy did not notify plain receiver")
	TEST_ASSERT(other in receiver.vis_contents, "Foreign visual removed")
	receiver.vis_contents -= other
	qdel(other)
	receiver.cut_overlay(foreign)
	receiver = receiver.ChangeTurf(/turf/open/floor/iron)
	TEST_ASSERT(settled(), "Receiver replacement timed out")
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), sand.visual_edge(receiver, "plain", SOUTH | EAST), "Receiver replacement lost donors")
	var/turf/open/auto_turf/copied = get_step(center, WEST)
	copied = copied.CopyOnTop(south)
	TEST_ASSERT(settled(), "CopyOnTop timed out")
	TEST_ASSERT_EQUAL(copied.icon_state, sand.state_at(copied.x, copied.y), "CopyOnTop did not re-anchor")
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), sand.visual_edge(receiver, "plain", SOUTH | EAST | WEST), "CopyOnTop lost a donor")
	south.set_terrain_material(null)
	east.set_terrain_material(null)
	TEST_ASSERT(settled(), "Setter removal timed out")
	var/last = sand.visual_edge(receiver, "plain", WEST)
	TEST_ASSERT_EQUAL(terrain_test_edges(receiver), last, "Expected the west donor")
	var/old_type = copied.type
	var/turf/replacement = copied.ChangeTurf(/turf/open/floor/plating, null, CHANGETURF_DEFER_CHANGE)
	replacement.AfterChange(CHANGETURF_DEFER_CHANGE, old_type)
	TEST_ASSERT(settled(), "Deferred removal timed out")
	TEST_ASSERT_NULL(terrain_test_edges(receiver), "Deferred removal left stale ownership")
	TEST_ASSERT(!terrain_test_overlay_index(receiver, last), "Deferred removal left stale graphics")

	// Mix 4x4 and 8x8 sheets at equal priority, then reverse donor insertion.
	var/datum/terrain_transition_material/shallow = catalog["snow_1"]
	var/turf/open/auto_turf/base = receiver.ChangeTurf(/turf/open/auto_turf/sand/layer0)
	var/turf/north_site = get_step(base, NORTH)
	north = north_site.ChangeTurf(/turf/open/auto_turf/sand/layer1)
	east.set_terrain_material("snow_1")
	TEST_ASSERT(settled(), "Mixed periods did not drain")
	var/list/pair = terrain_test_edges(base)
	TEST_ASSERT(islist(pair) && length(pair) == 2, "Two equal-priority donors expected")
	var/expected_sand = sand.visual_edge(base, "sand_0", NORTH)
	var/expected_snow = shallow.visual_edge(base, "sand_0", EAST)
	TEST_ASSERT_EQUAL(pair[1], expected_sand, "Compact donor moved")
	TEST_ASSERT_EQUAL(pair[2], expected_snow, "Original snow donor moved")
	north.set_terrain_material("sand_0")
	east.set_terrain_material(null)
	TEST_ASSERT(settled(), "Donor removal timed out")
	TEST_ASSERT_NULL(terrain_test_edges(base), "Old donor remained")
	east.set_terrain_material("snow_1")
	north.set_terrain_material(null)
	TEST_ASSERT(settled(), "Reverse insertion timed out")
	TEST_ASSERT(terrain_test_overlay_index(base, expected_sand) && terrain_test_overlay_index(base, expected_sand) < terrain_test_overlay_index(base, expected_snow), "Mixed period draw order changed")
	base.set_terrain_material("sand_1")
	TEST_ASSERT(settled(), "Sand receiver timed out")
	TEST_ASSERT_EQUAL(terrain_test_edges(base), shallow.visual_edge(base, "sand_1", EAST), "Lost snow_sand profile")
	base.set_terrain_material("snow_1")
	east.set_terrain_material("snow_2")
	TEST_ASSERT(settled(), "Snow receiver timed out")
	TEST_ASSERT_EQUAL(base.icon_state, shallow.state_at(base.x, base.y), "Shallow receiver phase changed")
	TEST_ASSERT_EQUAL(terrain_test_edges(base), snow.visual_edge(base, "snow_1", EAST), "Wrong deep snow phase")
	base.copyTurf(south)
	TEST_ASSERT(settled(), "Original snow copy timed out")
	TEST_ASSERT_EQUAL(south.icon_state, shallow.state_at(south.x, south.y), "Original snow copied a foreign phase")
	var/turf/open/auto_turf/cover = get_step(base, SOUTHWEST)
	cover.CopyOnTop(base)
	TEST_ASSERT(settled(), "Original snow CopyOnTop timed out")
	TEST_ASSERT_EQUAL(cover.icon_state, shallow.state_at(cover.x, cover.y), "Original snow CopyOnTop did not re-anchor")
