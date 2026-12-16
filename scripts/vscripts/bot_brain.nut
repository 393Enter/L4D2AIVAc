// Bot Brain - survivor bot quality-of-life improvements for L4D2.
//
// 1.8.x "vanilla AI" mode (VanillaAIMode = true):
// Ordinary bot movement and combat are left to the native AI. The active
// overrides are aggressive common-infected target acquisition (including
// bile-attracted commons, excluding infected inside a pipe-bomb blast),
// independent pipe-bomb avoidance, explicit item tasks (G-wheel marked gas
// cans/throwables, throwable pickup/use with ballistic path clearance and
// molotov/pipe-bomb friendly-fire checks, secondary-weapon priority upgrades)
// plus unwanted sniper/pitchfork avoidance. Tank handling, following, the old
// target-suppression manager, reload weapon switching and saferoom
// self-healing are disabled by default and left to the native AI. The old
// implementations remain in this file; VanillaAIMode=false re-enables the
// tank/follow/reload/heal helpers, while the legacy suppression manager also
// requires AggressiveTargetingEnabled=false.
//
// Active features:
//   * Manual G wheel: hold G, move the mouse (up/right/left), release to confirm;
//     it always opens (if no target, the title says so and the default is cancel).
//     Marks the aimed gas can or throwable and assigns the nearest eligible bot.
//     A second G press while a gas order is active chooses a placement point,
//     the default generator/car drop position, or cancels the gas order.
//     The G binding is sent only after a human player exists (binding at map
//     spawn fails with "no player").
//   * Gas cans are carried on the bot's backpack (not in a weapon slot), so the
//     native bot AI cannot drop them by switching back to a firearm. While
//     transporting, the bot follows the player; if infected threaten it, it
//     drops the can, shoves, fights, then re-picks the same can. At a generator
//     or car it puts the can down beside the target; at a marked point it puts
//     the can down there. It does not operate the fueling point itself: the game
//     still requires a survivor to pick the can up and use the generator/car.
//     Automatic gas-can fetching is disabled.
//   * 1.8.1 physical gas-can drop: a parented backpack prop has no physics
//     simulation and ClearParent alone leaves its movetype at 0. Drops now
//     convert the can through the bot's weapon slot (Use) and call the engine's
//     DropItem, which restores the physical prop; jobs are tracked in
//     GasDropJobs.
//   * 1.8.2 hit reaction: while carrying a gas can, being damaged no longer
//     widens the drop radius (GasDropOnHurt = false). The bot keeps carrying
//     through ranged hits and only drops for an infected inside the normal
//     close-threat radius (190), to shove and clear it.
//   * 1.8.3 unwanted-item avoidance: restored independently of the disabled
//     combat managers (AvoidUnwantedWeapons = true). Bots skip world Hunting
//     Rifles, AWPs, Scouts and pitchforks again and any already-held unwanted
//     item is stripped. The 30-round Military Sniper remains allowed.
//   * 1.8.4 secondary priority: bots only replace their secondary weapon when a
//     better tier is visible nearby. A strictly higher tier upgrades; equal and
//     lower tiers never switch. Native bots are prevented from picking ground
//     secondaries themselves so the rule is not bypassed. Tier order: Magnum >
//     fireaxe > guitar/shovel/katana > dual P220 > single P220 >
//     crowbar/chainsaw > golf club/frying pan/baseball bat/nightstick >
//     machete/cricket bat/knife. Pitchfork remains banned; all sniper rifles
//     except the 30-round Military Sniper remain banned.
//   * 1.8.5 throw friendly-fire guard: only molotovs and pipe bombs are
//     checked. Before throwing, every living survivor (including the thrower)
//     must be outside the effect radius of the planned landing point. Molotov
//     uses the server's inferno_max_range (default 500); pipe bomb uses a
//     conservative 450 (400-unit blast plus 50 margin). Bile jars are not
//     checked. Unsafe targets are skipped during target selection and
//     re-checked immediately before the attack is pressed.
//   * 1.8.7 aggressive zombies and pipe-bomb exception: free bots are given a
//     common-infected attack target within 1200 units when one is visible (this
//     includes commons distracted/attracted by a bile jar, which native bots
//     otherwise ignore). Infected inside a pipe-bomb blast radius are never
//     selected. Pipe-bomb avoidance is enabled independently again, so bots
//     abandon tasks and run out of the blast area. CommandABot cmd=0 only
//     redirects the target; neither the fire button nor weapon choice is
//     forced. Bots already aiming at a special infected/Tank/Witch are skipped
//     so native high-priority combat is not interrupted. Controlled by
//     AggressiveTargetingEnabled and PipeBombEvasionEnabled, both independent
//     of VanillaAIMode.
//   * 1.8.6 throw path clearance: HasClearThrow now checks the actual ballistic
//     arc instead of the straight eye-to-target line. It samples the trajectory
//     with the same throw speed/gravity used by ComputeThrowAim and traces each
//     segment. Walls, ceilings, props and survivors anywhere along the path
//     reject the target (infected/tanks hit by the arc remain valid targets).
//     Only a collision within a small landing tolerance of the target point is
//     accepted as the intended ground impact; the old 120-unit near-target
//     wall tolerance is gone.
//   * Bots pick up ground throwables (pipe bomb / molotov / bile jar) and then
//     throw them at safe clusters and tanks. A manually marked throwable is
//     reserved while the wheel is open and fetched by the nearest eligible bot.
//   * The native melee convar remains enabled so equipped melee weapons are
//     still used; secondary pickup itself is driven by the priority manager.
//
// Written as a VScript addon. The entry hook is mapspawn_addon.nut; the mod
// deliberately does not use director_base_addon.nut.

Msg("[Bot Brain] script loaded\n");

::BotBrain <- {
	Version = "1.8.7"
	Debug = false

	// 1.8.x: leave normal bot movement/combat to the native AI. Aggressive
	// common targeting, pipe-bomb avoidance, item tasks and secondary priority
	// are explicit overrides controlled separately. Set false to restore the
	// old tank/follow/reload-defense, sniper-avoidance and saferoom-heal
	// helpers. Aggressive targeting and pipe-bomb evasion keep precedence while
	// their own flags are true; the legacy suppression manager only runs when
	// AggressiveTargetingEnabled is also false.
	VanillaAIMode = true

	// 1.8.3: keep unwanted sniper/pitchfork avoidance active separately from
	// VanillaAIMode. Set false to let bots pick those items up normally again.
	AvoidUnwantedWeapons = true

	// 1.8.4: manage secondary-slot upgrades by exact tier comparison. Set false
	// to stop the custom priority manager and restore native secondary pickup.
	SecondaryPriorityEnabled = true

	// 1.8.7: aggressively give free bots a common-infected attack target (also
	// catches bile-attracted commons that native AI ignores). Targets inside a
	// pipe bomb's blast radius are excluded. Set false to stop this targeting.
	AggressiveTargetingEnabled = true

	// 1.8.7: independently restore pipe-bomb avoidance (flee the blast area)
	// even while VanillaAIMode is true. Set false to disable it.
	PipeBombEvasionEnabled = true
	AggressiveTargetRange = 1200.0
	AggressiveTargetRefreshInterval = 0.75

	Thinker = null
	WheelThinker = null
	Busy = {}
	Suppressed = {}
	ErrorsShown = {}
	GasDropJobs = {}

	GasOrder = null
	ThrowOrder = null
	WheelBindSent = false
	MarkerCounter = 0

	Wheel = {
		Open = false,
		Player = null,
		Mode = "item",
		BaseYaw = 0.0,
		BasePitch = 0.0,
		TargetGas = null,
		TargetThrow = null,
		TargetThrowClass = "",
		TargetThrowSpawner = false,
		DefaultIndex = 0,
		Highlight = 0,
		GroundPos = null,
		GroundRaw = null,
		NoTarget = false,
		OpenedAt = 0.0,
		UseHud = false,
		OldChallenge = 0,
		Rules = null,
		Layout = null,
		SwallowUntilRelease = false,
		PrevDown = false,
		HudShown = false,
		LastHudText = "",
		FallbackText = "",
		HudOldFingerprint = "",
		PendingThrowIdx = -1
	}

	SawAlive = false

	LastHealCheck = 0.0
	LastThrowCheck = 0.0
	LastGasCheck = 0.0
	LastSettingsCheck = -100.0
	LastSniperCheck = 0.0
	LastUnwantedOwnerCheck = -100.0
	LastSecondaryBlockCheck = -100.0
	LastSecondaryPriorityCheck = -100.0
	LastPickupCheck = 0.0

	LastThrowTime = 0.0
	LastThrowTypeTime = {}

	NextHealAllowed = {}
	NextGasAllowed = {}
	NextPickupAllowed = {}
	GasBlacklist = {}
	PickupBlacklist = {}
	RetreatFromBomb = {}
	RedirectTargets = {}
	AggressiveTargets = {}
	TankOverrides = {}
	LastBotHealth = {}
	LastBotHurtAt = {}
	NextReloadDefenseAllowed = {}
	FollowLeashed = {}
	FollowNextCmd = {}
	HumanLastPositions = {}
	LastHumanMoveAt = 0.0

	ReloadDefenseHurtWindow = 0.6
	ReloadDefenseCooldown = 1.0
	ReloadDefenseHealthDrop = 0.75

	GasPouringIdx = -1
	GasAssistUnlocked = false

	// 1.8.5 throw safety. Only molotov and pipe bombs are checked for
	// teammates in the effect radius. Set ThrowFriendlyFireCheck=false to
	// disable this check and keep the previous target-selection distances.
	// Molotov covers the game's maximum inferno spread (inferno_max_range,
	// default 500). Pipe bomb uses the 400-unit blast radius plus a 50-unit
	// margin, matching the existing pipe-bomb avoidance radius in
	// CollectPipeBombs.
	ThrowFriendlyFireCheck = true
	MolotovFriendlyFallbackRadius = 500.0
	PipeBombFriendlyRadius = 450.0

	// 1.8.6 throw path clearance. The trajectory is sampled with the same
	// gravity used by ComputeThrowAim. Only collisions within the small landing
	// tolerance of the target's intended ground impact are accepted.
	ThrowGravity = 800.0
	ThrowPathStep = 0.04
	ThrowPathLandingTolerance = 30.0
	ThrowPathMaxTime = 4.0

	ThrowableClasses = ["weapon_pipe_bomb", "weapon_molotov", "weapon_vomitjar"]
	ThrowableSpawnClasses = ["weapon_pipe_bomb_spawn", "weapon_molotov_spawn", "weapon_vomitjar_spawn"]
	ThrowablePickupClasses = [
		"weapon_pipe_bomb", "weapon_molotov", "weapon_vomitjar",
		"weapon_pipe_bomb_spawn", "weapon_molotov_spawn", "weapon_vomitjar_spawn"
	]
	ThrowablePickupRadius = 1100.0
	ThrowablePickupRange = 105.0
	ThrowableGrantDelay = 0.45
	ThrowableCombatGrantRange = 300.0
	ThrowableCombatGrantDelay = 1.5
	ThrowableRedirectRange = 1200.0

	UnwantedSniperClasses = [
		"weapon_hunting_rifle", "weapon_sniper_awp", "weapon_sniper_scout"
	]
	UnwantedSpawnerClasses = [
		"weapon_hunting_rifle_spawn", "weapon_sniper_awp_spawn",
		"weapon_sniper_scout_spawn"
	]
	UnwantedOwnerCheckInterval = 0.25
	UnwantedItemOwner = null

	// 1.8.4 secondary priority. All world ground secondaries are hidden from
	// native bot pickup; the priority manager can still give any of them to a
	// bot through the item's Use input. Upgrades are considered only for
	// un-frozen, non-busy bots within this radius and with line of sight.
	SecondaryWorldClasses = [
		"weapon_melee", "weapon_chainsaw", "weapon_pistol", "weapon_pistol_magnum"
	]
	SecondaryPriorityRadius = 600.0
	SecondaryPriorityCheckInterval = 0.2
	SecondaryPriorityBlockInterval = 0.1

	TraceMask = 0

	FL_FROZEN = 32
	BTN_ATTACK = 1
	BTN_USE = 32
	BTN_ATTACK2 = 2048
	WheelBindMask = 16384

	WheelFlickDegrees = 8.0
	WheelMaxHoldTime = 8.0
	WheelAimDistance = 1200.0
	WheelAimConeMinDot = 0.90
	WheelGroundTraceDistance = 900.0
	WheelGroundTolerance = 180.0
	GasThreatRadius = 190.0
	GasHurtThreatRadius = 550.0
	GasCombatClearRadius = 320.0
	GasCombatClearTime = 0.6
	GasShoveTime = 0.28
	GasShoveInterval = 1.0
	GasCombatAttackInterval = 0.4
	GasTargetSnapRadius = 160.0
	GasMaxCombatTime = 15.0
	GasPourStartTimeout = 2.2
	GasArriveVerticalTolerance = 18.0

	// Delivered gas cans are dropped at the generator/car by default. The game
	// does not fuel itself from a nearby can; a survivor must pick it up and use
	// the point. Set this to true to restore the experimental automatic pour.
	GasAutoPour = false

	// 1.8.2: while carrying a gas can on the back, being damaged no longer
	// widens the drop radius from GasThreatRadius to GasHurtThreatRadius. The
	// bot still drops the can for an infected inside the normal close-threat
	// radius (190). Set true to restore the old hit-triggered drop reaction.
	GasDropOnHurt = false

	HealThreshold = 70.0
	SpareMedkitRadius = 600.0
	HordeMin = 8
	TankSafeDistance = 300.0
	TankAwarenessRange = 2200.0
	TankRetreatStart = 420.0
	TankRetreatStop = 620.0
	TankRetreatMaxTime = 2.0
	TankRetreatStuckTime = 1.0
	TankAttackBurstTime = 2.5
	TankEmergencyRetreatDistance = 160.0
	TankAddPriorityRadius = 260.0
	TankReevaluateInterval = 0.25
	TankCommandInterval = 0.55
	TankRetreatInterval = 0.35
	TankBusyCancelRadius = 650.0
	BombSafeMargin = 80.0
	BombEscapeReissueInterval = 0.35
	BombEscapeProgressDistance = 25.0
	BombEscapeProgressTime = 1.0
	RetreatHumanMaxDistance = 2800.0
	GasProgressTimeout = 20.0
	GasCombatProgressTimeout = 35.0
	GasPhaseTimeout = 90.0
	GasWaitTargetTimeout = 25.0
	GasActivationRadius = 1000.0
	GasCanPlayerRadius = 500.0
	GasFetcherPlayerRadius = 650.0
	GasFetchAbortMargin = 250.0
	GasHurtWindow = 0.8
	GasDropCooldown = 3.0
	GasDropBlacklistTime = 1.5
	GasDropUseTimeout = 1.2
	GasDropUseRetry = 0.25
	GasDropReleaseTimeout = 1.0
	GasDeliverPlayerRadius = 350.0
	GasCarryCommandInterval = 0.75
	PickupIdlePlayerRadius = 150.0
	PickupMovePlayerRadius = 500.0
	PickupFetcherPlayerRadius = 650.0
	PickupAbortMargin = 250.0
	HumanIdleThreshold = 1.0
	FollowIdleStart = 100.0
	FollowIdleStop = 55.0
	FollowMoveStart = 300.0
	FollowMoveStop = 140.0
	FollowReissueInterval = 0.75
	FollowHurtWindow = 0.9
	ActiveHumanOrigins = []
};

if ("BotBrainDebugOverride" in getroottable())
	::BotBrain.Debug = ::BotBrainDebugOverride;

// ---------------------------------------------------------------------------
// Logging
// ---------------------------------------------------------------------------

::BotBrain.Log <- function (msg)
{
	if (::BotBrain.Debug)
		Msg("[Bot Brain] " + msg + "\n");
};

::BotBrain.ErrorOnce <- function (key, err)
{
	if (!(key in ::BotBrain.ErrorsShown))
	{
		::BotBrain.ErrorsShown[key] <- true;
		Msg("[Bot Brain] ERROR (" + key + "): " + err + "\n");
	}
};

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------

::BotBrain.Dist2D <- function (a, b)
{
	local dx = a.x - b.x;
	local dy = a.y - b.y;
	return sqrt(dx * dx + dy * dy);
};

::BotBrain.Dist3D <- function (a, b)
{
	local dx = a.x - b.x;
	local dy = a.y - b.y;
	local dz = a.z - b.z;
	return sqrt(dx * dx + dy * dy + dz * dz);
};

::BotBrain.GetActiveClass <- function (p)
{
	if (p == null)
		return "";
	local w = p.GetActiveWeapon();
	if (w == null)
		return "";
	if (!w.IsValid())
		return "";
	return w.GetClassname();
};

::BotBrain.IsFrozen <- function (p)
{
	return (NetProps.GetPropInt(p, "m_fFlags") & ::BotBrain.FL_FROZEN) != 0;
};

::BotBrain.SetFrozen <- function (p, on)
{
	local flags = NetProps.GetPropInt(p, "m_fFlags");
	if (on)
		NetProps.SetPropInt(p, "m_fFlags", flags | ::BotBrain.FL_FROZEN);
	else
		NetProps.SetPropInt(p, "m_fFlags", flags & ~::BotBrain.FL_FROZEN);
};

::BotBrain.SetButton <- function (p, bit, on)
{
	local bits = NetProps.GetPropInt(p, "m_afButtonForced");
	if (on)
		NetProps.SetPropInt(p, "m_afButtonForced", bits | bit);
	else
		NetProps.SetPropInt(p, "m_afButtonForced", bits & ~bit);
};

::BotBrain.SetButtonDisabled <- function (p, bit, on)
{
	local bits = NetProps.GetPropInt(p, "m_afButtonDisabled");
	if (on)
		NetProps.SetPropInt(p, "m_afButtonDisabled", bits | bit);
	else
		NetProps.SetPropInt(p, "m_afButtonDisabled", bits & ~bit);
};

::BotBrain.SetStateFrozen <- function (st, on)
{
	st.Frozen = on;
	if (st.Bot != null && st.Bot.IsValid())
		::BotBrain.SetFrozen(st.Bot, on);
};

::BotBrain.SetStateButton <- function (st, bit, on)
{
	if (on)
		st.Buttons = st.Buttons | bit;
	else
		st.Buttons = st.Buttons & ~bit;

	if (st.Bot != null && st.Bot.IsValid())
		::BotBrain.SetButton(st.Bot, bit, on);
};

::BotBrain.TrySwitchItem <- function (p, cls)
{
	try
	{
		p.SwitchToItem(cls);
		return true;
	}
	catch (e)
	{
		return false;
	}
};

::BotBrain.GetTotalHealth <- function (p)
{
	local h = 0.0;
	try { h = p.GetHealth().tofloat(); } catch (e) { h = 0.0; }
	try
	{
		local b = p.GetHealthBuffer();
		if (b != null)
			h += b.tofloat();
	}
	catch (e) {}
	return h;
};

::BotBrain.HasItem <- function (p, cls)
{
	if (p == null || !p.IsValid() || !p.IsSurvivor())
		return null;
	local inv = {};
	try { GetInvTable(p, inv); } catch (e) { return null; }
	foreach (slot, item in inv)
	{
		if (item == null)
			continue;
		if (!item.IsValid())
			continue;
		if (item.GetClassname() == cls)
			return item;
	}
	return null;
};

// A gas can carried in the backpack is parented to the survivor rather than
// held in a weapon slot. Both forms count as carrying for manual gas orders.
::BotBrain.GetCarriedGasCan <- function (p)
{
	if (p == null || !p.IsValid() || !p.IsSurvivor())
		return null;
	local held = ::BotBrain.HasItem(p, "weapon_gascan");
	if (held != null)
		return held;

	local gas = null;
	while ((gas = Entities.FindByClassname(gas, "weapon_gascan")) != null)
	{
		if (gas == null || !gas.IsValid())
			continue;
		local parent = null;
		try { parent = gas.GetMoveParent(); } catch (e) { parent = null; }
		if (parent != null && parent.IsValid() &&
			parent.GetEntityIndex() == p.GetEntityIndex())
			return gas;
	}
	return null;
};

::BotBrain.IsStanding <- function (p)
{
	if (p == null || !p.IsValid() || !p.IsSurvivor())
		return false;
	try
	{
		if (p.IsDead())
			return false;
		if (p.IsIncapacitated() || p.IsHangingFromLedge() || p.IsDominatedBySpecialInfected())
			return false;
		if (p.IsImmobilized())
			return false;
		if (p.IsStaggering())
			return false;
	}
	catch (e)
	{
		return false;
	}
	return true;
};

::BotBrain.IsManualBotUsable <- function (p)
{
	if (p == null || !p.IsValid() || !p.IsSurvivor())
		return false;
	try
	{
		if (p.IsDead())
			return false;
		if (p.IsIncapacitated() || p.IsHangingFromLedge() || p.IsDominatedBySpecialInfected())
			return false;
	}
	catch (e)
	{
		return false;
	}
	return true;
};

::BotBrain.IsIdleBot <- function (p)
{
	if (p == null || !p.IsValid() || !p.IsSurvivor())
		return false;
	local bot = false;
	try { bot = IsPlayerABot(p); } catch (e) { return false; }
	if (!bot)
		return false;
	if (!::BotBrain.IsStanding(p))
		return false;
	if (::BotBrain.IsFrozen(p))
		return false;
	if (p.GetEntityIndex() in ::BotBrain.Busy)
		return false;

	// A carried gascan means the bot is already busy with a prop. Other
	// consumables may be merely held (not used); actual healing/reviving is
	// covered by IsImmobilized above.
	if (::BotBrain.GetActiveClass(p) == "weapon_gascan")
		return false;

	return true;
};

::BotBrain.IsStateBotValid <- function (st)
{
	local b = st.Bot;
	if (b == null)
		return false;
	try
	{
		if (!b.IsValid())
			return false;
		if (!b.IsSurvivor())
			return false;
		if (!IsPlayerABot(b))
			return false;
		if (b.IsDead())
			return false;
	}
	catch (e)
	{
		return false;
	}
	return true;
};

::BotBrain.IsNearAny <- function (positions, pos, radius)
{
	local r2 = radius * radius;
	foreach (p in positions)
	{
		local dx = pos.x - p.x;
		local dy = pos.y - p.y;
		local dz = pos.z - p.z;
		if ((dx * dx + dy * dy + dz * dz) <= r2)
			return true;
	}
	return false;
};

::BotBrain.IsScavengeMode <- function ()
{
	local mode = "";
	try { mode = Director.GetGameMode(); } catch (e) { mode = ""; }
	if (mode != null)
	{
		try { mode = mode.tostring().tolower(); } catch (e) { mode = ""; }
		if (mode.find("scavenge") != null)
			return true;
	}
	try
	{
		local cv = Convars.GetStr("mp_gamemode");
		if (cv != null && cv.tolower().find("scavenge") != null)
			return true;
	}
	catch (e) {}
	return false;
};

// Returns the center of a nearby nav area, or null if there is none.
::BotBrain.GetNavPointNear <- function (pos, tolerance)
{
	local area = null;
	try { area = NavMesh.GetNearestNavArea(pos, tolerance, false, true); } catch (e) { return null; }
	if (area == null)
		return null;

	local center = null;
	try { center = area.GetCenter(); } catch (e) { return null; }
	if (center == null)
		return null;

	if (::BotBrain.Dist3D(center, pos) > tolerance * 1.7)
		return null;
	return center;
};

// Walks the connected nav-area graph from the bot's current area and returns
// the center of the first reachable area outside the danger radius. This avoids
// picking a nav area that exists nearby in world space but is split off by a
// wall, fence or elevation change.
::BotBrain.FindReachableRetreatPoint <- function (bot, threatPos, safeRadius)
{
	local origin = bot.GetOrigin();
	local startArea = null;
	try { startArea = NavMesh.GetNearestNavArea(origin, 250.0, false, true); } catch (e) { startArea = null; }
	if (startArea == null)
		return null;

	local visited = {};
	local queue = [startArea];
	local depths = [0];
	local startId = -1;
	try { startId = startArea.GetID(); } catch (e) { startId = -1; }
	if (startId >= 0)
		visited[startId] <- true;

	local idx = 0;
	local maxDepth = 14;
	local maxAreas = 600;
	while (idx < queue.len() && idx < maxAreas)
	{
		local area = queue[idx];
		local depth = depths[idx];
		idx++;

		local center = null;
		try { center = area.GetCenter(); } catch (e) { center = null; }
		if (center != null && ::BotBrain.Dist3D(center, threatPos) >= safeRadius + 40.0)
			return center;

		if (depth >= maxDepth)
			continue;

		for (local dir = 0; dir < 4; dir++)
		{
			local adjacent = {};
			try { area.GetAdjacentAreas(dir, adjacent); } catch (e) { continue; }
			foreach (key, neighbor in adjacent)
			{
				if (neighbor == null)
					continue;
				local nid = -1;
				try { nid = neighbor.GetID(); } catch (e) { nid = -1; }
				if (nid < 0 || (nid in visited))
					continue;
				visited[nid] <- true;
				queue.append(neighbor);
				depths.append(depth + 1);
				if (queue.len() >= maxAreas)
					break;
			}
			if (queue.len() >= maxAreas)
				break;
		}
	}
	return null;
};

// If a human is already outside the danger radius and on the away side, use
// the human's position as the escape target. The human knows the route out and
// bots naturally regroup there.
::BotBrain.FindSafeHumanRetreatPoint <- function (bot, threatPos, safeRadius, humanOrigins)
{
	local origin = bot.GetOrigin();
	local dx = origin.x - threatPos.x;
	local dy = origin.y - threatPos.y;
	local dz = origin.z - threatPos.z;
	local curDist = sqrt(dx * dx + dy * dy + dz * dz);
	local planar = sqrt(dx * dx + dy * dy);
	local best = null;
	local bestD = 1000000000.0;

	foreach (h in humanOrigins)
	{
		if (::BotBrain.Dist3D(h, threatPos) < safeRadius + 50.0)
			continue;
		local hx = h.x - origin.x;
		local hy = h.y - origin.y;
		local hlen = sqrt(hx * hx + hy * hy);
		if (hlen < 1.0 || hlen > ::BotBrain.RetreatHumanMaxDistance)
			continue;
		if (curDist >= 1.0 && planar >= 1.0)
		{
			local dot = (dx * hx + dy * hy) / (hlen * planar);
			if (dot < -0.25)
				continue;
		}
		if (hlen < bestD)
		{
			bestD = hlen;
			best = h;
		}
	}
	return best;
};

// Finds a navigable point outside safeRadius around threatPos. A safe human is
// preferred, then a connected nav area outside the radius; radial sampling is
// only a fallback for maps where an area has no usable adjacency data.
::BotBrain.FindSafeRetreatPoint <- function (bot, threatPos, safeRadius, humanOrigins)
{
	local safeHuman = ::BotBrain.FindSafeHumanRetreatPoint(bot, threatPos, safeRadius, humanOrigins);
	if (safeHuman != null)
		return safeHuman;

	local reachable = ::BotBrain.FindReachableRetreatPoint(bot, threatPos, safeRadius);
	if (reachable != null)
		return reachable;

	local origin = bot.GetOrigin();
	local dx = origin.x - threatPos.x;
	local dy = origin.y - threatPos.y;
	local dz = origin.z - threatPos.z;
	local curDist = sqrt(dx * dx + dy * dy + dz * dz);
	local baseAngle = 0.0;

	if (curDist < 1.0)
	{
		// Extremely rare: use the nearest human as the escape direction, else
		// fall back to a fixed direction.
		if (humanOrigins.len() > 0)
		{
			local h = humanOrigins[0];
			dx = h.x - threatPos.x;
			dy = h.y - threatPos.y;
		}
		if (sqrt(dx * dx + dy * dy) < 1.0)
		{
			dx = 1.0;
			dy = 0.0;
		}
		baseAngle = atan2(dy, dx);
	}
	else
		baseAngle = atan2(dy, dx);

	local targetDist = safeRadius + 60.0;
	local need = targetDist - curDist;
	if (need < 140.0)
		need = 140.0;

	local distances = [need, need + 220.0];
	local offsets = [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0];
	local best = null;
	local bestScore = -1000000000.0;
	local rad = 0.017453292519943295;

	foreach (off in offsets)
	{
		local ang = baseAngle + off * rad;
		local cs = cos(ang);
		local sn = sin(ang);
		foreach (d in distances)
		{
			local cand = Vector(origin.x + cs * d, origin.y + sn * d, origin.z);
			local nav = ::BotBrain.GetNavPointNear(cand, 120.0);
			if (nav == null)
				continue;

			local threatD = ::BotBrain.Dist3D(nav, threatPos);
			if (threatD < safeRadius + 30.0)
				continue;
			local moveD = ::BotBrain.Dist3D(nav, origin);
			local score = (threatD - safeRadius) * 0.2 - moveD;
			if (score > bestScore)
			{
				bestScore = score;
				best = nav;
			}
		}
	}

	// Prefer regrouping with a human who is already clear of the threat.
	foreach (h in humanOrigins)
	{
		if (::BotBrain.Dist3D(h, threatPos) < safeRadius + 50.0)
			continue;

		local hx = h.x - origin.x;
		local hy = h.y - origin.y;
		local hlen = sqrt(hx * hx + hy * hy);
		if (hlen < 1.0)
			continue;
		if (curDist >= 1.0)
		{
			local dot = (dx * hx + dy * hy) / (hlen * sqrt(dx * dx + dy * dy));
			if (dot < -0.25)
				continue;
		}

		local nav = ::BotBrain.GetNavPointNear(h, 150.0);
		if (nav == null)
			continue;
		local threatD = ::BotBrain.Dist3D(nav, threatPos);
		if (threatD < safeRadius + 30.0)
			continue;
		local score = (threatD - safeRadius) * 0.2 - ::BotBrain.Dist3D(nav, origin) - 30.0;
		if (score > bestScore)
		{
			bestScore = score;
			best = nav;
		}
	}

	if (best != null)
		return best;

	// No nav-validated point; still give the bot a direction away from the
	// threat. CommandABot's pathfinder will do its best with it.
	local planar = sqrt(dx * dx + dy * dy);
	if (planar < 1.0)
	{
		dx = 1.0;
		dy = 0.0;
		planar = 1.0;
	}
	return Vector(origin.x + (dx / planar) * need, origin.y + (dy / planar) * need, origin.z);
};

// ---------------------------------------------------------------------------
// Settings (director options / convars)
// ---------------------------------------------------------------------------

::BotBrain.IsSniperClass <- function (cls)
{
	if (cls == null)
		return false;
	if (typeof(cls) != "string")
		return false;
	foreach (c in ::BotBrain.UnwantedSniperClasses)
	{
		if (cls == c)
			return true;
	}
	return false;
};

::BotBrain.IsPitchforkItem <- function (item)
{
	if (item == null || !item.IsValid())
		return false;
	if (item.GetClassname() != "weapon_melee")
		return false;

	local scriptName = "";
	try { scriptName = NetProps.GetPropString(item, "m_strMapSetScriptName"); } catch (e) { scriptName = ""; }
	if (typeof(scriptName) == "string" && scriptName.find("pitchfork") != null)
		return true;

	local modelName = "";
	try { modelName = item.GetModelName(); } catch (e) { modelName = ""; }
	if (typeof(modelName) == "string" && modelName.find("pitchfork") != null)
		return true;
	return false;
};

::BotBrain.IsPitchforkSpawner <- function (item)
{
	if (item == null || !item.IsValid())
		return false;
	if (item.GetClassname() != "weapon_melee_spawn")
		return false;
	local modelName = "";
	try { modelName = item.GetModelName(); } catch (e) { modelName = ""; }
	if (typeof(modelName) == "string" && modelName.find("pitchfork") != null)
		return true;
	return false;
};

::BotBrain.EnsureUnwantedItemOwner <- function ()
{
	if (::BotBrain.UnwantedItemOwner != null)
	{
		try
		{
			if (::BotBrain.UnwantedItemOwner.IsValid())
				return ::BotBrain.UnwantedItemOwner;
		}
		catch (e) {}
	}

	local owner = null;
	try { owner = Entities.FindByName(null, "botbrain_unwanted_owner"); } catch (e) { owner = null; }
	if (owner == null || !owner.IsValid())
	{
		try { owner = SpawnEntityFromTable("info_target", { targetname = "botbrain_unwanted_owner" }); } catch (e) { owner = null; }
	}
	::BotBrain.UnwantedItemOwner = owner;
	return owner;
};

::BotBrain.BlockUnwantedWorldItem <- function (item, owner, label)
{
	if (item == null || !item.IsValid())
		return;

	local existing = null;
	try { existing = item.GetOwnerEntity(); } catch (e) { existing = null; }
	if (existing != null)
	{
		local existingValid = false;
		try { existingValid = existing.IsValid(); } catch (e) { existingValid = false; }
		if (existingValid)
			return;
	}

	try { NetProps.SetPropEntity(item, "m_hOwnerEntity", owner); }
	catch (e)
	{
		::BotBrain.ErrorOnce("block_owner", e);
		return;
	}
	::BotBrain.Log("native avoid: tagged " + label + " (" + item.GetClassname() + ")");
};

