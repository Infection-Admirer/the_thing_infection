AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "THE TRUE FORM (5x Mega-Boss)"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "trueform"
ENT.CanSplitSpiderHead = false
ENT.CanReviveCorpse = false
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = false
ENT.StartsDocile = false
ENT.IsTrueFormBoss = true
ENT.AutomaticFrameAdvance = true

-- Local-space weak-point offsets matching the sculpted glowing eyes & vertical ribbed chest maws on true_form.mdl!
ENT.WeakPoints = {
	Vector(58,  0, 464), -- Crown central skull maw
	Vector(62,  0, 365), -- Upper chest maw
	Vector(62,  0, 295), -- Mid chest maw
	Vector(60, 22, 340), -- Right glowing chest eye
	Vector(60,-24, 330), -- Left glowing chest eye
}

function ENT:SetupDataTables()
	if self.BaseClass and self.BaseClass.SetupDataTables then
		self.BaseClass.SetupDataTables(self)
	end
	self:NetworkVar("Int", 4, "BossPhase")
	self:NetworkVar("String", 1, "BossTelegraph")
	self:NetworkVar("Float", 5, "BossTelegraphEnd")
end

function ENT:GetWeakPointPositions()
	local out = {}
	for _, off in ipairs(self.WeakPoints) do
		table.insert(out, self:LocalToWorld(off))
	end
	return out
end

function ENT:GetBossPhaseNumber()
	local frac = self:Health() / math.max(1, self:GetMaxHealth())
	if frac <= 0.25 then return 3 end
	if frac <= 0.60 then return 2 end
	return 1
end

function ENT:GetCooldownScale()
	local p = self:GetBossPhaseNumber()
	if p == 3 then return 0.65 end
	if p == 2 then return 0.80 end
	return 1.0
end

function ENT:SetTelegraph(text, duration)
	self:SetBossTelegraph(text or "")
	self:SetBossTelegraphEnd(duration and (CurTime() + duration) or 0)
end

function ENT:Initialize()
	self:SetCustomCollisionCheck(true)
	self:CollisionRulesChanged()

	if SERVER then
		-- Strict 5x clearance check even when spawned directly from the Spawnmenu!
		if THE_THING.HasTrueFormSpace and not THE_THING.HasTrueFormSpace(self:GetPos(), self) then
			for _, ply in ipairs(player.GetAll()) do
				if IsValid(ply) and ply:GetPos():DistToSqr(self:GetPos()) < (650 * 650) then
					ply:ChatPrint("[TRUE FORM] Not enough open space! Requires ~500u ceiling height and ~220u clear width (try outdoors!).")
				end
			end
			self:Remove()
			return
		end

		self:SetThingVariant("trueform")
		self:SetIsTransformed(true)
		self:SetBiomass(self.InitialBiomass or 10)
		self:SetVisualVariant(1)
		self:SetBossPhase(1)
		self:SetBossTelegraph("")
		self:SetBossTelegraphEnd(0)

		local mdl = THE_THING.Config.Models.TrueForm or "models/the_thing/true_form_v2.mdl"
		if util.IsValidModel(mdl) then
			self:SetModel(mdl)
		else
			self:SetModel("models/the_thing/amalgam_thing_v3.mdl")
			self:SetModelScale(4.5, 0)
		end

		-- Immediately orient toward the nearest player on emergence!
		local nearestPly, bestD = nil, math.huge
		for _, ply in ipairs(player.GetAll()) do
			if IsValid(ply) and ply:Alive() then
				local d = ply:GetPos():DistToSqr(self:GetPos())
				if d < bestD then bestD = d; nearestPly = ply end
			end
		end
		if IsValid(nearestPly) then
			local ang = (nearestPly:GetPos() - self:GetPos()):Angle()
			self:SetAngles(Angle(0, ang.y, 0))
		end

		-- Exact 6x source boss health!
		local baseHP = self.SourceBossMaxHP and (self.SourceBossMaxHP * 6) or (THE_THING.Config.Stats.TrueForm.Health or 9900)
		self:SetMaxHealth(baseHP)
		self:SetHealth(baseHP)

		self.WalkSpeed = 0
		self.RunSpeed = 0
		self:SetSolid(SOLID_BBOX)
		self:SetCollisionBounds(Vector(-96, -96, 0), Vector(96, 96, 480))
		self:SetCollisionGroup(COLLISION_GROUP_NPC)
		self:SetBloodColor(BLOOD_COLOR_RED)
		self.loco:SetDesiredSpeed(0)
		self.loco:SetStepHeight(0)
		self.loco:SetAcceleration(0)

		local now = CurTime()
		self.NextClawTime = now + 2.8
		self.NextRoarTime = now + 8.0
		self.NextVomitTime = now + 5.2
		self.NextGrabTime = now + 10.0
		self.NextSpawnTime = now + 7.5
		self.NextBossSync = 0
		self.NextStaggerTime = now + 4.0
		self.TrueFormBurnUntil = 0
		self.ClawAlt = false
		self.LockFacingUntil = 0

		self:CreateNPCTargetBullseye()
		self:CreateExtraBullseyes()

		self:PlayBossSequence("emerge", 1.0, 2.0)

		local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
		if roar then self:EmitSound(roar, 120, 48, 1.0) end
		util.ScreenShake(self:GetPos(), 16, 8, 2.2, 2200)
		THE_THING.BroadcastRadio("[OUTPOST 31] THE TRUE FORM HAS EMERGED! Aim for its glowing eyes & chest maws!", Color(255, 36, 36))
	end
