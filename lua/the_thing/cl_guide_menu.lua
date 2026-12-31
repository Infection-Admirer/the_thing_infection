-- The Thing: Outpost 31 Infection
-- First-Time Welcome & Complete Field Manual Menu (thing_guide / Utilities tab)

THE_THING = THE_THING or {}

local GUIDE_COOKIE = "TheThing_GuideSeen_v1"
local ActiveGuideFrame = nil

local COL_BG = Color(14, 18, 24, 248)
local COL_SIDEBAR = Color(10, 13, 18, 255)
local COL_CARD = Color(22, 27, 35, 240)
local COL_CARD_BORDER = Color(52, 62, 76, 200)
local COL_ACCENT = Color(168, 26, 30, 255)
local COL_ACCENT_SOFT = Color(115, 22, 26, 220)
local COL_GOLD = Color(242, 192, 88, 255)
local COL_TEXT = Color(226, 232, 240, 255)
local COL_MUTED = Color(168, 178, 192, 255)

local GUIDE_TABS = {
	{
		id = "overview",
		label = "Overview & Outbreaks",
		subtitle = "Core infection loop, stealth rules, fire lethality, factions, and trust.",
		cards = {
			{
				title = "Stealth Infiltration vs. Aggressive Mode",
				body = "By default, infected NPCs stay disguised as ordinary humans or huskies (Imitations). When alone with an uninfected target and no witnesses have sightline, they perform a 5.0-second silent assimilation animation (throat tendrils or infectious vomit). Uninfected NPCs within hearing range can hear the struggle, open doors to rush over, and expose the Thing! Enable Aggressive Mode in Utilities -> The Thing if you want immediate open outbreaks.",
			},
			{
				title = "Delayed Infections (Read CLEAN on Blood Tests!)",
				body = "Claw strikes, Infection Fluid, Blood Crawlers, Severed Thing Limbs, and unburned corpse contact can inflict a Delayed Infection that incubates silently for 20-45 seconds. Until that timer expires, Blood Tests read CLEAN (Human) — Admin ESP reveals incubating targets in magenta.",
			},
			{
				title = "Fire & Explosives Kill Things Permanently",
				body = "Conventional bullets are resisted by active Things (especially Apex Bosses). Non-fire kills leave unburned dormant corpses that revive after 14 seconds — and may detach a Norris Spider-Head. Only fire (Flamethrowers, Molotovs, Dragon's Breath, Incendiary .357, Flame Traps) or explosives (Dynamite, C4, Frag shells, Fuel Cans) permanently char corpses and stop revival.",
			},
			{
				title = "Player Assimilation & Fight-Back",
				body = "Disguised infected NPCs and Infected Scientists can silently assimilate isolated players without an intact Hazmat suit. You are slowed to 14% speed and cannot jump for 5 seconds, but you can still aim and shoot! Dealing >= 18 damage, burning, or blasting the attacker aborts the assimilation and forces it to erupt.",
			},
			{
				title = "Factions & Witnessed Trust System",
				body = "Use Utilities -> The Thing (or console: thing_set_faction rebel / combine / neutral) to switch allegiance. During active outbreaks, Combine and Resistance hold a temporary truce against Things. NPCs remember actions they witness: burning dormant corpses or severed limbs raises Trust, while breaking doors or hurting allies lowers it. Doomsday Preppers gain trust slower and no longer attack neutral bystanders unprovoked.",
			},
			{
				title = "Player Death, Defibrillator & Thing-Corpse Revival",
				body = "When killed by a Thing, players face the same 50/50 infected-corpse chance as NPCs. On death, press Space to die/respawn immediately or wait up to 20s (thing_defib_window) for a teammate or Doctor/Medic NPC to revive you with the Outpost Defibrillator. If you become a Thing corpse, you can press Space to die now or revive as a Thing in 10 seconds keeping your held weapons (toggleable via thing_player_corpse_revive).",
			},
		},
	},
	{
		id = "variants",
		label = "Thing Variants & Bosses",
		subtitle = "13 Thing forms, 3 Apex Bosses, Merge/Split biomass, limb severing, and Play Dead ambushes.",
		cards = {
			{
				title = "Every Thing Has Multiple Looks",
				body = "Each Thing class rolls from 3-4 distinct visual variations (victim models, flayed HL2 Classic/Fast/Poison bodies with headcrabs stripped, Antlion-flesh horrors, and custom compiled attachments). No two outbreaks look identical.",
			},
			{
				title = "Standard Humanoid & Specialist Variants",
				body = "• Assimilator Thing (320 HP): Balanced hunter with pounce lunge and Infection Fluid spit.\n• Palmer-Thing (360 HP): Gaping custom Chest-Maw with a fleshy tongue grapple that yanks prey inward.\n• Split-Face / Bennings-Thing (410 HP): Twin fused skulls, massive Bennings claw, and panic shriek.\n• Norris-Thing / Stalker (220 HP): Fast custom-modeled gaunt stalker with split ribcage maw, osseous scythe-claws, and predatory pounce lunge.\n• Bile-Spitter Thing (350 HP): Bloated custom bile glands & acid mandibles; fires a 3-shot Infection Fluid volley and bursts on non-fire death (boils away safely if burned!).",
			},
			{
				title = "Dogs, Crawlers, Latchers & Ceiling Things",
				body = "• Kennel / Dog-Thing (260 HP): Starts disguised as a docile Siberian Husky, erupts with twin acid jets or mutates into an Immobile Thing.\n• Norris Spider-Head (85 HP): Hides from groups and flamethrowers; leaps onto isolated heads for a 10s mash-to-escape QTE (shootable by allies!).\n• Blood Crawler (45 HP): Bursts out of positive Petri Dishes, hides under props, and revives from corpses unless burned.\n• Immobile Grapple-Thing (420 HP): Limbless torso that hangs from ceilings on 3 taut fleshy tendrils and reels prey upward.",
			},
			{
				title = "2011-Style Shoot-Off Limb Severing (3 Seconds!)",
				body = "Focus non-fire gunfire onto any Thing's arm or leg (toggleable via thing_limb_severing). Severed arms lose 12% melee damage and severed legs slow the Thing by 20% — AND the severed limb pops onto the floor, twitches, sprouts tendrils, and after 3 seconds mutates into a live crawling Severed Thing Limb (65 HP) that sprints and leaps at ankles! Burn fallen limbs immediately to destroy them.",
			},
			{
				title = "Apex Bosses & THE TRUE FORM",
				body = "High-biomass Things evolve 50/50 into Blair-Thing or Edvard-Adam Amalgam. If a Boss gathers 10 Biomass (thing_trueform_biomass), it seeks an open area and mutates into THE TRUE FORM:\n• Blair-Thing (1650 HP): Seismic Ground-Slam, Tendril Grapple Lash, Tendril Storm, Bull-Rush Charge, Biomass Regeneration (stop with fire!), and bud-off.\n• Edvard-Adam Amalgam (1600 HP): Twin-headed bone-scythe titan with Sonic Terror Roar, leaping Scythe Cleave, 5-shot Bile Fan, Biomass Fission, and Devour Frenzy.\n• THE TRUE FORM (6x source boss HP, 5x size, immobile): Takes 120% fire damage (no burn effect!), custom Boss HUD bar, spawns Normal Things, Roars (15 dmg AoE), Vomits (75% delayed infect; blocked by intact Hazmat), Claw Swipes, and Grab-to-Biomass attacks.",
			},
			{
				title = "Biomass Merge, Split & Husky AI",
				body = "• Merge & Split (thing_merge_split_enable): Things can merge with custom animations (+1 Biomass) or split (-1 Biomass) to spawn another Thing. Every humanoid Thing also runs smooth per-variant procedural locomotion and attack animations.\n• Siberian Husky AI: Updated fight-and-flee behavior against threats and active Things.",
			},
			{
				title = "Play Dead Ambushes (Tuned Rare)",
				body = "Disguised Imitations and wounded human-form Things occasionally collapse into convincing fake ragdolls instead of dying or erupting right away. If you walk close to inspect an unburned body — boom, ambush! Burn suspicious bodies or poke them from a distance.",
			},
		},
	},
	{
		id = "weapons",
		label = "Weapons & Ammo Modes",
		subtitle = "26 custom-modeled Outpost 31 SWEPs, 38 custom ammo types, ADS, gun bash, and NPC support.",
		cards = {
			{
				title = "Shotguns: 12G Pump & 4G Heavy (-24% Speed)",
				body = "Both shotguns feature zero-centered ADS (RMB), Gun Bash (V / Middle Mouse / E+LMB), and 5 selectable ammo types (press B or E+R for timed swap):\n• Buckshot: Fast balanced close-quarters spread (1100u).\n• Slugs: Accurate high-recoil heavy round (4096u).\n• Dragon's Breath: Fire-lethal incendiary pellets + fire patches (420u short range!).\n• Flechette: Armor-piercing darts that bypass Thing bullet resistance (2200u).\n• Frag-13 / Frag-4: Explosive ordnance shells that obliterate Things & doors (2600u).",
			},
			{
				title = "Outpost .357 Revolver (5 Ammo Modes)",
				body = "Press B or E+R for a timed cylinder swap between 5 balanced loads:\n• .357 Magnum: Reliable 6-round all-rounder.\n• Hollow Point: High damage + flinch vs. unarmored Things (reduced vs. armor).\n• Incendiary: Fire-lethal rounds that ignite Things, corpses, fuelcans & detonate dynamite.\n• Armor-Piercing: Pierces Thing resistance & penetrates 1 target.\n• Ratshot: Fast 6-pellet CQC scatter (380u max range) ideal for Spider-Heads & Severed Limbs.",
			},
			{
				title = "Rifles, Pistol, Dual-Wield & Tactical Gear",
				body = "• Outpost 9mm Pistol, 5.56mm Assault Rifle, 7.62mm LMG & .308 Sniper Rifle: Each uses its own custom ammo type and box (plus the Universal Ammo Crate).\n• Dual 9mm Semi-Auto Pistols & Dual .357 Revolvers: Reduced accuracy with animated reloads. Dual Pistols fire left gun (LMB) & right gun (RMB). Use Middle Mouse (MMB) for Dual-Wield ADS.\n• Outpost Defibrillator: Revives dead NPCs or players within 20s (thing_defib_window). Careful — reviving an infected corpse cuts off their hands and turns them into a Thing corpse after 4s!\n• Outpost 31 Binoculars: Long-range scouting.",
			},
			{
				title = "Fire, Explosives & Survival Gear",
				body = "• M2 Napalm Flamethrower & Combine Plasma Flamer: Overhauled with selectable fire modes, projectiles, plasma fire, heat/venting gauge, and reload.\n• CO2 Fire Extinguisher: Puts out fires on allies/world safely and earns +10 ally Trust.\n• Molotov Cocktail & Dynamite / Remote Detonator / C4: Fire-lethal crowd control & traps.\n• Outpost Survival Knife: Fast melee with custom hands.\n• Cellular Purge Serum (Cure): Cures infected NPCs or players.\n• Playable Thing SWEP: Granted automatically when you are assimilated (toggle disguise, transform, devour, smash doors!).",
			},
		},
	},
	{
		id = "defense",
		label = "Blood Tests, Hazmat & Defense",
		subtitle = "Diagnostic lab testing, Bio-Seal suits, fortifications, and traps.",
		cards = {
			{
				title = "Authentic Two-Step Blood Test",
				body = "Draw a subject's blood with the Blood Test Kit into a physical Petri Dish, then heat the copper wire and dip it into the dish! Clean samples emit white steam; infected blood erupts with a shrieking Blood Crawler and forces the nearby Imitation to reveal itself. Toggle Quick Mode (thing_bloodtest_quick 1) for instant handheld testing.",
			},
			{
				title = "HL2 Hazmat Suit & Patch Kit",
				body = "Pick up and wear Rebel or Combine Hazmat Suits (ent_thing_hazmat). Above 40% Bio-Seal integrity, suits 100% block silent assimilation, Spider-Head head-latches, and Blood Crawler bites, plus reduce all Thing damage by 35%. Repair damaged Bio-Seals using the Hazmat Patch Kit.",
			},
			{
				title = "Barricade Hammer, Repairs & Traps",
				body = "• Barricade Hammer: Board up doors (20s Thing breach), windows (8s Thing breach), and vent openings! Also repairs damaged Outpost 31 Main Generators and destroyed Security Cameras.\n• Flame Traps & Laser Mines: Place perimeter traps that scorch or blast intruding Things (NPC Trappers crouch past friendly traps).\n• Napalm Fuel Canisters: Shoot near Things for fire-lethal chain explosions.",
			},
		},
	},
	{
		id = "specialists",
		label = "Specialists & CCTV Security",
		subtitle = "11 specialized Outpost NPCs (including Doctors/Medics) and live security camera surveillance.",
		cards = {
			{
				title = "Outpost Specialist NPCs",
				body = "• Outpost Doctor & Combine Medic: Rush to revive dead uninfected NPCs and players within the 20s defibrillator window.\n• Outpost Scientist & Combine Hazmat Scientist: Escorted by armed guards; test nearby personnel and lure suspects (careful — if infected, they can lure isolated players too!).\n• Doomsday Prepper & Combine Hazmat Prepper: Heavily armed survivors (gain trust slower; no longer attack neutral bystanders randomly).\n• Outpost Trapper & Combine Trapper: Place traps and fire incendiary rounds.\n• Combine Flameteam: Overwatch pyros with 55% fire resistance and plasma flamers.\n• Outpost Security Officer & Combine Security Officer: Posted at the CCTV Console; sprint to investigate camera alerts with 1450u range, Molotov throws, and incendiary rounds (.357 / AR2).",
			},
			{
				title = "Security Cameras & Console",
				body = "Use the Camera Kit SWEP to mount live wall cameras across key rooms and inspect feeds from the Security Console. Active Things can sabotage unattended cameras — repair broken black-screen cameras with the Barricade Hammer!",
			},
		},
	},
	{
		id = "map",
		label = "Outpost 31 Map & Vents",
		subtitle = "Interactive features, lighting, underground tunnels, and crawlable vents on gm_outpost31.",
		cards = {
			{
				title = "Interactive Outpost 31 Controls",
				body = "Walk up and press +E on map switches (or toggle via thing_outpost_special_features):\n• Main Power Breaker & Destroyable Generators (darkens base & cuts CCTV power until repaired).\n• Infirmary Blast Seal (locks/unlocks the blood-test lab blast doors).\n• Boltable Dog Kennel Gate (keeps Things locked inside — auto-bolts when caged).\n• Radio Distress Alarm (alerts the compound).",
			},
			{
				title = "29-Portal Interconnected Vent Web",
				body = "Disguised infected, active Things (except massive Blair & Amalgam bosses), and fleeing human NPCs crawl silently through the wall-chase ventilation network beneath and around rooms. Barricade vent grates with the Barricade Hammer to shut down flank routes!",
			},
			{
				title = "Atmosphere, Cold Storage & Spawn Weapons",
				body = "Default lighting is Polar Twilight (toggle Overcast Daylight via thing_outpost_daylight). Turn on the Antarctic Blizzard, snow fog, and wind via thing_cl_blizzard. Cold Storage automatically spawns the Frozen Thing specimen in ice.",
			},
		},
	},
	{
		id = "settings",
		label = "Keybinds & Quick Settings",
		subtitle = "Cheat sheet of controls plus instant client settings.",
		cards = {
			{
				title = "Essential Keybinds & Commands",
				body = "• B  or  E + R  — Timed ammo-type swap (Shotguns & .357 Revolver)\n• V  or  Middle Mouse  or  E + LMB  — Shotgun Gun Bash\n• LMB / RMB — Dual Pistols fire left / right gun separately\n• Middle Mouse (MMB) — Dual-Wield ADS\n• RMB — Zero-centered ADS (rifles/shotguns) / Secondary mode\n• Space — Die / respawn immediately on death or Thing-corpse prompt\n• +E — Interact with Outpost buttons, cameras, Hazmat suits & Petri Dishes\n• Z — Undo (ownership transfers properly across morphs & eruptions)\n• Console: thing_guide / thing_help — Re-open this Field Manual anytime\n• Console: thing_set_faction rebel | combine | neutral\n• Server ConVars: thing_merge_split_enable, thing_trueform_biomass, thing_defib_window, thing_player_corpse_revive",
			},
		},
		hasSettings = true,
	},
}