// The native bot item-pickup code does not consult DirectorOptions.ShouldAvoidItem
// for map weapon pickups. Instead, mark unwanted world weapons with a dummy owner.
// Native bots treat items with an owner as unavailable, while human +use still works.
::BotBrain.UpdateUnwantedItemOwners <- function (now)
{
	if ((now - ::BotBrain.LastUnwantedOwnerCheck) < ::BotBrain.UnwantedOwnerCheckInterval)
		return;
	::BotBrain.LastUnwantedOwnerCheck = now;

	local owner = ::BotBrain.EnsureUnwantedItemOwner();
	if (owner == null)
		return;

	foreach (cls in ::BotBrain.UnwantedSniperClasses)
	{
		local item = null;
		while ((item = Entities.FindByClassname(item, cls)) != null)
		{
			if (!item.IsValid())
				continue;
			::BotBrain.BlockUnwantedWorldItem(item, owner, cls);
		}
	}

	local melee = null;
	while ((melee = Entities.FindByClassname(melee, "weapon_melee")) != null)
	{
		if (!melee.IsValid())
			continue;
		if (!::BotBrain.IsPitchforkItem(melee))
			continue;
		::BotBrain.BlockUnwantedWorldItem(melee, owner, "pitchfork");
	}

	foreach (cls in ::BotBrain.UnwantedSpawnerClasses)
	{
		local spawner = null;
		while ((spawner = Entities.FindByClassname(spawner, cls)) != null)
		{
			if (!spawner.IsValid())
				continue;
			::BotBrain.BlockUnwantedWorldItem(spawner, owner, cls);
		}
	}

	local meleeSpawner = null;
	while ((meleeSpawner = Entities.FindByClassname(meleeSpawner, "weapon_melee_spawn")) != null)
	{
		if (!meleeSpawner.IsValid())
			continue;
		if (!::BotBrain.IsPitchforkSpawner(meleeSpawner))
			continue;
		::BotBrain.BlockUnwantedWorldItem(meleeSpawner, owner, "pitchfork_spawner");
	}
};

::BotBrain.RefreshTraceMask <- function ()
{
	local mask = 0;
	try
	{
		local ms = g_MapScript;
		if (ms != null && ("TRACE_MASK_SHOT" in ms))
		{
			local m = ms.TRACE_MASK_SHOT;
			if (m != null)
				mask = m.tointeger();
		}
	}
	catch (e) {}

	if (mask == 0)
		mask = 0x4600400B;

	::BotBrain.TraceMask = mask;
	::BotBrain.Log("trace mask = " + mask);
};

::BotBrain.EnsureSettings <- function (surv, now)
{
	if (surv.active.len() == 0)
		return;

	// Keep the native melee-use gate enabled. The secondary priority manager
	// handles ground pickup; this convar keeps native AI willing to use melee
	// weapons it has been given. Re-apply if the game/another script reset it.
	try
	{
		local cur = -1.0;
		local raw = Convars.GetFloat("sb_max_team_melee_weapons");
		if (raw != null)
			cur = raw.tofloat();
		if (cur <= 0.0)
		{
			Convars.SetValue("sb_max_team_melee_weapons", 4);
			::BotBrain.Log("melee support enabled");
		}
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("melee_convar", e);
	}

	if (::BotBrain.TraceMask == 0)
		::BotBrain.RefreshTraceMask();
};

// ---------------------------------------------------------------------------
// Action state cleanup
// ---------------------------------------------------------------------------

::BotBrain.DropGasCan <- function (st)
{
	local b = st.Bot;
	local gas = st.Gascan;
	if (b == null || gas == null)
		return;
	if (!b.IsValid() || !gas.IsValid())
		return;
	if (!IsPlayerABot(b))
		return;

	local owner = null;
	local parent = null;
	try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
	try { parent = gas.GetMoveParent(); } catch (e) { parent = null; }
	local ownedByBot = (owner != null && owner.IsValid() &&
		owner.GetEntityIndex() == b.GetEntityIndex());
	local parentedToBot = (parent != null && parent.IsValid() &&
		parent.GetEntityIndex() == b.GetEntityIndex());
	if (!ownedByBot && !parentedToBot)
		return;

	local dropPos = b.GetOrigin() + Vector(0, 0, 24);
	if ("DropPending" in st)
	{
		st.DropPending = true;
		st.DropPos = dropPos;
	}

	local now = Time();
	local gasIdx = gas.GetEntityIndex();
	local job = null;
	if (gasIdx in ::BotBrain.GasDropJobs)
		job = ::BotBrain.GasDropJobs[gasIdx];

	if (ownedByBot)
	{
		// Let the engine drop the can. DropItem is what restores the physical
		// move-type; clearing the parent manually leaves a floating prop.
		try { b.DropItem("weapon_gascan"); } catch (e2) { ::BotBrain.ErrorOnce("drop_gascan", e2); }
		if (job == null)
		{
			job = {
				Bot = b,
				BotIdx = b.GetEntityIndex(),
				Gas = gas,
				GasIdx = gasIdx,
				DropPos = dropPos,
				Stage = "release",
				StartedAt = now,
				LastUseAt = now,
				ReleaseAt = now,
				LastDropAt = now
			};
			::BotBrain.GasDropJobs[gasIdx] <- job;
		}
		else
		{
			job.DropPos = dropPos;
			job.Stage = "release";
			job.ReleaseAt = now;
			job.LastDropAt = now;
		}
		::BotBrain.Log("gas: native drop item requested for " + ::BotBrain.SafePlayerName(b));
		return;
	}

	if (parentedToBot)
	{
		if (job == null)
		{
			job = {
				Bot = b,
				BotIdx = b.GetEntityIndex(),
				Gas = gas,
				GasIdx = gasIdx,
				DropPos = dropPos,
				Stage = "use",
				StartedAt = now,
				LastUseAt = 0.0,
				ReleaseAt = 0.0,
				LastDropAt = 0.0
			};
			::BotBrain.GasDropJobs[gasIdx] <- job;
			try
			{
				DoEntFire("!self", "Use", "", 0, b, gas);
				job.LastUseAt = now;
				::BotBrain.Log("gas: native drop use sent for " + ::BotBrain.SafePlayerName(b));
			}
			catch (e3) { ::BotBrain.ErrorOnce("drop_gas_use", e3); }
		}
		else
		{
			job.DropPos = dropPos;
		}
	}
};

::BotBrain.FallbackDropGasCan <- function (job)
{
	if (job == null)
		return;
	local gas = job.Gas;
	local b = job.Bot;
	if (gas == null || !gas.IsValid())
		return;

	if (b != null && b.IsValid() && IsPlayerABot(b))
	{
		local owner = null;
		try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
		if (owner != null && owner.IsValid() &&
			owner.GetEntityIndex() == b.GetEntityIndex())
		{
			try { b.DropItem("weapon_gascan"); } catch (e2) { ::BotBrain.ErrorOnce("drop_fallback_item", e2); }
		}
	}

	if (gas.IsValid())
	{
		local owner2 = null;
		try { owner2 = gas.GetOwnerEntity(); } catch (e3) { owner2 = null; }
		if (owner2 != null && owner2.IsValid() &&
			b != null && b.IsValid() &&
			owner2.GetEntityIndex() == b.GetEntityIndex())
		{
			try { NetProps.SetPropEntity(gas, "m_hOwnerEntity", null); } catch (e4) {}
		}
		try { DoEntFire("!self", "ClearParent", "", 0, null, gas); } catch (e5) {}
		if (job.DropPos != null)
			try { gas.SetOrigin(job.DropPos); } catch (e6) {}
	}
};

::BotBrain.UpdateGasDropJobs <- function (now)
{
	if (::BotBrain.GasDropJobs == null)
		return;
	local remove = [];
	foreach (gasIdx, job in ::BotBrain.GasDropJobs)
	{
		local gas = job.Gas;
		local b = job.Bot;
		if (gas == null || !gas.IsValid())
		{
			remove.append(gasIdx);
			continue;
		}

		local owner = null;
		local parent = null;
		try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
		try { parent = gas.GetMoveParent(); } catch (e2) { parent = null; }
		local botValid = (b != null && b.IsValid());
		local botDead = true;
		if (botValid)
		{
			try { botDead = b.IsDead(); } catch (e3) { botDead = false; }
		}
		local ownerIsBot = (owner != null && owner.IsValid() &&
			botValid && owner.GetEntityIndex() == b.GetEntityIndex());
		local parentIsBot = (parent != null && parent.IsValid() &&
			botValid && parent.GetEntityIndex() == b.GetEntityIndex());

		if (job.Stage == "use")
		{
			if (ownerIsBot)
			{
				if (botDead)
				{
					::BotBrain.FallbackDropGasCan(job);
					remove.append(gasIdx);
					continue;
				}
				try { b.DropItem("weapon_gascan"); } catch (e4) { ::BotBrain.ErrorOnce("drop_job_item", e4); }
				job.Stage = "release";
				job.ReleaseAt = now;
				job.LastDropAt = now;
				::BotBrain.Log("gas: native drop item sent for " + ::BotBrain.SafePlayerName(b));
				continue;
			}
			if (owner != null && owner.IsValid())
			{
				// Someone else took it; do not try to steal it back.
				remove.append(gasIdx);
				continue;
			}
			if (!botValid || botDead)
			{
				::BotBrain.FallbackDropGasCan(job);
				remove.append(gasIdx);
				continue;
			}
			if (parent == null || !parent.IsValid())
			{
				// The engine already released it (for example, a native pickup
				// followed by a native drop). Done.
				if (job.DropPos != null)
					try { gas.SetOrigin(job.DropPos); } catch (e5) {}
				remove.append(gasIdx);
				continue;
			}
			if (!parentIsBot)
			{
				remove.append(gasIdx);
				continue;
			}
			if ((now - job.StartedAt) > ::BotBrain.GasDropUseTimeout)
			{
				::BotBrain.Log("gas: native drop use timeout; falling back");
				::BotBrain.FallbackDropGasCan(job);
				remove.append(gasIdx);
				continue;
			}
			if ((now - job.LastUseAt) >= ::BotBrain.GasDropUseRetry)
			{
				try
				{
					DoEntFire("!self", "Use", "", 0, b, gas);
					job.LastUseAt = now;
				}
				catch (e6) {}
			}
			continue;
		}

		// Stage: release. DropItem has already been requested.
		if (owner == null && (parent == null || !parent.IsValid()))
		{
			if (job.DropPos != null)
				try { gas.SetOrigin(job.DropPos); } catch (e7) {}
			remove.append(gasIdx);
			continue;
		}
		if (owner != null && owner.IsValid() && !ownerIsBot)
		{
			remove.append(gasIdx);
			continue;
		}
		if (parent != null && parent.IsValid() && !parentIsBot)
		{
			remove.append(gasIdx);
			continue;
		}
		if (!botValid || botDead)
		{
			::BotBrain.FallbackDropGasCan(job);
			remove.append(gasIdx);
			continue;
		}
		if (ownerIsBot && (now - job.LastDropAt) >= ::BotBrain.GasDropUseRetry)
		{
			try { b.DropItem("weapon_gascan"); } catch (e8) {}
			job.LastDropAt = now;
		}
		if ((now - job.ReleaseAt) > ::BotBrain.GasDropReleaseTimeout)
		{
			::BotBrain.Log("gas: native drop release timeout; falling back");
			::BotBrain.FallbackDropGasCan(job);
			remove.append(gasIdx);
		}
	}

	foreach (gasIdx in remove)
		delete ::BotBrain.GasDropJobs[gasIdx];
};

// Pick up a ground gas can onto the survivor's backpack. Keeping the prop
// parented to a survivor attachment instead of in a weapon slot prevents the
// native bot AI from switching back to its gun and dropping the can.
::BotBrain.AttachGasCanToBot <- function (bot, gas)
{
	if (bot == null || !bot.IsValid() || !bot.IsSurvivor() || !IsPlayerABot(bot))
		return false;
	if (gas == null || !gas.IsValid())
		return false;
	if (gas.GetClassname() != "weapon_gascan")
		return false;

	local botIdx = bot.GetEntityIndex();

	local owner = null;
	local parent = null;
	try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
	try { parent = gas.GetMoveParent(); } catch (e) { parent = null; }

	if (parent != null && parent.IsValid())
	{
		if (parent.GetEntityIndex() == botIdx)
			return true;
		return false;
	}
	if (owner != null && owner.IsValid())
	{
		if (owner.GetEntityIndex() != botIdx)
			return false;
	}

	// Convert an engine inventory gas can into a script backpack first.
	if (owner != null && owner.IsValid())
	{
		try { bot.DropItem("weapon_gascan"); } catch (e) { ::BotBrain.ErrorOnce("attach_dropitem", e); }
		if (gas.IsValid())
		{
			local owner2 = null;
			try { owner2 = gas.GetOwnerEntity(); } catch (e2) { owner2 = null; }
			if (owner2 != null && owner2.IsValid() &&
				owner2.GetEntityIndex() == botIdx)
			{
				try { NetProps.SetPropEntity(gas, "m_hOwnerEntity", null); } catch (e3) {}
			}
		}
	}

	if (!gas.IsValid())
		return false;

	// A stale parent from an earlier conversion must not be inherited.
	local parent2 = null;
	try { parent2 = gas.GetMoveParent(); } catch (e4) { parent2 = null; }
	if (parent2 != null && parent2.IsValid())
	{
		if (parent2.GetEntityIndex() != botIdx)
			return false;
	}

	local chosen = "attach_R_shoulderBladeAim";
	local attachments = ["medkit", "molotov", "pills", "attach_R_shoulderBladeAim"];
	foreach (att in attachments)
	{
		local attachId = 0;
		try { attachId = bot.LookupAttachment(att); } catch (e5) { attachId = 0; }
		if (attachId != 0)
		{
			chosen = att;
			break;
		}
	}

	try
	{
		DoEntFire("!self", "SetParent", "!activator", 0.0, bot, gas);
		gas.SetOrigin(bot.GetCenter());
		DoEntFire("!self", "SetParentAttachment", chosen, 0.02, bot, gas);
	}
	catch (e6)
	{
		::BotBrain.ErrorOnce("attach_gascan", e6);
		return false;
	}
	return true;
};

::BotBrain.ClearSuppressionFor <- function (p)
{
	if (p == null)
		return;
	local idx = p.GetEntityIndex();
	if (idx in ::BotBrain.Suppressed)
	{
		if (p.IsValid())
		{
			try { ::BotBrain.SetButtonDisabled(p, ::BotBrain.BTN_ATTACK, false); } catch (e) {}
		}
		delete ::BotBrain.Suppressed[idx];
	}
};

::BotBrain.ClearAllSuppression <- function ()
{
	local keys = [];
	foreach (idx, rec in ::BotBrain.Suppressed)
		keys.append(idx);

	foreach (idx in keys)
	{
		local rec = ::BotBrain.Suppressed[idx];
		if (rec != null && rec.Bot != null && rec.Bot.IsValid())
		{
			try { ::BotBrain.SetButtonDisabled(rec.Bot, ::BotBrain.BTN_ATTACK, false); } catch (e) {}
		}
		delete ::BotBrain.Suppressed[idx];
	}
};

::BotBrain.EndBusy <- function (st, dropGas = false)
{
	if (st == null)
		return;
	if (st.Ended == true)
		return;
	st.Ended = true;

	local b = st.Bot;
	local idx = st.Idx;
	local mode = st.Mode;

	if (idx in ::BotBrain.Busy)
		delete ::BotBrain.Busy[idx];

	if (mode == "gas" && ::BotBrain.GasPouringIdx == idx)
		::BotBrain.GasPouringIdx = -1;

	if (mode == "gas" && ("Manual" in st) && st.Manual)
	{
		::BotBrain.Log("gas: state end for " + ::BotBrain.SafePlayerName(b) +
			" phase=" + st.Phase + " drop=" + dropGas);
	}

	if (mode == "throw")
	{
		local n = "?";
		if (b != null && b.IsValid())
		{
			try { n = b.GetPlayerName(); } catch (e) {}
		}
		::BotBrain.Log("throw: state end for " + n + " phase=" + st.Phase);
	}

	if (b != null)
	{
		try
		{
			if (b.IsValid())
			{
				if (st.Buttons & ::BotBrain.BTN_ATTACK)
					::BotBrain.SetButton(b, ::BotBrain.BTN_ATTACK, false);
				if (st.Buttons & ::BotBrain.BTN_USE)
					::BotBrain.SetButton(b, ::BotBrain.BTN_USE, false);
				if (st.Buttons & ::BotBrain.BTN_ATTACK2)
					::BotBrain.SetButton(b, ::BotBrain.BTN_ATTACK2, false);
				if (st.Frozen)
					::BotBrain.SetFrozen(b, false);

				if (mode == "gas")
				{
					if (dropGas && st.Gascan != null && st.Gascan.IsValid() &&
						::BotBrain.IsHoldingGasCan(b, st.Gascan))
						::BotBrain.DropGasCan(st);
				}

				if ((mode == "gas" || mode == "pickup") && IsPlayerABot(b) && !b.IsDead())
				{
					try { CommandABot({ cmd = 3, bot = b }); } catch (e) {}
				}
			}
		}
		catch (e)
		{
			::BotBrain.ErrorOnce("end_busy", e);
		}
	}

	st.Bot = null;
};

::BotBrain.ClearAllBusyStates <- function (dropGas = true)
{
	local keys = [];
	foreach (idx, st in ::BotBrain.Busy)
		keys.append(idx);

	foreach (idx in keys)
	{
		local st = ::BotBrain.Busy[idx];
		if (st != null)
			::BotBrain.EndBusy(st, dropGas);
	}
	::BotBrain.Busy = {};
	::BotBrain.GasPouringIdx = -1;
};

// ---------------------------------------------------------------------------
// Survivor/round tracking
// ---------------------------------------------------------------------------

::BotBrain.CollectSurvivors <- function ()
{
	local ret = {
		all = [],
		bots = [],
		humans = [],
		active = [],
		activeBots = [],
		activeHumans = [],
		activeBotByIdx = {}
	};

	local e = null;
	while ((e = Entities.FindByClassname(e, "player")) != null)
	{
		if (!e.IsValid())
			continue;
		local isSurv = false;
		try { isSurv = e.IsSurvivor(); } catch (err) { isSurv = false; }
		if (!isSurv)
			continue;

		ret.all.append(e);
		local bot = false;
		try { bot = IsPlayerABot(e); } catch (err) { bot = false; }
		if (bot)
			ret.bots.append(e);
		else
			ret.humans.append(e);

		local dead = true;
		try { dead = e.IsDead(); } catch (err) { dead = true; }
		if (!dead)
		{
			ret.active.append(e);
			if (bot)
			{
				ret.activeBots.append(e);
				ret.activeBotByIdx[e.GetEntityIndex()] <- e;
			}
			else
				ret.activeHumans.append(e);
		}
	}

	return ret;
};

::BotBrain.OnNewRound <- function (now)
{
	try
	{
		if (::BotBrain.Wheel.Open || ::BotBrain.Wheel.HudShown)
			::BotBrain.AbortWheel();
	}
	catch (e) {}
	::BotBrain.ClearAllBusyStates(true);
	::BotBrain.ClearAllSuppression();
	::BotBrain.Busy = {};
	::BotBrain.Suppressed = {};
	try { ::BotBrain.ClearManualOrdersOnReset(); } catch (e) {}
	::BotBrain.GasOrder = null;
	::BotBrain.ThrowOrder = null;
	::BotBrain.LastHealCheck = 0.0;
	::BotBrain.LastThrowCheck = 0.0;
	::BotBrain.LastGasCheck = 0.0;
	::BotBrain.LastSettingsCheck = -100.0;
	::BotBrain.LastSniperCheck = 0.0;
	::BotBrain.LastUnwantedOwnerCheck = -100.0;
	::BotBrain.LastPickupCheck = 0.0;
	::BotBrain.LastThrowTime = 0.0;
	::BotBrain.LastThrowTypeTime = {};
	::BotBrain.NextHealAllowed = {};
	::BotBrain.NextGasAllowed = {};
	::BotBrain.NextPickupAllowed = {};
	::BotBrain.GasBlacklist = {};
	::BotBrain.PickupBlacklist = {};
	::BotBrain.RetreatFromBomb = {};
	::BotBrain.RedirectTargets = {};
	::BotBrain.AggressiveTargets = {};
	::BotBrain.TankOverrides = {};
	::BotBrain.LastBotHealth = {};
	::BotBrain.LastBotHurtAt = {};
	::BotBrain.NextReloadDefenseAllowed = {};
	::BotBrain.GasPouringIdx = -1;
	::BotBrain.GasAssistUnlocked = false;
	::BotBrain.FollowLeashed = {};
	::BotBrain.FollowNextCmd = {};
	::BotBrain.HumanLastPositions = {};
	::BotBrain.LastHumanMoveAt = 0.0;
	::BotBrain.ActiveHumanOrigins = [];
	::BotBrain.UnwantedItemOwner = null;
	::BotBrain.Log("new round");
};

::BotBrain.OnNoAlive <- function (now)
{
	try
	{
		if (::BotBrain.Wheel.Open || ::BotBrain.Wheel.HudShown)
			::BotBrain.AbortWheel();
	}
	catch (e) {}
	::BotBrain.ClearAllBusyStates(true);
	::BotBrain.ClearAllSuppression();
	::BotBrain.Busy = {};
	::BotBrain.Suppressed = {};
	try { ::BotBrain.ClearManualOrdersOnReset(); } catch (e) {}
	::BotBrain.GasOrder = null;
	::BotBrain.ThrowOrder = null;
	::BotBrain.GasPouringIdx = -1;
	::BotBrain.GasAssistUnlocked = false;
	::BotBrain.RetreatFromBomb = {};
	::BotBrain.RedirectTargets = {};
	::BotBrain.AggressiveTargets = {};
	::BotBrain.TankOverrides = {};
	::BotBrain.FollowLeashed = {};
	::BotBrain.FollowNextCmd = {};
	::BotBrain.Log("no alive survivors");
};

::BotBrain.UpdateRound <- function (surv, now)
{
	if (surv.active.len() > 0)
	{
		if (!::BotBrain.SawAlive)
		{
			::BotBrain.SawAlive = true;
			::BotBrain.OnNewRound(now);
		}
	}
	else
	{
		if (::BotBrain.SawAlive)
		{
			::BotBrain.SawAlive = false;
			::BotBrain.OnNoAlive(now);
		}
	}
};

// ---------------------------------------------------------------------------
// Follow leash
// ---------------------------------------------------------------------------

::BotBrain.ClearFollowLeash <- function (bot)
{
	if (bot == null || !bot.IsValid())
		return;
	local idx = bot.GetEntityIndex();
	if (!(idx in ::BotBrain.FollowLeashed))
		return;

	if (!bot.IsDead())
	{
		try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
	}
	delete ::BotBrain.FollowLeashed[idx];
	if (idx in ::BotBrain.FollowNextCmd)
		delete ::BotBrain.FollowNextCmd[idx];
};

::BotBrain.GetNearestHumanOrigin <- function (pos)
{
	local best = null;
	local bestD = 1000000000.0;
	foreach (h in ::BotBrain.ActiveHumanOrigins)
	{
		local d = ::BotBrain.Dist3D(pos, h);
		if (d < bestD)
		{
			bestD = d;
			best = h;
		}
	}
	return best;
};

::BotBrain.UpdateFollowLeash <- function (surv, now)
{
	if (surv == null)
		return;

	// Scavenge bots have their own gas-can objective. Native Scavenge bots are
	// already good at it, and pulling them back to the player fights the mode.
	if (::BotBrain.IsScavengeMode())
		return;

	local humanOrigins = ::BotBrain.ActiveHumanOrigins;
	local activeMap = {};
	foreach (b in surv.activeBots)
	{
		if (b != null && b.IsValid())
			activeMap[b.GetEntityIndex()] <- true;
	}

	local allowFollow = (humanOrigins.len() > 0);
	if (allowFollow)
	{
		// Don't pull bots away while someone is down, grabbed or hanging.
		foreach (p in surv.active)
		{
			if (p == null || !p.IsValid())
				continue;
			if (p.IsIncapacitated() || p.IsHangingFromLedge() || p.IsDominatedBySpecialInfected())
			{
				allowFollow = false;
				break;
			}
		}
	}

	local moving = (now - ::BotBrain.LastHumanMoveAt) <= ::BotBrain.HumanIdleThreshold;
	local startRadius = moving ? ::BotBrain.FollowMoveStart : ::BotBrain.FollowIdleStart;
	local stopRadius = moving ? ::BotBrain.FollowMoveStop : ::BotBrain.FollowIdleStop;

	foreach (b in surv.activeBots)
	{
		if (b == null || !b.IsValid())
			continue;

		local idx = b.GetEntityIndex();
		local leashed = (idx in ::BotBrain.FollowLeashed);

		// Our other states own their own movement command.
		if (idx in ::BotBrain.Busy)
		{
			if (leashed)
			{
				delete ::BotBrain.FollowLeashed[idx];
				if (idx in ::BotBrain.FollowNextCmd)
					delete ::BotBrain.FollowNextCmd[idx];
			}
			continue;
		}

		// Tank and pipe-bomb managers own both movement and attack target.
		if ((idx in ::BotBrain.TankOverrides) || (idx in ::BotBrain.RetreatFromBomb) ||
			(idx in ::BotBrain.RedirectTargets))
		{
			if (leashed)
			{
				delete ::BotBrain.FollowLeashed[idx];
				if (idx in ::BotBrain.FollowNextCmd)
					delete ::BotBrain.FollowNextCmd[idx];
			}
			continue;
		}

		// Never pull a bot away while it is carrying an objective gas can.
		if (::BotBrain.GetActiveClass(b) == "weapon_gascan")
		{
			if (leashed)
			{
				delete ::BotBrain.FollowLeashed[idx];
				if (idx in ::BotBrain.FollowNextCmd)
					delete ::BotBrain.FollowNextCmd[idx];
			}
			continue;
		}

		local clear = !allowFollow;
		if (!clear)
		{
			if (b.IsDead() || b.IsIncapacitated() || b.IsHangingFromLedge() ||
				b.IsDominatedBySpecialInfected() || ::BotBrain.IsFrozen(b))
				clear = true;
		}
		if (!clear)
		{
			local combat = false;
			try { combat = b.IsInCombat(); } catch (e) { combat = false; }
			if (combat)
				clear = true;
			else if (idx in ::BotBrain.LastBotHurtAt &&
				(now - ::BotBrain.LastBotHurtAt[idx]) <= ::BotBrain.FollowHurtWindow)
				clear = true;
		}

		local humanPos = null;
		if (!clear)
		{
			humanPos = ::BotBrain.GetNearestHumanOrigin(b.GetOrigin());
			if (humanPos == null)
				clear = true;
		}

		local dist = 0.0;
		if (!clear)
		{
			dist = ::BotBrain.Dist3D(b.GetOrigin(), humanPos);
			if (leashed && dist <= stopRadius)
				clear = true;
		}

		if (clear)
		{
			if (leashed)
				::BotBrain.ClearFollowLeash(b);
			continue;
		}

		if (!leashed && dist <= startRadius)
			continue;

		local issue = (!leashed);
		if (leashed)
		{
			if (!(idx in ::BotBrain.FollowNextCmd) ||
				(now - ::BotBrain.FollowNextCmd[idx]) >= ::BotBrain.FollowReissueInterval)
				issue = true;
		}
		if (!issue)
			continue;

		try
		{
			CommandABot({ cmd = 1, pos = humanPos, bot = b });
			::BotBrain.FollowLeashed[idx] <- true;
			::BotBrain.FollowNextCmd[idx] <- now;
		}
		catch (e)
		{
			::BotBrain.ErrorOnce("follow_cmd", e);
		}
	}

	local stale = [];
	foreach (idx, flag in ::BotBrain.FollowLeashed)
	{
		if (!(idx in activeMap))
			stale.append(idx);
	}
	foreach (idx in stale)
	{
		delete ::BotBrain.FollowLeashed[idx];
		if (idx in ::BotBrain.FollowNextCmd)
			delete ::BotBrain.FollowNextCmd[idx];
	}
};

// ---------------------------------------------------------------------------
// Main tick
// ---------------------------------------------------------------------------

::BotBrain.Tick <- function ()
{
	local now = Time();
	local surv = ::BotBrain.CollectSurvivors();

	::BotBrain.UpdateRound(surv, now);

	::BotBrain.ActiveHumanOrigins = [];
	local newHumanPositions = {};
	local humanMoved = false;
	foreach (p in surv.activeHumans)
	{
		local idx = p.GetEntityIndex();
		local pos = p.GetOrigin();
		::BotBrain.ActiveHumanOrigins.append(pos);
		if (idx in ::BotBrain.HumanLastPositions)
		{
			if (::BotBrain.Dist3D(pos, ::BotBrain.HumanLastPositions[idx]) > 2.0)
				humanMoved = true;
		}
		newHumanPositions[idx] <- pos;
	}
	::BotBrain.HumanLastPositions = newHumanPositions;
	if (humanMoved)
		::BotBrain.LastHumanMoveAt = now;

	if (::BotBrain.AvoidUnwantedWeapons)
	{
		try { ::BotBrain.UpdateUnwantedItemOwners(now); } catch (e) { ::BotBrain.ErrorOnce("unwanted_owner", e); }
	}

	if (::BotBrain.SecondaryPriorityEnabled)
	{
		try { ::BotBrain.UpdateSecondaryPickupBlockers(surv, now); } catch (e) { ::BotBrain.ErrorOnce("secondary_blocker", e); }
	}

	// Record health changes before processing states so a gas/pickup task can
	// abort on the same tick the bot is hit.
	try { ::BotBrain.UpdateReloadDefense(surv, now); } catch (e) { ::BotBrain.ErrorOnce("reload_defense", e); }
	try { ::BotBrain.ProcessBusy(now); } catch (e) { ::BotBrain.ErrorOnce("process_busy", e); }
	try { ::BotBrain.UpdateGasDropJobs(now); } catch (e) { ::BotBrain.ErrorOnce("gas_drop_jobs", e); }
	if (!::BotBrain.VanillaAIMode)
	{
		try { ::BotBrain.UpdateTankBehavior(surv, now); } catch (e) { ::BotBrain.ErrorOnce("tank_behavior", e); }
	}
	if (::BotBrain.PipeBombEvasionEnabled)
	{
		try { ::BotBrain.UpdatePipeBombEvasion(surv, now); } catch (e) { ::BotBrain.ErrorOnce("bomb_evade", e); }
	}
	if (::BotBrain.AggressiveTargetingEnabled)
	{
		try { ::BotBrain.UpdateAggressiveTargeting(surv, now); } catch (e) { ::BotBrain.ErrorOnce("aggressive_targeting", e); }
	}
	else if (!::BotBrain.VanillaAIMode)
	{
		try { ::BotBrain.UpdateSuppression(surv, now); } catch (e) { ::BotBrain.ErrorOnce("suppression", e); }
	}
	try { ::BotBrain.UpdateManualOrders(surv, now); } catch (e) { ::BotBrain.ErrorOnce("manual_orders", e); }

	if (::BotBrain.AvoidUnwantedWeapons && (now - ::BotBrain.LastSniperCheck) >= 0.4)
	{
		::BotBrain.LastSniperCheck = now;
		try { ::BotBrain.CheckSniperWeapons(surv, now); } catch (e) { ::BotBrain.ErrorOnce("sniper_strip", e); }
	}

	if (::BotBrain.SecondaryPriorityEnabled)
	{
		try { ::BotBrain.UpdateSecondaryPriorities(surv, now); } catch (e) { ::BotBrain.ErrorOnce("secondary_priority", e); }
	}

	if (surv.active.len() > 0)
	{
		if ((now - ::BotBrain.LastSettingsCheck) >= 2.0)
		{
			::BotBrain.LastSettingsCheck = now;
			try { ::BotBrain.EnsureSettings(surv, now); } catch (e) { ::BotBrain.ErrorOnce("settings", e); }
		}

		local left = true;
		try { left = Director.HasAnySurvivorLeftSafeArea(); } catch (e) { left = true; }

		if (!left && !::BotBrain.VanillaAIMode)
		{
			if ((now - ::BotBrain.LastHealCheck) >= 0.5)
			{
				::BotBrain.LastHealCheck = now;
				try { ::BotBrain.CheckHeal(surv, now); } catch (e) { ::BotBrain.ErrorOnce("heal", e); }
			}
		}

		// Combat itself is the trigger guard for grenades. Do not depend on the
		// saferoom-left flag; wave-based modes such as Survival never set it.
		if ((now - ::BotBrain.LastThrowCheck) >= 0.4)
		{
			::BotBrain.LastThrowCheck = now;
			try { ::BotBrain.CheckThrow(surv, now); } catch (e) { ::BotBrain.ErrorOnce("throw", e); }
		}

		// Gas cans are no longer fetched automatically. The G wheel on the
		// player is the only entry point for a manual gas order.
		if ((now - ::BotBrain.LastPickupCheck) >= 0.25)
		{
			::BotBrain.LastPickupCheck = now;
			try { ::BotBrain.CheckThrowablePickups(surv, now); } catch (e) { ::BotBrain.ErrorOnce("pickup", e); }
		}
	}

	if (!::BotBrain.VanillaAIMode)
	{
		try { ::BotBrain.UpdateFollowLeash(surv, now); } catch (e) { ::BotBrain.ErrorOnce("follow_leash", e); }
	}

	return 0.15;
};