end

function ENT:BodyUpdate()
	self:FrameAdvance()
end

function ENT:PlayBossSequence(seqName, rate, holdDuration)
	if not SERVER then return false end
	local seq = self:LookupSequence(seqName)
	if not seq or seq < 0 then
		seq = self:LookupSequence("idle")
		if not seq or seq < 0 then return false end
	end
	self:ResetSequence(seq)
	self:SetCycle(0)
	self:SetPlaybackRate(rate or 1.0)
	self.CurrentBossSeq = seqName
	self.CurrentBossSeqEnd = (holdDuration and holdDuration > 0) and (CurTime() + holdDuration) or 0
	return true
end

function ENT:GetLookTarget()
	if IsValid(self.Enemy) and (not self.Enemy:IsPlayer() or self.Enemy:Alive()) and self.Enemy:Health() > 0 then
		return self.Enemy
	end
	local nearest, bestD = nil, 3200 * 3200
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and not ply:IsFlagSet(FL_NOTARGET) then
			local d = ply:GetPos():DistToSqr(self:GetPos())
			if d < bestD then bestD = d; nearest = ply end
		end
	end
	return nearest
end

function ENT:GetBullseyeAnchorPos()
	return self:GetPos() + Vector(0, 0, 145)
end

function ENT:CreateExtraBullseyes()
	if not SERVER then return end
	self.ExtraBullseyes = self.ExtraBullseyes or {}
	for _, zOff in ipairs({ 260, 390 }) do
		local be = ents.Create("npc_bullseye")
		if IsValid(be) then
			be:SetPos(self:GetPos() + Vector(0, 0, zOff))
			be:SetKeyValue("health", "999999")
			be:SetKeyValue("minangle", "360")
			be:SetKeyValue("mindist", "0")
			be:SetKeyValue("spawnflags", "0")
			be:Spawn()
			be:Activate()
			be:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
			be:SetNoDraw(true)
			be.ThingParent = self
			table.insert(self.ExtraBullseyes, { ent = be, z = zOff })
		end
	end
end

function ENT:RemoveExtraBullseyes()
	if not istable(self.ExtraBullseyes) then return end
	for _, rec in ipairs(self.ExtraBullseyes) do
		if IsValid(rec.ent) then rec.ent:Remove() end
	end
	self.ExtraBullseyes = nil