local function AddCard(scroll, titleText, bodyText)
	local card = vgui.Create("DPanel", scroll)
	card:Dock(TOP)
	card:DockMargin(0, 0, 8, 10)
	card:DockPadding(14, 10, 14, 12)
	card.Paint = function(self, w, h)
		draw.RoundedBox(5, 0, 0, w, h, COL_CARD)
		surface.SetDrawColor(COL_CARD_BORDER)
		surface.DrawOutlinedRect(0, 0, w, h, 1)
		surface.SetDrawColor(COL_ACCENT)
		surface.DrawRect(0, 0, 3, h)
	end

	local title = vgui.Create("DLabel", card)
	title:Dock(TOP)
	title:DockMargin(0, 0, 0, 5)
	title:SetFont("DermaDefaultBold")
	title:SetTextColor(COL_GOLD)
	title:SetText(titleText)
	title:SetWrap(true)
	title:SetAutoStretchVertical(true)

	local body = vgui.Create("DLabel", card)
	body:Dock(TOP)
	body:SetFont("DermaDefault")
	body:SetTextColor(COL_TEXT)
	body:SetText(bodyText)
	body:SetWrap(true)
	body:SetAutoStretchVertical(true)

	card.PerformLayout = function(self)
		self:SizeToChildren(false, true)
	end
	return card