::BotBrain.ProcessBusy <- function (now)
{
	local keys = [];
	foreach (idx, st in ::BotBrain.Busy)
		keys.append(idx);

	foreach (idx in keys)
	{
		if (!(idx in ::BotBrain.Busy))
			continue;

		local st = ::BotBrain.Busy[idx];
		if (st == null)
			continue;

		try
		{
			if (st.Mode == "heal")
				::BotBrain.ProcessHeal(st, now);
			else if (st.Mode == "throw")
				::BotBrain.ProcessThrow(st, now);
			else if (st.Mode == "gas")
				::BotBrain.ProcessManualGas(st, now);
			else if (st.Mode == "pickup")
				::BotBrain.ProcessPickup(st, now);
			else
				::BotBrain.EndBusy(st, false);
		}
		catch (e)
		{
			::BotBrain.ErrorOnce("busy_" + st.Mode, e);
			try { ::BotBrain.EndBusy(st, st.Mode == "gas"); } catch (e2) {}
		}
	}
};

// ---------------------------------------------------------------------------
// Sniper weapon cleanup
// ---------------------------------------------------------------------------

// The native AI should skip owned weapons. If a bot somehow already has an
// unwanted weapon (pickup race, old save, script-given), strip only the
// bot-held instance as a backstop.
::BotBrain.CheckSniperWeapons <- function (surv, now)
{
	foreach (b in surv.activeBots)
	{
		local idx = b.GetEntityIndex();
		if (idx in ::BotBrain.Busy)
			continue;

		local inv = {};
		try { GetInvTable(b, inv); } catch (e) { continue; }

		local strip = [];
		foreach (slot, item in inv)
		{
			if (item == null || !item.IsValid())
				continue;

			local cls = item.GetClassname();
			local label = "";
			if (::BotBrain.IsSniperClass(cls))
				label = cls;
			else if (::BotBrain.IsPitchforkItem(item))
				label = "pitchfork";

			if (label != "")
				strip.append({ Item = item, Class = cls, Label = label });
		}

		foreach (rec in strip)
		{
			if (!b.IsValid())
				break;

			::BotBrain.Log("strip blocked weapon " + rec.Label + " from " + b.GetPlayerName());

			// Drop first so the bot's weapon state is detached cleanly, then
			// remove the dropped instance so the bot cannot immediately re-grab it.
			try { b.DropItem(rec.Class); } catch (e) { ::BotBrain.ErrorOnce("sniper_drop", e); }

			if (rec.Item != null && rec.Item.IsValid())
			{
				try { DoEntFire("!self", "Kill", "", 0, null, rec.Item); } catch (e) { ::BotBrain.ErrorOnce("sniper_kill", e); }
			}

			if (::BotBrain.GetActiveClass(b) == rec.Class)
			{
				foreach (fallback in ["weapon_pistol", "weapon_pistol_magnum", "weapon_melee", "weapon_chainsaw"])
				{
					if (::BotBrain.HasItem(b, fallback) != null)
					{
						::BotBrain.TrySwitchItem(b, fallback);
						break;
					}
				}
			}
		}
	}
};

// ---------------------------------------------------------------------------
// Secondary-weapon priority (1.8.4)
// ---------------------------------------------------------------------------

// Return a stable kind string for a weapon_melee entity. The engine stores the
// melee script name on the weapon (for example "crowbar", "electric_guitar",
// "tonfa" or "frying_pan"); the model name is a fallback if a custom item does
// not expose that field.
::BotBrain.GetMeleePriorityKind <- function (item)
{
	if (item == null || !item.IsValid())
		return "";

	local scriptName = "";
	local modelName = "";
	try { scriptName = NetProps.GetPropString(item, "m_strMapSetScriptName"); } catch (e) { scriptName = ""; }
	try { modelName = item.GetModelName(); } catch (e2) { modelName = ""; }
	if (typeof(scriptName) != "string")
		scriptName = "";
	if (typeof(modelName) != "string")
		modelName = "";

	local haystack = (" " + scriptName + " " + modelName + " ").tolower();
	if (haystack.find("pitchfork") != null)
		return "pitchfork";
	if (haystack.find("fireaxe") != null || haystack.find("fire_axe") != null)
		return "fireaxe";
	if (haystack.find("guitar") != null)
		return "guitar";
	if (haystack.find("shovel") != null)
		return "shovel";
	if (haystack.find("katana") != null)
		return "katana";
	if (haystack.find("crowbar") != null)
		return "crowbar";
	if (haystack.find("golf") != null)
		return "golfclub";
	if (haystack.find("frying") != null)
		return "frying_pan";
	if (haystack.find("baseball") != null)
		return "baseball_bat";
	if (haystack.find("tonfa") != null || haystack.find("nightstick") != null)
		return "nightstick";
	if (haystack.find("machete") != null)
		return "machete";
	if (haystack.find("cricket") != null)
		return "cricket_bat";
	if (haystack.find("knife") != null)
		return "knife";
	if (haystack.find("chainsaw") != null)
		return "chainsaw";
	return "other";
};

// Tier values: higher is better. The exact gaps are not important; only the
// ordering and strict "greater than" comparison are used.
::BotBrain.GetMeleePriority <- function (item)
{
	local kind = ::BotBrain.GetMeleePriorityKind(item);
	if (kind == "fireaxe")
		return 70;
	if (kind == "guitar" || kind == "shovel" || kind == "katana")
		return 60;
	if (kind == "crowbar" || kind == "chainsaw")
		return 30;
	if (kind == "golfclub" || kind == "frying_pan" || kind == "baseball_bat" || kind == "nightstick")
		return 20;
	if (kind == "pitchfork")
		return 0;
	// Machete, cricket bat and knife are the lowest listed melee tier.
	// Unknown/unlisted melee weapons share that fallback tier.
	return 10;
};

::BotBrain.IsSecondaryWorldClass <- function (cls)
{
	if (cls == null)
		return false;
	foreach (c in ::BotBrain.SecondaryWorldClasses)
	{
		if (cls == c)
			return true;
	}
	return false;
};

// Dual P220s are represented by one weapon_pistol entity carrying these
// DT_TerrorGun network fields. Inventory count alone stays at one.
::BotBrain.GetWeaponDualState <- function (item)
{
	if (item == null || !item.IsValid())
		return false;
	local wielding = 0;
	local has = 0;
	try { wielding = NetProps.GetPropInt(item, "m_isDualWielding"); } catch (e) { wielding = 0; }
	try { has = NetProps.GetPropInt(item, "m_hasDualWeapons"); } catch (e2) { has = 0; }
	return (wielding != 0 || has != 0);
};

::BotBrain.GetSecondaryState <- function (p)
{
	local state = {
		Priority = 0,
		PistolCount = 0,
		DualPistols = false
	};
	if (p == null || !p.IsValid() || !p.IsSurvivor())
		return state;

	local inv = {};
	try { GetInvTable(p, inv); } catch (e) { return state; }
	foreach (slot, item in inv)
	{
		if (item == null || !item.IsValid())
			continue;
		local cls = item.GetClassname();
		if (cls == "weapon_pistol")
		{
			state.PistolCount = state.PistolCount + 1;
			if (::BotBrain.GetWeaponDualState(item))
				state.DualPistols = true;
		}
		else if (cls == "weapon_pistol_magnum")
		{
			if (state.Priority < 80)
				state.Priority = 80;
		}
		else if (cls == "weapon_melee")
		{
			local prio = ::BotBrain.GetMeleePriority(item);
			if (prio > state.Priority)
				state.Priority = prio;
		}
		else if (cls == "weapon_chainsaw")
		{
			if (state.Priority < 30)
				state.Priority = 30;
		}
	}

	if (state.DualPistols || state.PistolCount >= 2)
	{
		if (state.Priority < 50)
			state.Priority = 50;
	}
	else if (state.PistolCount == 1)
	{
		if (state.Priority < 40)
			state.Priority = 40;
	}
	return state;
};

// Effective resulting tier for a world secondary for this bot. A standard
// pistol is worth 50 when the bot already has exactly one (the pickup makes it
// dual) and 40 when it has none. A bot that already has dual P220s cannot
// improve by taking another standard pistol.
::BotBrain.GetSecondaryCandidatePriority <- function (item, state)
{
	if (item == null || !item.IsValid() || state == null)
		return -1;
	local cls = item.GetClassname();
	if (cls == "weapon_pistol_magnum")
		return 80;
	if (cls == "weapon_pistol")
	{
		if (state.DualPistols || state.PistolCount >= 2)
			return -1;
		if (state.PistolCount == 1)
			return 50;
		return 40;
	}
	if (cls == "weapon_melee")
	{
		if (::BotBrain.IsPitchforkItem(item))
			return -1;
		return ::BotBrain.GetMeleePriority(item);
	}
	if (cls == "weapon_chainsaw")
		return 30;
	return -1;
};

// Every item currently in a living survivor's inventory. World pickups held by
// a human or bot must not be tagged as available ground loot.
::BotBrain.BuildHeldItemSet <- function (surv)
{
	local held = {};
	if (surv == null)
		return held;
	foreach (p in surv.all)
	{
		if (p == null || !p.IsValid())
			continue;
		local inv = {};
		try { GetInvTable(p, inv); } catch (e) { continue; }
		foreach (slot, item in inv)
		{
			if (item == null || !item.IsValid())
				continue;
			held[item.GetEntityIndex()] <- true;
		}
	}
	return held;
};

// Hide all ground secondaries from the native pickup logic. The priority
// manager below still equips whichever of these it selects through the Use
// input; the temporary dummy owner does not block that input.
::BotBrain.UpdateSecondaryPickupBlockers <- function (surv, now)
{
	if (!::BotBrain.SecondaryPriorityEnabled)
		return;
	if ((now - ::BotBrain.LastSecondaryBlockCheck) < ::BotBrain.SecondaryPriorityBlockInterval)
		return;
	::BotBrain.LastSecondaryBlockCheck = now;

	local owner = ::BotBrain.EnsureUnwantedItemOwner();
	if (owner == null)
		return;
	local ownerIdx = owner.GetEntityIndex();

	// If a blocked item was picked up (by the priority manager or a human),
	// clear the dummy owner so the held weapon is not treated as unavailable.
	foreach (p in surv.all)
	{
		if (p == null || !p.IsValid())
			continue;
		local inv = {};
		try { GetInvTable(p, inv); } catch (e) { continue; }
		foreach (slot, heldItem in inv)
		{
			if (heldItem == null || !heldItem.IsValid())
				continue;
			if (!::BotBrain.IsSecondaryWorldClass(heldItem.GetClassname()))
				continue;
			local holder = null;
			try { holder = heldItem.GetOwnerEntity(); } catch (e2) { holder = null; }
			if (holder == null || !holder.IsValid())
				continue;
			if (holder.GetEntityIndex() != ownerIdx)
				continue;
			try { NetProps.SetPropEntity(heldItem, "m_hOwnerEntity", null); } catch (e3) {}
		}
	}

	local held = ::BotBrain.BuildHeldItemSet(surv);
	foreach (cls in ::BotBrain.SecondaryWorldClasses)
	{
		local item = null;
		while ((item = Entities.FindByClassname(item, cls)) != null)
		{
			if (item == null || !item.IsValid())
				continue;
			if ((item.GetEntityIndex() in held))
				continue;
			::BotBrain.BlockUnwantedWorldItem(item, owner, "secondary:" + cls);
		}
	}
};

// Choose at most one strictly-better visible secondary per non-busy bot. The
// item is equipped with the engine's Use input, not by overriding movement or
// combat, so native AI remains otherwise in control.
::BotBrain.UpdateSecondaryPriorities <- function (surv, now)
{
	if (!::BotBrain.SecondaryPriorityEnabled)
		return;
	if ((now - ::BotBrain.LastSecondaryPriorityCheck) < ::BotBrain.SecondaryPriorityCheckInterval)
		return;
	::BotBrain.LastSecondaryPriorityCheck = now;
	if (surv == null || surv.activeBots.len() == 0)
		return;

	local owner = ::BotBrain.EnsureUnwantedItemOwner();
	local ownerIdx = -1;
	if (owner != null)
		ownerIdx = owner.GetEntityIndex();

	local held = ::BotBrain.BuildHeldItemSet(surv);
	local items = [];
	foreach (cls in ::BotBrain.SecondaryWorldClasses)
	{
		local worldItem = null;
		while ((worldItem = Entities.FindByClassname(worldItem, cls)) != null)
		{
			if (worldItem == null || !worldItem.IsValid())
				continue;
			local worldIdx = worldItem.GetEntityIndex();
			if (worldIdx in held)
				continue;
			local itemOwner = null;
			try { itemOwner = worldItem.GetOwnerEntity(); } catch (e) { itemOwner = null; }
			if (itemOwner != null && itemOwner.IsValid())
			{
				if (ownerIdx < 0 || itemOwner.GetEntityIndex() != ownerIdx)
					continue;
			}
			items.append(worldItem);
		}
	}
	if (items.len() == 0)
		return;

	local claimed = {};
	foreach (b in surv.activeBots)
	{
		if (b == null || !b.IsValid())
			continue;
		// Skip frozen and task-busy bots. Ordinary combat is still allowed;
		// movement and engagement decisions are left to the native AI.
		if (!::BotBrain.IsIdleBot(b))
			continue;

		local state = ::BotBrain.GetSecondaryState(b);
		local origin = b.GetOrigin();
		local best = null;
		local bestScore = state.Priority;
		local bestDist = 0.0;
		foreach (candidate in items)
		{
			if (!candidate.IsValid())
				continue;
			local candidateIdx = candidate.GetEntityIndex();
			if (candidateIdx in claimed)
				continue;

			local prio = ::BotBrain.GetSecondaryCandidatePriority(candidate, state);
			if (prio <= state.Priority)
				continue;

			local dist = ::BotBrain.Dist3D(origin, candidate.GetOrigin());
			if (dist > ::BotBrain.SecondaryPriorityRadius)
				continue;

			if (best != null)
			{
				if (prio < bestScore)
					continue;
				if (prio == bestScore && dist >= bestDist)
					continue;
			}

			if (!::BotBrain.WheelHasLos(b, candidate, candidate.GetOrigin() + Vector(0, 0, 20)))
				continue;

			best = candidate;
			bestScore = prio;
			bestDist = dist;
		}

		if (best == null)
			continue;

		local label = best.GetClassname();
		if (label == "weapon_melee")
			label = ::BotBrain.GetMeleePriorityKind(best);
		::BotBrain.Log("secondary priority: " + b.GetPlayerName() +
			" equips " + label + " (" + bestScore + " > " + state.Priority + ")");

		try { DoEntFire("!self", "Use", "", 0, b, best); }
		catch (e4)
		{
			::BotBrain.ErrorOnce("secondary_use", e4);
			continue;
		}
		claimed[best.GetEntityIndex()] <- true;
	}
};

// ---------------------------------------------------------------------------
// Ground throwable pickup
// ---------------------------------------------------------------------------

::BotBrain.GetThrowableClass <- function (p)
{
	if (p == null || !p.IsValid() || !p.IsSurvivor())
		return "";

	foreach (cls in ::BotBrain.ThrowableClasses)
	{
		if (::BotBrain.HasItem(p, cls) != null)
			return cls;
	}
	return "";
};

::BotBrain.BlacklistPickup <- function (item, now)
{
	if (item != null && item.IsValid())
		::BotBrain.PickupBlacklist[item.GetEntityIndex()] <- now + 4.0;
};

::BotBrain.GetThrowableClassForItemClass <- function (cls)
{
	if (cls == "weapon_pipe_bomb" || cls == "weapon_pipe_bomb_spawn")
		return "weapon_pipe_bomb";
	if (cls == "weapon_molotov" || cls == "weapon_molotov_spawn")
		return "weapon_molotov";
	if (cls == "weapon_vomitjar" || cls == "weapon_vomitjar_spawn")
		return "weapon_vomitjar";
	return "";
};

::BotBrain.SpawnerHasItems <- function (item)
{
	if (item == null || !item.IsValid())
		return false;

	local count = 0;
	try { count = NetProps.GetPropInt(item, "m_itemCount"); } catch (e) { count = 0; }

	local flags = 0;
	try { flags = NetProps.GetPropInt(item, "m_spawnflags"); } catch (e) { flags = 0; }

	return (count > 0) || ((flags & 8) == 8);
};

::BotBrain.GetGiveItemName <- function (cls)
{
	if (cls == "weapon_pipe_bomb")
		return "pipe_bomb";
	if (cls == "weapon_molotov")
		return "molotov";
	if (cls == "weapon_vomitjar")
		return "vomitjar";
	return "";
};

::BotBrain.TryGrantThrowableFromItem <- function (bot, item, cls)
{
	if (bot == null || !bot.IsValid())
		return false;
	if (::BotBrain.GetThrowableClass(bot) != "")
		return true;
	if (item == null || !item.IsValid())
		return false;

	// Spawner entities must be consumed through the game's Use interaction;
	// giving the weapon directly would leave the map spawner unspent.
	local itemCls = item.GetClassname();
	if (itemCls.find("_spawn") != null)
		return false;

	local owner = null;
	try { owner = item.GetOwnerEntity(); } catch (e) { owner = null; }
	if (owner != null)
		return false;

	local giveName = ::BotBrain.GetGiveItemName(cls);
	if (giveName == "")
		return false;

	try
	{
		bot.GiveItem(giveName);
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("pickup_grant", e);
		return false;
	}

	if (::BotBrain.GetThrowableClass(bot) == "")
		return false;

	if (item != null && item.IsValid())
	{
		local owner2 = null;
		try { owner2 = item.GetOwnerEntity(); } catch (e) { owner2 = null; }
		if (owner2 == null)
		{
			try { DoEntFire("!self", "Kill", "", 0, null, item); } catch (e) {}
		}
	}
	return true;
};

::BotBrain.StartPickup <- function (bot, item, itemClass, now, manual = false)
{
	local idx = bot.GetEntityIndex();
	if (idx in ::BotBrain.Busy)
		return false;
	if (item == null || !item.IsValid())
		return false;

	local isSpawner = false;
	try { isSpawner = (item.GetClassname().find("_spawn") != null); } catch (e) {}

	::BotBrain.ClearSuppressionFor(bot);

	local st = {
		Mode = "pickup",
		Bot = bot,
		Idx = idx,
		Manual = manual,
		ManualKind = manual ? "throw" : "",
		Item = item,
		ItemIdx = item.GetEntityIndex(),
		ItemClass = itemClass,
		IsSpawner = isSpawner,
		SpawnerUseTried = false,
		Phase = "go",
		Start = now,
		PhaseStart = now,
		PickStart = 0.0,
		GrantTried = false,
		LastCmd = 0.0,
		LastPos = bot.GetOrigin(),
		LastMoveAt = now,
		Buttons = 0,
		Frozen = false,
		Ended = false
	};

	::BotBrain.ClearFollowLeash(bot);
	::BotBrain.Busy[idx] <- st;
	local itemTag = "";
	if (isSpawner)
		itemTag = " (spawner)";
	::BotBrain.Log("pickup: " + bot.GetPlayerName() + " going for " + itemClass + itemTag +
		" at " + item.GetOrigin());

	try
	{
		CommandABot({ cmd = 1, pos = item.GetOrigin(), bot = bot });
		st.LastCmd = now;
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("pickup_start_cmd", e);
	}
	return true;
};

::BotBrain.CheckThrowablePickups <- function (surv, now)
{
	local botCount = surv.activeBots.len();
	if (botCount == 0)
		return;

	local pickupStates = 0;
	local claimed = {};
	foreach (idx, st in ::BotBrain.Busy)
	{
		if (st.Mode != "pickup")
			continue;
		pickupStates++;
		if (st.Item != null && st.Item.IsValid())
			claimed[st.Item.GetEntityIndex()] <- true;
	}

	local humanCount = surv.activeHumans.len();
	local maxPickups = botCount;
	if (humanCount > 0)
		maxPickups = (botCount > 1) ? (botCount - 1) : 1;
	if (maxPickups < 1)
		maxPickups = 1;
	if (maxPickups > botCount)
		maxPickups = botCount;
	if (pickupStates >= maxPickups)
		return;

	local bad = [];
	foreach (idx, until in ::BotBrain.PickupBlacklist)
	{
		if (now >= until)
			bad.append(idx);
	}
	foreach (idx in bad)
		delete ::BotBrain.PickupBlacklist[idx];

	local humanOrigins = ::BotBrain.ActiveHumanOrigins;
	local humanMoving = (now - ::BotBrain.LastHumanMoveAt) <= ::BotBrain.HumanIdleThreshold;

	while (pickupStates < maxPickups)
	{
		local candidates = [];
		foreach (p in surv.activeBots)
		{
			if (!::BotBrain.IsIdleBot(p))
				continue;
			if (humanOrigins.len() > 0)
			{
				local botNearRadius = humanMoving
					? ::BotBrain.PickupFetcherPlayerRadius
					: (::BotBrain.PickupIdlePlayerRadius + 100.0);
				if (!::BotBrain.IsNearAny(humanOrigins, p.GetOrigin(), botNearRadius))
					continue;
			}
			local pidx = p.GetEntityIndex();
			if (pidx in ::BotBrain.Busy)
				continue;
			if (pidx in ::BotBrain.Suppressed)
				continue;
			if (pidx in ::BotBrain.RetreatFromBomb)
				continue;
			if (pidx in ::BotBrain.RedirectTargets)
				continue;
			if (pidx in ::BotBrain.NextPickupAllowed && now < ::BotBrain.NextPickupAllowed[pidx])
				continue;
			if (::BotBrain.GetThrowableClass(p) != "")
				continue;

			candidates.append(p);
		}
		if (candidates.len() == 0)
			break;

		local bestBot = null;
		local bestItem = null;
		local bestClass = "";
		local bestD = 1000000000.0;

		foreach (p in candidates)
		{
			local combat = false;
			try { combat = p.IsInCombat(); } catch (e) { combat = false; }
			local maxRange = combat ? 900.0 : ::BotBrain.ThrowablePickupRadius;

			foreach (cls in ::BotBrain.ThrowablePickupClasses)
			{
				local isSpawner = (cls.find("_spawn") != null);
				local actualClass = ::BotBrain.GetThrowableClassForItemClass(cls);
				if (actualClass == "")
					continue;

				local item = null;
				while ((item = Entities.FindByClassname(item, cls)) != null)
				{
					if (!item.IsValid())
						continue;

					if (isSpawner)
					{
						if (!::BotBrain.SpawnerHasItems(item))
							continue;
					}
					else
					{
						local owner = null;
						try { owner = item.GetOwnerEntity(); } catch (e) { owner = null; }
						if (owner != null)
							continue;
					}

					local iidx = item.GetEntityIndex();
					if (iidx in claimed)
						continue;
					if (::BotBrain.IsManualThrowReserved(iidx))
						continue;
					if (iidx in ::BotBrain.PickupBlacklist)
						continue;

					if (humanOrigins.len() > 0)
					{
						local itemNearRadius = humanMoving
							? ::BotBrain.PickupMovePlayerRadius
							: ::BotBrain.PickupIdlePlayerRadius;
						if (!::BotBrain.IsNearAny(humanOrigins, item.GetOrigin(), itemNearRadius))
							continue;
					}

					local d = ::BotBrain.Dist3D(p.GetOrigin(), item.GetOrigin());
					if (d > maxRange)
						continue;

					if (d < bestD)
					{
						bestD = d;
						bestBot = p;
						bestItem = item;
						bestClass = actualClass;
					}
				}
			}
		}

		if (bestBot == null || bestItem == null)
			break;

		claimed[bestItem.GetEntityIndex()] <- true;
		if (!::BotBrain.StartPickup(bestBot, bestItem, bestClass, now))
			break;
		pickupStates++;
	}
};