end

function ENT:BroadcastBossHUD()
	if not SERVER then return end
	net.Start("TheThing_TrueFormBossHUD")
		net.WriteEntity(self)
		net.WriteBool(self:Health() > 0 and not self.HasDied)
		net.WriteUInt(math.max(0, math.Round(self:Health())), 16)
		net.WriteUInt(math.max(1, math.Round(self:GetMaxHealth())), 16)
		net.WriteUInt(math.Clamp(self:GetBiomass(), 0, 255), 8)
		net.WriteUInt(math.Clamp(self:GetBossPhaseNumber(), 1, 3), 3)
		local tele = (self:GetBossTelegraphEnd() > CurTime()) and self:GetBossTelegraph() or ""
		net.WriteString(tele)
		net.WriteFloat(math.max(0, self:GetBossTelegraphEnd() - CurTime()))
	net.Broadcast()
end

function ENT:Think()
	if SERVER then
		local now = CurTime()

		-- Keep smooth sequence playback running every server tick (even during death collapse!)
		self:NextThink(now)

		-- Suppress Source's visual onfire sprites at ALL times while preserving internal burn DoT!
		if self:IsOnFire() then
			self:Extinguish()
			self.TrueFormBurnUntil = math.max(self.TrueFormBurnUntil or 0, now + 4.5)
			self.LastBurnTime = now
		end

		if self.HasDied then
			return true
		end

		if self:Health() <= 0 then
			self:OnKilled(DamageInfo())
			return true
		end

		-- Continuously & smoothly rotate to face the player/prey at 66Hz (pauses briefly only during locked strike impact!)
		if not (THE_THING.IsAIDisabled and THE_THING.IsAIDisabled()) and now >= (self.LockFacingUntil or 0) then
			local lookTgt = self:GetLookTarget()
			if IsValid(lookTgt) then
				local toTgt = lookTgt:GetPos() - self:GetPos()
				if toTgt:Length2DSqr() > 16 then
					local desiredYaw = toTgt:Angle().y
					local curYaw = self:GetAngles().y
					local turnRate = (self.CurrentBossSeq ~= "idle") and 145 or 105
					local newYaw = math.ApproachAngle(curYaw, desiredYaw, FrameTime() * turnRate)
					self:SetAngles(Angle(0, newYaw, 0))
				end
			end
		end

		-- Auto-return to looping breathing idle once any one-shot animation completes
		if self.CurrentBossSeq ~= "idle" and (self.CurrentBossSeqEnd or 0) > 0 and now >= self.CurrentBossSeqEnd then
			self:PlayBossSequence("idle", 1.0, 0)
		end

		-- Tick internal invisible fire DoT at 120% fire scaling!
		if now < (self.TrueFormBurnUntil or 0) and now >= (self.NextInternalBurnTick or 0) then
			self.NextInternalBurnTick = now + 0.5
			local bd = DamageInfo()
			bd:SetDamage(9) -- scaled x1.20 inside sv_combat_hooks -> ~11 dmg/0.5s
			bd:SetDamageType(DMG_BURN)
			bd:SetAttacker(IsValid(self.LastBurnAttacker) and self.LastBurnAttacker or game.GetWorld())
			bd:SetInflictor(self)
			bd:SetDamagePosition(self:WorldSpaceCenter())
			self:TakeDamageInfo(bd)
		end

		-- Keep all 3 bullseyes synced cleanly
		self:SyncNPCTargetBullseye()
		if istable(self.ExtraBullseyes) then
			local basePos = self:GetPos()
			for _, rec in ipairs(self.ExtraBullseyes) do
				if IsValid(rec.ent) then
					rec.ent:SetPos(basePos + Vector(0, 0, rec.z))
				end
			end
		end

		local curP = self:GetBossPhaseNumber()
		if curP ~= self:GetBossPhase() then
			self:SetBossPhase(curP)
			self:PlayBossSequence("stagger", 1.0, 1.35)
			local r = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
			if r then self:EmitSound(r, 125, 44 + curP * 4, 1.0) end
			util.ScreenShake(self:GetPos(), 18, 9, 1.8, 2200)
			THE_THING.BroadcastRadio(string.format("[THE TRUE FORM] ENTERED PHASE %d!", curP), Color(255, 50, 40))
		end

		if now >= (self.NextBossSync or 0) then
			self.NextBossSync = now + 0.25
			self:BroadcastBossHUD()
		end
		return true
	end
