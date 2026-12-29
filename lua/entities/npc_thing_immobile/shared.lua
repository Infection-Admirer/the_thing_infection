AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Immobile Grapple-Thing"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false -- Spawned via Spawnmenu NPCs list

ENT.ThingVariant = "immobile"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = false
ENT.StartsDocile = false

function ENT:SetupDataTables()
	if self.BaseClass and self.BaseClass.SetupDataTables then
		self.BaseClass.SetupDataTables(self)
	end
	self:NetworkVar("Bool", 1, "IsHanging")
	self:NetworkVar("Vector", 0, "HangAnchor1")
	self:NetworkVar("Vector", 1, "HangAnchor2")
	self:NetworkVar("Vector", 2, "HangAnchor3")
end

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.ImmobileThing
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)
	local mdl = THE_THING.Config.Models.ImmobileThing
	if vis == 2 and mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(1.12, 0)
		self:SetMaterial("")
		self:SetColor(Color(210, 108, 110))
	elseif vis == 3 and mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(1.04, 0)
		self:SetMaterial("")
		self:SetColor(Color(215, 175, 168))
	elseif mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(1.0, 0)
		self:SetMaterial("")
		self:SetColor(Color(255, 255, 255))
	else
		self:SetModel("models/Gibs/Fast_Zombie_Torso.mdl")
		self:SetMaterial(THE_THING.Config.Models.FleshMaterial)
	end

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = 0
	self.RunSpeed = 0
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 0.9
	self.SpitCooldown = stats.SpitCooldown
	self.NextGrapplePull = CurTime() + 0.4
	self.NextPreyGrapple = CurTime() + 2.0
	self.NextHangAttempt = CurTime() + 1.2
	self.NextHangAnchorRefresh = 0
	self.HangTargetZ = nil
	self:SetIsHanging(false)

	self.loco:SetStepHeight(24)
	self.loco:SetJumpHeight(55)
	self.loco:SetDeathDropHeight(700)
	self.loco:SetAcceleration(750)
	self.loco:SetDeceleration(650)
end

function ENT:ApplyServerMutationVisuals()
	self.HasMutatedVisuals = true
end

-- Find 3 real ceiling / upper-wall anchor points above the Immobile Thing for movie-style mid-air hanging!
function ENT:FindCeilingHangAnchors(origin)
	origin = origin or (self:GetPos() + Vector(0, 0, 28))
	-- First verify there is an actual ceiling / roof structure overhead (90..360 units up)
	local trUp = util.TraceLine({
		start = origin,
		endpos = origin + Vector(0, 0, 360),
		filter = self,
		mask = MASK_SOLID_BRUSHONLY,
	})
	if not trUp.Hit or trUp.HitSky then return nil, nil end
	local ceilZ = trUp.HitPos.z
	if (ceilZ - origin.z) < 58 then return nil, nil end

	local rays = {
		Vector(0.55, 0.45, 0.95):GetNormalized(),
		Vector(-0.55, 0.48, 0.95):GetNormalized(),
		Vector(0.05, -0.62, 0.95):GetNormalized(),
	}
	local anchors = {}
	for i, dir in ipairs(rays) do
		local tr = util.TraceLine({
			start = origin,
			endpos = origin + dir * 380,
			filter = self,
			mask = MASK_SOLID_BRUSHONLY,
		})
		if tr.Hit and not tr.HitSky then
			anchors[i] = tr.HitPos
		else
			anchors[i] = Vector(origin.x + dir.x * 75, origin.y + dir.y * 75, ceilZ)
		end
	end
	return anchors, ceilZ
end