::BotBrain.ProcessPickup <- function (st, now)
{
	local bot = st.Bot;
	if (!::BotBrain.IsStateBotValid(st))
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	if (bot.IsIncapacitated() || bot.IsHangingFromLedge() || bot.IsDominatedBySpecialInfected())
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	if (!st.Manual && st.Idx in ::BotBrain.LastBotHurtAt &&
		(now - ::BotBrain.LastBotHurtAt[st.Idx]) <= ::BotBrain.GasHurtWindow)
	{
		::BotBrain.Log("pickup: stopped after being attacked (" + bot.GetPlayerName() + ")");
		::BotBrain.NextPickupAllowed[st.Idx] <- now + 3.0;
		::BotBrain.EndBusy(st, false);
		return;
	}

	local item = st.Item;
	local isSpawner = st.IsSpawner;
	local hasThrowable = ::BotBrain.GetThrowableClass(bot);

	local humanOrigins = ::BotBrain.ActiveHumanOrigins;
	if (!st.Manual && humanOrigins.len() > 0 && item != null && item.IsValid())
	{
		local humanMoving = (now - ::BotBrain.LastHumanMoveAt) <= ::BotBrain.HumanIdleThreshold;
		local itemLimit = (humanMoving
			? ::BotBrain.PickupMovePlayerRadius
			: ::BotBrain.PickupIdlePlayerRadius) + ::BotBrain.PickupAbortMargin;
		local botLimit = ::BotBrain.PickupFetcherPlayerRadius + ::BotBrain.PickupAbortMargin;
		local itemNear = ::BotBrain.IsNearAny(humanOrigins, item.GetOrigin(), itemLimit);
		local botNear = ::BotBrain.IsNearAny(humanOrigins, bot.GetOrigin(), botLimit);
		if (!itemNear || !botNear)
		{
			::BotBrain.NextPickupAllowed[st.Idx] <- now + 2.0;
			::BotBrain.Log("pickup: aborted because the player moved away (" + bot.GetPlayerName() + ")");
			::BotBrain.EndBusy(st, false);
			return;
		}
	}

	if (st.Phase == "go")
	{
		if (hasThrowable != "")
		{
			local inCombat = false;
			try { inCombat = bot.IsInCombat(); } catch (e) {}
			::BotBrain.Log("pickup: " + bot.GetPlayerName() + " now carries " + hasThrowable +
				" combat=" + inCombat);
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (item == null || !item.IsValid())
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (isSpawner)
		{
			if (!::BotBrain.SpawnerHasItems(item))
			{
				::BotBrain.EndBusy(st, false);
				return;
			}
		}
		else
		{
			local owner = null;
			try { owner = item.GetOwnerEntity(); } catch (e) { owner = null; }
			if (owner != null)
			{
				::BotBrain.EndBusy(st, false);
				return;
			}
		}

		local d = ::BotBrain.Dist3D(bot.GetOrigin(), item.GetOrigin());

		local combat = false;
		try { combat = bot.IsInCombat(); } catch (e) { combat = false; }
		if (!st.Manual && combat && d > 1000.0)
		{
			// The bot is needed in the fight; abandon distant looting.
			::BotBrain.NextPickupAllowed[st.Idx] <- now + 3.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (d <= ::BotBrain.ThrowablePickupRange)
		{
			st.Phase = "pick";
			st.PickStart = now;
			::BotBrain.SetStateFrozen(st, true);
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
			::BotBrain.AimAt(bot, item.GetOrigin() + Vector(0, 0, 20));
			return;
		}

		// In a fight the native bot AI can keep the bot busy shooting for a
		// long time while it is supposed to be walking to the item. Once it is
		// reasonably close, hand it the item instead of letting it stall.
		if (!st.GrantTried && !isSpawner && combat && d <= ::BotBrain.ThrowableCombatGrantRange &&
			(now - st.Start) >= ::BotBrain.ThrowableCombatGrantDelay)
		{
			st.GrantTried = true;

			if (::BotBrain.TraceMask == 0)
				::BotBrain.RefreshTraceMask();
			local clearLine = true;
			local tr = {
				start = bot.EyePosition(),
				end = item.GetOrigin() + Vector(0, 0, 20),
				ignore = bot,
				mask = ::BotBrain.TraceMask
			};
			TraceLine(tr);
			if (tr.hit && tr.pos != null)
			{
				try
				{
					if ((tr.pos - item.GetOrigin()).Length() > 90.0)
						clearLine = false;
				}
				catch (e) {}
			}

			if (clearLine && ::BotBrain.TryGrantThrowableFromItem(bot, item, st.ItemClass))
			{
				::BotBrain.Log("pickup: " + bot.GetPlayerName() + " picked up " + st.ItemClass +
					" (combat fallback, dist=" + format("%.1f", d) + ")");
				::BotBrain.EndBusy(st, false);
				return;
			}
		}

		if (!::BotBrain.GasProgressOK(st, bot, now))
		{
			::BotBrain.Log("pickup: timeout reaching " + st.ItemClass + " (" + bot.GetPlayerName() + ")");
			::BotBrain.BlacklistPickup(item, now);
			::BotBrain.NextPickupAllowed[st.Idx] <- now + 3.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		if ((now - st.LastCmd) >= 0.5 || st.LastCmd == 0.0)
		{
			try
			{
				CommandABot({ cmd = 1, pos = item.GetOrigin(), bot = bot });
				st.LastCmd = now;
			}
			catch (e)
			{
				::BotBrain.ErrorOnce("pickup_cmd", e);
			}
		}
		return;
	}

	if (st.Phase == "pick")
	{
		if (hasThrowable != "")
		{
			local inCombat = false;
			try { inCombat = bot.IsInCombat(); } catch (e) {}
			::BotBrain.Log("pickup: " + bot.GetPlayerName() + " picked up " + hasThrowable +
				" combat=" + inCombat);
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (item == null || !item.IsValid())
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		::BotBrain.SetStateFrozen(st, true);
		::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
		::BotBrain.AimAt(bot, item.GetOrigin() + Vector(0, 0, 20));

		local owned = false;
		if (!isSpawner)
		{
			try { owned = item.GetOwnerEntity() == bot || item.GetMoveParent() == bot; } catch (e) { owned = false; }
			if (owned)
			{
				local inCombat = false;
				try { inCombat = bot.IsInCombat(); } catch (e) {}
				::BotBrain.Log("pickup: " + bot.GetPlayerName() + " picked up " + st.ItemClass +
					" combat=" + inCombat);
				::BotBrain.EndBusy(st, false);
				return;
			}
		}

		if ((now - st.PickStart) > ::BotBrain.ThrowableGrantDelay)
		{
			if (isSpawner)
			{
				if (!st.SpawnerUseTried)
				{
					st.SpawnerUseTried = true;
					try { DoEntFire("!self", "Use", "", 0, bot, item); } catch (e) { ::BotBrain.ErrorOnce("pickup_spawner_use", e); }
					st.PickStart = now;
					::BotBrain.Log("pickup: " + bot.GetPlayerName() + " forcing Use on spawner " + item.GetClassname());
					return;
				}

				::BotBrain.Log("pickup: failed to use spawner " + item.GetClassname() + " (" + bot.GetPlayerName() + ")");
				::BotBrain.BlacklistPickup(item, now);
				::BotBrain.NextPickupAllowed[st.Idx] <- now + 1.0;
				::BotBrain.EndBusy(st, false);
				return;
			}

			local dist = ::BotBrain.Dist3D(bot.GetOrigin(), item.GetOrigin());
			if (::BotBrain.TryGrantThrowableFromItem(bot, item, st.ItemClass))
			{
				::BotBrain.Log("pickup: " + bot.GetPlayerName() + " picked up " + st.ItemClass +
					" (grant fallback, dist=" + format("%.1f", dist) + ")");
				::BotBrain.EndBusy(st, false);
				return;
			}
			::BotBrain.Log("pickup: failed to pick up " + st.ItemClass + " (" + bot.GetPlayerName() +
				", dist=" + format("%.1f", dist) + ")");
			::BotBrain.BlacklistPickup(item, now);
			::BotBrain.NextPickupAllowed[st.Idx] <- now + 1.0;
			::BotBrain.EndBusy(st, false);
			return;
		}
		return;
	}

	::BotBrain.EndBusy(st, false);
};

// ---------------------------------------------------------------------------
// Saferoom healing
// ---------------------------------------------------------------------------

::BotBrain.CountSpareMedkits <- function (surv)
{
	local positions = [];
	foreach (p in surv.active)
		positions.append(p.GetOrigin());
	if (positions.len() == 0)
		return 0;

	local count = 0;

	local kit = null;
	while ((kit = Entities.FindByClassname(kit, "weapon_first_aid_kit")) != null)
	{
		if (!kit.IsValid())
			continue;
		local owner = null;
		try { owner = kit.GetOwnerEntity(); } catch (e) { owner = null; }
		if (owner != null)
			continue;
		if (::BotBrain.IsNearAny(positions, kit.GetOrigin(), ::BotBrain.SpareMedkitRadius))
			count++;
	}

	local spawner = null;
	while ((spawner = Entities.FindByClassname(spawner, "weapon_first_aid_kit_spawn")) != null)
	{
		if (!spawner.IsValid())
			continue;
		local items = 0;
		try { items = NetProps.GetPropInt(spawner, "m_itemCount"); } catch (e) { items = 0; }
		if (items <= 0)
			continue;
		if (::BotBrain.IsNearAny(positions, spawner.GetOrigin(), ::BotBrain.SpareMedkitRadius))
			count++;
	}

	return count;
};

::BotBrain.CheckHeal <- function (surv, now)
{
	if (surv.active.len() == 0)
		return;

	local weak = 0;
	foreach (p in surv.active)
	{
		if (::BotBrain.GetTotalHealth(p) < ::BotBrain.HealThreshold)
			weak++;
	}
	if (weak == 0)
		return;

	local spare = ::BotBrain.CountSpareMedkits(surv);
	if (::BotBrain.Debug)
		::BotBrain.Log("heal check: weak=" + weak + " spare=" + spare);
	if (spare < weak)
		return;

	foreach (p in surv.activeBots)
	{
		if (!::BotBrain.IsIdleBot(p))
			continue;
		if (::BotBrain.GetTotalHealth(p) >= ::BotBrain.HealThreshold)
			continue;

		local idx = p.GetEntityIndex();
		if (idx in ::BotBrain.NextHealAllowed && now < ::BotBrain.NextHealAllowed[idx])
			continue;

		if (::BotBrain.HasItem(p, "weapon_first_aid_kit") == null)
			continue;

		::BotBrain.StartHeal(p, now);
	}
};

::BotBrain.StartHeal <- function (bot, now)
{
	local idx = bot.GetEntityIndex();
	if (idx in ::BotBrain.Busy)
		return;

	::BotBrain.ClearSuppressionFor(bot);

	local duration = 5.0;
	try
	{
		local d = Convars.GetFloat("first_aid_kit_use_duration");
		if (d != null && d > 0.0)
			duration = d.tofloat();
	}
	catch (e) {}

	local st = {
		Mode = "heal",
		Bot = bot,
		Idx = idx,
		Phase = "select",
		Start = now,
		Duration = duration,
		UseStart = 0.0,
		EndAt = 0.0,
		LastSwitchAt = 0.0,
		LastRealHealth = bot.GetHealth(),
		Buttons = 0,
		Frozen = false,
		Ended = false
	};

	::BotBrain.ClearFollowLeash(bot);
	::BotBrain.Busy[idx] <- st;
	::BotBrain.SetStateFrozen(st, true);
	::BotBrain.Log("heal: start " + bot.GetPlayerName() + " hp=" + ::BotBrain.GetTotalHealth(bot));
};

::BotBrain.ProcessHeal <- function (st, now)
{
	local bot = st.Bot;

	if (!::BotBrain.IsStateBotValid(st))
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	if (bot.IsIncapacitated() || bot.IsHangingFromLedge() || bot.IsDominatedBySpecialInfected())
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	local real = bot.GetHealth();
	if (st.Phase == "using" && real < st.LastRealHealth)
	{
		// The bot is being hurt; fighting back is better than finishing the heal.
		::BotBrain.NextHealAllowed[st.Idx] <- now + 4.0;
		::BotBrain.EndBusy(st, false);
		return;
	}
	st.LastRealHealth = real;

	local active = ::BotBrain.GetActiveClass(bot);

	if (st.Phase == "select")
	{
		if (active == "weapon_first_aid_kit")
		{
			st.Phase = "using";
			st.UseStart = now;
			st.EndAt = now + st.Duration + 0.15;
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, true);
			::BotBrain.SetStateFrozen(st, true);

			local w = bot.GetActiveWeapon();
			if (w != null && w.IsValid())
			{
				try { NetProps.SetPropFloat(w, "m_flNextPrimaryAttack", Time() - 1.0); } catch (e) {}
			}
			::BotBrain.Log("heal: using on " + bot.GetPlayerName());
			return;
		}

		if (::BotBrain.HasItem(bot, "weapon_first_aid_kit") == null)
		{
			::BotBrain.NextHealAllowed[st.Idx] <- now + 2.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		if ((now - st.Start) > 1.8)
		{
			::BotBrain.NextHealAllowed[st.Idx] <- now + 3.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		::BotBrain.SetStateFrozen(st, true);
		if ((now - st.LastSwitchAt) >= 0.1)
		{
			::BotBrain.TrySwitchItem(bot, "weapon_first_aid_kit");
			st.LastSwitchAt = now;
		}
		return;
	}

	if (st.Phase == "using")
	{
		if (active == "weapon_first_aid_kit")
		{
			// Keep holding the attack input so the kit finishes.
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, true);
			::BotBrain.SetStateFrozen(st, true);
			if (now >= st.EndAt)
				::BotBrain.EndBusy(st, false);
		}
		else
		{
			// Kit consumed or use interrupted; release the bot.
			::BotBrain.EndBusy(st, false);
		}
		return;
	}

	::BotBrain.EndBusy(st, false);
};

// ---------------------------------------------------------------------------
// Throwables
// ---------------------------------------------------------------------------

::BotBrain.CollectPipeBombs <- function ()
{
	local bombs = [];
	local pb = null;
	while ((pb = Entities.FindByClassname(pb, "pipe_bomb_projectile")) != null)
	{
		if (!pb.IsValid())
			continue;

		local r = 0.0;
		try { r = NetProps.GetPropFloat(pb, "m_explodeRadius").tofloat(); } catch (e) { r = 0.0; }
		if (r <= 1.0)
		{
			try { r = NetProps.GetPropInt(pb, "m_explodeRadius").tofloat(); } catch (e) { r = 0.0; }
		}
		if (r <= 1.0)
			r = 400.0;

		bombs.append({ Ent = pb, Pos = pb.GetOrigin(), Radius = r + 50.0 });
	}
	return bombs;
};

::BotBrain.IsDoomedByBombs <- function (pos, bombs)
{
	foreach (b in bombs)
	{
		if (::BotBrain.Dist3D(pos, b.Pos) <= b.Radius)
			return true;
	}
	return false;
};

::BotBrain.CollectTanks <- function ()
{
	local tanks = [];
	local e = null;
	while ((e = Entities.FindByClassname(e, "player")) != null)
	{
		if (!e.IsValid())
			continue;
		local surv = false;
		try { surv = e.IsSurvivor(); } catch (err) { surv = true; }
		if (surv)
			continue;

		local zt = -1;
		try { zt = e.GetZombieType(); } catch (err) { zt = -1; }
		if (zt != 8)
			continue;

		local dead = true;
		try { dead = e.IsDead(); } catch (err) { dead = true; }
		if (dead)
			continue;

		tanks.append(e);
	}
	return tanks;
};

::BotBrain.ComputeThrowAim <- function (bot, targetPos)
{
	local eye = bot.EyePosition();
	local dx = targetPos.x - eye.x;
	local dy = targetPos.y - eye.y;
	local dz = targetPos.z - eye.z;
	local dist = sqrt(dx * dx + dy * dy);

	local yaw = bot.EyeAngles().Yaw();
	if (dist >= 1.0)
		yaw = atan2(dy, dx) * 180.0 / 3.14159265358979;

	local v = 1000.0;
	try
	{
		local pv = Convars.GetFloat("player_throwforce");
		if (pv != null && pv > 50.0)
			v = pv.tofloat();
	}
	catch (e) {}

	local g = ::BotBrain.ThrowGravity;
	local pitch = -30.0;
	if (dist >= 1.0)
	{
		local v2 = v * v;
		local disc = v2 * v2 - g * (g * dist * dist + 2.0 * dz * v2);
		if (disc >= 0.0)
		{
			local tanTheta = (v2 - sqrt(disc)) / (g * dist);
			local theta = atan2(tanTheta, 1.0) * 180.0 / 3.14159265358979;
			pitch = -theta;
		}
		else
		{
			pitch = -45.0;
		}
	}

	if (pitch < -70.0) pitch = -70.0;
	if (pitch > 35.0) pitch = 35.0;

	return { Pitch = pitch, Yaw = yaw };
};

::BotBrain.AimAt <- function (bot, pos)
{
	local eye = bot.EyePosition();
	local dx = pos.x - eye.x;
	local dy = pos.y - eye.y;
	local dz = pos.z - eye.z;
	local yaw = atan2(dy, dx) * 180.0 / 3.14159265358979;
	local dist = sqrt(dx * dx + dy * dy);
	local pitch = -atan2(dz, dist) * 180.0 / 3.14159265358979;
	bot.SnapEyeAngles(QAngle(pitch, yaw, 0));
};

// 1.8.5: effect radius used by the friendly-fire guard. Only molotovs and pipe
// bombs have a radius here; bile jars intentionally return zero and are never
// blocked by this check.
::BotBrain.GetThrowFriendlyRadius <- function (throwClass)
{
	if (!::BotBrain.ThrowFriendlyFireCheck)
		return 0.0;
	if (throwClass == "weapon_molotov")
	{
		local r = 0.0;
		try
		{
			local v = Convars.GetFloat("inferno_max_range");
			if (v != null)
				r = v.tofloat();
		}
		catch (e) { r = 0.0; }
		if (r <= 1.0)
			r = ::BotBrain.MolotovFriendlyFallbackRadius;
		return r;
	}
	if (throwClass == "weapon_pipe_bomb")
		return ::BotBrain.PipeBombFriendlyRadius;
	return 0.0;
};

// True when any living survivor (including the thrower) is inside the effect
// radius around the planned landing point. The target-selection safety distance
// uses the same radii, and ProcessThrow calls this again right before pressing
// the attack button so a teammate moving into the area during the setup
// cancels the throw. If survivor data is unavailable, stay conservative.
::BotBrain.WouldThrowHurtTeammates <- function (throwClass, targetPos, surv)
{
	local radius = ::BotBrain.GetThrowFriendlyRadius(throwClass);
	if (radius <= 0.0)
		return false;
	if (targetPos == null)
		return false;

	if (surv == null)
		surv = ::BotBrain.CollectSurvivors();
	if (surv == null || !("active" in surv))
		return true;

	foreach (s in surv.active)
	{
		if (s == null || !s.IsValid())
			continue;
		if (::BotBrain.Dist3D(s.GetOrigin(), targetPos) <= radius)
			return true;
	}
	return false;
};

// 1.8.6: check the actual thrown arc, not the straight eye-to-target line.
// A straight trace misses obstacles that only the arc hits (ceilings, overhangs)
// and the old 120-unit near-target tolerance accepted walls that made the
// throwable bounce back. Trace the ballistic arc segment by segment; a world
// obstacle or a survivor anywhere before the landing point rejects the throw.
// Infected/tank hits remain valid targets, and only a collision within the
// landing tolerance of the intended target point is accepted as ground impact.
::BotBrain.HasClearThrow <- function (bot, targetPos)
{
	if (bot == null || !bot.IsValid() || targetPos == null)
		return false;

	local mask = ::BotBrain.TraceMask;
	if (mask == 0)
	{
		::BotBrain.RefreshTraceMask();
		mask = ::BotBrain.TraceMask;
	}
	if (mask == 0)
		return false; // cannot verify the arc: do not throw

	local aim = ::BotBrain.ComputeThrowAim(bot, targetPos);
	local eye = bot.EyePosition();
	local dir = QAngle(aim.Pitch, aim.Yaw, 0).Forward();

	local speed = 1000.0;
	try
	{
		local pv = Convars.GetFloat("player_throwforce");
		if (pv != null && pv > 50.0)
			speed = pv.tofloat();
	}
	catch (e) {}

	local vx = dir.x * speed;
	local vy = dir.y * speed;
	local vz = dir.z * speed;
	local hspeed = sqrt(vx * vx + vy * vy);
	if (hspeed <= 1.0)
		return false;

	local dx = targetPos.x - eye.x;
	local dy = targetPos.y - eye.y;
	local tEnd = sqrt(dx * dx + dy * dy) / hspeed;
	if (tEnd <= 0.001 || tEnd > ::BotBrain.ThrowPathMaxTime)
		return false;

	local grav = ::BotBrain.ThrowGravity;
	local step = ::BotBrain.ThrowPathStep;
	if (step < 0.01)
		step = 0.01;

	local t = 0.0;
	local prev = eye;
	while (t < tEnd)
	{
		local nt = t + step;
		if (nt > tEnd)
			nt = tEnd;

		local pos = Vector(eye.x + vx * nt, eye.y + vy * nt,
			eye.z + vz * nt - 0.5 * grav * nt * nt);
		local tr = {
			start = prev,
			end = pos,
			ignore = bot,
			mask = mask
		};
		TraceLine(tr);

		if (tr.hit)
		{
			local ent = tr.enthit;
			if (ent != null && ent.IsValid())
			{
				local cls = ent.GetClassname();
				if (cls == "player")
				{
					local isSurv = false;
					try { isSurv = ent.IsSurvivor(); } catch (e2) { isSurv = true; }
					if (isSurv)
						return false; // teammate directly in the throw path
					return true; // tank/special infected is a valid target
				}
				if (cls == "infected" || cls == "witch")
					return true;
			}

			// Only the intended ground impact near the target point is okay.
			if (tr.pos != null)
			{
				if ((tr.pos - targetPos).Length() <= ::BotBrain.ThrowPathLandingTolerance)
					return true;
			}
			return false;
		}

		prev = pos;
		t = nt;
	}
	return true;
};

::BotBrain.FindHordeTarget <- function (bot, surv, bombs, minSafeDist)
{
	local origin = bot.GetOrigin();
	local total = 0;
	local points = [];
	local bestPoint = null;
	local bestMin = -1.0;

	local e = null;
	while ((e = Entities.FindByClassnameWithin(e, "infected", origin, 950.0)) != null)
	{
		if (!e.IsValid())
			continue;

		local life = 0;
		try { life = NetProps.GetPropInt(e, "m_lifeState"); } catch (err) { life = 0; }
		if (life != 0)
			continue;

		total++;
		local o = e.GetOrigin();

		local doomed = false;
		foreach (b in bombs)
		{
			if (::BotBrain.Dist3D(o, b.Pos) <= b.Radius + 80.0)
			{
				doomed = true;
				break;
			}
		}
		if (doomed)
			continue;

		local minDist = 1000000.0;
		foreach (s in surv.active)
		{
			local d = ::BotBrain.Dist3D(o, s.GetOrigin());
			if (d < minDist)
				minDist = d;
		}
		if (minDist < minSafeDist)
			continue;

		points.append(o);
		if (minDist > bestMin)
		{
			bestMin = minDist;
			bestPoint = o;
		}
	}

	if (::BotBrain.Debug)
		::BotBrain.Log("horde: total=" + total + " points=" + points.len() + " safeDist=" + minSafeDist);

	if (total < ::BotBrain.HordeMin || points.len() < 5)
		return null;

	local cx = 0.0, cy = 0.0, cz = 0.0;
	foreach (p in points)
	{
		cx += p.x;
		cy += p.y;
		cz += p.z;
	}
	local n = points.len().tofloat();
	local target = Vector(cx / n, cy / n, cz / n);

	local safe = true;
	foreach (s in surv.active)
	{
		if (::BotBrain.Dist3D(target, s.GetOrigin()) < minSafeDist)
		{
			safe = false;
			break;
		}
	}
	if (!safe && bestPoint != null)
		target = bestPoint;

	return target;
};

::BotBrain.CanThrowType <- function (throwClass, now, bombs)
{
	if (throwClass == "weapon_pipe_bomb")
	{
		if (bombs.len() > 0)
			return false;
		if (throwClass in ::BotBrain.LastThrowTypeTime && (now - ::BotBrain.LastThrowTypeTime[throwClass]) < 3.0)
			return false;
	}
	else
	{
		if (throwClass in ::BotBrain.LastThrowTypeTime && (now - ::BotBrain.LastThrowTypeTime[throwClass]) < 6.0)
			return false;
	}
	return true;
};

::BotBrain.CheckThrow <- function (surv, now)
{
	if ((now - ::BotBrain.LastThrowTime) < 0.8)
		return;

	local bombs = ::BotBrain.CollectPipeBombs();
	local tanks = ::BotBrain.CollectTanks();

	foreach (bot in surv.activeBots)
	{
		if (!::BotBrain.IsIdleBot(bot))
			continue;

		local idx = bot.GetEntityIndex();
		if (idx in ::BotBrain.Suppressed)
			continue;

		local inCombat = false;
		try { inCombat = bot.IsInCombat(); } catch (e) { inCombat = false; }
		if (!inCombat)
			continue;

		local hasPipe = ::BotBrain.HasItem(bot, "weapon_pipe_bomb") != null;
		local hasMolly = ::BotBrain.HasItem(bot, "weapon_molotov") != null;
		local hasVomit = ::BotBrain.HasItem(bot, "weapon_vomitjar") != null;
		if (!hasPipe && !hasMolly && !hasVomit)
			continue;

		local chosenType = null;
		local targetPos = null;

		// A distant tank is the safest and most useful target for fire.
		if (hasMolly || hasVomit)
		{
			foreach (tank in tanks)
			{
				local tankOrigin = tank.GetOrigin();
				local lead = tankOrigin;
				try
				{
					local vel = tank.GetVelocity();
					if (vel != null)
						lead = Vector(tankOrigin.x + vel.x * 0.45, tankOrigin.y + vel.y * 0.45, tankOrigin.z);
				}
				catch (e) {}

				local safe = true;
				foreach (s in surv.active)
				{
					if (::BotBrain.Dist3D(tankOrigin, s.GetOrigin()) < ::BotBrain.TankSafeDistance ||
						::BotBrain.Dist3D(lead, s.GetOrigin()) < ::BotBrain.TankSafeDistance)
					{
						safe = false;
						break;
					}
				}
				if (!safe)
					continue;
				if (::BotBrain.Dist3D(bot.GetOrigin(), lead) > 1150.0)
					continue;
				if (!::BotBrain.HasClearThrow(bot, lead))
					continue;

				local tankThrow = hasMolly ? "weapon_molotov" : "weapon_vomitjar";
				if (::BotBrain.WouldThrowHurtTeammates(tankThrow, lead, surv))
				{
					::BotBrain.Log("throw: tank target rejected, " + tankThrow + " would hit a teammate");
					continue;
				}

				chosenType = tankThrow;
				targetPos = lead;
				break;
			}
		}

		if (chosenType == null)
		{
			local type = null;
			if (hasPipe && ::BotBrain.CanThrowType("weapon_pipe_bomb", now, bombs))
				type = "weapon_pipe_bomb";
			else if (hasMolly && ::BotBrain.CanThrowType("weapon_molotov", now, bombs))
				type = "weapon_molotov";
			else if (hasVomit && ::BotBrain.CanThrowType("weapon_vomitjar", now, bombs))
				type = "weapon_vomitjar";

			if (type != null)
			{
				local safeDist = (type == "weapon_pipe_bomb") ? 220.0 : 320.0;
				local friendlyRadius = ::BotBrain.GetThrowFriendlyRadius(type);
				if (friendlyRadius > safeDist)
					safeDist = friendlyRadius;
				local hordeTarget = ::BotBrain.FindHordeTarget(bot, surv, bombs, safeDist);
				if (hordeTarget != null && ::BotBrain.HasClearThrow(bot, hordeTarget))
				{
					if (::BotBrain.WouldThrowHurtTeammates(type, hordeTarget, surv))
					{
						::BotBrain.Log("throw: horde target rejected, " + type + " would hit a teammate");
					}
					else
					{
						chosenType = type;
						targetPos = hordeTarget;
					}
				}
			}
		}

		if (chosenType == null || targetPos == null)
			continue;
		if (!::BotBrain.CanThrowType(chosenType, now, bombs))
			continue;
		if (::BotBrain.WouldThrowHurtTeammates(chosenType, targetPos, surv))
		{
			::BotBrain.Log("throw: skip unsafe " + chosenType + " target for " + bot.GetPlayerName());
			continue;
		}

		::BotBrain.StartThrow(bot, chosenType, targetPos, now);
		return; // one throw at a time
	}
};

::BotBrain.StartThrow <- function (bot, throwClass, targetPos, now)
{
	local idx = bot.GetEntityIndex();
	if (idx in ::BotBrain.Busy)
		return;
	if (::BotBrain.HasItem(bot, throwClass) == null)
		return;

	::BotBrain.ClearSuppressionFor(bot);

	local aim = ::BotBrain.ComputeThrowAim(bot, targetPos);

	local st = {
		Mode = "throw",
		Bot = bot,
		Idx = idx,
		ThrowClass = throwClass,
		TargetPos = targetPos,
		AimPitch = aim.Pitch,
		AimYaw = aim.Yaw,
		Phase = "select",
		Start = now,
		LastSwitchAt = 0.0,
		PressedAt = 0.0,
		EndAt = 0.0,
		Buttons = 0,
		Frozen = false,
		Ended = false
	};

	::BotBrain.ClearFollowLeash(bot);
	::BotBrain.Busy[idx] <- st;
	::BotBrain.SetStateFrozen(st, true);
	::BotBrain.LastThrowTime = now;
	::BotBrain.LastThrowTypeTime[throwClass] <- now;
	::BotBrain.TrySwitchItem(bot, throwClass);
	::BotBrain.Log("throw: start " + throwClass + " by " + bot.GetPlayerName() +
		" pitch=" + format("%.1f", aim.Pitch) + " yaw=" + format("%.1f", aim.Yaw));
};

::BotBrain.ProcessThrow <- function (st, now)
{
	local bot = st.Bot;

	if (!::BotBrain.IsStateBotValid(st))
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	if (bot.IsIncapacitated() || bot.IsHangingFromLedge() || bot.IsDominatedBySpecialInfected())
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	local stagger = false;
	try { stagger = bot.IsStaggering(); } catch (e) {}
	if (stagger)
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	local active = ::BotBrain.GetActiveClass(bot);
	local aimAngle = QAngle(st.AimPitch, st.AimYaw, 0);

	if (st.Phase == "select")
	{
		::BotBrain.SetStateFrozen(st, true);
		try { bot.SnapEyeAngles(aimAngle); } catch (e) {}

		if (active == st.ThrowClass)
		{
			if (::BotBrain.WouldThrowHurtTeammates(st.ThrowClass, st.TargetPos, null))
			{
				::BotBrain.Log("throw: cancel unsafe " + st.ThrowClass + " by " + bot.GetPlayerName() +
					" (teammate in effect radius)");
				::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, false);
				::BotBrain.EndBusy(st, false);
				return;
			}

			st.Phase = "throw";
			st.PressedAt = now;
			st.EndAt = now + 0.8;

			local w = bot.GetActiveWeapon();
			if (w != null && w.IsValid())
			{
				try { NetProps.SetPropFloat(w, "m_flNextPrimaryAttack", Time() - 1.0); } catch (e) {}
			}
			::BotBrain.Log("throw: pressing attack with " + st.ThrowClass + " by " + bot.GetPlayerName());
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, true);
			return;
		}

		if (::BotBrain.HasItem(bot, st.ThrowClass) == null)
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		if ((now - st.Start) > 1.5)
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		if ((now - st.LastSwitchAt) >= 0.1)
		{
			::BotBrain.TrySwitchItem(bot, st.ThrowClass);
			st.LastSwitchAt = now;
		}
		return;
	}

	if (st.Phase == "throw")
	{
		// Once the throw animation has swapped back to the primary weapon, the
		// projectile has left the hand. Release the bot immediately so the core
		// AI cannot accidentally fire the primary with our forced button bit.
		if (active != st.ThrowClass && (now - st.PressedAt) > 0.05)
		{
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, false);
			::BotBrain.EndBusy(st, false);
			return;
		}

		::BotBrain.SetStateFrozen(st, true);

		if ((now - st.PressedAt) <= 0.45)
		{
			try { bot.SnapEyeAngles(aimAngle); } catch (e) {}
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, true);
		}
		else
		{
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, false);
		}

		if (now >= st.EndAt)
		{
			::BotBrain.EndBusy(st, false);
			return;
		}
	}
};

// ---------------------------------------------------------------------------
// Gas cans
// ---------------------------------------------------------------------------

::BotBrain.GetScavengeScore <- function ()
{
	local gr = null;
	try { gr = Entities.FindByClassname(null, "terror_gamerules"); } catch (e) { return null; }
	if (gr == null || !gr.IsValid())
		return null;

	local score = 0;
	local goal = 0;
	try
	{
		score = NetProps.GetPropInt(gr, "terror_gamerules_data.m_iScavengeTeamScore");
		goal = NetProps.GetPropInt(gr, "terror_gamerules_data.m_nScavengeItemsGoal");
	}
	catch (e)
	{
		return null;
	}
	return { Score = score, Goal = goal };
};

::BotBrain.FindGasSetup <- function (surv)
{
	local info = ::BotBrain.GetScavengeScore();
	if (info != null)
	{
		if (info.Goal <= 0)
			return null;
		if (info.Score >= info.Goal)
			return null;
	}

	local bestTarget = null;
	local bestNav = null;
	local bestDist = 1000000000.0;

	local t = null;
	while ((t = Entities.FindByClassname(t, "point_prop_use_target")) != null)
	{
		if (!t.IsValid())
			continue;

		local flags = 0;
		try { flags = NetProps.GetPropInt(t, "m_spawnflags"); } catch (e) { flags = 0; }
		if (flags != 1)
			continue;

		local area = null;
		try { area = NavMesh.GetNearestNavArea(t.GetOrigin(), 400.0, true, true); } catch (e) { area = null; }
		if (area == null)
			continue;

		local nav = null;
		try { nav = area.GetCenter(); } catch (e) { nav = null; }
		if (nav == null)
			continue;

		local nearest = 1000000000.0;
		foreach (p in surv.active)
		{
			local d = ::BotBrain.Dist3D(nav, p.GetOrigin());
			if (d < nearest)
				nearest = d;
		}
		if (nearest < bestDist)
		{
			bestDist = nearest;
			bestTarget = t;
			bestNav = nav;
		}
	}

	if (bestTarget == null)
		return null;
	return { Target = bestTarget, NavPos = bestNav };
};

::BotBrain.GasProgressOK <- function (st, bot, now)
{
	local pos = bot.GetOrigin();
	if (st.LastPos == null)
	{
		st.LastPos = pos;
		st.LastMoveAt = now;
	}
	else if ((pos - st.LastPos).Length() >= 40.0)
	{
		st.LastPos = pos;
		st.LastMoveAt = now;
	}

	local limit = ::BotBrain.GasProgressTimeout;
	local combat = false;
	try { combat = bot.IsInCombat(); } catch (e) {}
	if (combat)
		limit = ::BotBrain.GasCombatProgressTimeout;

	if ((now - st.LastMoveAt) > limit)
		return false;
	if ((now - st.PhaseStart) > ::BotBrain.GasPhaseTimeout)
		return false;
	return true;
};

::BotBrain.BlacklistGas <- function (gas, now)
{
	if (gas == null || !gas.IsValid())
		return;
	::BotBrain.GasBlacklist[gas.GetEntityIndex()] <- now + 20.0;
};

::BotBrain.StartGas <- function (bot, gas, target, navPos, now)
{
	local idx = bot.GetEntityIndex();
	if (idx in ::BotBrain.Busy)
		return false;

	::BotBrain.ClearSuppressionFor(bot);

	local st = {
		Mode = "gas",
		Bot = bot,
		Idx = idx,
		Gascan = gas,
		Target = target,
		NavPos = navPos,
		Phase = "to_gas",
		Start = now,
		PhaseStart = now,
		PickStart = 0.0,
		WaitStart = 0.0,
		PourStart = 0.0,
		LastCmd = 0.0,
		LastPos = bot.GetOrigin(),
		LastMoveAt = now,
		Buttons = 0,
		Frozen = false,
		Ended = false
	};

	::BotBrain.ClearFollowLeash(bot);
	::BotBrain.Busy[idx] <- st;
	::BotBrain.Log("gas: " + bot.GetPlayerName() + " fetching can at " + gas.GetOrigin());
	try
	{
		CommandABot({ cmd = 1, pos = gas.GetOrigin(), bot = bot });
		st.LastCmd = now;
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("gas_start_cmd", e);
	}
	return true;
};

::BotBrain.CheckGas <- function (surv, now)
{
	local botCount = surv.activeBots.len();
	if (botCount == 0)
		return;

	// Native Scavenge bots already understand gas cans and pour targets. Taking
	// them over here caused cans to be dropped while bots were pulled between
	// the objective and the player, so leave Scavenge entirely to native AI.
	if (::BotBrain.IsScavengeMode())
		return;

	// Do not send bots away while somebody is down and needs help.
	foreach (p in surv.active)
	{
		try
		{
			if (p.IsIncapacitated() || p.IsHangingFromLedge() || p.IsDominatedBySpecialInfected())
				return;
		}
		catch (e) {}
	}

	local gasStates = 0;
	local claimed = {};
	foreach (idx, st in ::BotBrain.Busy)
	{
		if (st.Mode == "gas")
		{
			gasStates++;
			if (st.Gascan != null && st.Gascan.IsValid())
				claimed[st.Gascan.GetEntityIndex()] <- true;
		}
	}

	local humanCount = surv.activeHumans.len();
	local maxFetchers = botCount;
	if (humanCount > 0)
		maxFetchers = (botCount > 1) ? (botCount - 1) : 1;
	if (maxFetchers < 1)
		maxFetchers = 1;
	if (maxFetchers > botCount)
		maxFetchers = botCount;

	if (gasStates >= maxFetchers)
		return;

	local setup = ::BotBrain.FindGasSetup(surv);
	if (setup == null)
		return;

	local humanNear = false;
	local anyNear = false;
	foreach (p in surv.active)
	{
		local d = ::BotBrain.Dist3D(p.GetOrigin(), setup.NavPos);
		if (d <= ::BotBrain.GasActivationRadius)
		{
			anyNear = true;
			local bot = false;
			try { bot = IsPlayerABot(p); } catch (e) { bot = false; }
			if (!bot)
				humanNear = true;
		}
	}
	if (humanCount > 0)
	{
		if (!humanNear)
			return;
	}
	else
	{
		if (!anyNear)
			return;
	}

	// Don't start fetching gas cans until the human has actually started on
	// the gas objective. This prevents bots from taking the gas job (and
	// running ahead of the player) just because the target happens to be close.
	if (humanCount == 0)
	{
		::BotBrain.GasAssistUnlocked = true;
	}
	else if (!::BotBrain.GasAssistUnlocked)
	{
		local unlocked = false;
		foreach (p in surv.activeHumans)
		{
			if (::BotBrain.HasItem(p, "weapon_gascan") != null)
			{
				unlocked = true;
				break;
			}
		}
		if (!unlocked)
		{
			local sc = ::BotBrain.GetScavengeScore();
			if (sc != null && sc.Score > 0)
				unlocked = true;
		}
		if (!unlocked && setup.Target != null && setup.Target.IsValid())
		{
			local uo = null;
			try { uo = NetProps.GetPropEntity(setup.Target, "m_useActionOwner"); } catch (e) { uo = null; }
			if (uo != null && uo.IsValid() && uo.IsSurvivor())
			{
				local uoBot = false;
				try { uoBot = IsPlayerABot(uo); } catch (e) { uoBot = false; }
				if (!uoBot)
					unlocked = true;
			}
		}
		if (!unlocked)
			return;
		::BotBrain.GasAssistUnlocked = true;
	}

	// Expire gascan blacklist entries.
	local badKeys = [];
	foreach (idx, until in ::BotBrain.GasBlacklist)
	{
		if (now >= until)
			badKeys.append(idx);
	}
	foreach (idx in badKeys)
		delete ::BotBrain.GasBlacklist[idx];

	local humanOrigins = ::BotBrain.ActiveHumanOrigins;

	while (gasStates < maxFetchers)
	{
		local candidates = [];
		foreach (p in surv.activeBots)
		{
			if (!::BotBrain.IsIdleBot(p))
				continue;
			if (humanOrigins.len() > 0 &&
				!::BotBrain.IsNearAny(humanOrigins, p.GetOrigin(), ::BotBrain.GasFetcherPlayerRadius))
				continue;
			local pidx = p.GetEntityIndex();
			if (pidx in ::BotBrain.Busy)
				continue;
			if (pidx in ::BotBrain.NextGasAllowed && now < ::BotBrain.NextGasAllowed[pidx])
				continue;
			candidates.append(p);
		}
		if (candidates.len() == 0)
			break;

		local bestBot = null;
		local bestGas = null;
		local bestD = 1000000000.0;

		foreach (p in candidates)
		{
			local gas = null;
			while ((gas = Entities.FindByClassname(gas, "weapon_gascan")) != null)
			{
				if (!gas.IsValid())
					continue;
				if (gas.GetOwnerEntity() != null || gas.GetMoveParent() != null)
					continue;

				if (humanOrigins.len() > 0 &&
					!::BotBrain.IsNearAny(humanOrigins, gas.GetOrigin(), ::BotBrain.GasCanPlayerRadius))
					continue;

				local gidx = gas.GetEntityIndex();
				if (gidx in claimed)
					continue;
				if (gidx in ::BotBrain.GasBlacklist)
					continue;

				local d = ::BotBrain.Dist3D(p.GetOrigin(), gas.GetOrigin());
				if (d < bestD)
				{
					bestD = d;
					bestBot = p;
					bestGas = gas;
				}
			}
		}

		if (bestBot == null || bestGas == null)
			break;

		// Mark the can before StartGas so a second iteration cannot choose it.
		claimed[bestGas.GetEntityIndex()] <- true;
		if (!::BotBrain.StartGas(bestBot, bestGas, setup.Target, setup.NavPos, now))
			break;
		gasStates++;
	}
};