end

-- Override BaseClass OnInjured: never walk/flee, track fire attacker for invisible burn DoT, flinch on heavy hits!
function ENT:OnInjured(dmginfo)
	if not SERVER or self.HasDied then return end
	local now = CurTime()
	self.LastDamagedTime = now
	if dmginfo:IsDamageType(DMG_BURN) or dmginfo:IsDamageType(DMG_SLOWBURN) then
		self.TrueFormBurnUntil = math.max(self.TrueFormBurnUntil or 0, now + 4.5)
		self.LastBurnTime = now
		self.LastBurnAttacker = dmginfo:GetAttacker()
		if self:IsOnFire() then self:Extinguish() end
	end
	-- Play stagger flinch animation on heavy weak-point or blast hits when idle
	if (dmginfo:GetDamage() >= 85 or dmginfo:IsExplosionDamage()) and now >= (self.NextStaggerTime or 0) and self.CurrentBossSeq == "idle" then
		self.NextStaggerTime = now + 7.5
		self:PlayBossSequence("stagger", 1.15, 1.15)
	end
	if self:Health() <= 0 and not self.HasDied then
		self:OnKilled(dmginfo)
	end
end

-- ABILITY 1: Cataclysmic Roar (15 DMG_SONIC to EVERYTHING within 1400u!)
function ENT:PerformTrueFormRoar()
	if not SERVER then return end
	local stats = THE_THING.Config.Stats.TrueForm
	self.NextRoarTime = CurTime() + (stats.RoarCooldown * self:GetCooldownScale())
	self:SetTelegraph("⚠ ROAR INCOMING — 15 SONIC DMG!", 1.25)
	self:BroadcastBossHUD()
	self:PlayBossSequence("roar", 1.0, 2.35)

	local rPre = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if rPre then self:EmitSound(rPre, 118, 42, 1.0) end
	coroutine.wait(1.25)
	if not IsValid(self) or self.HasDied or self:Health() <= 0 then return end

	local pos = self:GetPos()
	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if roar then self:EmitSound(roar, 130, 44, 1.0) end
	util.ScreenShake(pos, 18, 9, 1.8, 2200)

	net.Start("TheThing_TrueFormFX")
		net.WriteUInt(0, 2) -- 0 = Roar shockwave ring
		net.WriteVector(pos + Vector(0, 0, 220))
		net.WriteFloat(stats.RoarRadius or 1400)
	net.Broadcast()

	-- Deals exactly 15 sonic damage to EVERYTHING (players, NPCs, breakables, glass, props!)
	for _, ent in ipairs(ents.FindInSphere(pos, stats.RoarRadius or 1400)) do
		if IsValid(ent) and ent ~= self and ent:GetClass() ~= "npc_bullseye" then
			local cls = ent:GetClass()
			if cls == "func_breakable" or cls == "func_breakable_surf" then
				ent:Fire("Break", "", 0)
			elseif ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() then
				if not THE_THING.IsThingMonster(ent) then
					local dmg = DamageInfo()
					dmg:SetDamage(stats.RoarDamage or 15)
					dmg:SetDamageType(DMG_SONIC)
					dmg:SetAttacker(self)
					dmg:SetInflictor(self)
					dmg:SetDamagePosition(ent:WorldSpaceCenter())
					ent:TakeDamageInfo(dmg)
					if ent:IsPlayer() then
						ent:ViewPunch(Angle(math.Rand(-8, 8), math.Rand(-10, 10), math.Rand(-6, 6)))
					end
				end
			elseif cls == "prop_physics" then
				local d = DamageInfo()
				d:SetDamage(15)
				d:SetDamageType(DMG_SONIC)
				d:SetAttacker(self)
				d:SetInflictor(self)
				ent:TakeDamageInfo(d)
			end
		end
	end
	self:SetTelegraph("", 0)
	coroutine.wait(0.85)
