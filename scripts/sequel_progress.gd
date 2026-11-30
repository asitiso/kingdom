extends RefCounted

const Checkpoint = preload("res://scripts/checkpoint.gd")

const VOYAGE_READY := "first_voyage"
const LANDED := "landed"
const DELIVERED := "first_mail_delivered"
const BELL_ANSWERED := "evening_bell_answered"
const HOUSE_FOUND := "erased_house_found"
const LETTER_RECOVERED := "archive_letter_recovered"
const INSPECTION_DRAINED := "inspection_walkway_drained"
const INSPECTION_CROSSED := "inspection_bag_found"
const OBSERVATORY_DEFENSE_CLEARED := "observatory_defense_cleared"
const OBSERVATORY_CONTACT := "observatory_nera_contact"
const RESCUE_DRAINED := "rescue_gallery_drained"
const NERA_SAFE := "nera_reached_safety"
const MIRA_REUNITED := "mira_reunited"
const REPLY_SENT := "first_reply_dispatched"
const BLUE_BRIDGE_REACHED := "blue_bridge_reached"
const REPLY_DELIVERED := "first_reply_delivered"
const PILLAR_MAIL_RECOVERED := "pillar_mail_recovered"
const CUSTOMS_PROOF := "customs_reregistration_proof"
const CUSTOMS_GALLERY_CLEARED := "customs_gallery_cleared"
const BEACONS_RESTORED := "old_beacon_addresses_restored"
const OUTER_MAIL_DELIVERED := "outer_mail_delivered"
const OUTER_REPLY_RECORDED := "outer_reply_recorded"
const OUTER_FIRST_SEARCHED := "outer_first_searched"
const OUTER_INVESTIGATION_DONE := "outer_investigation_done"
const LOST_BELL_ANSWERED := "lost_bell_answered"
const SOUTH_CAVE_LANTERNS := "south_cave_lanterns"
const SOUTH_CAVE_REUNION := "south_cave_reunion"
const REFUGE_SHIP_RESCUED := "refuge_ship_rescued"
const REFUGE_HARBOR_REACHED := "refuge_harbor_reached"
const REFUGE_HOMECOMING_RECORDED := "refuge_homecoming_recorded"
const NORTH_SLUICE_PASSED := "north_sluice_passed"
const FOURTH_WHARF_BOX := "fourth_wharf_box"
const FOURTH_WHARF_TESTIMONY := "fourth_wharf_testimony"
const WAREHOUSE_MAIL_RECOVERED := "warehouse_mail_recovered"
const BUREAU_ORDER_VERIFIED := "bureau_order_verified"
const BUREAU_IMPRESSION_RECORDED := "bureau_impression_recorded"
const TIDE_TOWER_CLEARED := "tide_tower_cleared"
const TIDE_TOWER_STOPPED := "tide_tower_stopped"
const BRIDGE_RECALL_NOTICED := "bridge_recall_noticed"
const BRIDGE_RECALL_CANCELLED := "bridge_recall_cancelled"
const INCOMING_COPIES_HELD := "incoming_copies_held"
const MOORING_CARGO_HELD := "mooring_cargo_held"
const MOORING_PATROL_CLEARED := "mooring_patrol_cleared"
const NORTH_BUOY_REPLIED := "north_buoy_replied"
const SUNKEN_POST_ROUTE_MARKED := "sunken_post_route_marked"
const RETURN_POST_GATE_OPENED := "return_post_gate_opened"
const RETURN_POST_GUARD_CLEARED := "return_post_guard_cleared"
const COASTAL_LETTERS_DISPATCHED := "coastal_letters_dispatched"
const EAST_WAREHOUSE_RECEIVED := "east_warehouse_received"
const REPAIR_WORKSHOP_RECEIVED := "repair_workshop_received"
const ALLEY_DRAINED := "alley_drained"
const COASTAL_ADDRESSES_REGISTERED := "coastal_addresses_registered"
const SALT_ROAD_LETTER_READ := "salt_road_letter_read"
const SALT_ROAD_CROSSED := "salt_road_crossed"
const SALT_VILLAGE_SENDER_FOUND := "salt_village_sender_found"
const SALT_LEDGER_TRACED := "salt_ledger_traced"
const WINDBREAK_ORDER_READ := "windbreak_order_read"
const WHITE_GATE_CAPTAIN_MET := "white_gate_captain_met"
const WHITE_GATE_CHAIN_RAISED := "white_gate_chain_raised"
const SALT_SUPPLY_ARRIVED := "salt_supply_arrived"
const SALT_CARGO_ESCORTED := "salt_cargo_escorted"
const SALT_CARGO_DELIVERED := "salt_cargo_delivered"
const SALT_VILLAGE_MAPPED := "salt_village_mapped"
const SALT_FIRST_POST_SENT := "salt_first_post_sent"
const COASTAL_RECEIPT_COMPARED := "coastal_receipt_compared"
const WEST_CHART_PROOF_RECORDED := "west_chart_proof_recorded"
const WEST_CHART_PLATE_REPLACED := "west_chart_plate_replaced"
const WEST_CHART_DISPATCHED := "west_chart_dispatched"
const WEST_REEF_TRACED := "west_reef_traced"
const WEST_CAVE_LEDGE_CROSSED := "west_cave_ledge_crossed"
const WEST_BUOY_RECOVERED := "west_buoy_recovered"
const WEST_BUOY_GUARD_CLEARED := "west_buoy_guard_cleared"
const WEST_BUOY_SEAL_MATCHED := "west_buoy_seal_matched"
const WEST_OBSERVATORY_LOG_READ := "west_observatory_log_read"
const WEST_SIGNAL_TOWER_ANSWERED := "west_signal_tower_answered"
const WEST_SIGNAL_KEEPER_MET := "west_signal_keeper_met"
const WEST_SIGNAL_SOURCE_FOUND := "west_signal_source_found"
const WEST_SANDBAR_LANDED := "west_sandbar_landed"
const WEST_WARDEN_PASSED := "west_warden_passed"
const WEST_TRANSMITTER_CUT := "west_transmitter_cut"
const WEST_WARNING_GUARD_CLEARED := "west_warning_guard_cleared"
const WEST_SHIP_WARNED := "west_ship_warned"
const WEST_CAPTAIN_MET := "west_captain_met"
const WEST_VOYAGE_LOG_MATCHED := "west_voyage_log_matched"
const WEST_RELAY_TAG_FOUND := "west_relay_tag_found"
const BLACK_ANCHOR_DISPATCH_FOUND := "black_anchor_dispatch_found"
const EAST_WORK_PIER_RIG_UNVEILED := "east_work_pier_rig_unveiled"
const EAST_RIG_DISPATCH_READ := "east_rig_dispatch_read"
const TWIN_CHANNEL_GUIDED := "twin_channel_guided"
const WORKBOAT_TAIL_FOUND := "workboat_tail_found"
const SHIPYARD_SIGNAL_SEEN := "shipyard_signal_seen"
const DRYDOCK_PRISM_TRACED := "drydock_prism_traced"
const DRYDOCK_ESCAPE_CLEARED := "drydock_escape_cleared"
const TIDAL_CHANNEL_CROSSED := "tidal_channel_crossed"
const TOWPATH_CART_TRACED := "towpath_cart_traced"
const THREE_BELL_GATE_OPENED := "three_bell_gate_opened"
const BELL_ARCHIVE_ORDER_FOUND := "bell_archive_order_found"
const CENTRAL_TOWER_ISOLATED := "central_tower_isolated"
const MIDNIGHT_QUAY_MARK_RECORDED := "midnight_quay_mark_recorded"
const MIDNIGHT_QUAY_PURSUIT_CLEARED := "midnight_quay_pursuit_cleared"
const HARBOR_FOUNDRY_TRACED := "harbor_foundry_traced"
const BREAKWATER_VAULT_OPENED := "breakwater_vault_opened"
const VAULT_CHART_VILLAGE_MARKED := "vault_chart_village_marked"
const RILL_ISLAND_LANDED := "rill_island_landed"
const RILL_POST_SORTED := "rill_post_sorted"
const RILL_PINE_LETTER_DELIVERED := "rill_pine_letter_delivered"
const RILL_MAINLAND_MAIL_SENT := "rill_mainland_mail_sent"
const NORTH_LIGHTHOUSE_LETTER_DELIVERED := "north_lighthouse_letter_delivered"
const NORTH_LIGHTHOUSE_REPLY_SENT := "north_lighthouse_reply_sent"
const RILL_LIGHTHOUSE_REPLY_RECEIVED := "rill_lighthouse_reply_received"
const NORTH_QUAY_LOG_FOUND := "north_quay_log_found"
const NORTH_QUAY_ROUTE_TRACED := "north_quay_route_traced"
const LANTERN_GATE_MOORINGS_FOUND := "lantern_gate_moorings_found"
const MOORING_SHELTER_LEAD_RECORDED := "mooring_shelter_lead_recorded"
const SHELL_LEDGE_WATER_DELIVERED := "shell_ledge_water_delivered"
const SHELTER_SIGNAL_TESTIMONY_RECORDED := "shelter_signal_testimony_recorded"
const SIGNAL_STAIRS_PASSENGER_LIST_FOUND := "signal_stairs_passenger_list_found"
const FIRST_BOAT_SLUICE_MARK_RECORDED := "first_boat_sluice_mark_recorded"
const REED_SLUICE_BOARDING_TOKEN_FOUND := "reed_sluice_boarding_token_found"
const ROYAL_WATERWAY_IDENTIFIED := "royal_waterway_identified"
const ROYAL_WATERWAY_LEDGER_FOUND := "royal_waterway_ledger_found"
const ROYAL_DEPARTURE_ORDER_RECORDED := "royal_departure_order_recorded"
const TWIN_PAVILION_TIDE_LOGGED := "twin_pavilion_tide_logged"
const TWIN_PAVILION_ARRIVAL_RECORDED := "twin_pavilion_arrival_recorded"
const SERIN_TESTIMONY_RECORDED := "serin_testimony_recorded"
const BLACKSTONE_PASSAGE_LEDGER_FOUND := "blackstone_passage_ledger_found"
const OLD_WAYSTATION_TRANSFER_RECORDED := "old_waystation_transfer_recorded"
const DRYWELL_PASSAGE_RECORDED := "drywell_passage_recorded"
const CLIFF_BEACON_REPLY_RECORDED := "cliff_beacon_reply_recorded"
const ROCKGATE_WITNESS_RECORDED := "rockgate_witness_recorded"
const ROCKGATE_NAME_CLOTH_RECORDED := "rockgate_name_cloth_recorded"
const STONESHADE_LETTER_FOUND := "stoneshade_letter_found"
const STONESHADE_LETTER_DELIVERED := "stoneshade_letter_delivered"
const ONJAE_REPLY_SEALED := "onjae_reply_sealed"
const DAWN_REPLY_DISPATCHED := "dawn_reply_dispatched"
const YEONHUI_REPLY_RECEIVED := "yeonhui_reply_received"
const FERRY_SIGNATURE_RECORDED := "ferry_signature_recorded"
const FERRY_NAME_TAGS_RECOVERED := "ferry_name_tags_recovered"
const FERRY_NAME_TAG_ROUTE_RECORDED := "ferry_name_tag_route_recorded"
const GULL_RETURN_LEDGER_FOUND := "gull_return_ledger_found"
const GULL_HOLD_ORDER_RECORDED := "gull_hold_order_recorded"
const MIST_ARCHIVE_CHART_FOUND := "mist_archive_chart_found"
const STONE_WILLOW_TIDE_RECORDED := "stone_willow_tide_recorded"
const WILLOW_PASSAGE_LANDED := "willow_passage_landed"
const WILLOW_RETURN_SIGNAL_RECORDED := "willow_return_signal_recorded"
const WILLOW_BELL_ANSWERED := "willow_bell_answered"
const ARA_NAME_TAGS_DELIVERED := "ara_name_tags_delivered"
const RETURN_REGISTRY_FOUND := "return_registry_found"
const RETURN_CANDIDATE_RECORDED := "return_candidate_recorded"
const ONJAE_RETURN_ACCEPTED := "onjae_return_accepted"
const ONJAE_RETURN_LOGGED := "onjae_return_logged"
const YEONHUI_ESCORT_COMPLETE := "yeonhui_escort_complete"
const WILLOW_REUNION_RECORDED := "willow_reunion_recorded"
const RETURN_INVITATION_POSTED := "return_invitation_posted"
const SODAM_REPLY_RECORDED := "sodam_reply_recorded"
const SODAM_SUPPLY_PASSED := "sodam_supply_passed"
const SODAM_LANDING_RECORDED := "sodam_landing_recorded"
const SODAM_SHELF_RECORDED := "sodam_shelf_recorded"
const WILLOW_SHELTER_SIGN_RECORDED := "willow_shelter_sign_recorded"
const WILLOW_GUEST_WELCOMED := "willow_guest_welcomed"
const WILLOW_FERRY_SEAT_RESERVED := "willow_ferry_seat_reserved"
const WILLOW_SEAT_SIGNAL_ANSWERED := "willow_seat_signal_answered"
const WILLOW_SLUICE_PATH_CLEARED := "willow_sluice_path_cleared"
const WILLOW_MIRU_BOARDED := "willow_miru_boarded"
const WILLOW_MIRU_HOME_LIT := "willow_miru_home_lit"
const WILLOW_NIGHT_GUIDE_LOGGED := "willow_night_guide_logged"
const WILLOW_NIGHT_DOCK_LOGGED := "willow_night_dock_logged"
const WILLOW_YUDAM_HOME_LOGGED := "willow_yudam_home_logged"
const WILLOW_HOMECOMING_LEDGER_CLOSED := "willow_homecoming_ledger_closed"
const WILLOW_SAND_LETTER_LOGGED := "willow_sand_letter_logged"
const WILLOW_SAND_CHART_LOGGED := "willow_sand_chart_logged"
const WILLOW_SAND_TIDE_LOGGED := "willow_sand_tide_logged"
const WILLOW_SAND_CROSSING_LOGGED := "willow_sand_crossing_logged"
const WILLOW_SAND_LANDING_LOGGED := "willow_sand_landing_logged"
const WILLOW_SAND_MAILBOX_LOGGED := "willow_sand_mailbox_logged"
const WILLOW_SAND_DISPATCH_LOGGED := "willow_sand_dispatch_logged"
const WILLOW_SAND_BUOY_PREPARED := "willow_sand_buoy_prepared"
const WILLOW_SAND_BUOY_ESCORTED := "willow_sand_buoy_escorted"
const WILLOW_SAND_BUOY_INSTALLED := "willow_sand_buoy_installed"
const WILLOW_SAND_MAIL_FERRY_ARRIVED := "willow_sand_mail_ferry_arrived"
const WILLOW_SAND_FAMILY_MAIL_LOADED := "willow_sand_family_mail_loaded"
const WILLOW_SAND_MAIL_FERRY_DEPARTED := "willow_sand_mail_ferry_departed"
const WILLOW_SAND_MAIL_REPLY_LOGGED := "willow_sand_mail_reply_logged"
const WILLOW_SAND_REPLY_DELIVERED := "willow_sand_reply_delivered"
const WILLOW_SAND_FAMILY_REUNITED := "willow_sand_family_reunited"
const WILLOW_SAND_WEST_QUAY_CLEARED := "willow_sand_west_quay_cleared"
const WILLOW_SAND_WEST_QUAY_SIGNAL_LOGGED := "willow_sand_west_quay_signal_logged"
const WILLOW_SAND_INNER_BERTH_LOGGED := "willow_sand_inner_berth_logged"
const WILLOW_SAND_DARK_GATE_TRACE_LOGGED := "willow_sand_dark_gate_trace_logged"
const WILLOW_SAND_MISSING_BOAT_FOUND := "willow_sand_missing_boat_found"
const WILLOW_SAND_CREW_RESCUED := "willow_sand_crew_rescued"
const WILLOW_SAND_CREW_HANDOFF_LOGGED := "willow_sand_crew_handoff_logged"
const WILLOW_SAND_REPAIR_CARGO_RECOVERED := "willow_sand_repair_cargo_recovered"
const WILLOW_SAND_GATE_LAMP_REPAIRED := "willow_sand_gate_lamp_repaired"
const WILLOW_SAND_GATE_TRIAL_PASSED := "willow_sand_gate_trial_passed"
const WILLOW_SAND_NORTH_ROUTE_REOPENED := "willow_sand_north_route_reopened"
const WILLOW_SAND_REGULAR_POST_DEPARTED := "willow_sand_regular_post_departed"
const WILLOW_SAND_REGULAR_POST_RECEIVED := "willow_sand_regular_post_received"
const WILLOW_SAND_REGULAR_POST_ROUNDTRIP_LOGGED := "willow_sand_regular_post_roundtrip_logged"
const WILLOW_SAND_THIRD_LIGHT_LOGGED := "willow_sand_third_light_logged"
const WILLOW_OLD_LANDING_LOGGED := "willow_old_landing_logged"
const WILLOW_HAEON_MET := "willow_haeon_met"
const WILLOW_HAEON_DEFENDED := "willow_haeon_defended"
const WILLOW_BRIDGE_EMBLEM_MATCHED := "willow_bridge_emblem_matched"
const WILLOW_BRIDGE_POSTBOX_LOGGED := "willow_bridge_postbox_logged"
const WILLOW_MILL_LETTER_DELIVERED := "willow_mill_letter_delivered"
const WILLOW_UPSTREAM_GATE_CLEARED := "willow_upstream_gate_cleared"
const WILLOW_HAJIN_REACHED := "willow_hajin_reached"
const WILLOW_OLD_DRAIN_CLEARED := "willow_old_drain_cleared"
const WILLOW_CARGO_MANIFEST_LOGGED := "willow_cargo_manifest_logged"
const WILLOW_ARCHIVE_RESCUED := "willow_archive_rescued"
const WILLOW_ARCHIVE_LETTERS_RETURNED := "willow_archive_letters_returned"
const SUPPLY_ROUTES := ["lantern", "cliff"]
const REFUGE_ALL_HEARD := 3
const LIGHTHOUSE_SENDER := "lighthouse_sender"
const CHAIN_TOWER_LOG := "chain_tower_log"
const OUTER_LEADS := [LIGHTHOUSE_SENDER, CHAIN_TOWER_LOG]
const REPLY_UPPER := "bell_high_path"
const REPLY_LOWER := "tide_lower_path"
const REPLY_ROUTES := [REPLY_UPPER, REPLY_LOWER]
const CHECKPOINTS := [VOYAGE_READY, LANDED, DELIVERED, BELL_ANSWERED, HOUSE_FOUND, LETTER_RECOVERED,
	INSPECTION_DRAINED, INSPECTION_CROSSED, OBSERVATORY_DEFENSE_CLEARED, OBSERVATORY_CONTACT, RESCUE_DRAINED, NERA_SAFE, MIRA_REUNITED, REPLY_SENT,
	BLUE_BRIDGE_REACHED, REPLY_DELIVERED, PILLAR_MAIL_RECOVERED, CUSTOMS_PROOF, CUSTOMS_GALLERY_CLEARED, BEACONS_RESTORED,
	OUTER_MAIL_DELIVERED, OUTER_REPLY_RECORDED, OUTER_FIRST_SEARCHED, OUTER_INVESTIGATION_DONE, LOST_BELL_ANSWERED,
	SOUTH_CAVE_LANTERNS, SOUTH_CAVE_REUNION, REFUGE_SHIP_RESCUED, REFUGE_HARBOR_REACHED, REFUGE_HOMECOMING_RECORDED,
	NORTH_SLUICE_PASSED, FOURTH_WHARF_BOX, FOURTH_WHARF_TESTIMONY, WAREHOUSE_MAIL_RECOVERED, BUREAU_ORDER_VERIFIED,
	BUREAU_IMPRESSION_RECORDED, TIDE_TOWER_CLEARED, TIDE_TOWER_STOPPED, BRIDGE_RECALL_NOTICED, BRIDGE_RECALL_CANCELLED,
	INCOMING_COPIES_HELD, MOORING_CARGO_HELD, MOORING_PATROL_CLEARED, NORTH_BUOY_REPLIED, SUNKEN_POST_ROUTE_MARKED, RETURN_POST_GATE_OPENED,
	RETURN_POST_GUARD_CLEARED, COASTAL_LETTERS_DISPATCHED, EAST_WAREHOUSE_RECEIVED, REPAIR_WORKSHOP_RECEIVED, ALLEY_DRAINED,
	COASTAL_ADDRESSES_REGISTERED, SALT_ROAD_LETTER_READ, SALT_ROAD_CROSSED, SALT_VILLAGE_SENDER_FOUND, SALT_LEDGER_TRACED,
	WINDBREAK_ORDER_READ, WHITE_GATE_CAPTAIN_MET, WHITE_GATE_CHAIN_RAISED, SALT_SUPPLY_ARRIVED, SALT_CARGO_ESCORTED, SALT_CARGO_DELIVERED,
	SALT_VILLAGE_MAPPED, SALT_FIRST_POST_SENT, COASTAL_RECEIPT_COMPARED, WEST_CHART_PROOF_RECORDED,
	WEST_CHART_PLATE_REPLACED, WEST_CHART_DISPATCHED, WEST_REEF_TRACED, WEST_CAVE_LEDGE_CROSSED,
	WEST_BUOY_RECOVERED, WEST_BUOY_GUARD_CLEARED, WEST_BUOY_SEAL_MATCHED, WEST_OBSERVATORY_LOG_READ, WEST_SIGNAL_TOWER_ANSWERED,
	WEST_SIGNAL_KEEPER_MET, WEST_SIGNAL_SOURCE_FOUND, WEST_SANDBAR_LANDED, WEST_WARDEN_PASSED, WEST_TRANSMITTER_CUT,
	WEST_WARNING_GUARD_CLEARED, WEST_SHIP_WARNED, WEST_CAPTAIN_MET, WEST_VOYAGE_LOG_MATCHED, WEST_RELAY_TAG_FOUND, BLACK_ANCHOR_DISPATCH_FOUND,
	EAST_WORK_PIER_RIG_UNVEILED, EAST_RIG_DISPATCH_READ, TWIN_CHANNEL_GUIDED, WORKBOAT_TAIL_FOUND, SHIPYARD_SIGNAL_SEEN,
	DRYDOCK_PRISM_TRACED, DRYDOCK_ESCAPE_CLEARED, TIDAL_CHANNEL_CROSSED, TOWPATH_CART_TRACED, THREE_BELL_GATE_OPENED, BELL_ARCHIVE_ORDER_FOUND,
	CENTRAL_TOWER_ISOLATED, MIDNIGHT_QUAY_MARK_RECORDED, MIDNIGHT_QUAY_PURSUIT_CLEARED, HARBOR_FOUNDRY_TRACED, BREAKWATER_VAULT_OPENED,
	VAULT_CHART_VILLAGE_MARKED, RILL_ISLAND_LANDED, RILL_POST_SORTED, RILL_PINE_LETTER_DELIVERED, RILL_MAINLAND_MAIL_SENT,
	NORTH_LIGHTHOUSE_LETTER_DELIVERED, NORTH_LIGHTHOUSE_REPLY_SENT, RILL_LIGHTHOUSE_REPLY_RECEIVED, NORTH_QUAY_LOG_FOUND,
	NORTH_QUAY_ROUTE_TRACED, LANTERN_GATE_MOORINGS_FOUND, MOORING_SHELTER_LEAD_RECORDED, SHELL_LEDGE_WATER_DELIVERED,
	SHELTER_SIGNAL_TESTIMONY_RECORDED, SIGNAL_STAIRS_PASSENGER_LIST_FOUND, FIRST_BOAT_SLUICE_MARK_RECORDED,
	REED_SLUICE_BOARDING_TOKEN_FOUND, ROYAL_WATERWAY_IDENTIFIED, ROYAL_WATERWAY_LEDGER_FOUND,
	ROYAL_DEPARTURE_ORDER_RECORDED, TWIN_PAVILION_TIDE_LOGGED, TWIN_PAVILION_ARRIVAL_RECORDED,
	SERIN_TESTIMONY_RECORDED, BLACKSTONE_PASSAGE_LEDGER_FOUND, OLD_WAYSTATION_TRANSFER_RECORDED,
	DRYWELL_PASSAGE_RECORDED, CLIFF_BEACON_REPLY_RECORDED, ROCKGATE_WITNESS_RECORDED, ROCKGATE_NAME_CLOTH_RECORDED,
	STONESHADE_LETTER_FOUND, STONESHADE_LETTER_DELIVERED, ONJAE_REPLY_SEALED, DAWN_REPLY_DISPATCHED,
	YEONHUI_REPLY_RECEIVED, FERRY_SIGNATURE_RECORDED, FERRY_NAME_TAGS_RECOVERED, FERRY_NAME_TAG_ROUTE_RECORDED,
	GULL_RETURN_LEDGER_FOUND, GULL_HOLD_ORDER_RECORDED, MIST_ARCHIVE_CHART_FOUND, STONE_WILLOW_TIDE_RECORDED,
	WILLOW_PASSAGE_LANDED, WILLOW_RETURN_SIGNAL_RECORDED, WILLOW_BELL_ANSWERED, ARA_NAME_TAGS_DELIVERED,
	RETURN_REGISTRY_FOUND, RETURN_CANDIDATE_RECORDED, ONJAE_RETURN_ACCEPTED, ONJAE_RETURN_LOGGED, YEONHUI_ESCORT_COMPLETE,
	WILLOW_REUNION_RECORDED, RETURN_INVITATION_POSTED, SODAM_REPLY_RECORDED, SODAM_SUPPLY_PASSED, SODAM_LANDING_RECORDED,
	SODAM_SHELF_RECORDED, WILLOW_SHELTER_SIGN_RECORDED, WILLOW_GUEST_WELCOMED, WILLOW_FERRY_SEAT_RESERVED,
	WILLOW_SEAT_SIGNAL_ANSWERED, WILLOW_SLUICE_PATH_CLEARED, WILLOW_MIRU_BOARDED, WILLOW_MIRU_HOME_LIT,
	WILLOW_NIGHT_GUIDE_LOGGED, WILLOW_NIGHT_DOCK_LOGGED, WILLOW_YUDAM_HOME_LOGGED, WILLOW_HOMECOMING_LEDGER_CLOSED,
	WILLOW_SAND_LETTER_LOGGED, WILLOW_SAND_CHART_LOGGED, WILLOW_SAND_TIDE_LOGGED, WILLOW_SAND_CROSSING_LOGGED,
	WILLOW_SAND_LANDING_LOGGED, WILLOW_SAND_MAILBOX_LOGGED, WILLOW_SAND_DISPATCH_LOGGED, WILLOW_SAND_BUOY_PREPARED,
	WILLOW_SAND_BUOY_ESCORTED, WILLOW_SAND_BUOY_INSTALLED, WILLOW_SAND_MAIL_FERRY_ARRIVED,
	WILLOW_SAND_FAMILY_MAIL_LOADED, WILLOW_SAND_MAIL_FERRY_DEPARTED, WILLOW_SAND_MAIL_REPLY_LOGGED,
	WILLOW_SAND_REPLY_DELIVERED, WILLOW_SAND_FAMILY_REUNITED, WILLOW_SAND_WEST_QUAY_CLEARED,
	WILLOW_SAND_WEST_QUAY_SIGNAL_LOGGED, WILLOW_SAND_INNER_BERTH_LOGGED, WILLOW_SAND_DARK_GATE_TRACE_LOGGED,
	WILLOW_SAND_MISSING_BOAT_FOUND, WILLOW_SAND_CREW_RESCUED, WILLOW_SAND_CREW_HANDOFF_LOGGED,
	WILLOW_SAND_REPAIR_CARGO_RECOVERED, WILLOW_SAND_GATE_LAMP_REPAIRED, WILLOW_SAND_GATE_TRIAL_PASSED,
	WILLOW_SAND_NORTH_ROUTE_REOPENED, WILLOW_SAND_REGULAR_POST_DEPARTED, WILLOW_SAND_REGULAR_POST_RECEIVED,
	WILLOW_SAND_REGULAR_POST_ROUNDTRIP_LOGGED, WILLOW_SAND_THIRD_LIGHT_LOGGED, WILLOW_OLD_LANDING_LOGGED,
	WILLOW_HAEON_MET, WILLOW_HAEON_DEFENDED, WILLOW_BRIDGE_EMBLEM_MATCHED, WILLOW_BRIDGE_POSTBOX_LOGGED,
	WILLOW_MILL_LETTER_DELIVERED, WILLOW_UPSTREAM_GATE_CLEARED, WILLOW_HAJIN_REACHED, WILLOW_OLD_DRAIN_CLEARED,
	WILLOW_CARGO_MANIFEST_LOGGED, WILLOW_ARCHIVE_RESCUED, WILLOW_ARCHIVE_LETTERS_RETURNED]