::BotBrain.ProcessGas <- function (st, now)
{
	local bot = st.Bot;

	if (!::BotBrain.IsStateBotValid(st))
	{
		::BotBrain.EndBusy(st, true);
		return;
	}

	if (bot.IsIncapacitated() || bot.IsHangingFromLedge() || bot.IsDominatedBySpecialInfected())
	{
		::BotBrain.EndBusy(st, true);
		return;
	}

	if (st.Target == null || !st.Target.IsValid())
	{
		::BotBrain.EndBusy(st, true);
		return;
	}

	local carriedCan = st.Gascan;
	local carrying = false;
	if (carriedCan != null && carriedCan.IsValid())
	{
		try { carrying = (carriedCan.GetOwnerEntity() == bot || carriedCan.GetMoveParent() == bot); } catch (e) { carrying = false; }
	}

	// Any damage cancels the current gas task. If a can is being carried,
	// EndBusy(true) drops it; otherwise the bot is freed to fight back.
	if (st.Idx in ::BotBrain.LastBotHurtAt &&
		(now - ::BotBrain.LastBotHurtAt[st.Idx]) <= ::BotBrain.GasHurtWindow &&
		!(carrying && !::BotBrain.GasDropOnHurt))
	{
		local reason = carrying ? "dropped can after being attacked" : "stopped after being attacked";
		::BotBrain.Log("gas: " + reason + " (" + bot.GetPlayerName() + ")");
		::BotBrain.NextGasAllowed[st.Idx] <- now + ::BotBrain.GasDropCooldown;
		if (carriedCan != null && carriedCan.IsValid())
		{
			try
			{
				::BotBrain.GasBlacklist[carriedCan.GetEntityIndex()] <-
					now + (carrying ? ::BotBrain.GasDropBlacklistTime : 2.0);
			}
			catch (e) {}
		}
		::BotBrain.EndBusy(st, true);
		return;
	}

	// While still walking to a can, keep the player nearby; don't chase it
	// across the map if the player has moved on.
	if ((st.Phase == "to_gas" || st.Phase == "pick") && !carrying &&
		::BotBrain.ActiveHumanOrigins.len() > 0 &&
		carriedCan != null && carriedCan.IsValid())
	{
		local humans = ::BotBrain.ActiveHumanOrigins;
		local canNear = ::BotBrain.IsNearAny(humans, carriedCan.GetOrigin(),
			::BotBrain.GasCanPlayerRadius + ::BotBrain.GasFetchAbortMargin);
		local botNear = ::BotBrain.IsNearAny(humans, bot.GetOrigin(),
			::BotBrain.GasFetcherPlayerRadius + ::BotBrain.GasFetchAbortMargin);
		if (!canNear || !botNear)
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 2.5;
			try { ::BotBrain.GasBlacklist[carriedCan.GetEntityIndex()] <- now + 2.0; } catch (e) {}
			::BotBrain.Log("gas: aborting fetch, player moved away (" + bot.GetPlayerName() + ")");
			::BotBrain.EndBusy(st, false);
			return;
		}
	}

	if (st.Phase == "to_gas")
	{
		local gas = st.Gascan;
		if (gas == null || !gas.IsValid())
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (gas.GetOwnerEntity() == bot)
		{
			st.Phase = "carry";
			st.PhaseStart = now;
			st.LastCmd = 0.0;
			st.LastPos = bot.GetOrigin();
			st.LastMoveAt = now;
			return;
		}

		if (gas.GetOwnerEntity() != null)
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (::BotBrain.Dist3D(bot.GetOrigin(), gas.GetOrigin()) <= 85.0)
		{
			st.Phase = "pick";
			st.PickStart = now;
			st.PhaseStart = now;
			::BotBrain.SetStateFrozen(st, true);
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
			::BotBrain.AimAt(bot, gas.GetOrigin() + Vector(0, 0, 20));
			return;
		}

		if (!::BotBrain.GasProgressOK(st, bot, now))
		{
			::BotBrain.BlacklistGas(gas, now);
			::BotBrain.NextGasAllowed[st.Idx] <- now + 2.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		if ((now - st.LastCmd) >= 1.0 || st.LastCmd == 0.0)
		{
			try
			{
				CommandABot({ cmd = 1, pos = gas.GetOrigin(), bot = bot });
				st.LastCmd = now;
			}
			catch (e) { ::BotBrain.ErrorOnce("gas_cmd", e); }
		}
		return;
	}

	if (st.Phase == "pick")
	{
		local gas = st.Gascan;
		if (gas == null || !gas.IsValid())
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		::BotBrain.SetStateFrozen(st, true);
		::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
		::BotBrain.AimAt(bot, gas.GetOrigin() + Vector(0, 0, 20));

		if (gas.GetOwnerEntity() == bot || gas.GetMoveParent() == bot)
		{
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, false);
			::BotBrain.SetStateFrozen(st, false);
			st.Phase = "carry";
			st.PhaseStart = now;
			st.LastCmd = 0.0;
			st.LastPos = bot.GetOrigin();
			st.LastMoveAt = now;
			::BotBrain.Log("gas: picked up by " + bot.GetPlayerName());
			return;
		}

		if ((now - st.PickStart) > 1.1)
		{
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, false);
			::BotBrain.SetStateFrozen(st, false);
			::BotBrain.NextGasAllowed[st.Idx] <- now + 2.0;
			::BotBrain.EndBusy(st, false);
			return;
		}
		return;
	}

	if (st.Phase == "carry")
	{
		local gas = st.Gascan;
		if (gas == null || !gas.IsValid() || gas.GetOwnerEntity() != bot)
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 2.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		local humans = ::BotBrain.ActiveHumanOrigins;
		if (humans.len() == 0 ||
			::BotBrain.IsNearAny(humans, st.NavPos, ::BotBrain.GasDeliverPlayerRadius))
		{
			st.Phase = "to_target";
			st.PhaseStart = now;
			st.LastCmd = 0.0;
			st.LastPos = bot.GetOrigin();
			st.LastMoveAt = now;
			try
			{
				CommandABot({ cmd = 1, pos = st.NavPos, bot = bot });
				st.LastCmd = now;
			}
			catch (e) {}
			return;
		}

		// Stay with the player while carrying the can. Don't deliver until the
		// player is near the gas target.
		local humanPos = ::BotBrain.GetNearestHumanOrigin(bot.GetOrigin());
		if (humanPos != null &&
			(st.LastCmd == 0.0 || (now - st.LastCmd) >= ::BotBrain.GasCarryCommandInterval))
		{
			try
			{
				CommandABot({ cmd = 1, pos = humanPos, bot = bot });
				st.LastCmd = now;
			}
			catch (e) { ::BotBrain.ErrorOnce("gas_carry_cmd", e); }
		}
		return;
	}

	if (st.Phase == "to_target")
	{
		local gas = st.Gascan;
		if (gas == null || !gas.IsValid() || gas.GetOwnerEntity() != bot)
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 3.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		local d2 = ::BotBrain.Dist2D(bot.GetOrigin(), st.NavPos);
		local dz = fabs(bot.GetOrigin().z - st.NavPos.z);
		if (d2 <= 35.0 && dz < 120.0)
		{
			st.Phase = "wait_target";
			st.WaitStart = now;
			::BotBrain.SetStateFrozen(st, true);
			try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
			return;
		}

		if (!::BotBrain.GasProgressOK(st, bot, now))
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 4.0;
			::BotBrain.EndBusy(st, true);
			return;
		}

		if ((now - st.LastCmd) >= 1.0 || st.LastCmd == 0.0)
		{
			try
			{
				CommandABot({ cmd = 1, pos = st.NavPos, bot = bot });
				st.LastCmd = now;
			}
			catch (e) { ::BotBrain.ErrorOnce("gas_cmd", e); }
		}
		return;
	}

	if (st.Phase == "wait_target")
	{
		local gas = st.Gascan;
		if (gas == null || !gas.IsValid() || gas.GetOwnerEntity() != bot)
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 2.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		::BotBrain.SetStateFrozen(st, true);

		local free = true;
		local uo = null;
		try { uo = NetProps.GetPropEntity(st.Target, "m_useActionOwner"); } catch (e) { uo = null; }
		if (uo != null)
			free = false;
		if (::BotBrain.GasPouringIdx != -1 && ::BotBrain.GasPouringIdx != st.Idx)
			free = false;

		if (free)
		{
			::BotBrain.GasPouringIdx = st.Idx;
			st.Phase = "pour";
			st.PourStart = now;
			::BotBrain.AimAt(bot, st.Target.GetOrigin() + Vector(0, 0, 32));
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
			::BotBrain.Log("gas: pour start by " + bot.GetPlayerName());
			return;
		}

		if ((now - st.WaitStart) > ::BotBrain.GasWaitTargetTimeout)
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 3.0;
			::BotBrain.EndBusy(st, true);
		}
		return;
	}

	if (st.Phase == "pour")
	{
		local gas = st.Gascan;
		if (gas == null || !gas.IsValid())
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 0.6;
			::BotBrain.Log("gas: pour complete by " + bot.GetPlayerName());
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (gas.GetOwnerEntity() != bot)
		{
			// Dropped/removed before the game consumed it.
			::BotBrain.NextGasAllowed[st.Idx] <- now + 2.0;
			::BotBrain.EndBusy(st, false);
			return;
		}

		::BotBrain.SetStateFrozen(st, true);
		::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
		::BotBrain.AimAt(bot, st.Target.GetOrigin() + Vector(0, 0, 32));

		if ((now - st.PourStart) > 6.0)
		{
			::BotBrain.NextGasAllowed[st.Idx] <- now + 3.0;
			::BotBrain.EndBusy(st, true);
		}
		return;
	}

	::BotBrain.EndBusy(st, false);
};

// ---------------------------------------------------------------------------
// Pipe bomb avoidance
// ---------------------------------------------------------------------------

::BotBrain.FindNonDoomedCommon <- function (bot, bombs, maxRange)
{
	local origin = bot.GetOrigin();
	local eye = bot.EyePosition();
	local best = null;
	local bestD = 1000000000.0;

	local e = null;
	while ((e = Entities.FindByClassnameWithin(e, "infected", origin, maxRange)) != null)
	{
		if (!e.IsValid())
			continue;

		local life = 0;
		try { life = NetProps.GetPropInt(e, "m_lifeState"); } catch (err) { life = 0; }
		if (life != 0)
			continue;

		local pos = e.GetOrigin();
		if (::BotBrain.IsDoomedByBombs(pos, bombs))
			continue;

		local d = ::BotBrain.Dist3D(origin, pos);
		if (d >= bestD)
			continue;

		// Prefer a target with a clear line of fire. A different infected in
		// front of this one is left for its own evaluation.
		if (::BotBrain.TraceMask != 0)
		{
			local tr = {
				start = eye,
				end = pos + Vector(0, 0, 35),
				ignore = bot,
				mask = ::BotBrain.TraceMask
			};
			TraceLine(tr);
			if (tr.hit)
			{
				local hit = tr.enthit;
				if (hit == null || !hit.IsValid() || hit != e)
					continue;
			}
		}

		best = e;
		bestD = d;
	}
	return best;
};

::BotBrain.IssueRedirectAttack <- function (bot, target, now)
{
	local idx = bot.GetEntityIndex();
	local rec = null;
	if (idx in ::BotBrain.RedirectTargets)
		rec = ::BotBrain.RedirectTargets[idx];

	if (rec != null && rec.Target == target && (now - rec.IssuedAt) < 0.75)
		return;

	local targetChanged = (rec == null || rec.Target != target);
	try
	{
		CommandABot({ cmd = 0, target = target, bot = bot });
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("redirect_cmd", e);
	}

	if (rec == null)
		rec = { Bot = bot, Target = target, IssuedAt = now };
	else
	{
		rec.Bot = bot;
		rec.Target = target;
		rec.IssuedAt = now;
	}
	::BotBrain.RedirectTargets[idx] <- rec;

	if (targetChanged)
	{
		::BotBrain.Log("redirect: " + bot.GetPlayerName() +
			" switching to a non-doomed common");
	}
};

::BotBrain.ChooseReloadDefenseClass <- function (bot, activeCls)
{
	if (activeCls != "weapon_melee" && ::BotBrain.HasItem(bot, "weapon_melee") != null)
		return "weapon_melee";
	if (activeCls != "weapon_chainsaw" && ::BotBrain.HasItem(bot, "weapon_chainsaw") != null)
		return "weapon_chainsaw";
	if (activeCls != "weapon_pistol" && ::BotBrain.HasItem(bot, "weapon_pistol") != null)
		return "weapon_pistol";
	if (activeCls != "weapon_pistol_magnum" && ::BotBrain.HasItem(bot, "weapon_pistol_magnum") != null)
		return "weapon_pistol_magnum";
	return "";
};

// Track bot health/hurt timestamps for the item tasks. When VanillaAIMode is
// off, also switch a bot to its secondary if its primary is reloading and it
// takes damage.
::BotBrain.UpdateReloadDefense <- function (surv, now)
{
	if (surv == null)
		return;

	local activeMap = {};
	foreach (b in surv.activeBots)
	{
		if (b != null && b.IsValid())
			activeMap[b.GetEntityIndex()] <- true;
	}

	local stale = [];
	foreach (idx, h in ::BotBrain.LastBotHealth)
	{
		if (!(idx in activeMap))
			stale.append(idx);
	}
	foreach (idx in stale)
	{
		if (idx in ::BotBrain.LastBotHealth)
			delete ::BotBrain.LastBotHealth[idx];
		if (idx in ::BotBrain.LastBotHurtAt)
			delete ::BotBrain.LastBotHurtAt[idx];
		if (idx in ::BotBrain.NextReloadDefenseAllowed)
			delete ::BotBrain.NextReloadDefenseAllowed[idx];
	}

	foreach (b in surv.activeBots)
	{
		if (b == null || !b.IsValid())
			continue;

		local idx = b.GetEntityIndex();
		local health = ::BotBrain.GetTotalHealth(b);
		local hadHealth = false;
		local prevHealth = 0.0;
		if (idx in ::BotBrain.LastBotHealth)
		{
			hadHealth = true;
			prevHealth = ::BotBrain.LastBotHealth[idx];
		}
		::BotBrain.LastBotHealth[idx] <- health;

		if (hadHealth && (prevHealth - health) > ::BotBrain.ReloadDefenseHealthDrop)
			::BotBrain.LastBotHurtAt[idx] <- now;

		if (::BotBrain.VanillaAIMode)
			continue;

		if (!(idx in ::BotBrain.LastBotHurtAt))
			continue;
		if ((now - ::BotBrain.LastBotHurtAt[idx]) > ::BotBrain.ReloadDefenseHurtWindow)
			continue;

		if (idx in ::BotBrain.Busy)
			continue;
		if (b.IsDead() || b.IsIncapacitated() || b.IsHangingFromLedge() || b.IsDominatedBySpecialInfected())
			continue;
		if (::BotBrain.IsFrozen(b))
			continue;
		if (idx in ::BotBrain.NextReloadDefenseAllowed && now < ::BotBrain.NextReloadDefenseAllowed[idx])
			continue;

		local w = b.GetActiveWeapon();
		if (w == null || !w.IsValid())
			continue;

		local reloading = false;
		try { reloading = (NetProps.GetPropInt(w, "m_bInReload") != 0); } catch (e) { reloading = false; }
		if (!reloading)
			continue;

		local activeCls = w.GetClassname();
		local defense = ::BotBrain.ChooseReloadDefenseClass(b, activeCls);
		if (defense == "")
			continue;

		::BotBrain.NextReloadDefenseAllowed[idx] <- now + ::BotBrain.ReloadDefenseCooldown;
		if (::BotBrain.TrySwitchItem(b, defense))
			::BotBrain.Log("reload-defense: " + b.GetPlayerName() + " " + activeCls + " -> " + defense);
		else
			::BotBrain.Log("reload-defense: " + b.GetPlayerName() + " failed " + activeCls + " -> " + defense);
	}
};

// Nearest non-Tank infected around a bot. Special infected and plain commons
// are included because the request is to clear whatever is actually attacking
// the bot before turning focus back to a Tank.
::BotBrain.FindNearbyTankThreat <- function (bot, tank, radius, bombs)
{
	if (bot == null || tank == null || !tank.IsValid())
		return null;

	local origin = bot.GetOrigin();
	local tankIdx = tank.GetEntityIndex();
	local best = null;
	local bestD = 1000000000.0;
	local e = null;

	while ((e = Entities.FindByClassnameWithin(e, "infected", origin, radius)) != null)
	{
		if (e == null || !e.IsValid())
			continue;
		local life = 0;
		try { life = NetProps.GetPropInt(e, "m_lifeState"); } catch (err) { life = 0; }
		if (life != 0)
			continue;
		if (bombs != null && bombs.len() > 0 && ::BotBrain.IsDoomedByBombs(e.GetOrigin(), bombs))
			continue;
		local d = ::BotBrain.Dist3D(origin, e.GetOrigin());
		if (d < bestD)
		{
			bestD = d;
			best = e;
		}
	}

	e = null;
	while ((e = Entities.FindByClassnameWithin(e, "player", origin, radius)) != null)
	{
		if (e == null || !e.IsValid())
			continue;
		if (e.GetEntityIndex() == tankIdx)
			continue;
		local isSurv = false;
		try { isSurv = e.IsSurvivor(); } catch (err) { isSurv = true; }
		if (isSurv)
			continue;
		local dead = true;
		try { dead = e.IsDead(); } catch (err) { dead = true; }
		if (dead)
			continue;
		local zt = -1;
		try { zt = e.GetZombieType(); } catch (err) { zt = -1; }
		if (zt == 8)
			continue;
		local d = ::BotBrain.Dist3D(origin, e.GetOrigin());
		if (d < bestD)
		{
			bestD = d;
			best = e;
		}
	}

	return best;
};

// Tank handling:
//  - back away when a Tank is close (direct nav move, native retreat fallback)
//  - focus-fire the Tank when no non-Tank infected is close
//  - clear nearby commons/specials first
//  - cancel loot/heal/gas tasks that would otherwise freeze the bot
::BotBrain.UpdateTankBehavior <- function (surv, now)
{
	local tanks = ::BotBrain.CollectTanks();
	local active = {};
	foreach (b in surv.activeBots)
	{
		if (b != null && b.IsValid())
			active[b.GetEntityIndex()] <- b;
	}

	local stale = [];
	foreach (idx, rec in ::BotBrain.TankOverrides)
	{
		local b = rec.Bot;
		if (b == null || !b.IsValid() || !(idx in active))
			stale.append(idx);
	}
	foreach (idx in stale)
		delete ::BotBrain.TankOverrides[idx];

	if (tanks.len() == 0)
	{
		local keys = [];
		foreach (idx, rec in ::BotBrain.TankOverrides)
			keys.append(idx);
		foreach (idx in keys)
		{
			local rec = ::BotBrain.TankOverrides[idx];
			local b = (rec != null) ? rec.Bot : null;
			if (b != null && b.IsValid() && !(idx in ::BotBrain.Busy) &&
				!(idx in ::BotBrain.RetreatFromBomb) && !(idx in ::BotBrain.RedirectTargets))
			{
				try { CommandABot({ cmd = 3, bot = b }); } catch (e) {}
			}
			delete ::BotBrain.TankOverrides[idx];
		}
		::BotBrain.TankOverrides = {};
		return;
	}

	local bombs = [];
	try { bombs = ::BotBrain.CollectPipeBombs(); } catch (e) { bombs = []; }
	local handled = {};

	foreach (b in surv.activeBots)
	{
		if (b == null || !b.IsValid())
			continue;
		local idx = b.GetEntityIndex();

		// Higher-priority systems own movement and target selection.
		if ((idx in ::BotBrain.RetreatFromBomb) || (idx in ::BotBrain.RedirectTargets))
		{
			if (idx in ::BotBrain.TankOverrides)
				delete ::BotBrain.TankOverrides[idx];
			continue;
		}

		local tank = null;
		local tankDist = 1000000000.0;
		foreach (t in tanks)
		{
			if (t == null || !t.IsValid())
				continue;
			local d = ::BotBrain.Dist3D(b.GetOrigin(), t.GetOrigin());
			if (d < tankDist)
			{
				tankDist = d;
				tank = t;
			}
		}
		if (tank == null || tankDist > ::BotBrain.TankAwarenessRange)
			continue;

		if (idx in ::BotBrain.Busy)
		{
			local st = ::BotBrain.Busy[idx];
			local canCancel = (tankDist <= ::BotBrain.TankBusyCancelRadius && st != null &&
				(st.Mode == "pickup" || st.Mode == "gas" || st.Mode == "heal"));
			if (!canCancel)
			{
				if (idx in ::BotBrain.TankOverrides)
					delete ::BotBrain.TankOverrides[idx];
				continue;
			}
			try { ::BotBrain.EndBusy(st, st.Mode == "gas"); } catch (e) {}
		}

		local blocked = false;
		try
		{
			if (b.IsDead() || b.IsIncapacitated() || b.IsHangingFromLedge() ||
				b.IsDominatedBySpecialInfected() || ::BotBrain.IsFrozen(b) || b.IsStaggering())
				blocked = true;
		}
		catch (e) { blocked = true; }
		if (blocked)
			continue;

		local rec = null;
		if (idx in ::BotBrain.TankOverrides)
			rec = ::BotBrain.TankOverrides[idx];
		local oldMode = (rec != null) ? rec.Mode : "";
		local oldTarget = (rec != null) ? rec.Target : null;

		local dist = ::BotBrain.Dist3D(b.GetOrigin(), tank.GetOrigin());
		local retreat = false;
		if (dist <= ::BotBrain.TankRetreatStart)
			retreat = true;
		else if (oldMode == "retreat" && dist < ::BotBrain.TankRetreatStop)
			retreat = true;

		local add = ::BotBrain.FindNearbyTankThreat(b, tank, ::BotBrain.TankAddPriorityRadius, bombs);

		// Nearby commons/specials are cleared first unless the Tank is already
		// in melee range. That was the explicit target priority requested.
		if (add != null && dist > ::BotBrain.TankEmergencyRetreatDistance)
			retreat = false;

		// Do not run forever in a dead end while the Tank kills the team. After
		// a short retreat burst, or when the path is clearly stuck, force a
		// firing window even if the Tank is still close; once that window ends
		// the normal retreat condition resumes.
		if (rec != null && retreat && rec.Mode == "retreat" &&
			((now - rec.ModeStartedAt) >= ::BotBrain.TankRetreatMaxTime ||
			 (now - rec.ProgressAt) >= ::BotBrain.TankRetreatStuckTime))
		{
			rec.AttackBurstUntil = now + ::BotBrain.TankAttackBurstTime;
			rec.ModeStartedAt = now;
		}
		if (rec != null && rec.AttackBurstUntil > now)
			retreat = false;

		local mode = "focus";
		local target = tank;
		if (retreat)
		{
			mode = "retreat";
			target = null;
		}
		else if (add != null)
		{
			mode = "adds";
			target = add;
		}

		if (rec == null || rec.Tank != tank)
		{
			rec = {
				Bot = b,
				Tank = tank,
				ThreatPos = tank.GetOrigin(),
				Mode = "",
				Target = null,
				FleePos = null,
				UseNativeRetreat = false,
				IssuedAt = 0.0,
				ProgressPos = b.GetOrigin(),
				ProgressAt = now,
				ModeStartedAt = now,
				AttackBurstUntil = 0.0
			};
			::BotBrain.TankOverrides[idx] <- rec;
		}
		rec.Bot = b;
		rec.Tank = tank;

		local modeChanged = (rec.Mode != mode);
		if (modeChanged)
		{
			rec.Mode = mode;
			rec.IssuedAt = 0.0;
			rec.FleePos = null;
			rec.UseNativeRetreat = false;
			rec.ProgressPos = b.GetOrigin();
			rec.ProgressAt = now;
			rec.ModeStartedAt = now;
			if (mode == "retreat")
				rec.AttackBurstUntil = 0.0;
			if (mode == "retreat")
				::BotBrain.Log("tank: " + b.GetPlayerName() + " retreating from Tank");
			else if (mode == "adds")
				::BotBrain.Log("tank: " + b.GetPlayerName() + " clearing nearby infected");
			else
				::BotBrain.Log("tank: " + b.GetPlayerName() + " focusing Tank");
		}

		if (mode == "retreat")
		{
			local tankPos = tank.GetOrigin();
			if (rec.FleePos == null || ::BotBrain.Dist3D(rec.ThreatPos, tankPos) > 40.0)
			{
				rec.ThreatPos = tankPos;
				rec.FleePos = ::BotBrain.FindSafeRetreatPoint(b, tankPos,
					::BotBrain.TankRetreatStop + 80.0, ::BotBrain.ActiveHumanOrigins);
				rec.UseNativeRetreat = false;
				rec.IssuedAt = 0.0;
				rec.ProgressPos = b.GetOrigin();
				rec.ProgressAt = now;
			}

			local origin = b.GetOrigin();
			if (::BotBrain.Dist3D(origin, rec.ProgressPos) >= ::BotBrain.BombEscapeProgressDistance)
			{
				rec.ProgressPos = origin;
				rec.ProgressAt = now;
			}
			else if ((now - rec.ProgressAt) >= ::BotBrain.BombEscapeProgressTime)
			{
				if (!rec.UseNativeRetreat)
				{
					rec.UseNativeRetreat = true;
					rec.IssuedAt = 0.0;
				}
				else
				{
					rec.FleePos = ::BotBrain.FindSafeRetreatPoint(b, tankPos,
						::BotBrain.TankRetreatStop + 80.0, ::BotBrain.ActiveHumanOrigins);
					rec.UseNativeRetreat = false;
					rec.IssuedAt = 0.0;
				}
				rec.ProgressPos = origin;
				rec.ProgressAt = now;
			}

			if (rec.IssuedAt == 0.0 || (now - rec.IssuedAt) >= ::BotBrain.TankRetreatInterval)
			{
				try
				{
					if (rec.UseNativeRetreat || rec.FleePos == null)
						CommandABot({ cmd = 2, target = tank, bot = b });
					else
						CommandABot({ cmd = 1, pos = rec.FleePos, bot = b });
				}
				catch (e) { ::BotBrain.ErrorOnce("tank_retreat_cmd", e); }
				rec.IssuedAt = now;
			}
		}
		else
		{
			rec.Target = target;
			if (rec.IssuedAt == 0.0 || (now - rec.IssuedAt) >= ::BotBrain.TankCommandInterval ||
				oldTarget != target)
			{
				try { CommandABot({ cmd = 0, target = target, bot = b }); }
				catch (e) { ::BotBrain.ErrorOnce("tank_focus_cmd", e); }
				rec.IssuedAt = now;
			}
		}

		handled[idx] <- true;
	}

	// Release records for bots we did not handle this tick (Tank moved out of
	// awareness, bot died/busy, etc.). Do not reset commands owned by other
	// higher-priority systems.
	local dropKeys = [];
	foreach (idx, rec in ::BotBrain.TankOverrides)
	{
		if (!(idx in handled))
			dropKeys.append(idx);
	}
	foreach (idx in dropKeys)
	{
		local rec = ::BotBrain.TankOverrides[idx];
		local b = (rec != null) ? rec.Bot : null;
		if (b != null && b.IsValid() && !(idx in ::BotBrain.Busy) &&
			!(idx in ::BotBrain.RetreatFromBomb) && !(idx in ::BotBrain.RedirectTargets))
		{
			try { CommandABot({ cmd = 3, bot = b }); } catch (e) {}
		}
		delete ::BotBrain.TankOverrides[idx];
	}
};

::BotBrain.UpdatePipeBombEvasion <- function (surv, now)
{
	local bombs = ::BotBrain.CollectPipeBombs();

	local active = {};
	foreach (b in surv.activeBots)
	{
		if (b != null && b.IsValid())
			active[b.GetEntityIndex()] <- b;
	}

	// Release bots that can leave the danger area again.
	local clearKeys = [];
	foreach (idx, rec in ::BotBrain.RetreatFromBomb)
	{
		local b = rec.Bot;
		if (b == null || !b.IsValid() || !(idx in active))
		{
			clearKeys.append(idx);
			continue;
		}
		if (idx in ::BotBrain.Busy)
			continue;

		local inDanger = false;
		foreach (bomb in bombs)
		{
			if (::BotBrain.Dist3D(b.GetOrigin(), bomb.Pos) <= bomb.Radius)
			{
				inDanger = true;
				break;
			}
		}

		if (!inDanger)
		{
			try { CommandABot({ cmd = 3, bot = b }); } catch (e) {}
			clearKeys.append(idx);
		}
	}
	foreach (idx in clearKeys)
		delete ::BotBrain.RetreatFromBomb[idx];

	if (bombs.len() == 0)
		return;

	foreach (b in surv.activeBots)
	{
		if (b == null || !b.IsValid())
			continue;

		local idx = b.GetEntityIndex();
		local threat = null;
		local nearest = 1000000000.0;
		foreach (bomb in bombs)
		{
			local d = ::BotBrain.Dist3D(b.GetOrigin(), bomb.Pos);
			if (d <= bomb.Radius && d < nearest)
			{
				nearest = d;
				threat = bomb;
			}
		}
		if (threat == null)
			continue;

		// A ticking pipe bomb overrides looting, healing, using and gas
		// carrying. Free the bot before trying to path it away.
		if (idx in ::BotBrain.Busy)
		{
			local st = ::BotBrain.Busy[idx];
			local dropGas = (st != null && st.Mode == "gas");
			try { ::BotBrain.EndBusy(st, dropGas); } catch (e) {}
		}

		if (b.IsDead() || b.IsIncapacitated() || b.IsHangingFromLedge() ||
			b.IsDominatedBySpecialInfected())
			continue;
		try { if (b.IsStaggering()) continue; } catch (e) {}

		// Lower-priority orders must not keep the bot in place.
		try { ::BotBrain.ClearFollowLeash(b); } catch (e) {}
		if (idx in ::BotBrain.RedirectTargets)
			delete ::BotBrain.RedirectTargets[idx];

		local rec = null;
		if (idx in ::BotBrain.RetreatFromBomb)
			rec = ::BotBrain.RetreatFromBomb[idx];

		local first = false;
		if (rec == null || rec.Bomb != threat.Ent)
		{
			first = true;
			rec = {
				Bot = b,
				Bomb = threat.Ent,
				FleePos = null,
				ThreatPos = threat.Pos,
				UseNativeRetreat = false,
				IssuedAt = 0.0,
				ProgressPos = b.GetOrigin(),
				ProgressAt = now
			};
			::BotBrain.RetreatFromBomb[idx] <- rec;
		}

		if (rec.FleePos == null || ::BotBrain.Dist3D(rec.ThreatPos, threat.Pos) > 40.0)
		{
			rec.ThreatPos = threat.Pos;
			rec.FleePos = ::BotBrain.FindSafeRetreatPoint(b, threat.Pos,
				threat.Radius + ::BotBrain.BombSafeMargin, ::BotBrain.ActiveHumanOrigins);
			rec.UseNativeRetreat = false;
			rec.IssuedAt = 0.0;
		}

		local origin = b.GetOrigin();
		if (::BotBrain.Dist3D(origin, rec.ProgressPos) >= ::BotBrain.BombEscapeProgressDistance)
		{
			rec.ProgressPos = origin;
			rec.ProgressAt = now;
		}
		else if ((now - rec.ProgressAt) >= ::BotBrain.BombEscapeProgressTime)
		{
			// Direct move is not making progress. Let the native retreat path
			// take over for a moment before trying a fresh nav point.
			if (!rec.UseNativeRetreat)
			{
				rec.UseNativeRetreat = true;
				rec.IssuedAt = 0.0;
			}
			else
			{
				rec.FleePos = ::BotBrain.FindSafeRetreatPoint(b, threat.Pos,
					threat.Radius + ::BotBrain.BombSafeMargin, ::BotBrain.ActiveHumanOrigins);
				rec.UseNativeRetreat = false;
				rec.IssuedAt = 0.0;
			}
			rec.ProgressPos = origin;
			rec.ProgressAt = now;
		}

		if ((now - rec.IssuedAt) >= ::BotBrain.BombEscapeReissueInterval || first)
		{
			try
			{
				if (rec.UseNativeRetreat || rec.FleePos == null)
					CommandABot({ cmd = 2, target = threat.Ent, bot = b });
				else
					CommandABot({ cmd = 1, pos = rec.FleePos, bot = b });
			}
			catch (e)
			{
				::BotBrain.ErrorOnce("bomb_retreat_cmd", e);
			}
			rec.IssuedAt = now;
			if (first)
			{
				local targetText = "native retreat";
				if (!rec.UseNativeRetreat && rec.FleePos != null)
					targetText = "nav " + rec.FleePos;
				::BotBrain.Log("evade: " + b.GetPlayerName() + " fleeing pipe bomb (" +
					targetText + ")");
			}
		}
	}
};