function ENT:StartCeilingHang()
	if not SERVER or self:GetIsHanging() or self:IsOnFire() then return false end
	local anchors, ceilZ = self:FindCeilingHangAnchors()
	if not anchors or not ceilZ then return false end

	-- Verify enough vertical clearance between floor and ceiling (at least 110u tall room)
	local trFloor = util.TraceLine({
		start = self:GetPos() + Vector(0, 0, 16),
		endpos = self:GetPos() - Vector(0, 0, 220),
		filter = self,
		mask = MASK_SOLID_BRUSHONLY,
	})
	local floorZ = trFloor.Hit and trFloor.HitPos.z or self:GetPos().z
	if (ceilZ - floorZ) < 110 then return false end

	self:SetHangAnchor1(anchors[1])
	self:SetHangAnchor2(anchors[2])
	self:SetHangAnchor3(anchors[3])
	self:SetIsHanging(true)
	self.HangTargetZ = math.Clamp(ceilZ - 58, floorZ + 48, ceilZ - 50)
	self.HangGoalPos = nil
	self.NextHangAnchorRefresh = CurTime() + 1.1

	-- Disable NextBot gravity cleanly so C++ locomotion never fights or rubber-bands our mid-air suspension!
	if self.loco and self.loco.SetGravity then
		self.loco:SetGravity(0)
		self.loco:SetVelocity(vector_origin)
	end

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if snd then self:EmitSound(snd, 88, math.random(112, 136), 0.95) end
	return true
end

function ENT:DropFromCeiling(cooldown)
	if not SERVER then return end
	if not self:GetIsHanging() then return end
	self:SetIsHanging(false)
	self:SetHangAnchor1(vector_origin)
	self:SetHangAnchor2(vector_origin)
	self:SetHangAnchor3(vector_origin)
	self.HangTargetZ = nil
	self.HangGoalPos = nil
	self.NextHangAttempt = CurTime() + (cooldown or 5.5)
	if self.loco then
		if self.loco.SetGravity then self.loco:SetGravity(600) end
		self.loco:SetVelocity(Vector(0, 0, -100))
	end
end

-- Per-frame buttery-smooth mid-air suspension & ceiling glide (runs in Think with gravity = 0 -> zero jitter!)
function ENT:Think()
	if SERVER then
		self:SyncNPCTargetBullseye()
		if self:GetIsHanging() and self:Health() > 0 and not self.HasDied then
			local dt = math.Clamp(FrameTime(), 0.005, 0.05)
			self:UpdateCeilingHangMotion(self.HangGoalPos, dt)
			self:NextThink(CurTime())
			return true
		end
	end
end