static func reached(current: String, milestone: String) -> bool:
	var index := CHECKPOINTS.find(milestone)
	return index >= 0 and CHECKPOINTS.find(current) >= index

static func checkpoint(path: String) -> String:
	var state := _load_state(path)
	var current: Variant = state.get_value("sequel", "checkpoint", "")
	return current if current in CHECKPOINTS else ""

static func reply_route(path: String) -> String:
	var route: Variant = _load_state(path).get_value("sequel", "reply_route", "")
	return route if route in REPLY_ROUTES else ""

static func outer_lead(path: String) -> String:
	var lead: Variant = _load_state(path).get_value("sequel", "outer_lead", "")
	return lead if lead in OUTER_LEADS else ""

static func supply_route(path: String) -> String:
	var route: Variant = _load_state(path).get_value("sequel", "supply_route", "")
	return route if route in SUPPLY_ROUTES else ""

static func refuge_visits(path: String) -> int:
	return _refuge_visits(_load_state(path))

static func _refuge_visits(state: ConfigFile) -> int:
	var visits: Variant = state.get_value("sequel", "refuge_visits", 0)
	return visits if visits is int and visits >= 0 and visits <= REFUGE_ALL_HEARD else 0

static func record_refuge_visit(path: String, index: int) -> Error:
	var state := _load_state(path)
	if index < 0 or index >= 2 or not reached(state.get_value("sequel", "checkpoint", ""), REFUGE_HARBOR_REACHED):
		return ERR_INVALID_PARAMETER
	var previous := _refuge_visits(state)
	var visits := previous | (1 << index)
	if visits == previous:
		return OK
	state.set_value("sequel", "refuge_visits", visits)
	return _save_state(state, path)