// Legacy pipe-bomb-only target redirect. UpdateAggressiveTargeting supersedes
// this manager whenever AggressiveTargetingEnabled is true (Tick then skips
// this function). It remains available for the old suppression path when
// aggressive targeting is disabled and VanillaAIMode is false.
::BotBrain.UpdateSuppression <- function (surv, now)
{
	local bombs = ::BotBrain.CollectPipeBombs();

	// Never leave attack button overrides behind. We only redirect a bot to a
	// better target; we do not freeze its fire button.
	::BotBrain.ClearAllSuppression();

	if (bombs.len() == 0)
	{
		local resetKeys = [];
		foreach (idx, rec in ::BotBrain.RedirectTargets)
		{
			local b = rec.Bot;
			if (b != null && b.IsValid() && !(idx in ::BotBrain.Busy) &&
				!(idx in ::BotBrain.RetreatFromBomb))
			{
				try { CommandABot({ cmd = 3, bot = b }); } catch (e) {}
			}
			resetKeys.append(idx);
		}
		foreach (idx in resetKeys)
			delete ::BotBrain.RedirectTargets[idx];
		return;
	}

	// Drop redirects whose target died or is itself inside the blast. Keep
	// clean redirects so the bot does not spend the whole bomb standing still.
	local resetKeys = [];
	foreach (idx, rec in ::BotBrain.RedirectTargets)
	{
		local b = rec.Bot;
		local keep = false;
		if (b != null && b.IsValid() && !(idx in ::BotBrain.Busy) &&
			!(idx in ::BotBrain.RetreatFromBomb) && rec.Target != null)
		{
			local target = rec.Target;
			try
			{
				if (target.IsValid() && target.GetClassname() == "infected")
				{
					local life = 0;
					try { life = NetProps.GetPropInt(target, "m_lifeState"); } catch (e) { life = 0; }
					if (life == 0 && !::BotBrain.IsDoomedByBombs(target.GetOrigin(), bombs))
						keep = true;
				}
			}
			catch (e) { keep = false; }
		}

		if (!keep)
		{
			if (b != null && b.IsValid() && !(idx in ::BotBrain.Busy) &&
				!(idx in ::BotBrain.RetreatFromBomb))
			{
				try { CommandABot({ cmd = 3, bot = b }); } catch (e) {}
			}
			resetKeys.append(idx);
		}
	}
	foreach (idx in resetKeys)
		delete ::BotBrain.RedirectTargets[idx];

	if (::BotBrain.TraceMask == 0)
		::BotBrain.RefreshTraceMask();

	foreach (bot in surv.activeBots)
	{
		local idx = bot.GetEntityIndex();
		if (idx in ::BotBrain.Busy)
			continue;
		if (idx in ::BotBrain.RetreatFromBomb)
			continue;
		if (!::BotBrain.IsIdleBot(bot))
			continue;

		// Keep a valid redirect order refreshed; otherwise another AI system or
		// a completed attack can leave the bot idle for the rest of the bomb.
		if (idx in ::BotBrain.RedirectTargets)
		{
			local rec = ::BotBrain.RedirectTargets[idx];
			if (rec != null && rec.Target != null)
				::BotBrain.IssueRedirectAttack(bot, rec.Target, now);
			continue;
		}

		local start = bot.EyePosition();
		local end = start + bot.EyeAngles().Forward().Scale(2000.0);
		local tr = {
			start = start,
			end = end,
			ignore = bot,
			mask = ::BotBrain.TraceMask
		};
		TraceLine(tr);

		if (!tr.hit)
			continue;
		local hit = tr.enthit;
		if (hit == null || !hit.IsValid())
			continue;
		if (hit.GetClassname() != "infected")
			continue;

		local life = 0;
		try { life = NetProps.GetPropInt(hit, "m_lifeState"); } catch (e) { life = 0; }
		if (life != 0)
			continue;

		local pos = hit.GetOrigin();
		if (!::BotBrain.IsDoomedByBombs(pos, bombs))
			continue;

		local target = ::BotBrain.FindNonDoomedCommon(bot, bombs, ::BotBrain.ThrowableRedirectRange);
		if (target == null)
		{
			// Do not lock the fire button. With no non-doomed target the bot
			// should keep fighting whatever the native AI chooses.
			continue;
		}

		::BotBrain.IssueRedirectAttack(bot, target, now);
	}
};

// ---------------------------------------------------------------------------
// Aggressive common-infected targeting (1.8.7)
// ---------------------------------------------------------------------------

// True while the bot is looking directly at a special infected, Tank or Witch.
// Those targets are handled by native high-priority combat (or the legacy tank
// manager) and must not be pulled away by an aggressive common target.
::BotBrain.IsAimingAtPriorityEnemy <- function (bot)
{
	local mask = ::BotBrain.TraceMask;
	if (mask == 0)
	{
		::BotBrain.RefreshTraceMask();
		mask = ::BotBrain.TraceMask;
	}
	if (mask == 0)
		return false;

	local eye = bot.EyePosition();
	local tr = {
		start = eye,
		end = eye + bot.EyeAngles().Forward().Scale(2000.0),
		ignore = bot,
		mask = mask
	};
	TraceLine(tr);
	if (!tr.hit)
		return false;

	local hit = tr.enthit;
	if (hit == null || !hit.IsValid())
		return false;

	local cls = hit.GetClassname();
	if (cls == "witch")
		return true;
	if (cls != "player")
		return false;

	local isSurv = false;
	try { isSurv = hit.IsSurvivor(); } catch (e) { isSurv = true; }
	if (isSurv)
		return false;

	local dead = false;
	try { dead = hit.IsDead(); } catch (e2) { dead = false; }
	return !dead;
};

// True while the bot is reviving/using something. Don't disturb native
// revive/defibrillator/use actions with a new attack target.
::BotBrain.IsHelpingOrUsing <- function (bot)
{
	local t = null;
	try { t = NetProps.GetPropEntity(bot, "m_reviveTarget"); } catch (e) { t = null; }
	if (t != null)
		return true;
	t = null;
	try { t = NetProps.GetPropEntity(bot, "m_useActionTarget"); } catch (e2) { t = null; }
	return t != null;
};

// Keep a current common target only while it is alive, in range, outside every
// pipe bomb's blast radius and still visible. This makes the manager follow the
// nearest visible common instead of shooting a wall after the target moves.
::BotBrain.IsAggressiveTargetUsable <- function (bot, target, bombs)
{
	if (bot == null || !bot.IsValid() || target == null || !target.IsValid())
		return false;

	local cls = "";
	try { cls = target.GetClassname(); } catch (e) { return false; }
	if (cls != "infected")
		return false;

	local life = 0;
	try { life = NetProps.GetPropInt(target, "m_lifeState"); } catch (e2) { life = 0; }
	if (life != 0)
		return false;

	local pos = target.GetOrigin();
	if (::BotBrain.Dist3D(bot.GetOrigin(), pos) > ::BotBrain.AggressiveTargetRange)
		return false;
	if (::BotBrain.IsDoomedByBombs(pos, bombs))
		return false;

	local mask = ::BotBrain.TraceMask;
	if (mask != 0)
	{
		local tr = {
			start = bot.EyePosition(),
			end = pos + Vector(0, 0, 35),
			ignore = bot,
			mask = mask
		};
		TraceLine(tr);
		if (tr.hit)
		{
			local hit = tr.enthit;
			if (hit == null || !hit.IsValid() || hit != target)
				return false;
		}
	}
	return true;
};

::BotBrain.IssueAggressiveAttack <- function (bot, target, now)
{
	local idx = bot.GetEntityIndex();
	local rec = null;
	if (idx in ::BotBrain.AggressiveTargets)
		rec = ::BotBrain.AggressiveTargets[idx];

	// Refresh the same target occasionally so a completed action does not leave
	// the native AI idle for the rest of the engagement.
	if (rec != null && rec.Target == target &&
		(now - rec.IssuedAt) < ::BotBrain.AggressiveTargetRefreshInterval)
		return;

	local targetChanged = (rec == null || rec.Target != target);
	try
	{
		CommandABot({ cmd = 0, target = target, bot = bot });
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("aggressive_cmd", e);
	}

	if (rec == null)
		rec = { Bot = bot, Target = target, IssuedAt = now };
	else
	{
		rec.Bot = bot;
		rec.Target = target;
		rec.IssuedAt = now;
	}
	::BotBrain.AggressiveTargets[idx] <- rec;

	if (targetChanged)
		::BotBrain.Log("aggressive: " + bot.GetPlayerName() +
			" engaging a non-doomed common");
};

::BotBrain.ReleaseAggressiveTarget <- function (bot, canReset)
{
	if (bot == null || !bot.IsValid())
		return;
	local idx = bot.GetEntityIndex();
	if (!(idx in ::BotBrain.AggressiveTargets))
		return;

	delete ::BotBrain.AggressiveTargets[idx];
	if (canReset)
	{
		try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
	}
};

::BotBrain.UpdateAggressiveTargeting <- function (surv, now)
{
	if (surv == null)
		return;

	local bombs = [];
	try { bombs = ::BotBrain.CollectPipeBombs(); } catch (e) { bombs = []; }
	if (::BotBrain.TraceMask == 0)
		::BotBrain.RefreshTraceMask();

	local active = {};
	foreach (b in surv.activeBots)
	{
		if (b != null && b.IsValid())
			active[b.GetEntityIndex()] <- b;
	}

	local stale = [];
	foreach (idx, rec in ::BotBrain.AggressiveTargets)
	{
		if (!(idx in active))
			stale.append(idx);
	}
	foreach (idx in stale)
		delete ::BotBrain.AggressiveTargets[idx];

	foreach (bot in surv.activeBots)
	{
		if (bot == null || !bot.IsValid())
			continue;

		local idx = bot.GetEntityIndex();
		local rec = null;
		if (idx in ::BotBrain.AggressiveTargets)
			rec = ::BotBrain.AggressiveTargets[idx];

		local blocked = false;
		if (!::BotBrain.IsIdleBot(bot))
			blocked = true;
		if (blocked == false && (idx in ::BotBrain.RetreatFromBomb))
			blocked = true;
		if (blocked == false && (idx in ::BotBrain.TankOverrides))
			blocked = true;
		if (blocked == false && (idx in ::BotBrain.RedirectTargets))
			blocked = true;
		if (blocked == false && ::BotBrain.IsHelpingOrUsing(bot))
			blocked = true;
		if (blocked == false && ::BotBrain.IsAimingAtPriorityEnemy(bot))
			blocked = true;

		if (blocked)
		{
			if (rec != null)
			{
				// Do not clear another task's movement command. When a revival,
				// retreat or other override owns the bot, just drop our record.
				local canReset = !(idx in ::BotBrain.Busy) &&
					!(idx in ::BotBrain.RetreatFromBomb) &&
					!(idx in ::BotBrain.TankOverrides) &&
					!(idx in ::BotBrain.RedirectTargets) &&
					!::BotBrain.IsHelpingOrUsing(bot);
				::BotBrain.ReleaseAggressiveTarget(bot, canReset);
			}
			continue;
		}

		if (rec != null && ::BotBrain.IsAggressiveTargetUsable(bot, rec.Target, bombs))
		{
			::BotBrain.IssueAggressiveAttack(bot, rec.Target, now);
			continue;
		}

		local target = ::BotBrain.FindNonDoomedCommon(bot, bombs,
			::BotBrain.AggressiveTargetRange);
		if (target != null)
		{
			::BotBrain.IssueAggressiveAttack(bot, target, now);
			continue;
		}

		if (rec != null)
			::BotBrain.ReleaseAggressiveTarget(bot, true);
	}
};

// ---------------------------------------------------------------------------
// Manual marking (G wheel), world markers and manual orders
// ---------------------------------------------------------------------------

::BotBrain.AngleDeltaDeg <- function (a, b)
{
	local d = a - b;
	while (d > 180.0)
		d -= 360.0;
	while (d < -180.0)
		d += 360.0;
	return d;
};

::BotBrain.VecDot <- function (a, b)
{
	return a.x * b.x + a.y * b.y + a.z * b.z;
};

::BotBrain.NotifyPlayer <- function (player, text)
{
	if (text == null || text == "")
		return;
	if (player != null && player.IsValid() && !player.IsDead())
	{
		try { ClientPrint(player, 4, text); } catch (e) {}
	}
	::BotBrain.Log("notify: " + text);
};

::BotBrain.CreateBeamMarker <- function (pos, color)
{
	if (pos == null)
		return null;

	::BotBrain.MarkerCounter = ::BotBrain.MarkerCounter + 1;
	local markerPrefix = "bbmk_" + ::BotBrain.MarkerCounter;
	local start = null;
	local finish = null;
	local beam = null;
	try
	{
		start = SpawnEntityFromTable("info_target", {
			targetname = markerPrefix + "_s",
			origin = pos + Vector(0, 0, 30)
		});
		finish = SpawnEntityFromTable("info_target", {
			targetname = markerPrefix + "_e",
			origin = pos + Vector(0, 0, 280)
		});
	}
	catch (e) { ::BotBrain.ErrorOnce("marker_anchor", e); }

	if (start == null || finish == null)
	{
		::BotBrain.KillMarker({ Start = start, End = finish, Beam = null });
		return null;
	}

	try
	{
		beam = SpawnEntityFromTable("env_beam", {
			targetname = markerPrefix + "_b",
			LightningStart = markerPrefix + "_s",
			LightningEnd = markerPrefix + "_e",
			texture = "sprites/laserbeam",
			width = "3.0",
			boltwidth = "2.0",
			rendercolor = color,
			renderamt = "210",
			life = "0",
			noise = "0",
			spawnflags = "1"
		});
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("marker_beam", e);
		beam = null;
	}

	if (beam == null)
	{
		::BotBrain.KillMarker({ Start = start, End = finish, Beam = null });
		return null;
	}

	try { DoEntFire("!self", "TurnOn", "", 0, null, beam); } catch (e) {}
	return { Start = start, End = finish, Beam = beam, Pos = pos };
};

::BotBrain.MoveBeamMarker <- function (marker, pos)
{
	if (marker == null || pos == null)
		return;
	local s = marker.Start;
	local e = marker.End;
	if (s != null && s.IsValid())
	{
		try { s.SetOrigin(pos + Vector(0, 0, 30)); } catch (err) {}
	}
	if (e != null && e.IsValid())
	{
		try { e.SetOrigin(pos + Vector(0, 0, 280)); } catch (err) {}
	}
	marker.Pos = pos;
};

::BotBrain.KillMarker <- function (marker)
{
	if (marker == null)
		return;
	local ents = [marker.Beam, marker.End, marker.Start];
	foreach (ent in ents)
	{
		if (ent != null && ent.IsValid())
		{
			try { DoEntFire("!self", "Kill", "", 0, null, ent); } catch (e) {}
		}
	}
	marker.Beam = null;
	marker.End = null;
	marker.Start = null;
};

::BotBrain.FindNearestInfected <- function (origin, radius, excludeTank = true, losBot = null)
{
	local best = null;
	local bestD = 1000000000.0;
	local e = null;

	while ((e = Entities.FindByClassnameWithin(e, "infected", origin, radius)) != null)
	{
		if (e == null || !e.IsValid())
			continue;
		local life = 0;
		try { life = NetProps.GetPropInt(e, "m_lifeState"); } catch (err) { life = 0; }
		if (life != 0)
			continue;
		local d = ::BotBrain.Dist3D(origin, e.GetOrigin());
		if (losBot != null && d > 80.0 &&
			!::BotBrain.WheelHasLos(losBot, e, e.GetOrigin() + Vector(0, 0, 40)))
			continue;
		if (d < bestD)
		{
			bestD = d;
			best = e;
		}
	}

	e = null;
	while ((e = Entities.FindByClassnameWithin(e, "player", origin, radius)) != null)
	{
		if (e == null || !e.IsValid())
			continue;
		local isSurv = false;
		try { isSurv = e.IsSurvivor(); } catch (err) { isSurv = true; }
		if (isSurv)
			continue;
		local dead = true;
		try { dead = e.IsDead(); } catch (err) { dead = true; }
		if (dead)
			continue;
		local zt = -1;
		try { zt = e.GetZombieType(); } catch (err) { zt = -1; }
		if (excludeTank && zt == 8)
			continue;
		local d = ::BotBrain.Dist3D(origin, e.GetOrigin());
		if (losBot != null && d > 80.0 &&
			!::BotBrain.WheelHasLos(losBot, e, e.GetOrigin() + Vector(0, 0, 40)))
			continue;
		if (d < bestD)
		{
			bestD = d;
			best = e;
		}
	}
	return best;
};

// A point_prop_use_target is usually well above the survivor's feet (the car
// gas cap, generator valve, etc.). Prefer a nav area near the target's floor,
// not merely the nearest nav center in 3D (which can be the car roof or an
// upper walkway).
::BotBrain.FindGasTargetNav <- function (target)
{
	if (target == null || !target.IsValid())
		return null;
	local center = target.GetOrigin();
	local best = null;
	local bestScore = 1000000000.0;
	local radii = [0.0, 48.0, 84.0, 120.0, 156.0];

	for (local ri = 0; ri < radii.len(); ri++)
	{
		local radius = radii[ri];
		local count = (radius == 0.0) ? 1 : 16;
		for (local i = 0; i < count; i++)
		{
			local angle = (count == 1) ? 0.0 : (i * 6.28318530718 / count);
			local probe = Vector(center.x + cos(angle) * radius,
				center.y + sin(angle) * radius, center.z);
			local area = null;
			try
			{
				area = NavMesh.GetNavArea(probe, 120.0);
				if (area == null)
					area = NavMesh.GetNearestNavArea(probe, 220.0, true, true);
			}
			catch (e) { area = null; }
			if (area == null)
				continue;
			local p = null;
			try { p = area.GetCenter(); } catch (e2) { p = null; }
			if (p == null)
				continue;
			local flat = ::BotBrain.Dist2D(p, center);
			local dz = p.z - center.z;
			if (flat > 260.0 || dz > 48.0 || abs(dz) > 110.0)
				continue;
			local score = flat + abs(dz + 52.0) * 0.35;
			if (score < bestScore)
			{
				bestScore = score;
				best = p;
			}
		}
	}

	// Always include the direct nearest center as a fallback candidate.
	local nativeNav = ::BotBrain.GetNavPointNear(center, 400.0);
	if (nativeNav != null)
	{
		local flat = ::BotBrain.Dist2D(nativeNav, center);
		local dz = nativeNav.z - center.z;
		if (best == null || (flat <= 260.0 && dz <= 48.0 && abs(dz) <= 110.0 &&
			(flat + abs(dz + 52.0) * 0.35) < bestScore))
			best = nativeNav;
	}
	return best;
};

::BotBrain.FindNearestGasTarget <- function (pos)
{
	local best = null;
	local bestD = 1000000000.0;
	local t = null;
	while ((t = Entities.FindByClassname(t, "point_prop_use_target")) != null)
	{
		if (t == null || !t.IsValid())
			continue;
		local flags = 0;
		try { flags = NetProps.GetPropInt(t, "m_spawnflags"); } catch (e) { flags = 0; }
		if (flags != 1)
			continue;
		local nav = ::BotBrain.FindGasTargetNav(t);
		if (nav == null)
			continue;
		local d = ::BotBrain.Dist3D(t.GetOrigin(), pos);
		if (d < bestD)
		{
			bestD = d;
			best = { Target = t, NavPos = nav, Dist = d };
		}
	}
	return best;
};

::BotBrain.FindGasTargetNear <- function (pos, radius)
{
	local best = null;
	local bestD = 1000000000.0;
	local t = null;
	while ((t = Entities.FindByClassname(t, "point_prop_use_target")) != null)
	{
		if (t == null || !t.IsValid())
			continue;
		local flags = 0;
		try { flags = NetProps.GetPropInt(t, "m_spawnflags"); } catch (e) { flags = 0; }
		if (flags != 1)
			continue;
		local nav = ::BotBrain.FindGasTargetNav(t);
		if (nav == null)
			continue;
		local d = ::BotBrain.Dist3D(t.GetOrigin(), pos);
		if (d > radius || d >= bestD)
			continue;
		bestD = d;
		best = { Target = t, NavPos = nav, Dist = d };
	}
	return best;
};

// The nearest nav *center* to a use target is not necessarily a position the
// engine accepts for the pour use action. Build a short list of walkable floor
// points around the target, starting with points pulled toward the target along
// the known safe approach direction.
::BotBrain.AddGasPourCandidate <- function (positions, target, floorZ, angle, radius)
{
	if (target == null || !target.IsValid() || positions == null)
		return false;
	local center = target.GetOrigin();
	local raw = Vector(center.x + cos(angle) * radius, center.y + sin(angle) * radius, floorZ);

	foreach (p in positions)
	{
		if (::BotBrain.Dist2D(p, raw) < 8.0)
			return false;
	}

	local area = null;
	try { area = NavMesh.GetNavArea(raw + Vector(0, 0, 32), 80.0); } catch (e) { area = null; }
	if (area == null)
		return false;
	local areaCenter = null;
	try { areaCenter = area.GetCenter(); } catch (e2) { areaCenter = null; }
	if (areaCenter == null || abs(areaCenter.z - floorZ) > 96.0)
		return false;

	if (::BotBrain.TraceMask == 0)
		::BotBrain.RefreshTraceMask();
	local start = raw + Vector(0, 0, 58);
	local finish = target.GetOrigin();
	local tr = {
		start = start,
		end = finish,
		mask = ::BotBrain.TraceMask
	};
	TraceLine(tr);
	if (tr.hit && tr.pos != null)
	{
		local total = (finish - start).Length();
		local hitDist = (tr.pos - start).Length();
		if (total > 1.0 && hitDist < total * 0.70)
			return false;
	}

	positions.append(raw);
	return true;
};

::BotBrain.BuildGasPourPositions <- function (target, baseNav)
{
	local out = [];
	if (target == null || !target.IsValid() || baseNav == null)
		return out;

	local center = target.GetOrigin();
	local floorZ = baseNav.z;
	local baseAngle = atan2(baseNav.y - center.y, baseNav.x - center.x);
	local radii = [30.0, 38.0, 48.0, 60.0, 74.0, 88.0];

	// First try positions closer to the use target along the safe approach
	// direction indicated by the nav center.
	foreach (radius in radii)
		::BotBrain.AddGasPourCandidate(out, target, floorZ, baseAngle, radius);

	// Then sample angles around the target as fallbacks.
	local angles = [];
	for (local i = 0; i < 16; i++)
		angles.append(i * 0.3926990817);
	foreach (radius in radii)
	{
		foreach (angle in angles)
		{
			if (out.len() >= 24)
				break;
			local delta = ::BotBrain.AngleDeltaDeg(angle * 57.2957795131,
				baseAngle * 57.2957795131);
			if (abs(delta) < 5.0)
				continue;
			::BotBrain.AddGasPourCandidate(out, target, floorZ, angle, radius);
		}
	}

	local hasBase = false;
	foreach (p in out)
	{
		if (::BotBrain.Dist2D(p, baseNav) < 8.0)
		{
			hasBase = true;
			break;
		}
	}
	if (!hasBase)
		out.append(baseNav);

	return out;
};

::BotBrain.SetGasPourTargetPosition <- function (order, target, baseNav)
{
	if (order == null)
		return 0;
	local positions = ::BotBrain.BuildGasPourPositions(target, baseNav);
	order.PourPositions = positions;
	order.PourIndex = 0;
	if (positions.len() > 0)
	{
		order.NavPos = positions[0];
		order.DestPos = positions[0];
	}
	else
	{
		order.NavPos = baseNav;
		order.DestPos = baseNav;
	}
	::BotBrain.Log("gas: built " + positions.len() + " pour positions for target");
	return positions.len();
};

::BotBrain.AdvanceGasPourPosition <- function (order)
{
	if (order == null || order.PourPositions == null)
		return false;
	local count = order.PourPositions.len();
	if (count <= 1)
		return false;
	order.PourIndex = (order.PourIndex + 1) % count;
	order.NavPos = order.PourPositions[order.PourIndex];
	order.DestPos = order.NavPos;
	::BotBrain.Log("gas: trying pour position " + order.PourIndex + "/" + count +
		" at " + order.NavPos);
	::BotBrain.SyncGasMarkers(order);
	return true;
};

::BotBrain.WheelGasCanAvailable <- function (item)
{
	if (item == null || !item.IsValid())
		return false;
	local cls = "";
	try { cls = item.GetClassname(); } catch (e) { return false; }
	if (cls != "weapon_gascan")
		return false;
	local owner = null;
	local parent = null;
	try { owner = item.GetOwnerEntity(); } catch (e) { owner = null; }
	try { parent = item.GetMoveParent(); } catch (e) { parent = null; }
	return owner == null && parent == null;
};

::BotBrain.WheelThrowableAvailable <- function (item)
{
	if (item == null || !item.IsValid())
		return false;
	local cls = "";
	try { cls = item.GetClassname(); } catch (e) { return false; }
	if (::BotBrain.GetThrowableClassForItemClass(cls) == "")
		return false;
	if (cls.find("_spawn") != null)
		return ::BotBrain.SpawnerHasItems(item);
	local owner = null;
	local parent = null;
	try { owner = item.GetOwnerEntity(); } catch (e) { owner = null; }
	try { parent = item.GetMoveParent(); } catch (e) { parent = null; }
	return owner == null && parent == null;
};

::BotBrain.WheelHasLos <- function (player, item, point)
{
	if (player == null || item == null || point == null)
		return false;
	if (::BotBrain.TraceMask == 0)
		::BotBrain.RefreshTraceMask();
	local tr = {
		start = player.EyePosition(),
		end = point,
		ignore = player,
		mask = ::BotBrain.TraceMask
	};
	TraceLine(tr);
	if (!tr.hit)
		return true;
	if (tr.enthit != null && tr.enthit.IsValid() && tr.enthit.GetEntityIndex() == item.GetEntityIndex())
		return true;
	if (tr.pos != null && (tr.pos - point).Length() <= 90.0)
		return true;
	return false;
};

::BotBrain.WheelScanTargets <- function (player, mode)
{
	local ret = {
		TargetGas = null,
		TargetThrow = null,
		TargetThrowClass = "",
		TargetThrowSpawner = false,
		GasDot = -1.0,
		ThrowDot = -1.0,
		Default = 0,
		GroundPos = null,
		GroundRaw = null
	};
	if (player == null || !player.IsValid())
		return ret;

	local eye = player.EyePosition();
	local ang = player.EyeAngles();
	local fwd = ang.Forward();

	if (mode == "place")
	{
		if (::BotBrain.TraceMask == 0)
			::BotBrain.RefreshTraceMask();
		local tr = {
			start = eye,
			end = eye + fwd.Scale(::BotBrain.WheelGroundTraceDistance),
			ignore = player,
			mask = ::BotBrain.TraceMask
		};
		TraceLine(tr);
		if (tr.hit && tr.pos != null)
		{
			ret.GroundRaw = tr.pos;
			ret.GroundPos = ::BotBrain.GetNavPointNear(tr.pos, ::BotBrain.WheelGroundTolerance);
		}
		ret.Default = 0;
		return ret;
	}

	if (::BotBrain.TraceMask == 0)
		::BotBrain.RefreshTraceMask();

	local tr = {
		start = eye,
		end = eye + fwd.Scale(::BotBrain.WheelAimDistance),
		ignore = player,
		mask = ::BotBrain.TraceMask
	};
	TraceLine(tr);
	local directClass = "";
	local directGas = false;
	local directThrow = false;
	if (tr.hit && tr.enthit != null && tr.enthit.IsValid())
	{
		directClass = tr.enthit.GetClassname();
		if (directClass == "weapon_gascan" && ::BotBrain.WheelGasCanAvailable(tr.enthit))
		{
			ret.TargetGas = tr.enthit;
			ret.GasDot = 2.0;
			directGas = true;
		}
		else
		{
			local actual = ::BotBrain.GetThrowableClassForItemClass(directClass);
			if (actual != "" && ::BotBrain.WheelThrowableAvailable(tr.enthit))
			{
				ret.TargetThrow = tr.enthit;
				ret.TargetThrowClass = actual;
				ret.TargetThrowSpawner = directClass.find("_spawn") != null;
				ret.ThrowDot = 2.0;
				directThrow = true;
			}
		}
	}

	if (ret.TargetGas == null)
	{
		local item = null;
		while ((item = Entities.FindByClassname(item, "weapon_gascan")) != null)
		{
			if (!::BotBrain.WheelGasCanAvailable(item))
				continue;
			local point = item.GetOrigin() + Vector(0, 0, 15);
			local to = point - eye;
			local dist = to.Length();
			if (dist < 1.0 || dist > ::BotBrain.WheelAimDistance)
				continue;
			local dot = ::BotBrain.VecDot(to, fwd) / dist;
			if (dot < ::BotBrain.WheelAimConeMinDot || dot <= ret.GasDot)
				continue;
			if (!::BotBrain.WheelHasLos(player, item, point))
				continue;
			ret.TargetGas = item;
			ret.GasDot = dot;
		}
	}

	if (ret.TargetThrow == null)
	{
		foreach (cls in ::BotBrain.ThrowablePickupClasses)
		{
			local actual = ::BotBrain.GetThrowableClassForItemClass(cls);
			if (actual == "")
				continue;
			local item = null;
			while ((item = Entities.FindByClassname(item, cls)) != null)
			{
				if (!::BotBrain.WheelThrowableAvailable(item))
					continue;
				local point = item.GetOrigin() + Vector(0, 0, 15);
				local to = point - eye;
				local dist = to.Length();
				if (dist < 1.0 || dist > ::BotBrain.WheelAimDistance)
					continue;
				local dot = ::BotBrain.VecDot(to, fwd) / dist;
				if (dot < ::BotBrain.WheelAimConeMinDot || dot <= ret.ThrowDot)
					continue;
				if (!::BotBrain.WheelHasLos(player, item, point))
					continue;
				ret.TargetThrow = item;
				ret.TargetThrowClass = actual;
				ret.TargetThrowSpawner = cls.find("_spawn") != null;
				ret.ThrowDot = dot;
			}
		}
	}

	if (directGas)
		ret.Default = 0;
	else if (directThrow)
		ret.Default = 1;
	else if (ret.TargetThrow != null &&
		(ret.TargetGas == null || ret.ThrowDot > ret.GasDot + 0.004))
		ret.Default = 1;
	else
		ret.Default = 0;

	return ret;
};

::BotBrain.SafePlayerName <- function (p)
{
	local n = "?";
	if (p != null && p.IsValid())
	{
		try { n = p.GetPlayerName(); } catch (e) {}
	}
	return n;
};

::BotBrain.FindManualBot <- function (surv, pos, needNoGasCan, needNoThrowable, reservedIdx)
{
	if (surv == null)
		return null;

	local best = null;
	local bestD = 1000000000.0;

	foreach (b in surv.activeBots)
	{
		if (b == null || !b.IsValid())
			continue;
		if (!::BotBrain.IsManualBotUsable(b))
			continue;
		local idx = b.GetEntityIndex();
		if (reservedIdx >= 0 && idx == reservedIdx)
			continue;
		if (idx in ::BotBrain.TankOverrides || idx in ::BotBrain.RetreatFromBomb ||
			idx in ::BotBrain.RedirectTargets)
			continue;
		if (needNoGasCan && ::BotBrain.GetCarriedGasCan(b) != null)
			continue;
		if (needNoThrowable && ::BotBrain.GetThrowableClass(b) != "")
			continue;

		if (idx in ::BotBrain.Busy)
		{
			local st = ::BotBrain.Busy[idx];
			if (st != null && ("Manual" in st) && st.Manual)
				continue;
		}

		local d = ::BotBrain.Dist3D(pos, b.GetOrigin());
		if (d < bestD)
		{
			bestD = d;
			best = b;
		}
	}

	return best;
};

::BotBrain.DropGasFromOrder <- function (order)
{
	if (order == null || order.Bot == null || !order.Bot.IsValid() || order.Can == null || !order.Can.IsValid())
		return;
	if (!::BotBrain.IsHoldingGasCan(order.Bot, order.Can))
		return;
	local tmp = { Bot = order.Bot, Gascan = order.Can };
	::BotBrain.DropGasCan(tmp);
};

::BotBrain.CancelThrowOrder <- function (player, now, message)
{
	local order = ::BotBrain.ThrowOrder;
	if (order == null)
		return;
	::BotBrain.ThrowOrder = null;

	if (order.Marker != null)
	{
		::BotBrain.KillMarker(order.Marker);
		order.Marker = null;
	}

	local keys = [];
	foreach (idx, st in ::BotBrain.Busy)
	{
		if (st != null && st.Mode == "pickup" && ("Manual" in st) && st.Manual &&
			("ItemIdx" in st) && st.ItemIdx == order.ItemIdx)
			keys.append(idx);
	}
	foreach (idx in keys)
	{
		if (idx in ::BotBrain.Busy)
		{
			local st = ::BotBrain.Busy[idx];
			::BotBrain.EndBusy(st, false);
		}
	}

	if (message != null && message != "")
		::BotBrain.NotifyPlayer(player, message);
};

::BotBrain.CancelGasOrder <- function (player, now, dropGas, message)
{
	local order = ::BotBrain.GasOrder;
	if (order == null)
		return;
	::BotBrain.GasOrder = null;

	if (order.CanMarker != null)
	{
		::BotBrain.KillMarker(order.CanMarker);
		order.CanMarker = null;
	}
	if (order.DestMarker != null)
	{
		::BotBrain.KillMarker(order.DestMarker);
		order.DestMarker = null;
	}

	local keys = [];
	foreach (idx, st in ::BotBrain.Busy)
	{
		if (st != null && st.Mode == "gas" && ("Manual" in st) && st.Manual &&
			("GascanIdx" in st) && order.CanIdx != null && st.GascanIdx == order.CanIdx)
			keys.append(idx);
	}
	foreach (idx in keys)
	{
		if (idx in ::BotBrain.Busy)
		{
			local st = ::BotBrain.Busy[idx];
			::BotBrain.EndBusy(st, dropGas);
		}
	}

	if (dropGas)
		::BotBrain.DropGasFromOrder(order);

	if (message != null && message != "")
		::BotBrain.NotifyPlayer(player, message);
};