end

-- ABILITY 2: Corrosive Vomit Barrage (75% delayed infection, strictly blocked by Hazmat!)
function ENT:PerformTrueFormVomit(target)
	if not SERVER or not IsValid(target) then return end
	local stats = THE_THING.Config.Stats.TrueForm
	self.NextVomitTime = CurTime() + (stats.VomitCooldown * self:GetCooldownScale())
	self:SetTelegraph("⚠ VOMIT BARRAGE — TAKE COVER!", 0.95)
	self:BroadcastBossHUD()
	self:PlayBossSequence("vomit", 1.0, 2.45)
	self:EmitSound("npc/barnacle/barnacle_gulp2.wav", 112, 46, 1.0)
	coroutine.wait(0.95)
	if not IsValid(self) or self.HasDied or self:Health() <= 0 or not IsValid(target) then return end

	local function spewVolley(spreads)
		if not IsValid(self) or self.HasDied or not IsValid(target) then return end
		local startPos = self:LocalToWorld(Vector(62, 0, 365))
		local baseDir = (target:WorldSpaceCenter() - startPos):GetNormalized()
		for _, yawOff in ipairs(spreads) do
			local v = ents.Create("ent_thing_trueform_vomit")
			if IsValid(v) then
				local ang = baseDir:Angle()
				ang.y = ang.y + yawOff
				ang.p = math.Clamp(ang.p - 14, -60, 45)
				v:SetPos(startPos)
				v:SetAngles(ang)
				v:SetOwner(self)
				v.SpitOwner = self
				v:Spawn()
				v:Activate()
				local phys = v:GetPhysicsObject()
				if IsValid(phys) then
					phys:SetVelocity(ang:Forward() * 760)
				end
			end
		end
	end

	local spreads = (self:GetBossPhaseNumber() >= 3) and { -22, -11, 0, 11, 22, -6, 6 } or { -16, -8, 0, 8, 16 }
	spewVolley(spreads)
	self:SetTelegraph("", 0)
	coroutine.wait(0.55)
	if IsValid(self) and not self.HasDied and self:Health() > 0 and IsValid(target) then
		self:EmitSound("npc/barnacle/barnacle_gulp1.wav", 108, 48, 0.95)
		spewVolley({ -12, 0, 12 })
	end
	coroutine.wait(0.75)
end