end

local function AddSettingsCard(scroll)
	local card = vgui.Create("DPanel", scroll)
	card:Dock(TOP)
	card:DockMargin(0, 0, 8, 10)
	card:DockPadding(14, 10, 14, 14)
	card.Paint = function(self, w, h)
		draw.RoundedBox(5, 0, 0, w, h, COL_CARD)
		surface.SetDrawColor(COL_CARD_BORDER)
		surface.DrawOutlinedRect(0, 0, w, h, 1)
		surface.SetDrawColor(COL_GOLD)
		surface.DrawRect(0, 0, 3, h)
	end

	local title = vgui.Create("DLabel", card)
	title:Dock(TOP)
	title:DockMargin(0, 0, 0, 8)
	title:SetFont("DermaDefaultBold")
	title:SetTextColor(COL_GOLD)
	title:SetText("Live Client Preferences")
	title:SizeToContents()

	local function addCheck(label, cvarName)
		local cb = vgui.Create("DCheckBoxLabel", card)
		cb:Dock(TOP)
		cb:DockMargin(0, 0, 0, 6)
		cb:SetText(label)
		cb:SetTextColor(COL_TEXT)
		cb:SetConVar(cvarName)
		cb:SizeToContents()
		return cb
	end

	addCheck("Show this Field Manual automatically on first use", "thing_cl_show_guide_on_start")
	addCheck("Antarctic Blizzard, Whiteout Fog & Polar Wind", "thing_cl_blizzard")
	addCheck("Tension Heartbeat Audio Cues", "thing_cl_tension_audio")
	addCheck("Admin / Debug Infection ESP Overlay", "thing_cl_admin_esp")
	addCheck("Hide All Addon HUD Overlays", "thing_cl_hide_overlays")

	local btnReset = vgui.Create("DButton", card)
	btnReset:Dock(TOP)
	btnReset:DockMargin(0, 8, 0, 0)
	btnReset:SetTall(28)
	btnReset:SetText("Reset First-Time Welcome Flag")
	btnReset:SetTextColor(COL_TEXT)
	btnReset.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and COL_ACCENT or COL_ACCENT_SOFT)
	end
	btnReset.DoClick = function()
		cookie.Set(GUIDE_COOKIE, 0)
		chat.AddText(COL_GOLD, "[OUTPOST 31] ", COL_TEXT, "First-time Field Manual prompt reset.")
	end

	card.PerformLayout = function(self)
		self:SizeToChildren(false, true)
	end
	return card