::BotBrain.FinishGasOrder <- function (message)
{
	local order = ::BotBrain.GasOrder;
	if (order == null)
		return;
	::BotBrain.GasOrder = null;

	if (order.CanMarker != null)
	{
		::BotBrain.KillMarker(order.CanMarker);
		order.CanMarker = null;
	}
	if (order.DestMarker != null)
	{
		::BotBrain.KillMarker(order.DestMarker);
		order.DestMarker = null;
	}

	if (message != null && message != "")
		::BotBrain.NotifyPlayer(order.Player, message);
};

::BotBrain.SyncThrowMarker <- function (order)
{
	if (order == null)
		return;
	local item = order.Item;
	if (item == null || !item.IsValid() || !::BotBrain.WheelThrowableAvailable(item))
	{
		if (order.Marker != null)
		{
			::BotBrain.KillMarker(order.Marker);
			order.Marker = null;
		}
		return;
	}
	if (order.Marker == null)
		order.Marker = ::BotBrain.CreateBeamMarker(item.GetOrigin(), "80 200 255");
	else
		::BotBrain.MoveBeamMarker(order.Marker, item.GetOrigin());
};

::BotBrain.SyncGasMarkers <- function (order)
{
	if (order == null)
		return;

	local can = order.Can;
	if (can != null && can.IsValid() && ::BotBrain.WheelGasCanAvailable(can))
	{
		if (order.CanMarker == null)
			order.CanMarker = ::BotBrain.CreateBeamMarker(can.GetOrigin(), "255 190 70");
		else
			::BotBrain.MoveBeamMarker(order.CanMarker, can.GetOrigin());
	}
	else if (order.CanMarker != null)
	{
		::BotBrain.KillMarker(order.CanMarker);
		order.CanMarker = null;
	}

	if (order.NavPos != null)
	{
		if (order.DestMarker == null)
			order.DestMarker = ::BotBrain.CreateBeamMarker(order.NavPos, "70 255 150");
		else
			::BotBrain.MoveBeamMarker(order.DestMarker, order.NavPos);
	}
	else if (order.DestMarker != null)
	{
		::BotBrain.KillMarker(order.DestMarker);
		order.DestMarker = null;
	}
};

::BotBrain.UpdateAllOrderMarkers <- function ()
{
	if (::BotBrain.ThrowOrder != null)
		::BotBrain.SyncThrowMarker(::BotBrain.ThrowOrder);
	if (::BotBrain.GasOrder != null)
		::BotBrain.SyncGasMarkers(::BotBrain.GasOrder);
};

::BotBrain.CreateThrowOrder <- function (player, item, itemClass, spawner, now)
{
	if (item == null || !item.IsValid() || !::BotBrain.WheelThrowableAvailable(item))
	{
		::BotBrain.NotifyPlayer(player, "准星附近没有可标记的投掷物");
		return false;
	}

	if (::BotBrain.ThrowOrder != null)
		::BotBrain.CancelThrowOrder(null, now, "");

	local surv = ::BotBrain.CollectSurvivors();
	local reserved = -1;
	if (::BotBrain.GasOrder != null)
		reserved = ::BotBrain.GasOrder.BotIdx;
	local bot = ::BotBrain.FindManualBot(surv, item.GetOrigin(), false, true, reserved);
	if (bot == null)
	{
		::BotBrain.NotifyPlayer(player, "没有空闲机器人可以去拿投掷物");
		return false;
	}

	local order = {
		Item = item,
		ItemIdx = item.GetEntityIndex(),
		ItemClass = itemClass,
		IsSpawner = spawner,
		Bot = bot,
		BotIdx = bot.GetEntityIndex(),
		Player = player,
		StartedAt = now,
		Marker = null,
		NextStartAt = 0.0
	};
	::BotBrain.ThrowOrder = order;
	::BotBrain.SyncThrowMarker(order);
	::BotBrain.NotifyPlayer(player, "投掷物：" + ::BotBrain.SafePlayerName(bot) + " 去拿");
	return true;
};

::BotBrain.CreateGasOrder <- function (player, gas, now)
{
	if (gas == null || !gas.IsValid() || !::BotBrain.WheelGasCanAvailable(gas))
	{
		::BotBrain.NotifyPlayer(player, "准星附近没有可标记的油桶");
		return false;
	}
	if (::BotBrain.GasOrder != null)
		return false;

	local surv = ::BotBrain.CollectSurvivors();
	local reserved = -1;
	if (::BotBrain.ThrowOrder != null)
		reserved = ::BotBrain.ThrowOrder.BotIdx;
	local bot = ::BotBrain.FindManualBot(surv, gas.GetOrigin(), true, false, reserved);
	if (bot == null)
	{
		::BotBrain.NotifyPlayer(player, "没有空闲机器人可以去拿油桶");
		return false;
	}

	local setup = ::BotBrain.FindNearestGasTarget(player.GetOrigin());
	local order = {
		Can = gas,
		CanIdx = gas.GetEntityIndex(),
		Bot = bot,
		BotIdx = bot.GetEntityIndex(),
		Player = player,
		StartedAt = now,
		DestMode = (setup != null) ? "default" : "wait",
		Target = (setup != null) ? setup.Target : null,
		NavPos = (setup != null) ? setup.NavPos : null,
		DestPos = (setup != null) ? setup.NavPos : null,
		PourPositions = null,
		PourIndex = 0,
		CanMarker = null,
		DestMarker = null,
		NextStartAt = 0.0
	};
	::BotBrain.GasOrder = order;
	if (setup != null)
	{
		if (::BotBrain.GasAutoPour)
			::BotBrain.SetGasPourTargetPosition(order, setup.Target, setup.NavPos);
		else
		{
			order.PourPositions = null;
			order.PourIndex = 0;
			order.NavPos = setup.NavPos;
			order.DestPos = setup.NavPos;
		}
	}
	::BotBrain.SyncGasMarkers(order);

	local msg = "油桶：" + ::BotBrain.SafePlayerName(bot) + " 去拿";
	if (setup == null)
		msg += "（按G标记放置点）";
	::BotBrain.NotifyPlayer(player, msg);
	return true;
};

::BotBrain.SetGasPointDestination <- function (player, order, groundPos, groundRaw, now)
{
	if (order == null || groundPos == null)
	{
		::BotBrain.NotifyPlayer(player, "没有瞄到可以放置油桶的地面");
		return false;
	}

	order.DestMode = "point";
	order.DestPos = groundPos;
	if (!::BotBrain.GasAutoPour)
	{
		// Drop at the player's marker. Without automatic pouring there is no
		// reason to snap the marker to a nearby use target.
		order.Target = null;
		order.PourPositions = null;
		order.PourIndex = 0;
		order.NavPos = groundPos;
		order.DestPos = groundPos;
		::BotBrain.SyncGasMarkers(order);
		::BotBrain.NotifyPlayer(player, "已标记油桶放置点");
		return true;
	}

	local snapPos = groundRaw;
	if (snapPos == null)
		snapPos = groundPos;
	local snap = ::BotBrain.FindGasTargetNear(snapPos, ::BotBrain.GasTargetSnapRadius);
	if (snap != null)
	{
		order.Target = snap.Target;
		::BotBrain.SetGasPourTargetPosition(order, snap.Target, snap.NavPos);
	}
	else
	{
		order.Target = null;
		order.PourPositions = null;
		order.PourIndex = 0;
		order.NavPos = groundPos;
		order.DestPos = groundPos;
	}
	::BotBrain.SyncGasMarkers(order);
	::BotBrain.NotifyPlayer(player, "已标记油桶放置点");
	return true;
};

::BotBrain.SetGasDefaultDestination <- function (player, order, now)
{
	if (order == null)
		return false;
	local snap = ::BotBrain.FindNearestGasTarget(player.GetOrigin());
	if (snap == null)
	{
		order.DestMode = "wait";
		order.Target = null;
		order.NavPos = null;
		order.DestPos = null;
		order.PourPositions = null;
		order.PourIndex = 0;
		::BotBrain.SyncGasMarkers(order);
		::BotBrain.NotifyPlayer(player, "未找到默认加油目标，请按G标记放置点");
		return false;
	}
	order.DestMode = "default";
	order.Target = snap.Target;
	if (::BotBrain.GasAutoPour)
		::BotBrain.SetGasPourTargetPosition(order, snap.Target, snap.NavPos);
	else
	{
		order.PourPositions = null;
		order.PourIndex = 0;
		order.NavPos = snap.NavPos;
		order.DestPos = snap.NavPos;
	}
	::BotBrain.SyncGasMarkers(order);
	::BotBrain.NotifyPlayer(player, "默认目的地：发电机/汽车");
	return true;
};

::BotBrain.IsManualThrowReserved <- function (itemIdx)
{
	if (::BotBrain.ThrowOrder != null && ::BotBrain.ThrowOrder.ItemIdx == itemIdx)
		return true;
	if (::BotBrain.Wheel.PendingThrowIdx == itemIdx)
		return true;
	return false;
};

::BotBrain.StopManualThrowStatesForOrder <- function (order, exceptIdx)
{
	if (order == null)
		return;
	local keys = [];
	foreach (idx, st in ::BotBrain.Busy)
	{
		if (st == null || st.Mode != "pickup" || !("Manual" in st) || !st.Manual)
			continue;
		if (!("ItemIdx" in st) || st.ItemIdx != order.ItemIdx)
			continue;
		if (exceptIdx >= 0 && idx == exceptIdx)
			continue;
		keys.append(idx);
	}
	foreach (idx in keys)
	{
		if (idx in ::BotBrain.Busy)
			::BotBrain.EndBusy(::BotBrain.Busy[idx], false);
	}
};

::BotBrain.StopManualGasStatesForOrder <- function (order, exceptIdx)
{
	if (order == null)
		return;
	local keys = [];
	foreach (idx, st in ::BotBrain.Busy)
	{
		if (st == null || st.Mode != "gas" || !("Manual" in st) || !st.Manual)
			continue;
		if (!("GascanIdx" in st) || st.GascanIdx != order.CanIdx)
			continue;
		if (exceptIdx >= 0 && idx == exceptIdx)
			continue;
		keys.append(idx);
	}
	foreach (idx in keys)
	{
		if (idx in ::BotBrain.Busy)
			::BotBrain.EndBusy(::BotBrain.Busy[idx], false);
	}
};

::BotBrain.UpdateManualThrowOrder <- function (surv, now)
{
	local order = ::BotBrain.ThrowOrder;
	if (order == null)
		return;

	local item = order.Item;
	local itemValid = (item != null && item.IsValid());
	local cls = "";
	if (itemValid)
	{
		try { cls = item.GetClassname(); } catch (e) { cls = ""; }
	}
	local isSpawner = (cls.find("_spawn") != null);
	local owner = null;
	if (itemValid)
	{
		try { owner = item.GetOwnerEntity(); } catch (e) { owner = null; }
	}
	local assignedHasThrowable = false;
	if (order.Bot != null && order.Bot.IsValid())
		assignedHasThrowable = (::BotBrain.GetThrowableClass(order.Bot) != "");

	local manualBusy = false;
	local manualBusyIdx = -1;
	foreach (idx, st in ::BotBrain.Busy)
	{
		if (st != null && st.Mode == "pickup" && ("Manual" in st) && st.Manual &&
			("ItemIdx" in st) && st.ItemIdx == order.ItemIdx)
		{
			manualBusy = true;
			manualBusyIdx = idx;
			break;
		}
	}

	if (itemValid && !isSpawner)
	{
		if (owner != null && owner.IsValid())
		{
			if (assignedHasThrowable || owner.IsSurvivor())
			{
				::BotBrain.CancelThrowOrder(order.Player, now, "投掷物已拿到");
				return;
			}
		}
	}
	else if (itemValid && isSpawner)
	{
		if (assignedHasThrowable && !manualBusy)
		{
			::BotBrain.CancelThrowOrder(order.Player, now, "投掷物已拿到");
			return;
		}
		if (!manualBusy && !::BotBrain.SpawnerHasItems(item))
		{
			::BotBrain.CancelThrowOrder(order.Player, now, "投掷物标记已失效");
			return;
		}
	}
	else
	{
		if (assignedHasThrowable)
		{
			::BotBrain.CancelThrowOrder(order.Player, now, "投掷物已拿到");
			return;
		}
		::BotBrain.CancelThrowOrder(order.Player, now, "投掷物标记已失效");
		return;
	}

	if (assignedHasThrowable && !manualBusy)
	{
		::BotBrain.CancelThrowOrder(order.Player, now, "投掷物已拿到");
		return;
	}

	if (order.Bot == null || !order.Bot.IsValid() || !::BotBrain.IsManualBotUsable(order.Bot))
	{
		::BotBrain.StopManualThrowStatesForOrder(order, -1);
		order.Bot = null;
		order.BotIdx = -1;
		order.NextStartAt = 0.0;
		local reserved = -1;
		if (::BotBrain.GasOrder != null)
			reserved = ::BotBrain.GasOrder.BotIdx;
		local nb = ::BotBrain.FindManualBot(surv, item.GetOrigin(), false, true, reserved);
		if (nb != null)
		{
			order.Bot = nb;
			order.BotIdx = nb.GetEntityIndex();
			order.NextStartAt = 0.0;
		}
	}

	if (order.Bot == null)
		return;

	local idx = order.BotIdx;
	if (idx in ::BotBrain.TankOverrides || idx in ::BotBrain.RetreatFromBomb ||
		idx in ::BotBrain.RedirectTargets)
		return;

	local st = (idx in ::BotBrain.Busy) ? ::BotBrain.Busy[idx] : null;
	if (st != null)
	{
		if (st.Mode == "pickup" && ("Manual" in st) && st.Manual &&
			("ItemIdx" in st) && st.ItemIdx == order.ItemIdx)
			return;
		if (("Manual" in st) && st.Manual)
			return;
		if (now < order.NextStartAt)
			return;
		::BotBrain.EndBusy(st, st.Mode == "gas");
	}

	if (now < order.NextStartAt)
		return;

	if (manualBusy && manualBusyIdx != idx)
		::BotBrain.StopManualThrowStatesForOrder(order, idx);

	if (::BotBrain.StartPickup(order.Bot, item, order.ItemClass, now, true))
		order.NextStartAt = now + 0.5;
	else
		order.NextStartAt = now + 0.75;
};

::BotBrain.ReassignGasBot <- function (surv, order, now)
{
	local reserved = -1;
	if (::BotBrain.ThrowOrder != null)
		reserved = ::BotBrain.ThrowOrder.BotIdx;
	local nb = ::BotBrain.FindManualBot(surv, order.Can.GetOrigin(), true, false, reserved);
	order.Bot = nb;
	order.BotIdx = (nb != null) ? nb.GetEntityIndex() : -1;
	order.NextStartAt = 0.0;
};

::BotBrain.UpdateManualGasOrder <- function (surv, now)
{
	local order = ::BotBrain.GasOrder;
	if (order == null)
		return;

	local can = order.Can;
	if (can == null || !can.IsValid())
	{
		::BotBrain.CancelGasOrder(order.Player, now, false, "油桶标记已失效");
		return;
	}

	// If the assigned bot can no longer stand and still holds the can, make it
	// put the can down before finding a replacement.
	if (order.Bot != null && order.Bot.IsValid() && !::BotBrain.IsManualBotUsable(order.Bot))
	{
		if (::BotBrain.IsHoldingGasCan(order.Bot, can))
		{
			if (order.BotIdx in ::BotBrain.Busy)
			{
				local stOld = ::BotBrain.Busy[order.BotIdx];
				if (stOld != null && stOld.Mode == "gas" && ("Manual" in stOld) && stOld.Manual)
					::BotBrain.EndBusy(stOld, true);
				else
					::BotBrain.DropGasFromOrder(order);
			}
			else
			{
				::BotBrain.DropGasFromOrder(order);
			}
		}
		::BotBrain.StopManualGasStatesForOrder(order, -1);
		order.Bot = null;
		order.BotIdx = -1;
	}
	else if (order.Bot != null && !order.Bot.IsValid())
	{
		::BotBrain.StopManualGasStatesForOrder(order, -1);
		order.Bot = null;
		order.BotIdx = -1;
	}

	// A can can be carried in the engine inventory (owner) or attached to the
	// survivor as a backpack (move parent). Detect both forms so the task follows
	// whoever actually has it.
	local carrier = null;
	try
	{
		local owner = can.GetOwnerEntity();
		if (owner != null && owner.IsValid() && owner.IsSurvivor())
			carrier = owner;
	}
	catch (e) { carrier = null; }
	if (carrier == null)
	{
		try
		{
			local parent = can.GetMoveParent();
			if (parent != null && parent.IsValid() && parent.IsSurvivor())
				carrier = parent;
		}
		catch (e2) { carrier = null; }
	}

	if (carrier != null)
	{
		local carrierIsBot = false;
		try { carrierIsBot = IsPlayerABot(carrier); } catch (e3) { carrierIsBot = false; }
		if (!carrierIsBot)
		{
			::BotBrain.CancelGasOrder(order.Player, now, false, "油桶已被其他人拿走");
			return;
		}

		local carrierIdx = carrier.GetEntityIndex();
		if (order.BotIdx != carrierIdx)
		{
			::BotBrain.StopManualGasStatesForOrder(order, carrierIdx);
			order.Bot = carrier;
			order.BotIdx = carrierIdx;
			order.NextStartAt = 0.0;
		}
	}
	else if (order.Bot == null || !order.Bot.IsValid() || !::BotBrain.IsManualBotUsable(order.Bot))
	{
		::BotBrain.ReassignGasBot(surv, order, now);
	}

	if (order.Bot == null || !order.Bot.IsValid() || !::BotBrain.IsManualBotUsable(order.Bot))
		return;

	local idx = order.BotIdx;

	// If the assigned bot chose another gas can natively, give the order to a
	// different bot instead of looping forever with two cans.
	local carried = ::BotBrain.GetCarriedGasCan(order.Bot);
	if (carried != null && carried.IsValid() && carried.GetEntityIndex() != order.CanIdx)
	{
		::BotBrain.StopManualGasStatesForOrder(order, -1);
		order.Bot = null;
		order.BotIdx = -1;
		::BotBrain.ReassignGasBot(surv, order, now);
		if (order.Bot == null || !order.Bot.IsValid())
			return;
		idx = order.BotIdx;
	}

	if (idx in ::BotBrain.TankOverrides || idx in ::BotBrain.RetreatFromBomb ||
		idx in ::BotBrain.RedirectTargets)
		return;

	if (::BotBrain.ThrowOrder != null && ::BotBrain.ThrowOrder.BotIdx == idx)
		return;

	if (order.DestMode == "default" && (order.Target == null || !order.Target.IsValid()))
	{
		local snap = ::BotBrain.FindNearestGasTarget(order.Bot.GetOrigin());
		if (snap != null)
		{
			order.Target = snap.Target;
			if (::BotBrain.GasAutoPour)
				::BotBrain.SetGasPourTargetPosition(order, snap.Target, snap.NavPos);
			else
			{
				order.PourPositions = null;
				order.PourIndex = 0;
				order.NavPos = snap.NavPos;
				order.DestPos = snap.NavPos;
			}
		}
		else
		{
			order.DestMode = "wait";
			order.Target = null;
			order.NavPos = null;
			order.DestPos = null;
			order.PourPositions = null;
			order.PourIndex = 0;
		}
	}
	else if (order.DestMode == "point" && order.Target != null && !order.Target.IsValid())
	{
		order.Target = null;
		order.PourPositions = null;
		order.PourIndex = 0;
	}

	local st = (idx in ::BotBrain.Busy) ? ::BotBrain.Busy[idx] : null;
	if (st != null)
	{
		if (st.Mode == "gas" && ("Manual" in st) && st.Manual &&
			("GascanIdx" in st) && st.GascanIdx == order.CanIdx)
			return;
		if (("Manual" in st) && st.Manual)
			return;
		if (now < order.NextStartAt)
			return;
		::BotBrain.EndBusy(st, st.Mode == "gas");
	}

	if (now < order.NextStartAt)
		return;

	::BotBrain.StopManualGasStatesForOrder(order, idx);
	if (::BotBrain.StartManualGas(order.Bot, can, now))
		order.NextStartAt = now + 0.75;
	else
		order.NextStartAt = now + 0.75;
};

::BotBrain.UpdateManualOrders <- function (surv, now)
{
	if (surv == null)
		return;
	::BotBrain.UpdateManualGasOrder(surv, now);
	::BotBrain.UpdateManualThrowOrder(surv, now);
	::BotBrain.UpdateAllOrderMarkers();
};

::BotBrain.ClearManualOrdersOnReset <- function ()
{
	::BotBrain.StopManualGasStatesForOrder(::BotBrain.GasOrder, -1);
	::BotBrain.StopManualThrowStatesForOrder(::BotBrain.ThrowOrder, -1);

	if (::BotBrain.GasOrder != null)
	{
		local go = ::BotBrain.GasOrder;
		if (go.CanMarker != null) ::BotBrain.KillMarker(go.CanMarker);
		if (go.DestMarker != null) ::BotBrain.KillMarker(go.DestMarker);
	}
	if (::BotBrain.ThrowOrder != null)
	{
		local to = ::BotBrain.ThrowOrder;
		if (to.Marker != null) ::BotBrain.KillMarker(to.Marker);
	}
	::BotBrain.GasOrder = null;
	::BotBrain.ThrowOrder = null;
};

::BotBrain.IsHoldingGasCan <- function (bot, gas)
{
	if (bot == null || !bot.IsValid() || gas == null || !gas.IsValid())
		return false;
	local owner = null;
	try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
	if (owner != null && owner.IsValid() && owner.GetEntityIndex() == bot.GetEntityIndex())
		return true;
	local parent = null;
	try { parent = gas.GetMoveParent(); } catch (e) { parent = null; }
	if (parent != null && parent.IsValid() && parent.GetEntityIndex() == bot.GetEntityIndex())
		return true;
	return false;
};

::BotBrain.ClearGasButtons <- function (st)
{
	if (st == null)
		return;
	if (st.Buttons & ::BotBrain.BTN_ATTACK)
		::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK, false);
	if (st.Buttons & ::BotBrain.BTN_USE)
		::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, false);
	if (st.Buttons & ::BotBrain.BTN_ATTACK2)
		::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK2, false);
	if (st.Frozen)
		::BotBrain.SetStateFrozen(st, false);
};

::BotBrain.DoGasUseAttempt <- function (bot, gas, target, st, now)
{
	if (bot == null || !bot.IsValid() || target == null || !target.IsValid() ||
		gas == null || !gas.IsValid() || st == null)
		return;
	::BotBrain.SetStateFrozen(st, true);
	::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
	::BotBrain.AimAt(bot, target.GetOrigin());

	local owner = null;
	try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
	if (owner == null || !owner.IsValid())
	{
		try { DoEntFire("!self", "Use", "", 0.0, bot, gas); } catch (e2) {}
	}
	try { DoEntFire("!self", "Use", "", 0.0, bot, target); } catch (e3) {}
};

::BotBrain.StartManualGas <- function (bot, gas, now)
{
	if (bot == null || !bot.IsValid() || bot.IsDead() || gas == null || !gas.IsValid())
		return false;
	local idx = bot.GetEntityIndex();
	if (idx in ::BotBrain.Busy)
		return false;

	local owner = null;
	try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
	if (owner != null && owner.IsValid() && owner.GetEntityIndex() != idx)
		return false;
	local parent = null;
	try { parent = gas.GetMoveParent(); } catch (e) { parent = null; }
	if (parent != null && parent.IsValid() && parent.GetEntityIndex() != idx)
		return false;

	::BotBrain.ClearSuppressionFor(bot);

	local st = {
		Mode = "gas",
		Manual = true,
		ManualKind = "gas",
		Bot = bot,
		Idx = idx,
		Gascan = gas,
		GascanIdx = gas.GetEntityIndex(),
		Phase = "to_gas",
		Start = now,
		PhaseStart = now,
		PickStart = 0.0,
		WaitStart = 0.0,
		PourStart = 0.0,
		LastCmd = 0.0,
		LastPos = bot.GetOrigin(),
		LastMoveAt = now,
		Buttons = 0,
		Frozen = false,
		Ended = false,
		Following = false,
		PourUseSeen = false,
		PourUseClearAt = 0.0,
		LastUseAttempt = 0.0,
		DropPending = false,
		DropPos = null,
		CombatStart = 0.0,
		ClearSince = 0.0,
		ClearActive = false,
		LastAttackCmd = 0.0,
		NextShoveAt = 0.0,
		ShoveUntil = 0.0,
		AttackTarget = null
	};

	::BotBrain.ClearFollowLeash(bot);
	::BotBrain.Busy[idx] <- st;
	::BotBrain.Log("gas: manual fetch started by " + bot.GetPlayerName());

	try
	{
		CommandABot({ cmd = 1, pos = gas.GetOrigin(), bot = bot });
		st.LastCmd = now;
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("manual_gas_start_cmd", e);
	}
	return true;
};