-- ABILITY 3: Massive Sweeping Claw Swipe (alternates dramatic left & right arm cleaves!)
function ENT:PerformTrueFormClaw(target)
	if not SERVER or not IsValid(target) then return end
	local stats = THE_THING.Config.Stats.TrueForm
	self.NextClawTime = CurTime() + (stats.ClawCooldown * self:GetCooldownScale())
	self.ClawAlt = not self.ClawAlt
	self:PlayBossSequence(self.ClawAlt and "claw_left" or "claw_right", 1.05, 1.35)
	self:SetNWFloat("TheThing_LastAttackTime", CurTime())
	local tear = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if tear then self:EmitSound(tear, 110, 56, 1.0) end
	coroutine.wait(0.62)
	if not IsValid(self) or self.HasDied or self:Health() <= 0 then return end

	local pos = self:GetPos()
	local fwd = self:GetForward()
	util.ScreenShake(pos, 10, 7, 0.7, 900)
	for _, ent in ipairs(ents.FindInSphere(pos + fwd * 120, stats.ClawRange or 320)) do
		if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
			local toE = (ent:GetPos() - pos); toE.z = 0
			if toE:LengthSqr() < 1 or fwd:Dot(toE:GetNormalized()) > 0.15 then
				local away = (toE:LengthSqr() > 1) and toE:GetNormalized() or fwd
				local dmg = DamageInfo()
				dmg:SetDamage(stats.ClawDamage or 65)
				dmg:SetDamageType(DMG_SLASH)
				dmg:SetAttacker(self)
				dmg:SetInflictor(self)
				dmg:SetDamagePosition(ent:WorldSpaceCenter())
				dmg:SetDamageForce(away * 48000 + Vector(0, 0, 18000))
				ent:TakeDamageInfo(dmg)
				THE_THING.SpawnBloodBurst(ent:WorldSpaceCenter(), 7, 1.3)
				if ent:IsPlayer() then
					ent:SetVelocity(away * 480 + Vector(0, 0, 260))
					ent:ViewPunch(Angle(12, math.Rand(-10, 10), math.Rand(-6, 6)))
				elseif ent.loco then
					ent.loco:SetVelocity(away * 420 + Vector(0, 0, 220))
				end
			end
		end
	end
	coroutine.wait(0.55)
end

-- ABILITY 4: Telegraphed Biomass Grab Attack (Pure physical dodge — NO QTE! Caught = turned into +1 Biomass!)
function ENT:PerformTrueFormGrab(target)
	if not SERVER or not IsValid(target) then return end
	local stats = THE_THING.Config.Stats.TrueForm
	self.NextGrabTime = CurTime() + (stats.GrabCooldown * self:GetCooldownScale())

	self:SetTelegraph("⚠ GRAB ATTACK — DODGE OUT OF REACH!", 1.45)
	self:BroadcastBossHUD()
	self:PlayBossSequence("grab", 1.0, 2.55)
	local r = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if r then self:EmitSound(r, 112, 60, 1.0) end

	-- Track target during initial windup, then lock facing for the last 0.45s so sidestepping dodges cleanly!
	coroutine.wait(1.0)
	if not IsValid(self) or self.HasDied or self:Health() <= 0 then return end
	local grabDir = self:GetForward()
	self.LockFacingUntil = CurTime() + 1.05
	coroutine.wait(0.45)
	if not IsValid(self) or self.HasDied or self:Health() <= 0 then return end

	local pos = self:GetPos()
	local range = stats.GrabRange or 380
	local mawPos = self:LocalToWorld(Vector(62, 0, 295))

	-- Sweeping physical reach cone: anyone who sidestepped / sprinted out dodges completely!
	local caught = nil
	local bestD = range + 1
	for _, ent in ipairs(ents.FindInSphere(pos, range)) do
		if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
			local toE = (ent:GetPos() - pos); toE.z = 0
			local d = toE:Length()
			if d > 1 and grabDir:Dot(toE / d) > 0.62 and d < bestD then
				bestD = d
				caught = ent
			end
		end
	end

	if IsValid(caught) then
		net.Start("TheThing_TendrilBeam")
			net.WriteEntity(self)
			net.WriteEntity(caught)
			net.WriteVector(mawPos)
			net.WriteVector(caught:WorldSpaceCenter())
			net.WriteFloat(1.1)
		net.Broadcast()

		local tear = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
		if tear then caught:EmitSound(tear, 108, 62, 1.0) end
		if caught:IsPlayer() then
			caught:ChatPrint("[TRUE FORM] You failed to dodge the Grab Attack — consumed into Biomass!")
			caught:ViewPunch(Angle(25, math.Rand(-18, 18), 14))
		end

		-- Consume into Biomass after brief brutal reel-in (pure physical dodge, no QTE!)
		timer.Simple(0.85, function()
			if not IsValid(self) or self.HasDied or not IsValid(caught) then return end
			local cPos = caught:WorldSpaceCenter()
			THE_THING.SpawnBloodBurst(cPos, 16, 1.8)
			local kill = DamageInfo()
			kill:SetDamage(9999)
			kill:SetDamageType(DMG_SLASH)
			kill:SetAttacker(self)
			kill:SetInflictor(self)
			kill:SetDamagePosition(cPos)
			caught:TakeDamageInfo(kill)
			self:SetBiomass(self:GetBiomass() + 1)
			self:SetHealth(math.min(self:GetMaxHealth(), self:Health() + 350))
			THE_THING.BroadcastRadio("[THE TRUE FORM] Consumed a victim into +1 Biomass!", Color(255, 55, 45))
		end)
	else
		self:EmitSound("physics/concrete/concrete_break2.wav", 98, 65, 1.0)
	end
	self:SetTelegraph("", 0)
	coroutine.wait(0.85)