-- Smoothly suspend & swing the limbless Thing through mid-air on its 3 taut ceiling grapple hooks!
function ENT:UpdateCeilingHangMotion(goalPos, dt)
	if not SERVER or not self:GetIsHanging() then return end
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
		if self.loco and self.loco.SetGravity then self.loco:SetGravity(0) end
		if self.loco then self.loco:SetVelocity(vector_origin) end
		return
	end
	dt = dt or FrameTime()

	-- Drop down if burning!
	if self:IsOnFire() then
		self:DropFromCeiling(7.0)
		return
	end

	if self.loco and self.loco.SetGravity then
		self.loco:SetGravity(0)
	end

	local pos = self:GetPos()
	-- Periodically refresh ceiling hooks as we swing across the room!
	if CurTime() >= (self.NextHangAnchorRefresh or 0) then
		self.NextHangAnchorRefresh = CurTime() + 1.0
		local anchors, ceilZ = self:FindCeilingHangAnchors(pos + Vector(0, 0, 20))
		if not anchors or not ceilZ then
			self:DropFromCeiling(4.0)
			return
		end
		local trFloor = util.TraceLine({
			start = pos + Vector(0, 0, 10),
			endpos = pos - Vector(0, 0, 320),
			filter = self,
			mask = MASK_SOLID_BRUSHONLY,
		})
		local floorZ = trFloor.Hit and trFloor.HitPos.z or (pos.z - 60)
		if (ceilZ - floorZ) < 105 then
			self:DropFromCeiling(4.0)
			return
		end
		self:SetHangAnchor1(anchors[1])
		self:SetHangAnchor2(anchors[2])
		self:SetHangAnchor3(anchors[3])
		self.HangTargetZ = math.Clamp(ceilZ - 58, floorZ + 48, ceilZ - 50)
	end

	local targetZ = (self.HangTargetZ or pos.z) + math.sin(CurTime() * 2.4) * 5.0
	local dz = math.Clamp((targetZ - pos.z) * 3.8, -140, 180)
	local vx, vy = 0, 0

	if goalPos then
		local flat = Vector(goalPos.x - pos.x, goalPos.y - pos.y, 0)
		local dist = flat:Length()
		if dist > 48 then
			flat:Normalize()
			vx = flat.x * 195
			vy = flat.y * 195
			local targetYaw = flat:Angle().y
			local curAng = self:GetAngles()
			self:SetAngles(Angle(0, math.ApproachAngle(curAng.y, targetYaw, 240 * dt), 0))
		end
	end

	local nextPos = pos + Vector(vx * dt, vy * dt, dz * dt)
	local trMove = util.TraceHull({
		start = pos + Vector(0, 0, 4),
		endpos = nextPos + Vector(0, 0, 4),
		mins = Vector(-15, -15, 0),
		maxs = Vector(15, 15, 42),
		filter = self,
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	if not trMove.Hit and not trMove.StartSolid then
		self:SetPos(nextPos)
	else
		-- Try vertical-only adjust if horizontal path hits a wall/doorframe
		local trZ = util.TraceHull({
			start = pos + Vector(0, 0, 4),
			endpos = Vector(pos.x, pos.y, nextPos.z + 4),
			mins = Vector(-15, -15, 0),
			maxs = Vector(15, 15, 42),
			filter = self,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		if not trZ.Hit and not trZ.StartSolid then
			self:SetPos(Vector(pos.x, pos.y, nextPos.z))
		end
	end
	if self.loco then
		self.loco:SetVelocity(vector_origin)
	end
end

-- Fast movie-style skinny fleshy grappling-hook floor locomotion: fires 3 tendrils ahead and whips the limbless torso rapidly forward!
function ENT:PerformGrappleHookMove(goalPos, isCombat)
	if not SERVER or not goalPos then return false end
	local myPos = self:GetPos()
	local dir = goalPos - myPos
	dir.z = 0
	if dir:LengthSqr() < 16 then return false end
	dir:Normalize()

	self.NextGrapplePull = CurTime() + (isCombat and math.Rand(0.55, 0.85) or math.Rand(1.2, 1.8))
	self.loco:FaceTowards(goalPos)
	self:PlaySafeActivity({ ACT_RUN, ACT_WALK })

	-- Shoot 3 skinny fleshy grappling hooks into surfaces ahead/side-ahead to yank itself forward!
	local origin = myPos + Vector(0, 0, 24)
	local right = dir:Cross(Vector(0, 0, 1))
	local hooks = {
		(dir * 0.90 + right * 0.40 + Vector(0, 0, 0.20)):GetNormalized(),
		(dir * 0.90 - right * 0.40 + Vector(0, 0, 0.20)):GetNormalized(),
		(dir * 0.96 + Vector(0, 0, 0.08)):GetNormalized(),
	}

	for _, hdir in ipairs(hooks) do
		local tr = util.TraceLine({
			start = origin,
			endpos = origin + hdir * 380,
			filter = self,
			mask = MASK_SOLID_BRUSHONLY,
		})
		local anchor = tr.Hit and tr.HitPos or (origin + hdir * 260)
		net.Start("TheThing_TendrilBeam")
			net.WriteEntity(self)
			net.WriteEntity(NULL)
			net.WriteVector(origin)
			net.WriteVector(anchor)
			net.WriteFloat(0.55)
		net.Broadcast()
	end

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if snd then self:EmitSound(snd, 84, math.random(112, 138), 0.9) end

	-- Fast snappy grapple pull across the floor!
	if self.loco:IsOnGround() then
		self.loco:Jump()
	end
	local speed = isCombat and 540 or 380
	self.loco:SetVelocity(dir * speed + Vector(0, 0, 125))
	return true
end

-- Grapple a nearby NPC or Player with a skinny fleshy tendril and yank them inward/upward!
function ENT:PerformPreyGrapple(target)
	if not SERVER or not IsValid(target) then return false end
	local dist = self:GetPos():Distance(target:GetPos())
	if dist < 95 or dist > 520 then return false end

	local startPos = self:GetPos() + Vector(0, 0, 24)
	local endPos = target:WorldSpaceCenter()
	local tr = util.TraceLine({
		start = startPos,
		endpos = endPos,
		filter = { self, target },
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then return false end

	self.NextPreyGrapple = CurTime() + (THE_THING.Config.Stats.ImmobileThing.GrappleCooldown or 4.5)
	self.loco:FaceTowards(target:GetPos())
	self:PlaySafeActivity({ ACT_MELEE_ATTACK1 })

	net.Start("TheThing_TendrilBeam")
		net.WriteEntity(self)
		net.WriteEntity(target)
		net.WriteVector(startPos)
		net.WriteVector(endPos)
		net.WriteFloat(0.65)
	net.Broadcast()

	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if snd then self:EmitSound(snd, 90, math.random(92, 118), 0.95) end

	local dmg = DamageInfo()
	dmg:SetDamage(14)
	dmg:SetAttacker(self)
	dmg:SetInflictor(self)
	dmg:SetDamageType(DMG_SLASH)
	dmg:SetDamagePosition(endPos)
	target:TakeDamageInfo(dmg)
	THE_THING.SpawnBloodBurst(endPos, 4, 0.9)

	-- Yank prey straight toward our gaping torso (even lifting them off the ground if we're hanging on the ceiling!)
	local pull = (self:GetPos() - target:GetPos())
	if pull:LengthSqr() > 1 then
		pull:Normalize()
		local lift = self:GetIsHanging() and 280 or 160
		if target:IsPlayer() then
			target:SetVelocity(pull * 440 + Vector(0, 0, lift))
		elseif target.loco then
			target.loco:SetVelocity(pull * 380 + Vector(0, 0, lift))
		else
			target:SetVelocity(pull * 340 + Vector(0, 0, lift))
		end
	end

	if THE_THING.ApplyInfectionFluidSlow then
		THE_THING.ApplyInfectionFluidSlow(target, 3.0)
	end
	return true
end

function ENT:OnInjured(dmginfo)
	if SERVER and self:GetIsHanging() and (dmginfo:IsDamageType(DMG_BURN) or dmginfo:IsDamageType(DMG_BLAST) or dmginfo:GetDamage() >= 40) then
		self:DropFromCeiling(5.0)
	end
	if self.BaseClass and self.BaseClass.OnInjured then
		self.BaseClass.OnInjured(self, dmginfo)
	end
end

function ENT:OnKilled(dmginfo)
	self:DropFromCeiling(10)
	if self.BaseClass and self.BaseClass.OnKilled then
		self.BaseClass.OnKilled(self, dmginfo)
	end
end

function ENT:RunBehaviour()
	while IsValid(self) do
		if self:Health() <= 0 then return end
		self.loco:SetDesiredSpeed(0)
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.HangGoalPos = nil
			self.loco:SetVelocity(vector_origin)
			self:PlaySafeActivity({ ACT_IDLE })
			coroutine.wait(0.2)
			continue
		end

		if not IsValid(self.Enemy) or not self:IsValidPrey(self.Enemy) then
			self.Enemy = self:FindNearestPrey(1600)
		end

		-- Try hoisting up to hang in mid-air from the ceiling whenever indoors!
		if not self:GetIsHanging() and not self:IsOnFire() and CurTime() >= (self.NextHangAttempt or 0) then
			self.NextHangAttempt = CurTime() + 4.5
			if self:StartCeilingHang() then
				-- Successfully hoisted up on skinny ceiling tendrils!
			end
		end

		if IsValid(self.Enemy) then
			local target = self.Enemy
			local dist = self:GetPos():Distance(target:GetPos())
			self.loco:FaceTowards(target:GetPos())

			if dist <= (self.MeleeRange or 86) then
				self:PerformMeleeAttack(target)
			else
				if dist < 480 and CurTime() >= (self.NextPreyGrapple or 0) then
					self:PerformPreyGrapple(target)
				elseif dist < 820 and CurTime() >= (self.NextSpitTime or 0) then
					self.NextSpitTime = CurTime() + (self.SpitCooldown or 2.8)
					self:PlaySafeActivity({ ACT_MELEE_ATTACK1 })
					self:FireAcidSpit(target, 0)
				end
			end

			if self:GetIsHanging() then
				local flatDist = Vector(self:GetPos().x - target:GetPos().x, self:GetPos().y - target:GetPos().y, 0):Length()
				-- Signature Special: Ceiling Drop-Ambush (plummets onto prey directly below in a multi-tendril snare burst!)
				if flatDist <= 98 and (self:GetPos().z - target:GetPos().z) >= 65 and CurTime() >= (self.NextDropAmbush or 0) then
					self.NextDropAmbush = CurTime() + 9.0
					self:DropFromCeiling(5.5)
					self.loco:SetVelocity(Vector(0, 0, -240))
					local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
					if roar then self:EmitSound(roar, 96, math.random(84, 108), 1.0) end
					timer.Simple(0.35, function()
						if not IsValid(self) or self.HasDied or self:Health() <= 0 then return end
						local pos = self:GetPos()
						util.ScreenShake(pos, 8, 7, 0.75, 480)
						THE_THING.SpawnBloodBurst(pos + Vector(0, 0, 20), 9, 1.25)
						for _, vic in ipairs(ents.FindInSphere(pos, 145)) do
							if IsValid(vic) and vic ~= self and self:IsValidPrey(vic) then
								net.Start("TheThing_TendrilBeam")
									net.WriteEntity(self)
									net.WriteEntity(vic)
									net.WriteVector(pos + Vector(0, 0, 24))
									net.WriteVector(vic:WorldSpaceCenter())
									net.WriteFloat(0.65)
								net.Broadcast()
								local d = DamageInfo()
								d:SetDamage(30)
								d:SetDamageType(DMG_CLUB)
								d:SetAttacker(self)
								d:SetInflictor(self)
								d:SetDamagePosition(vic:WorldSpaceCenter())
								vic:TakeDamageInfo(d)
								if THE_THING.ApplyInfectionFluidSlow then
									THE_THING.ApplyInfectionFluidSlow(vic, 3.5)
								end
							end
						end
					end)
				else
					self.HangGoalPos = target:GetPos()
					self:PlaySafeActivity({ ACT_RUN, ACT_IDLE })
				end
				coroutine.wait(0.15)
			else
				self.HangGoalPos = nil
				if dist > 110 and CurTime() >= (self.NextGrapplePull or 0) then
					self:PerformGrappleHookMove(target:GetPos(), true)
				else
					self:PlaySafeActivity({ ACT_IDLE })
				end
				coroutine.wait(0.08)
			end
		else
			if self:GetIsHanging() then
				if not self.RoamTarget or CurTime() >= (self.NextRoamPick or 0) then
					self.RoamTarget = self:GetPos() + Vector(math.Rand(-240, 240), math.Rand(-240, 240), 0)
					self.NextRoamPick = CurTime() + 3.2
				end
				self.HangGoalPos = self.RoamTarget
				self:PlaySafeActivity({ ACT_IDLE })
				coroutine.wait(0.18)
			else
				self.HangGoalPos = nil
				if CurTime() >= (self.NextGrapplePull or 0) then
					local roam = self:GetPos() + Vector(math.Rand(-320, 320), math.Rand(-320, 320), 0)
					self:PerformGrappleHookMove(roam, false)
				else
					self:PlaySafeActivity({ ACT_IDLE })
				end
				coroutine.wait(0.10)
			end
		end
	end
end