static func _load_state(path: String) -> ConfigFile:
	var state := ConfigFile.new()
	return state if state.load(path) == OK else ConfigFile.new()

static func advance(path: String, next: String, selection := "") -> Error:
	var target := CHECKPOINTS.find(next)
	if target < 0 or (next == REPLY_SENT and selection not in REPLY_ROUTES) \
			or (next == OUTER_REPLY_RECORDED and selection not in OUTER_LEADS) \
			or (next == SALT_SUPPLY_ARRIVED and selection not in SUPPLY_ROUTES):
		return ERR_INVALID_PARAMETER
	var state := _load_state(path)
	var previous := CHECKPOINTS.find(state.get_value("sequel", "checkpoint", ""))
	if next == OUTER_REPLY_RECORDED and previous < CHECKPOINTS.find(OUTER_MAIL_DELIVERED):
		return ERR_INVALID_PARAMETER
	if next == REFUGE_HOMECOMING_RECORDED and _refuge_visits(state) != REFUGE_ALL_HEARD:
		return ERR_INVALID_PARAMETER
	if target >= CHECKPOINTS.find(OUTER_FIRST_SEARCHED) and (previous < target - 1
			or state.get_value("sequel", "outer_lead", "") not in OUTER_LEADS):
		return ERR_INVALID_PARAMETER
	if previous > target or (previous == target
			and (next != REPLY_SENT or state.get_value("sequel", "reply_route", "") in REPLY_ROUTES)
			and (next != OUTER_REPLY_RECORDED or state.get_value("sequel", "outer_lead", "") in OUTER_LEADS)):
		return OK
	state.set_value("sequel", "checkpoint", next)
	if next == REPLY_SENT:
		state.set_value("sequel", "reply_route", selection)
	elif next == OUTER_REPLY_RECORDED:
		state.set_value("sequel", "outer_lead", selection)
	elif next == SALT_SUPPLY_ARRIVED:
		state.set_value("sequel", "supply_route", selection)
	return _save_state(state, path)

static func _save_state(state: ConfigFile, path: String) -> Error:
	return Checkpoint.commit_config(state, path)