end

-- ABILITY 5: Spawn Normal Things around outer perimeter (with full convulsion/ejection animation!)
function ENT:PerformSpawnNormalThings()
	if not SERVER then return end
	local stats = THE_THING.Config.Stats.TrueForm
	self.NextSpawnTime = CurTime() + (stats.SpawnCooldown * self:GetCooldownScale())
	if THE_THING.CountActiveThings() >= (THE_THING.CVars.MaxThings:GetInt() + 4) then return end

	self:PlayBossSequence("spawn_things", 1.0, 2.0)
	local tear = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if tear then self:EmitSound(tear, 112, 50, 1.0) end
	coroutine.wait(0.95)
	if not IsValid(self) or self.HasDied or self:Health() <= 0 then return end

	local phase = self:GetBossPhaseNumber()
	local pool = (phase >= 2)
		and { "npc_thing_palmer", "npc_thing_splitface", "npc_thing_spitter", "npc_thing_norris" }
		or  { "npc_thing_assimilator", "npc_thing_dog", "npc_thing_norris" }
	local count = (phase >= 3) and 2 or 1
	local myPos = self:GetPos()
	for i = 1, count do
		local ang = math.rad(math.random(0, 359))
		local cand = myPos + Vector(math.cos(ang) * 185, math.sin(ang) * 185, 24)
		local tr = util.TraceHull({
			start = cand,
			endpos = cand - Vector(0, 0, 140),
			mins = Vector(-15, -15, 0),
			maxs = Vector(15, 15, 68),
			filter = self,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		if tr.Hit and not tr.StartSolid then
			local cls = THE_THING.RandomFrom(pool)
			local child = ents.Create(cls)
			if IsValid(child) then
				child:SetPos(tr.HitPos + Vector(0, 0, 4))
				child:SetAngles(Angle(0, math.random(0, 359), 0))
				child.StartErupted = true
				child.StartTransforming = true
				child.TransformDuration = 1.0
				child.InitialEnemy = IsValid(self.Enemy) and self.Enemy or nil
				child:Spawn()
				child:Activate()
				THE_THING.SpawnBloodBurst(tr.HitPos + Vector(0, 0, 28), 8, 1.2)
			end
		end
	end
	coroutine.wait(0.85)
end

function ENT:RunBehaviour()
	-- Wait briefly for dramatic emergence animation on spawn
	coroutine.wait(1.85)
	while IsValid(self) do
		if self:Health() <= 0 or self.HasDied then return end
		self.loco:SetDesiredSpeed(0)
		self.loco:SetVelocity(vector_origin)

		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			if self.CurrentBossSeq ~= "idle" then self:PlayBossSequence("idle", 1.0, 0) end
			coroutine.wait(0.25)
			continue
		end

		self.Enemy = self:FindNearestPrey(2600)
		local now = CurTime()

		if IsValid(self.Enemy) then
			local tgt = self.Enemy
			local dist = self:GetPos():Distance(tgt:GetPos())

			if now >= (self.NextGrabTime or 0) and dist <= 400 and dist >= 100 then
				self:PerformTrueFormGrab(tgt)
			elseif now >= (self.NextRoarTime or 0) and dist <= 1350 then
				self:PerformTrueFormRoar()
			elseif now >= (self.NextClawTime or 0) and dist <= 340 then
				self:PerformTrueFormClaw(tgt)
			elseif now >= (self.NextVomitTime or 0) and dist <= 1250 then
				self:PerformTrueFormVomit(tgt)
			elseif now >= (self.NextSpawnTime or 0) then
				self:PerformSpawnNormalThings()
			else
				if self.CurrentBossSeq ~= "idle" and now >= (self.CurrentBossSeqEnd or 0) then
					self:PlayBossSequence("idle", 1.0, 0)
				end
			end
		else
			if self.CurrentBossSeq ~= "idle" and now >= (self.CurrentBossSeqEnd or 0) then
				self:PlayBossSequence("idle", 1.0, 0)
			end
		end

		coroutine.wait(0.18)
	end
end

function ENT:OnKilled(dmginfo)
	if not SERVER or self.HasDied then return end
	self.HasDied = true
	self.LockFacingUntil = CurTime() + 10.0
	self:RemoveNPCTargetBullseye()
	self:RemoveExtraBullseyes()
	self:SetTelegraph("", 0)
	self:BroadcastBossHUD()
	self:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
	self:PlayBossSequence("death", 1.0, 2.75)

	local pos = self:GetPos()
	local r = THE_THING.RandomFrom(THE_THING.Config.Sounds.BlairRoar)
	if r then self:EmitSound(r, 130, 36, 1.0) end
	util.ScreenShake(pos, 22, 10, 3.0, 2800)
	THE_THING.SpawnBloodBurst(pos + Vector(0, 0, 280), 16, 2.0)
	THE_THING.BroadcastRadio("[OUTPOST 31] THE TRUE FORM HAS BEEN DESTROYED!", Color(110, 255, 130))
	hook.Run("OnNPCKilled", self, IsValid(dmginfo:GetAttacker()) and dmginfo:GetAttacker() or game.GetWorld(), IsValid(dmginfo:GetInflictor()) and dmginfo:GetInflictor() or self)

	-- Dramatic multi-stage collapse bursts during the 2.65s death animation before dissolving!
	timer.Simple(0.95, function()
		if not IsValid(self) then return end
		THE_THING.SpawnBloodBurst(self:GetPos() + Vector(0, 0, 210), 18, 2.2)
		local tSnd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
		if tSnd then self:EmitSound(tSnd, 120, 48, 1.0) end
	end)
	timer.Simple(1.85, function()
		if not IsValid(self) then return end
		THE_THING.SpawnBloodBurst(self:GetPos() + Vector(0, 0, 120), 22, 2.4)
		util.ScreenShake(self:GetPos(), 16, 8, 1.4, 2200)
	end)
	timer.Simple(2.65, function()
		if not IsValid(self) then return end
		THE_THING.SpawnBloodBurst(self:GetPos() + Vector(0, 0, 80), 28, 2.6)
		self:Remove()
	end)
end

function ENT:OnRemove()
	if SERVER then
		self:RemoveExtraBullseyes()
		net.Start("TheThing_TrueFormBossHUD")
			net.WriteEntity(self)
			net.WriteBool(false)
			net.WriteUInt(0, 16)
			net.WriteUInt(1, 16)
			net.WriteUInt(0, 8)
			net.WriteUInt(1, 3)
			net.WriteString("")
			net.WriteFloat(0)
		net.Broadcast()
	end
	if self.BaseClass and self.BaseClass.OnRemove then
		self.BaseClass.OnRemove(self)
	end
end