end

function THE_THING.OpenGuideMenu(isFirstTime)
	if IsValid(ActiveGuideFrame) then
		ActiveGuideFrame:Close()
	end

	local fw = math.min(980, ScrW() - 60)
	local fh = math.min(680, ScrH() - 60)

	local frame = vgui.Create("DFrame")
	frame:SetSize(fw, fh)
	frame:Center()
	frame:SetTitle("")
	frame:SetDraggable(true)
	frame:ShowCloseButton(false)
	frame:MakePopup()
	frame.Paint = function(self, w, h)
		draw.RoundedBox(6, 0, 0, w, h, COL_BG)
		surface.SetDrawColor(COL_ACCENT)
		surface.DrawRect(0, 0, w, 4)
		surface.SetDrawColor(COL_CARD_BORDER)
		surface.DrawOutlinedRect(0, 0, w, h, 1)
		draw.SimpleText("OUTPOST 31 FIELD MANUAL — THE THING INFECTION v" .. (THE_THING.Version or "1.1.0"), "Trebuchet24", 18, 22, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(isFirstTime and "FIRST-TIME ORIENTATION  •  ALL SYSTEMS & CONTROLS" or "COMPLETE FEATURE REFERENCE  •  TYPE thing_guide TO RE-OPEN", "DermaDefault", 19, 44, COL_MUTED, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
	local topClose = vgui.Create("DButton", frame)
	topClose:SetSize(26, 26)
	topClose:SetPos(fw - 36, 12)
	topClose:SetText("X")
	topClose:SetFont("DermaDefaultBold")
	topClose:SetTextColor(Color(255, 255, 255))
	topClose.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and Color(205, 38, 42) or COL_ACCENT_SOFT)
	end
	topClose.DoClick = function()
		frame:Close()
	end
	frame.OnClose = function()
		cookie.Set(GUIDE_COOKIE, 1)
		if isFirstTime then
			chat.AddText(COL_GOLD, "[OUTPOST 31] ", COL_TEXT, "Field Manual closed. Re-open anytime via console 'thing_guide' or Utilities -> The Thing.")
		end
	end
	ActiveGuideFrame = frame

	local body = vgui.Create("DPanel", frame)
	body:Dock(FILL)
	body:DockMargin(10, 42, 10, 10)
	body.Paint = function() end

	-- Left Sidebar Navigation
	local sidebar = vgui.Create("DPanel", body)
	sidebar:Dock(LEFT)
	sidebar:SetWide(225)
	sidebar:DockPadding(8, 8, 8, 8)
	sidebar.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, COL_SIDEBAR)
		surface.SetDrawColor(COL_CARD_BORDER)
		surface.DrawOutlinedRect(0, 0, w, h, 1)
	end

	-- Right Content Area
	local content = vgui.Create("DPanel", body)
	content:Dock(FILL)
	content:DockMargin(10, 0, 0, 0)
	content.Paint = function() end

	local headerTitle = vgui.Create("DLabel", content)
	headerTitle:Dock(TOP)
	headerTitle:DockMargin(4, 0, 4, 2)
	headerTitle:SetFont("Trebuchet24")
	headerTitle:SetTextColor(COL_TEXT)
	headerTitle:SetText("")
	headerTitle:SetTall(28)

	local headerSub = vgui.Create("DLabel", content)
	headerSub:Dock(TOP)
	headerSub:DockMargin(4, 0, 4, 8)
	headerSub:SetFont("DermaDefault")
	headerSub:SetTextColor(COL_MUTED)
	headerSub:SetText("")
	headerSub:SetWrap(true)
	headerSub:SetAutoStretchVertical(true)

	local scroll = vgui.Create("DScrollPanel", content)
	scroll:Dock(FILL)

	local tabButtons = {}
	local selectedIdx = 1

	local function SelectTab(idx)
		local tab = GUIDE_TABS[idx]
		if not tab then return end
		selectedIdx = idx
		headerTitle:SetText(tab.label)
		headerSub:SetText(tab.subtitle or "")
		scroll:Clear()
		for _, c in ipairs(tab.cards) do
			AddCard(scroll, c.title, c.body)
		end
		if tab.hasSettings then
			AddSettingsCard(scroll)
		end
	end

	for i, tab in ipairs(GUIDE_TABS) do
		local btn = vgui.Create("DButton", sidebar)
		btn:Dock(TOP)
		btn:DockMargin(0, 0, 0, 6)
		btn:SetTall(38)
		btn:SetText("")
		btn.Paint = function(self, w, h)
			local active = (selectedIdx == i)
			local bg = active and COL_ACCENT or (self:IsHovered() and Color(32, 38, 48, 255) or Color(18, 22, 30, 220))
			draw.RoundedBox(4, 0, 0, w, h, bg)
			if active then
				surface.SetDrawColor(COL_GOLD)
				surface.DrawRect(0, 0, 4, h)
			end
			draw.SimpleText(tab.label, "DermaDefaultBold", 12, h * 0.5, active and Color(255, 255, 255) or COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
		btn.DoClick = function()
			SelectTab(i)
		end
		tabButtons[i] = btn
	end

	-- Bottom "Got It" close button in sidebar
	local btnClose = vgui.Create("DButton", sidebar)
	btnClose:Dock(BOTTOM)
	btnClose:SetTall(36)
	btnClose:SetText("Close Field Manual")
	btnClose:SetFont("DermaDefaultBold")
	btnClose:SetTextColor(Color(255, 255, 255))
	btnClose.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and Color(188, 36, 40) or COL_ACCENT_SOFT)
	end
	btnClose.DoClick = function()
		frame:Close()
	end

	SelectTab(1)
	return frame
end

concommand.Add("thing_guide", function()
	THE_THING.OpenGuideMenu(false)
end)

concommand.Add("thing_help", function()
	THE_THING.OpenGuideMenu(false)
end)

hook.Add("InitPostEntity", "TheThing_FirstTimeGuideAutoOpen", function()
	timer.Simple(2.5, function()
		if not IsValid(LocalPlayer()) then return end
		local showCV = THE_THING.ClientCVars and THE_THING.ClientCVars.ShowGuideOnStart
		if showCV and not showCV:GetBool() then return end
		if cookie.GetNumber(GUIDE_COOKIE, 0) == 0 then
			THE_THING.OpenGuideMenu(true)
		end
	end)
end)