::BotBrain.ProcessManualGas <- function (st, now)
{
	if (st == null)
		return;
	local order = ::BotBrain.GasOrder;
	if (order == null || order.CanIdx != st.GascanIdx)
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	local bot = st.Bot;
	local gas = st.Gascan;
	if (st.Phase == "pour" && (gas == null || !gas.IsValid()))
	{
		// The engine consumed the can while pouring. That is success, not a
		// lost mark.
		::BotBrain.FinishGasOrder("油桶已送达");
		::BotBrain.EndBusy(st, false);
		return;
	}
	if (bot == null || !bot.IsValid() || gas == null || !gas.IsValid())
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	local dead = false;
	try { dead = bot.IsDead(); } catch (e) { dead = true; }
	local incap = false;
	try { incap = bot.IsIncapacitated() || bot.IsHangingFromLedge() || bot.IsDominatedBySpecialInfected(); } catch (e) { incap = true; }
	if (dead || incap)
	{
		::BotBrain.EndBusy(st, !dead && ::BotBrain.IsHoldingGasCan(bot, gas));
		return;
	}

	// If another survivor picked up the can, stop and let the controller decide
	// whether to cancel or transfer the order.
	local owner = null;
	try { owner = gas.GetOwnerEntity(); } catch (e) { owner = null; }
	if (st.Phase != "pour" &&
		owner != null && owner.IsValid() && owner.GetEntityIndex() != bot.GetEntityIndex())
	{
		::BotBrain.EndBusy(st, false);
		return;
	}
	local parent = null;
	try { parent = gas.GetMoveParent(); } catch (e) { parent = null; }
	if (st.Phase != "pour" &&
		parent != null && parent.IsValid() && parent.GetEntityIndex() != bot.GetEntityIndex())
	{
		::BotBrain.EndBusy(st, false);
		return;
	}

	local carrying = ::BotBrain.IsHoldingGasCan(bot, gas);

	// DropItem and ClearParent are queued entity inputs. Once the engine has
	// actually released the can, put it at the recorded world position so a
	// detached backpack prop cannot stay at an attachment transform.
	if (("DropPending" in st) && st.DropPending)
	{
		if (carrying)
		{
			// The parent/owner has not been cleared yet; keep waiting.
		}
		else if ((owner != null && owner.IsValid()) || (parent != null && parent.IsValid()))
		{
			st.DropPending = false;
		}
		else
		{
			if (st.DropPos != null)
			{
				try { gas.SetOrigin(st.DropPos); } catch (e0) {}
			}
			st.DropPending = false;
			::BotBrain.Log("gas: placed dropped can at " + (st.DropPos != null ? st.DropPos : Vector(0, 0, 0)));
		}
	}

	if (st.Phase != "combat" && st.Phase != "pour" &&
		st.Phase != "drop" && st.Phase != "drop_wait")
	{
		local otherCan = ::BotBrain.GetCarriedGasCan(bot);
		if (otherCan != null && otherCan.IsValid() && otherCan.GetEntityIndex() != st.GascanIdx)
		{
			::BotBrain.EndBusy(st, false);
			return;
		}
	}

	// Fight nearby infected first. During the pour itself we let the use action
	// try to finish unless the game interrupts it.
	if (st.Phase != "combat" && st.Phase != "pour" &&
		st.Phase != "drop" && st.Phase != "drop_wait")
	{
		local radius = ::BotBrain.GasThreatRadius;
		local hurt = false;
		if (st.Idx in ::BotBrain.LastBotHurtAt &&
			(now - ::BotBrain.LastBotHurtAt[st.Idx]) <= ::BotBrain.GasHurtWindow)
			hurt = true;
		if (hurt && (!carrying || ::BotBrain.GasDropOnHurt))
			radius = ::BotBrain.GasHurtThreatRadius;
		local threat = ::BotBrain.FindNearestInfected(bot.GetOrigin(), radius, true, bot);
		if (threat != null)
		{
			if (carrying)
				::BotBrain.DropGasCan(st);

			::BotBrain.ClearGasButtons(st);
			try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
			st.Phase = "combat";
			st.Following = false;
			st.CombatStart = now;
			st.PhaseStart = now;
			st.ClearSince = 0.0;
			st.ClearActive = false;
			st.NextShoveAt = now + ::BotBrain.GasShoveInterval;
			st.ShoveUntil = now + ::BotBrain.GasShoveTime;
			st.LastAttackCmd = 0.0;
			st.AttackTarget = null;
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK2, true);
			try { CommandABot({ cmd = 0, target = threat, bot = bot }); } catch (e) {}
			st.LastAttackCmd = now;
			st.AttackTarget = threat;
			::BotBrain.Log("gas: " + bot.GetPlayerName() + " dropped can / fighting nearby infected");
			return;
		}
	}

	if (st.Phase == "combat")
	{
		if ((now - st.CombatStart) > ::BotBrain.GasMaxCombatTime)
		{
			::BotBrain.Log("gas: combat timeout for " + bot.GetPlayerName());
			::BotBrain.ClearGasButtons(st);
			try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
			st.Phase = "to_gas";
			st.Following = false;
			st.PhaseStart = now;
			st.LastPos = bot.GetOrigin();
			st.LastMoveAt = now;
			st.LastCmd = 0.0;
			st.PickStart = 0.0;
			st.AttackTarget = null;
			st.ClearActive = false;
			st.ClearSince = 0.0;
			return;
		}

		// Keep forced shove only for its short burst.
		if (st.ShoveUntil > now)
		{
			if (!(st.Buttons & ::BotBrain.BTN_ATTACK2))
				::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK2, true);
		}
		else if (st.Buttons & ::BotBrain.BTN_ATTACK2)
		{
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK2, false);
		}
		if (st.Buttons & ::BotBrain.BTN_USE)
			::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, false);
		if (st.Frozen)
			::BotBrain.SetStateFrozen(st, false);

		local threat = ::BotBrain.FindNearestInfected(bot.GetOrigin(), ::BotBrain.GasCombatClearRadius, true, bot);
		if (threat != null)
		{
			st.ClearActive = false;
			st.ClearSince = 0.0;
			local d = ::BotBrain.Dist3D(bot.GetOrigin(), threat.GetOrigin());
			if (d <= 160.0 && now >= st.NextShoveAt)
			{
				st.ShoveUntil = now + ::BotBrain.GasShoveTime;
				st.NextShoveAt = now + ::BotBrain.GasShoveInterval;
				if (!(st.Buttons & ::BotBrain.BTN_ATTACK2))
					::BotBrain.SetStateButton(st, ::BotBrain.BTN_ATTACK2, true);
			}
			local needAttack = (st.AttackTarget == null || !st.AttackTarget.IsValid() ||
				st.AttackTarget.GetEntityIndex() != threat.GetEntityIndex() ||
				(now - st.LastAttackCmd) >= ::BotBrain.GasCombatAttackInterval);
			if (needAttack)
			{
				try { CommandABot({ cmd = 0, target = threat, bot = bot }); } catch (e) {}
				st.LastAttackCmd = now;
				st.AttackTarget = threat;
			}
			return;
		}

		if (!st.ClearActive)
		{
			st.ClearActive = true;
			st.ClearSince = now;
			return;
		}
		if ((now - st.ClearSince) < ::BotBrain.GasCombatClearTime)
			return;

		::BotBrain.ClearGasButtons(st);
		try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
		st.Phase = "to_gas";
		st.Following = false;
		st.PhaseStart = now;
		st.LastPos = bot.GetOrigin();
		st.LastMoveAt = now;
		st.LastCmd = 0.0;
		st.PickStart = 0.0;
		st.AttackTarget = null;
		st.ClearActive = false;
		st.ClearSince = 0.0;
		::BotBrain.Log("gas: area clear, " + bot.GetPlayerName() + " going back for the can");
		return;
	}

	if (st.Phase == "to_gas")
	{
		if (carrying)
		{
			local parentNow = null;
			try { parentNow = gas.GetMoveParent(); } catch (e) { parentNow = null; }
			if (parentNow != null && parentNow.IsValid() &&
				parentNow.GetEntityIndex() == bot.GetEntityIndex())
			{
				::BotBrain.ClearGasButtons(st);
				st.Phase = "carry";
				st.Following = false;
				st.PhaseStart = now;
				st.LastCmd = 0.0;
				st.LastPos = bot.GetOrigin();
				st.LastMoveAt = now;
				::BotBrain.Log("gas: " + bot.GetPlayerName() + " picked up the can");
				return;
			}

			// Native pickup raced with us; convert it to a backpack can before
			// the engine returns to a firearm and drops it.
			if (::BotBrain.AttachGasCanToBot(bot, gas))
			{
				::BotBrain.ClearGasButtons(st);
				st.Phase = "attach";
				st.PhaseStart = now;
				st.Following = false;
				st.LastCmd = 0.0;
				return;
			}
			::BotBrain.EndBusy(st, false);
			return;
		}
		if (owner != null && owner.IsValid())
		{
			::BotBrain.EndBusy(st, false);
			return;
		}

		local d = ::BotBrain.Dist3D(bot.GetOrigin(), gas.GetOrigin());
		if (d <= 90.0)
		{
			if (::BotBrain.AttachGasCanToBot(bot, gas))
			{
				::BotBrain.ClearGasButtons(st);
				st.Phase = "attach";
				st.PhaseStart = now;
				st.Following = false;
				st.LastCmd = 0.0;
				::BotBrain.Log("gas: " + bot.GetPlayerName() + " attaching the can to backpack");
			}
			else
			{
				::BotBrain.Log("gas: failed to attach can for " + bot.GetPlayerName());
				::BotBrain.EndBusy(st, false);
			}
			return;
		}

		if (!::BotBrain.GasProgressOK(st, bot, now))
		{
			::BotBrain.Log("gas: fetch progress timeout for " + bot.GetPlayerName());
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (st.LastCmd == 0.0 || (now - st.LastCmd) >= 1.0)
		{
			try
			{
				CommandABot({ cmd = 1, pos = gas.GetOrigin(), bot = bot });
				st.LastCmd = now;
			}
			catch (e) { ::BotBrain.ErrorOnce("manual_gas_move", e); }
		}
		return;
	}

	if (st.Phase == "attach")
	{
		local parentNow = null;
		local ownerNow = null;
		try { parentNow = gas.GetMoveParent(); } catch (e) { parentNow = null; }
		try { ownerNow = gas.GetOwnerEntity(); } catch (e2) { ownerNow = null; }
		if (parentNow != null && parentNow.IsValid() &&
			parentNow.GetEntityIndex() == bot.GetEntityIndex())
		{
			::BotBrain.ClearGasButtons(st);
			st.Phase = "carry";
			st.Following = false;
			st.PhaseStart = now;
			st.LastCmd = 0.0;
			st.LastPos = bot.GetOrigin();
			st.LastMoveAt = now;
			::BotBrain.Log("gas: " + bot.GetPlayerName() + " picked up the can");
			return;
		}
		if ((ownerNow != null && ownerNow.IsValid() &&
				ownerNow.GetEntityIndex() != bot.GetEntityIndex()) ||
			(parentNow != null && parentNow.IsValid() &&
				parentNow.GetEntityIndex() != bot.GetEntityIndex()))
		{
			::BotBrain.EndBusy(st, false);
			return;
		}
		if ((now - st.PhaseStart) > 0.7)
		{
			::BotBrain.Log("gas: attach timeout for " + bot.GetPlayerName());
			::BotBrain.EndBusy(st, false);
		}
		return;
	}

	if (st.Phase == "carry")
	{
		local parentNow = null;
		try { parentNow = gas.GetMoveParent(); } catch (e) { parentNow = null; }
		local parentedToBot = (parentNow != null && parentNow.IsValid() &&
			parentNow.GetEntityIndex() == bot.GetEntityIndex());
		if (!parentedToBot)
		{
			if (::BotBrain.IsHoldingGasCan(bot, gas))
			{
				// The engine inventory form can be taken away by the native bot
				// AI at any moment. Move it to the backpack immediately.
				if (::BotBrain.AttachGasCanToBot(bot, gas))
				{
					::BotBrain.ClearGasButtons(st);
					st.Phase = "attach";
					st.PhaseStart = now;
					st.Following = false;
					st.LastCmd = 0.0;
					return;
				}
			}
			::BotBrain.Log("gas: " + bot.GetPlayerName() + " no longer carries the can");
			::BotBrain.EndBusy(st, false);
			return;
		}
		if (("DropPending" in st) && st.DropPending)
			st.DropPending = false;
		local dest = order.NavPos;
		if (dest != null)
		{
			local humans = ::BotBrain.ActiveHumanOrigins;
			if (humans.len() == 0 ||
				::BotBrain.IsNearAny(humans, dest, ::BotBrain.GasDeliverPlayerRadius))
			{
				st.Phase = "to_target";
				st.Following = false;
				st.PhaseStart = now;
				st.LastCmd = 0.0;
				st.LastPos = bot.GetOrigin();
				st.LastMoveAt = now;
				try { CommandABot({ cmd = 1, pos = dest, bot = bot }); } catch (e) {}
				st.LastCmd = now;
				return;
			}
		}

		local humanPos = ::BotBrain.GetNearestHumanOrigin(bot.GetOrigin());
		if (humanPos == null)
		{
			if (st.Following)
			{
				st.Following = false;
				try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
			}
			return;
		}

		local followDist = ::BotBrain.Dist3D(bot.GetOrigin(), humanPos);
		local humanMoving = (now - ::BotBrain.LastHumanMoveAt) <= ::BotBrain.HumanIdleThreshold;
		local followStart = humanMoving ? ::BotBrain.FollowMoveStart : ::BotBrain.FollowIdleStart;
		local followStop = humanMoving ? ::BotBrain.FollowMoveStop : ::BotBrain.FollowIdleStop;

		if (st.Following)
		{
			if (followDist <= followStop)
			{
				st.Following = false;
				st.LastCmd = 0.0;
				try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
				return;
			}
			if ((now - st.LastCmd) >= ::BotBrain.GasCarryCommandInterval)
			{
				try
				{
					CommandABot({ cmd = 1, pos = humanPos, bot = bot });
					st.LastCmd = now;
				}
				catch (e) { ::BotBrain.ErrorOnce("manual_gas_follow", e); }
			}
		}
		else if (followDist > followStart)
		{
			try
			{
				CommandABot({ cmd = 1, pos = humanPos, bot = bot });
				st.Following = true;
				st.LastCmd = now;
			}
			catch (e) { ::BotBrain.ErrorOnce("manual_gas_follow", e); }
		}
		return;
	}

	if (st.Phase == "to_target")
	{
		if (!carrying)
		{
			::BotBrain.EndBusy(st, false);
			return;
		}
		local dest = order.NavPos;
		if (dest == null)
		{
			st.Phase = "carry";
			st.PhaseStart = now;
			st.LastCmd = 0.0;
			return;
		}

		local d2 = ::BotBrain.Dist2D(bot.GetOrigin(), dest);
		local dz = fabs(bot.GetOrigin().z - dest.z);
		if (d2 <= 35.0 && dz < ::BotBrain.GasArriveVerticalTolerance)
		{
			if (::BotBrain.GasAutoPour && order.Target != null && order.Target.IsValid())
			{
				st.Phase = "wait_target";
				st.PhaseStart = now;
				st.WaitStart = now;
				::BotBrain.SetStateFrozen(st, true);
				try { CommandABot({ cmd = 3, bot = bot }); } catch (e) {}
			}
			else
			{
				st.Phase = "drop";
				st.PhaseStart = now;
			}
			return;
		}

		if (!::BotBrain.GasProgressOK(st, bot, now))
		{
			::BotBrain.Log("gas: delivery progress timeout for " + bot.GetPlayerName());
			::BotBrain.EndBusy(st, false);
			return;
		}

		if (st.LastCmd == 0.0 || (now - st.LastCmd) >= 1.0)
		{
			try
			{
				CommandABot({ cmd = 1, pos = dest, bot = bot });
				st.LastCmd = now;
			}
			catch (e) { ::BotBrain.ErrorOnce("manual_gas_deliver", e); }
		}
		return;
	}

	if (st.Phase == "wait_target")
	{
		if (!carrying)
		{
			::BotBrain.EndBusy(st, false);
			return;
		}
		if (order.Target == null || !order.Target.IsValid())
		{
			st.Phase = "drop";
			st.PhaseStart = now;
			return;
		}

		::BotBrain.SetStateFrozen(st, true);
		local free = true;
		local uo = null;
		try { uo = NetProps.GetPropEntity(order.Target, "m_useActionOwner"); } catch (e) { uo = null; }
		if (uo != null)
			free = false;
		if (::BotBrain.GasPouringIdx != -1 && ::BotBrain.GasPouringIdx != st.Idx)
			free = false;

		if (free)
		{
			::BotBrain.GasPouringIdx = st.Idx;
			st.Phase = "pour";
			st.PhaseStart = now;
			st.PourStart = now;
			st.PourUseSeen = false;
			st.PourUseClearAt = 0.0;
			st.LastUseAttempt = now;
			::BotBrain.DoGasUseAttempt(bot, gas, order.Target, st, now);
			::BotBrain.Log("gas: pour start by " + bot.GetPlayerName());
			return;
		}

		if ((now - st.WaitStart) > ::BotBrain.GasPhaseTimeout)
		{
			::BotBrain.ClearGasButtons(st);
			::BotBrain.EndBusy(st, false);
		}
		return;
	}

	if (st.Phase == "pour")
	{
		if (!gas.IsValid())
		{
			::BotBrain.FinishGasOrder("油桶已送达");
			::BotBrain.EndBusy(st, false);
			return;
		}
		if (order.Target == null || !order.Target.IsValid())
		{
			::BotBrain.ClearGasButtons(st);
			::BotBrain.EndBusy(st, false);
			return;
		}

		::BotBrain.SetStateFrozen(st, true);
		::BotBrain.SetStateButton(st, ::BotBrain.BTN_USE, true);
		::BotBrain.AimAt(bot, order.Target.GetOrigin());

		local useOwner = null;
		try { useOwner = NetProps.GetPropEntity(order.Target, "m_useActionOwner"); } catch (e) { useOwner = null; }
		if (useOwner != null)
		{
			st.PourUseSeen = true;
			st.PourUseClearAt = 0.0;
		}
		else if (st.PourUseSeen)
		{
			if (st.PourUseClearAt == 0.0)
				st.PourUseClearAt = now;
			else if ((now - st.PourUseClearAt) > 0.35)
			{
				::BotBrain.Log("gas: pour use ended while can still exists (" + bot.GetPlayerName() + ")");
				::BotBrain.AdvanceGasPourPosition(order);
				::BotBrain.ClearGasButtons(st);
				::BotBrain.EndBusy(st, false);
				return;
			}
		}
		else if ((now - st.LastUseAttempt) >= 0.5)
		{
			// A parented backpack can is not in a weapon slot. The engine needs
			// the Use input on the can itself (then the target) to convert it into
			// the real pour action.
			st.LastUseAttempt = now;
			::BotBrain.DoGasUseAttempt(bot, gas, order.Target, st, now);
		}

		if (!st.PourUseSeen && (now - st.PourStart) > ::BotBrain.GasPourStartTimeout)
		{
			// No pour transaction started from this exact spot. Let the order
			// controller re-approach instead of freezing here indefinitely.
			::BotBrain.Log("gas: pour start timeout by " + bot.GetPlayerName());
			::BotBrain.AdvanceGasPourPosition(order);
			::BotBrain.ClearGasButtons(st);
			::BotBrain.EndBusy(st, false);
			return;
		}

		if ((now - st.PourStart) > 9.0)
		{
			::BotBrain.Log("gas: pour timeout by " + bot.GetPlayerName());
			::BotBrain.AdvanceGasPourPosition(order);
			::BotBrain.ClearGasButtons(st);
			::BotBrain.EndBusy(st, false);
		}
		return;
	}

	if (st.Phase == "drop")
	{
		::BotBrain.ClearGasButtons(st);
		if (::BotBrain.IsHoldingGasCan(bot, gas))
		{
			// Hold the bot still while the engine's Use/DropItem transaction
			// converts the parented backpack prop back into a physical can.
			::BotBrain.SetStateFrozen(st, true);
			::BotBrain.DropGasCan(st);
			st.Phase = "drop_wait";
			st.PhaseStart = now;
			return;
		}
		::BotBrain.FinishGasOrder("油桶已放下");
		::BotBrain.EndBusy(st, false);
		return;
	}

	if (st.Phase == "drop_wait")
	{
		if (("DropPending" in st) && st.DropPending)
		{
			if ((now - st.PhaseStart) > 2.5)
			{
				::BotBrain.Log("gas: drop placement timeout by " + bot.GetPlayerName());
				::BotBrain.ClearGasButtons(st);
				::BotBrain.FinishGasOrder("油桶已放下");
				::BotBrain.EndBusy(st, false);
			}
			return;
		}
		if ((now - st.PhaseStart) < 0.25)
			return;
		::BotBrain.FinishGasOrder("油桶已放下");
		::BotBrain.EndBusy(st, false);
		return;
	}

	::BotBrain.EndBusy(st, false);
};

::BotBrain.WheelGetOptions <- function (mode)
{
	if (mode == "place")
		return ["标记放置点", "默认目标", "取消油桶"];
	return ["标记油桶", "标记投掷物", "取消"];
};

::BotBrain.HideWheelHud <- function ()
{
	local w = ::BotBrain.Wheel;
	if (w.HudShown)
	{
		try { HUDSetLayout({ Fields = {} }); } catch (e) {}
		w.HudShown = false;
	}
	if (w.UseHud && w.Rules != null && w.Rules.IsValid())
	{
		try { NetProps.SetPropInt(w.Rules, "m_bChallengeModeActive", w.OldChallenge); } catch (e) {}
	}
	w.Rules = null;
	w.UseHud = false;
	w.Layout = null;
	w.OldChallenge = 0;
	w.LastHudText = "";
};

::BotBrain.RefreshWheelHud <- function ()
{
	local w = ::BotBrain.Wheel;
	if (!w.Open || !w.UseHud)
		return false;
	if (!("g_ModeScript" in getroottable()) || g_ModeScript == null)
		return false;

	try
	{
		local gm = g_ModeScript;
		local opts = ::BotBrain.WheelGetOptions(w.Mode);
		local title = "移动鼠标 松开G";
		if (w.NoTarget)
			title = "没有可标记物 松开取消";
		local labels = [];
		local sig = w.Mode + "|" + w.Highlight;
		for (local i = 0; i < opts.len(); i++)
		{
			local t = opts[i];
			if (i == w.Highlight)
				t = "[ " + t + " ]";
			labels.append(t);
			sig += "|" + t;
		}
		sig += "|" + title;

		if (w.HudShown && sig == w.LastHudText)
			return true;

		local center = gm.HUD_FLAG_ALIGN_CENTER;
		local titleSlot = gm.HUD_MID_BOX;
		local topSlot = gm.HUD_MID_TOP;
		local rightSlot = gm.HUD_RIGHT_TOP;
		local leftSlot = gm.HUD_LEFT_TOP;
		local fields = {};
		fields[titleSlot] <- { slot = titleSlot, flags = center, dataval = title };
		fields[topSlot] <- { slot = topSlot, flags = center, dataval = labels[0] };
		fields[rightSlot] <- { slot = rightSlot, flags = center, dataval = labels[1] };
		fields[leftSlot] <- { slot = leftSlot, flags = center, dataval = labels[2] };

		w.Layout = { Fields = fields };
		HUDSetLayout(w.Layout);
		HUDPlace(titleSlot, 0.30, 0.33, 0.40, 0.07);
		HUDPlace(topSlot, 0.30, 0.16, 0.40, 0.07);
		HUDPlace(rightSlot, 0.56, 0.48, 0.40, 0.07);
		HUDPlace(leftSlot, 0.04, 0.48, 0.40, 0.07);
		w.HudShown = true;
		w.LastHudText = sig;
		return true;
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("wheel_hud", e);
		return false;
	}
};

::BotBrain.ShowWheelFallback <- function ()
{
	local w = ::BotBrain.Wheel;
	if (w.Player == null || !w.Player.IsValid() || w.Player.IsDead())
		return;
	local opts = ::BotBrain.WheelGetOptions(w.Mode);
	local text = "松开G确认\n";
	if (w.NoTarget)
		text = "准星附近没有可标记物\n";
	for (local i = 0; i < opts.len(); i++)
	{
		if (i == w.Highlight)
			text += "> " + opts[i] + "\n";
		else
			text += "  " + opts[i] + "\n";
	}
	w.FallbackText = text;
	try { ClientPrint(w.Player, 4, text); } catch (e) {}
};

::BotBrain.OpenWheel <- function (player, now)
{
	if (player == null || !player.IsValid() || player.IsDead() || !::BotBrain.IsStanding(player))
		return false;
	local w = ::BotBrain.Wheel;
	if (w.Open)
		return false;

	local mode = (::BotBrain.GasOrder != null) ? "place" : "item";
	local scan = ::BotBrain.WheelScanTargets(player, mode);
	::BotBrain.Log("wheel: open mode=" + mode +
		" gasTarget=" + (scan.TargetGas != null) +
		" throwTarget=" + (scan.TargetThrow != null) +
		" gasOrder=" + (::BotBrain.GasOrder != null) +
		" throwOrder=" + (::BotBrain.ThrowOrder != null));
	::BotBrain.Wheel.PendingThrowIdx = -1;
	if (mode == "item" && scan.TargetThrow != null && scan.TargetThrow.IsValid())
		::BotBrain.Wheel.PendingThrowIdx = scan.TargetThrow.GetEntityIndex();

	local ang = player.EyeAngles();
	w.Open = true;
	w.Player = player;
	w.Mode = mode;
	w.BaseYaw = ang.Yaw();
	w.BasePitch = ang.Pitch();
	w.TargetGas = scan.TargetGas;
	w.TargetThrow = scan.TargetThrow;
	w.TargetThrowClass = scan.TargetThrowClass;
	w.TargetThrowSpawner = scan.TargetThrowSpawner;
	w.GroundPos = scan.GroundPos;
	w.GroundRaw = scan.GroundRaw;
	w.NoTarget = false;
	w.OpenedAt = now;
	w.SwallowUntilRelease = false;
	w.PrevDown = true;
	w.UseHud = false;
	w.HudShown = false;
	w.LastHudText = "";
	w.Rules = null;
	w.OldChallenge = 0;

	if (mode == "item")
	{
		w.NoTarget = (scan.TargetGas == null && scan.TargetThrow == null);
		w.DefaultIndex = scan.Default;
		if (w.NoTarget)
			w.DefaultIndex = 2;
	}
	else if (scan.GroundPos != null)
		w.DefaultIndex = 0;
	else
		w.DefaultIndex = 1;
	w.Highlight = w.DefaultIndex;

	local rules = null;
	local oldChallenge = 0;
	local canUseHud = false;
	try
	{
		rules = Entities.FindByClassname(null, "terror_gamerules");
		if (rules != null && rules.IsValid())
			oldChallenge = NetProps.GetPropInt(rules, "m_bChallengeModeActive");
	}
	catch (e) { rules = null; }
	try
	{
		canUseHud = ("g_ModeScript" in getroottable()) && g_ModeScript != null;
	}
	catch (e) { canUseHud = false; }

	if (rules != null && rules.IsValid() && canUseHud && oldChallenge == 0)
	{
		try
		{
			NetProps.SetPropInt(rules, "m_bChallengeModeActive", 1);
			w.Rules = rules;
			w.OldChallenge = oldChallenge;
			w.UseHud = true;
			if (!::BotBrain.RefreshWheelHud())
			{
				::BotBrain.HideWheelHud();
				::BotBrain.ShowWheelFallback();
			}
		}
		catch (e)
		{
			::BotBrain.ErrorOnce("wheel_enable_hud", e);
			::BotBrain.HideWheelHud();
			::BotBrain.ShowWheelFallback();
		}
	}
	else
		::BotBrain.ShowWheelFallback();

	return true;
};

::BotBrain.UpdateWheelHighlight <- function (now)
{
	local w = ::BotBrain.Wheel;
	if (!w.Open || w.Player == null || !w.Player.IsValid())
		return;
	local ang = w.Player.EyeAngles();
	local yawDelta = ::BotBrain.AngleDeltaDeg(ang.Yaw(), w.BaseYaw);
	local up = w.BasePitch - ang.Pitch();
	local left = yawDelta;
	local right = -yawDelta;
	local threshold = ::BotBrain.WheelFlickDegrees;

	local idx = w.DefaultIndex;
	local best = 0.0;
	if (up > threshold && up >= best)
	{
		best = up;
		idx = 0;
	}
	if (left > threshold && left > best)
	{
		best = left;
		idx = 2;
	}
	if (right > threshold && right > best)
	{
		best = right;
		idx = 1;
	}

	if (idx == w.Highlight)
		return;
	w.Highlight = idx;
	if (w.UseHud)
	{
		if (!::BotBrain.RefreshWheelHud())
		{
			::BotBrain.HideWheelHud();
			::BotBrain.ShowWheelFallback();
		}
	}
	else
		::BotBrain.ShowWheelFallback();
};

::BotBrain.ApplyWheelSelection <- function (player, mode, index, targetGas, targetThrow,
	targetThrowClass, targetThrowSpawner, groundPos, groundRaw, now)
{
	if (mode == "item")
	{
		if (index == 0)
		{
			if (targetGas == null)
			{
				::BotBrain.NotifyPlayer(player, "准星附近没有可标记的油桶");
				return;
			}
			if (!targetGas.IsValid() || !::BotBrain.WheelGasCanAvailable(targetGas))
			{
				::BotBrain.NotifyPlayer(player, "准星附近的油桶已经不在原地了");
				return;
			}
			::BotBrain.CreateGasOrder(player, targetGas, now);
		}
		else if (index == 1)
		{
			if (targetThrow == null)
			{
				::BotBrain.NotifyPlayer(player, "准星附近没有可标记的投掷物");
				return;
			}
			if (!targetThrow.IsValid() || !::BotBrain.WheelThrowableAvailable(targetThrow))
			{
				::BotBrain.NotifyPlayer(player, "准星附近的投掷物已经不在原地了");
				return;
			}
			::BotBrain.CreateThrowOrder(player, targetThrow, targetThrowClass, targetThrowSpawner, now);
		}
		else if (::BotBrain.ThrowOrder != null)
		{
			::BotBrain.CancelThrowOrder(player, now, "已取消投掷物标记");
		}
		return;
	}

	local order = ::BotBrain.GasOrder;
	if (order == null)
	{
		::BotBrain.NotifyPlayer(player, "油桶任务已经结束");
		return;
	}
	if (index == 0)
		::BotBrain.SetGasPointDestination(player, order, groundPos, groundRaw, now);
	else if (index == 1)
		::BotBrain.SetGasDefaultDestination(player, order, now);
	else
		::BotBrain.CancelGasOrder(player, now, true, "已取消油桶任务");
};

::BotBrain.CloseWheelMenu <- function (select, now)
{
	local w = ::BotBrain.Wheel;
	if (!w.Open)
	{
		::BotBrain.HideWheelHud();
		return;
	}

	local player = w.Player;
	local mode = w.Mode;
	local index = w.Highlight;
	local targetGas = w.TargetGas;
	local targetThrow = w.TargetThrow;
	local throwClass = w.TargetThrowClass;
	local throwSpawner = w.TargetThrowSpawner;
	local groundPos = w.GroundPos;
	local groundRaw = w.GroundRaw;
	::BotBrain.Log("wheel: close select=" + select + " mode=" + mode +
		" index=" + index + " noTarget=" + w.NoTarget +
		" gasTarget=" + (targetGas != null) + " throwTarget=" + (targetThrow != null));

	::BotBrain.HideWheelHud();

	w.Open = false;
	w.Player = null;
	w.Mode = "item";
	w.PendingThrowIdx = -1;
	w.TargetGas = null;
	w.TargetThrow = null;
	w.TargetThrowClass = "";
	w.TargetThrowSpawner = false;
	w.GroundPos = null;
	w.GroundRaw = null;
	w.NoTarget = false;
	w.Highlight = 0;
	w.DefaultIndex = 0;
	w.SwallowUntilRelease = false;
	w.LastHudText = "";
	w.FallbackText = "";

	if (select)
		::BotBrain.ApplyWheelSelection(player, mode, index, targetGas, targetThrow,
			throwClass, throwSpawner, groundPos, groundRaw, now);
};

::BotBrain.AbortWheel <- function ()
{
	::BotBrain.CloseWheelMenu(false, Time());
	::BotBrain.Wheel.SwallowUntilRelease = true;
};

::BotBrain.PollWheelInput <- function ()
{
	local w = ::BotBrain.Wheel;
	local now = Time();
	local surv = ::BotBrain.CollectSurvivors();

	// At map spawn there is no local player entity yet; executing "bind" then
	// fails with "no player" and the one-shot bind was lost for the whole map.
	// Wait until a human survivor actually exists.
	if (!::BotBrain.WheelBindSent && surv.activeHumans.len() > 0)
	{
		::BotBrain.WheelBindSent = true;
		try { SendToConsole("bind g \"+alt1\""); } catch (e) {}
	}

	local heldHuman = null;
	foreach (h in surv.activeHumans)
	{
		if (h == null || !h.IsValid() || h.IsDead() || !::BotBrain.IsStanding(h))
			continue;
		local mask = 0;
		try { mask = h.GetButtonMask(); } catch (e) { mask = 0; }
		if ((mask & ::BotBrain.WheelBindMask) != 0)
		{
			heldHuman = h;
			break;
		}
	}

	if (w.Open)
	{
		local p = w.Player;
		if (p == null || !p.IsValid() || p.IsDead() || !::BotBrain.IsStanding(p))
		{
			::BotBrain.AbortWheel();
			::BotBrain.Wheel.PrevDown = false;
			return 0.05;
		}
		local down = false;
		local m = 0;
		try { m = p.GetButtonMask(); } catch (e) { m = 0; }
		down = ((m & ::BotBrain.WheelBindMask) != 0);
		if (!down)
		{
			::BotBrain.CloseWheelMenu(true, now);
			::BotBrain.Wheel.PrevDown = false;
			return 0.05;
		}
		if ((now - w.OpenedAt) > ::BotBrain.WheelMaxHoldTime)
		{
			::BotBrain.AbortWheel();
			::BotBrain.Wheel.PrevDown = true;
			return 0.05;
		}
		::BotBrain.UpdateWheelHighlight(now);
		::BotBrain.Wheel.PrevDown = true;
		return 0.05;
	}

	if (w.SwallowUntilRelease)
	{
		if (heldHuman == null)
			w.SwallowUntilRelease = false;
		w.PrevDown = (heldHuman != null);
		return 0.05;
	}

	if (heldHuman != null)
	{
		if (w.PrevDown)
			return 0.05;
		w.PrevDown = true;
		local ok = false;
		try { ok = ::BotBrain.OpenWheel(heldHuman, now); }
		catch (e)
		{
			::BotBrain.ErrorOnce("wheel_open", e);
			ok = false;
		}
		if (!ok)
			w.SwallowUntilRelease = true;
	}
	else
		w.PrevDown = false;

	return 0.05;
};

::BotBrain.StartWheelThinker <- function ()
{
	local valid = false;
	if (::BotBrain.WheelThinker != null)
	{
		try { valid = ::BotBrain.WheelThinker.IsValid(); } catch (e) { valid = false; }
	}
	if (valid)
		return;

	local ent = null;
	try { ent = Entities.FindByName(null, "botbrain_wheel_thinker"); } catch (e) { ent = null; }
	if (ent == null || !ent.IsValid())
	{
		try
		{
			ent = SpawnEntityFromTable("info_target", { targetname = "botbrain_wheel_thinker" });
		}
		catch (e) { ent = null; }
	}
	if (ent == null)
		return;

	try
	{
		ent.ValidateScriptScope();
		local scope = ent.GetScriptScope();
		scope.think <- function ()
		{
			try
			{
				return ::BotBrain.PollWheelInput();
			}
			catch (e)
			{
				::BotBrain.ErrorOnce("wheel_think", e);
				try { ::BotBrain.AbortWheel(); } catch (e2) {}
				return 0.2;
			}
		};
		AddThinkToEnt(ent, "think");
		::BotBrain.WheelThinker = ent;
	}
	catch (e)
	{
		::BotBrain.ErrorOnce("wheel_thinker_setup", e);
	}
};

// ---------------------------------------------------------------------------
// Thinker / entry
// ---------------------------------------------------------------------------

::BotBrain.ResetMapState <- function ()
{
	try
	{
		if (::BotBrain.Wheel.Open)
			::BotBrain.CloseWheelMenu(false, Time());
		else
			::BotBrain.HideWheelHud();
	}
	catch (e) {}
	::BotBrain.ClearAllBusyStates(true);
	::BotBrain.ClearAllSuppression();
	::BotBrain.Busy = {};
	::BotBrain.Suppressed = {};
	try { ::BotBrain.ClearManualOrdersOnReset(); } catch (e) {}
	::BotBrain.GasOrder = null;
	::BotBrain.ThrowOrder = null;
	::BotBrain.GasDropJobs = {};
	::BotBrain.WheelThinker = null;
	::BotBrain.WheelBindSent = false;
	::BotBrain.MarkerCounter = 0;

	local wheel = ::BotBrain.Wheel;
	wheel.Open = false;
	wheel.Player = null;
	wheel.Mode = "item";
	wheel.BaseYaw = 0.0;
	wheel.BasePitch = 0.0;
	wheel.TargetGas = null;
	wheel.TargetThrow = null;
	wheel.TargetThrowClass = "";
	wheel.TargetThrowSpawner = false;
	wheel.DefaultIndex = 0;
	wheel.Highlight = 0;
	wheel.GroundPos = null;
	wheel.GroundRaw = null;
	wheel.NoTarget = false;
	wheel.OpenedAt = 0.0;
	wheel.UseHud = false;
	wheel.OldChallenge = 0;
	wheel.Rules = null;
	wheel.Layout = null;
	wheel.SwallowUntilRelease = false;
	wheel.PrevDown = false;
	wheel.HudShown = false;
	wheel.LastHudText = "";
	wheel.FallbackText = "";
	wheel.HudOldFingerprint = "";
	wheel.PendingThrowIdx = -1;

	::BotBrain.SawAlive = false;

	::BotBrain.LastHealCheck = 0.0;
	::BotBrain.LastThrowCheck = 0.0;
	::BotBrain.LastGasCheck = 0.0;
	::BotBrain.LastSettingsCheck = -100.0;
	::BotBrain.LastSniperCheck = 0.0;
	::BotBrain.LastUnwantedOwnerCheck = -100.0;
	::BotBrain.LastPickupCheck = 0.0;

	::BotBrain.LastThrowTime = 0.0;
	::BotBrain.LastThrowTypeTime = {};

	::BotBrain.NextHealAllowed = {};
	::BotBrain.NextGasAllowed = {};
	::BotBrain.NextPickupAllowed = {};
	::BotBrain.GasBlacklist = {};
	::BotBrain.PickupBlacklist = {};
	::BotBrain.RetreatFromBomb = {};
	::BotBrain.RedirectTargets = {};
	::BotBrain.AggressiveTargets = {};
	::BotBrain.TankOverrides = {};
	::BotBrain.LastBotHealth = {};
	::BotBrain.LastBotHurtAt = {};
	::BotBrain.NextReloadDefenseAllowed = {};

	::BotBrain.GasPouringIdx = -1;
	::BotBrain.GasAssistUnlocked = false;
	::BotBrain.FollowLeashed = {};
	::BotBrain.FollowNextCmd = {};
	::BotBrain.HumanLastPositions = {};
	::BotBrain.LastHumanMoveAt = 0.0;
	::BotBrain.ActiveHumanOrigins = [];
	::BotBrain.UnwantedItemOwner = null;

	::BotBrain.TraceMask = 0;

	::BotBrain.Thinker = null;
};

::BotBrain.StartThinker <- function ()
{
	local ent = null;
	try { ent = Entities.FindByName(null, "botbrain_thinker"); } catch (e) { ent = null; }

	if (ent == null || !ent.IsValid())
	{
		try
		{
			ent = SpawnEntityFromTable("info_target", { targetname = "botbrain_thinker" });
		}
		catch (e)
		{
			Msg("[Bot Brain] ERROR: could not create thinker: " + e + "\n");
			ent = null;
		}
	}

	if (ent == null)
		return;

	try
	{
		ent.ValidateScriptScope();
		local scope = ent.GetScriptScope();
		scope.think <- function ()
		{
			try
			{
				return ::BotBrain.Tick();
			}
			catch (e)
			{
				::BotBrain.ErrorOnce("think", e);
				return 0.5;
			}
		};
		AddThinkToEnt(ent, "think");
		::BotBrain.Thinker = ent;
		::BotBrain.StartWheelThinker();
		::BotBrain.Log("thinker started");
	}
	catch (e)
	{
		Msg("[Bot Brain] ERROR: thinker setup failed: " + e + "\n");
	}
};

::BotBrain.EnsureStarted <- function ()
{
	local valid = false;
	if (::BotBrain.Thinker != null)
	{
		try { valid = ::BotBrain.Thinker.IsValid(); } catch (e) { valid = false; }
	}
	if (valid)
	{
		try { ::BotBrain.StartWheelThinker(); } catch (e) {}
		return;
	}

	::BotBrain.ResetMapState();
	::BotBrain.StartThinker();
};

::BotBrain.EnsureStarted();
