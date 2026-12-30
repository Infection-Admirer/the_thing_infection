AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Norris Spider-Head"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "spiderhead"
ENT.CanSplitSpiderHead = false
ENT.CanReviveCorpse = false
ENT.CanEvolveToBlair = false
ENT.StartsDocile = false

function ENT:SetupDataTables()
	if self.BaseClass and self.BaseClass.SetupDataTables then
		self.BaseClass.SetupDataTables(self)
	end
	self:NetworkVar("Entity", 0, "LatchedVictim")
	self:NetworkVar("Float", 2, "LatchEndTime")
end

-- Prevent physics pushing/clipping between a latched Spider-Head and its victim while keeping it 100% shootable!
hook.Add("ShouldCollide", "TheThing_SpiderHeadLatchNoCollideVictim", function(ent1, ent2)
	if not IsValid(ent1) or not IsValid(ent2) then return end
	if ent1:GetClass() == "npc_thing_spiderhead" and ent1.GetLatchedVictim and ent1:GetLatchedVictim() == ent2 then
		return false
	end
	if ent2:GetClass() == "npc_thing_spiderhead" and ent2.GetLatchedVictim and ent2:GetLatchedVictim() == ent1 then
		return false
	end
end)

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.SpiderHead
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)
	local mdl = THE_THING.Config.Models.SpiderHead
	if vis == 2 and mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(1.10, 0)
		self:SetMaterial("")
		self:SetColor(Color(215, 118, 118))
	elseif vis == 3 and mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(0.94, 0)
		self:SetMaterial("")
		self:SetColor(Color(218, 202, 192))
	elseif mdl and util.IsValidModel(mdl) then
		self:SetModel(mdl)
		self:SetModelScale(1.0, 0)
		self:SetMaterial("")
		self:SetColor(Color(255, 255, 255))
	else
		self:SetModel("models/headcrabclassic.mdl")
		self:SetMaterial(THE_THING.Config.Models.FleshMaterial)
	end

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 0.72
	self.SpitCooldown = stats.LeapCooldown
	self.NextLatchTime = CurTime() + 1.2
	self.HideSpot = nil
	self.IsLeapingToHead = false
	self.IsLatched = false

	self.loco:SetStepHeight(22)
	self.loco:SetJumpHeight(86)
	self.loco:SetDeathDropHeight(700)
	self.loco:SetAcceleration(950)
	self.loco:SetDeceleration(900)
end

function ENT:ApplyServerMutationVisuals()
	self.HasMutatedVisuals = true
end

if SERVER then
	THE_THING.ActiveSpiderQTE = THE_THING.ActiveSpiderQTE or {}

	local QTE_KEYS = {
		{ name = "SPACE", code = KEY_SPACE, inBit = IN_JUMP },
		{ name = "E",     code = KEY_E,     inBit = IN_USE },
		{ name = "A",     code = KEY_A,     inBit = IN_MOVELEFT },
		{ name = "D",     code = KEY_D,     inBit = IN_MOVERIGHT },
	}

	function ENT:SendQTEState(ply, active, timeLeft, progress, keyName)
		if not IsValid(ply) or not ply:IsPlayer() then return end
		net.Start("TheThing_SpiderQTE")
			net.WriteBool(active == true)
			net.WriteFloat(math.max(0, timeLeft or 0))
			net.WriteUInt(math.Clamp(math.Round(progress or 0), 0, 100), 7)
			net.WriteString(keyName or "SPACE")
		net.Send(ply)
	end

	function ENT:GetVictimHeadPos(victim)
		if not IsValid(victim) then return self:GetPos() end
		if victim:IsPlayer() then
			-- Sit cleanly atop the player's head crown (zero near-plane camera clipping, visible in 3rd person & shootable by allies!)
			return victim:EyePos() + Vector(0, 0, 10)
		end
		local hb = victim:LookupBone("ValveBiped.Bip01_Head1")
		if hb and hb >= 0 then
			local bpos = victim:GetBonePosition(hb)
			if bpos and bpos ~= victim:GetPos() and bpos:LengthSqr() > 1 then
				return bpos + Vector(0, 0, 6)
			end
		end
		return victim:EyePos() + Vector(0, 0, 5)
	end

	-- Per-frame 66Hz smooth tracking for BOTH parabolic leap-to-head AND latched head grip (zero gravity jitter!)
	function ENT:Think()
		if self.BaseClass and self.BaseClass.Think then
			self.BaseClass.Think(self)
		end
		if self:Health() <= 0 or self.HasDied then return end

		local now = CurTime()
		if self.IsLeapingToHead then
			local targetAlive = IsValid(self.LeapTarget) and ((self.LeapTarget:IsPlayer() and self.LeapTarget:Alive()) or (not self.LeapTarget:IsPlayer() and self.LeapTarget:Health() > 0))
			if not targetAlive or now > ((self.LeapStartTime or now) + 1.5) then
				self:DetachFromHead(false)
				return
			end
			local dur = math.max(0.12, self.LeapDuration or 0.34)
			local t = math.Clamp((now - (self.LeapStartTime or now)) / dur, 0, 1)
			local startPos = self.LeapStartPos or self:GetPos()
			local endPos = self:GetVictimHeadPos(self.LeapTarget)
			local arcPos = LerpVector(t, startPos, endPos)
			arcPos.z = arcPos.z + math.sin(t * math.pi) * 34
			self:SetPos(arcPos)
			local dir = (endPos - startPos)
			if dir:LengthSqr() > 4 then
				local ang = dir:Angle()
				ang.p = Lerp(t, -28, 12)
				ang.r = 0
				self:SetAngles(ang)
			end
			if self.loco then
				self.loco:SetGravity(0)
				self.loco:SetVelocity(vector_origin)
			end
			self:SyncNPCTargetBullseye()
		elseif self.IsLatched then
			local victim = self:GetLatchedVictim()
			if IsValid(victim) and ((victim:IsPlayer() and victim:Alive()) or (not victim:IsPlayer() and victim:Health() > 0)) then
				local hPos = self:GetVictimHeadPos(victim)
				self:SetPos(hPos)
				local vYaw = victim:IsPlayer() and victim:EyeAngles().y or victim:GetAngles().y
				self:SetAngles(Angle(math.sin(now * 18) * 12, vYaw + 180 + math.cos(now * 11) * 14, math.cos(now * 15) * 14))
				if self.loco then
					self.loco:SetGravity(0)
					self.loco:SetVelocity(vector_origin)
				end
				self:SyncNPCTargetBullseye()
			else
				self:DetachFromHead(false)
			end
		end
	end

	function ENT:DetachFromHead(wasRippedOff)
		local victim = self:GetLatchedVictim()
		self:SetLatchedVictim(NULL)
		self:SetLatchEndTime(0)
		self.IsLatched = false
		self.IsLeapingToHead = false
		self.LeapTarget = nil
		self:CollisionRulesChanged()

		if self.loco and self.loco.SetGravity then
			self.loco:SetGravity(1000)
		end

		if IsValid(victim) and victim:IsPlayer() then
			THE_THING.ActiveSpiderQTE[victim] = nil
			self:SendQTEState(victim, false, 0, 0, "")
		end

		if wasRippedOff and IsValid(victim) then
			self.NextLatchTime = CurTime() + 9.0
			local fling = victim:IsPlayer() and victim:GetAimVector() or victim:GetForward()
			fling.z = 0.28
			fling:Normalize()
			self:SetPos(victim:EyePos() + fling * 38)
			if self.loco then
				self.loco:SetVelocity(fling * 340 + Vector(0, 0, 190))
			end
			local dmg = DamageInfo()
			dmg:SetDamage(35)
			dmg:SetDamageType(DMG_CLUB)
			dmg:SetAttacker(victim)
			dmg:SetInflictor(victim)
			self:TakeDamageInfo(dmg)
			if victim:IsPlayer() then
				victim:ChatPrint("[SURVIVED] You ripped the Norris Spider-Head off your head!")
			end
		end
	end

	-- Hide whenever >= 2 uninfected NPCs/players are nearby OR any nearby threat wields a Flamethrower!
	function ENT:ShouldHideFromThreats()
		if self.IsLatched or self.IsLeapingToHead then return false, nil end
		local myPos = self:GetPos()
		local threatCount = 0
		local seesFlamethrower = false
		local nearestThreat = nil
		local nearestDistSq = 650 * 650

		for _, ent in ipairs(ents.FindInSphere(myPos, 620)) do
			if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
				threatCount = threatCount + 1
				local dSq = myPos:DistToSqr(ent:GetPos())
				if dSq < nearestDistSq then
					nearestDistSq = dSq
					nearestThreat = ent
				end
				local wep = ent.GetActiveWeapon and ent:GetActiveWeapon() or nil
				if IsValid(wep) and wep:GetClass() == "weapon_thing_flamethrower" then
					seesFlamethrower = true
				end
			end
		end

		return (threatCount >= 2 or seesFlamethrower), nearestThreat
	end

	function ENT:FindHideSpot(threat)
		local myPos = self:GetPos()
		local away = IsValid(threat) and (myPos - threat:GetPos()) or VectorRand()
		away.z = 0
		if away:LengthSqr() < 1 then away = Vector(1, 0, 0) end
		away:Normalize()

		local bestPos, bestScore = nil, -1e9
		for _, prop in ipairs(ents.FindInSphere(myPos, 640)) do
			if IsValid(prop) and (prop:GetClass() == "prop_physics" or prop:GetClass() == "prop_dynamic") then
				local pPos = prop:GetPos()
				local d = myPos:Distance(pPos)
				if d > 55 and d < 620 then
					local score = (IsValid(threat) and pPos:Distance(threat:GetPos()) or 300) - d * 0.45
					if score > bestScore then
						bestScore = score
						bestPos = pPos + away * 22
					end
				end
			end
		end

		if bestPos then return bestPos end
		local tr = util.TraceLine({
			start = myPos + Vector(0, 0, 16),
			endpos = myPos + away * 380 + Vector(0, 0, 16),
			filter = self,
			mask = MASK_NPCSOLID_BRUSHONLY,
		})
		return tr.HitPos - away * 28
	end

	-- Smooth 0.34s parabolic Jump-to-Head + 10-second shootable Head-Latch Assimilation (with interactive Player QTE!)
	function ENT:LatchOntoHead(victim)
		if not IsValid(victim) or not self:IsValidPrey(victim) then return false end
		if self.IsLatched or self.IsLeapingToHead then return false end

		-- Verify clear sightline before leaping onto head
		local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(self:WorldSpaceCenter() + Vector(0, 0, 8), self:GetVictimHeadPos(victim), { self, victim, self.NPCTargetBullseye })
		if not canSee then return false end

		-- PHASE 1: Smooth 0.34s parabolic jump arc straight onto the victim's head!
		self.IsLeapingToHead = true
		self.LeapTarget = victim
		self.LeapStartPos = self:GetPos()
		self.LeapStartTime = CurTime()
		self.LeapDuration = math.Clamp(self:GetPos():Distance(self:GetVictimHeadPos(victim)) / 540, 0.22, 0.42)
		self:SetLatchedVictim(victim)
		self:CollisionRulesChanged()
		if self.loco then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetGravity(0)
			self.loco:SetVelocity(vector_origin)
		end

		local leapSnd = THE_THING.RandomFrom(THE_THING.Config.Sounds.SpiderSkitter)
		if leapSnd then self:EmitSound(leapSnd, 92, math.random(124, 148), 1.0) end

		local leapEnd = self.LeapStartTime + self.LeapDuration
		while IsValid(self) and self:Health() > 0 and not self.HasDied and CurTime() < leapEnd do
			if not IsValid(victim) or (victim:IsPlayer() and not victim:Alive()) or (not victim:IsPlayer() and victim:Health() <= 0) then
				self:DetachFromHead(false)
				return false
			end
			if self.LeapStartPos:Distance(victim:GetPos()) > 420 then
				self:DetachFromHead(false)
				return false
			end
			coroutine.yield()
		end

		self.IsLeapingToHead = false
		self.LeapTarget = nil

		if not IsValid(self) or self:Health() <= 0 or self.HasDied or not IsValid(victim) or not self:IsValidPrey(victim) then
			self:DetachFromHead(false)
			return false
		end

		-- HL2 Hazmat Suit 100% blocks Spider-Head head-latch infection upon impact!
		if THE_THING.CanSpiderHeadInfect and not THE_THING.CanSpiderHeadInfect(victim) then
			self:DetachFromHead(false)
			self.NextLatchTime = CurTime() + 6.0
			victim:EmitSound("physics/rubber/rubber_tire_impact_soft2.wav", 86, 118, 0.95)
			if victim:IsPlayer() then
				victim:ChatPrint("[HAZMAT] Your HL2 Hazmat helmet deflected the Spider-Head latch!")
			end
			local bounce = (self:GetPos() - victim:GetPos())
			bounce.z = 0
			if bounce:LengthSqr() < 1 then bounce = Vector(1, 0, 0) else bounce:Normalize() end
			if self.loco then self.loco:SetVelocity(bounce * 260 + Vector(0, 0, 160)) end
			return false
		end

		-- PHASE 2: Head-Latch Assimilation
		--   - Against NPCs: 1.8s violent face-latch struggle (shootable by allies), then NPC collapses dead & revives as a Thing in 10s!
		--   - Against Players: 10.0s interactive QTE struggle!
		self.IsLatched = true
		self:SetLatchedVictim(victim)
		self:CollisionRulesChanged()
		local isPlayerVictim = victim:IsPlayer()
		local latchDuration = isPlayerVictim and 10.0 or 1.8
		local latchEnd = CurTime() + latchDuration
		self:SetLatchEndTime(latchEnd)
		self.QTEProgress = 0
		self.QTEKeyIdx = 1
		self.NextQTEKeySwap = CurTime() + 2.2
		self.NextLatchSound = 0
		self.NextVictimPanic = 0

		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
		if snd then self:EmitSound(snd, 96, math.random(122, 145), 1.0) end
		THE_THING.SpawnBloodBurst(self:GetVictimHeadPos(victim), 5, 0.9)

		if isPlayerVictim then
			THE_THING.ActiveSpiderQTE[victim] = self
			self:SendQTEState(victim, true, latchDuration, 0, QTE_KEYS[1].name)
			victim:ViewPunch(Angle(10, math.Rand(-8, 8), math.Rand(-6, 6)))
			victim:ChatPrint("[DANGER] A Spider-Head latched onto your head! Mash the prompted QTE key before 10s expires!")
		end

		-- Alert nearby armed allies immediately so they can shoot the Spider-Head off the victim's head!
		if THE_THING.AlertWitnessesToThing then
			THE_THING.AlertWitnessesToThing(self, 1050)
		end

		while IsValid(self) and self:Health() > 0 and not self.HasDied and self.IsLatched do
			if not IsValid(victim) or (isPlayerVictim and not victim:Alive()) or (not isPlayerVictim and victim:Health() <= 0) then
				self:DetachFromHead(false)
				return false
			end

			local now = CurTime()
			local rem = latchEnd - now
			local hPos = self:GetVictimHeadPos(victim)

			if now >= (self.NextLatchSound or 0) then
				self.NextLatchSound = now + (isPlayerVictim and 1.35 or 0.65)
				local crunch = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
				if crunch then self:EmitSound(crunch, 86, math.random(105, 130), 0.9) end
				THE_THING.SpawnBloodBurst(hPos, 2, 0.7)
				if isPlayerVictim then
					victim:ViewPunch(Angle(math.Rand(-4, 4), math.Rand(-5, 5), math.Rand(-3, 3)))
				end
			end

			-- Make latched victim NPC visibly panic/cower & cry out while trying to claw it off!
			if not isPlayerVictim and victim:IsNPC() and now >= (self.NextVictimPanic or 0) then
				self.NextVictimPanic = now + 2.0
				victim:EmitSound("vo/npc/male01/pain0" .. math.random(1, 9) .. ".wav", 84, math.random(95, 110), 0.9)
				if victim.SetSchedule then
					victim:SetSchedule(SCHED_COWER)
				end
			end

			if isPlayerVictim then
				if now >= (self.NextQTEKeySwap or 0) then
					self.NextQTEKeySwap = now + 2.2
					self.QTEKeyIdx = ((self.QTEKeyIdx or 1) % #QTE_KEYS) + 1
				end
				self:SendQTEState(victim, true, rem, self.QTEProgress or 0, QTE_KEYS[self.QTEKeyIdx].name)

				if (self.QTEProgress or 0) >= 100 then
					self:DetachFromHead(true)
					return false
				end
			end

			if rem <= 0 then
				THE_THING.SpawnBloodBurst(hPos, 10, 1.3)
				local shriek = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
				if shriek then victim:EmitSound(shriek, 95, math.random(95, 118), 1.0) end

				if isPlayerVictim then
					THE_THING.ActiveSpiderQTE[victim] = nil
					self:SendQTEState(victim, false, 0, 0, "")
					THE_THING.InfectPlayer(victim, self, false)
				else
					-- NPC collapses dead immediately and revives as a live Thing after 10 seconds (cancelable by fire)!
					if THE_THING.KillNPCForSpiderRevive then
						THE_THING.KillNPCForSpiderRevive(victim, self, 10.0)
					else
						THE_THING.InfectNPC(victim, self, false)
					end
				end
				self:RemoveNPCTargetBullseye()
				self:Remove()
				return true
			end

			coroutine.wait(0.08)
		end

		self:DetachFromHead(false)
		return false
	end

	function ENT:OnKilled(dmginfo)
		self:DetachFromHead(false)
		if self.BaseClass and self.BaseClass.OnKilled then
			self.BaseClass.OnKilled(self, dmginfo)
		end
	end

	function ENT:OnRemove()
		self:DetachFromHead(false)
		if self.BaseClass and self.BaseClass.OnRemove then
			self.BaseClass.OnRemove(self)
		end
	end

	local function AdvancePlayerSpiderQTE(ply, spider)
		if not IsValid(ply) or not IsValid(spider) or not spider.IsLatched then return end
		local now = CurTime()
		if now < (spider.NextQTECredit or 0) then return end
		spider.NextQTECredit = now + 0.08
		spider.QTEProgress = math.min(100, (spider.QTEProgress or 0) + 12)
		ply:ViewPunch(Angle(math.Rand(-2.5, 2.5), math.Rand(-3.5, 3.5), math.Rand(-2, 2)))
		ply:EmitSound("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 3) .. ".wav", 74, math.random(105, 125), 0.75)
	end

	-- Interactive Player QTE input handler (supports BOTH raw PlayerButtonDown AND bound KeyPress!)
	hook.Add("PlayerButtonDown", "TheThing_SpiderQTEInput", function(ply, btn)
		local spider = THE_THING.ActiveSpiderQTE and THE_THING.ActiveSpiderQTE[ply] or nil
		if not IsValid(spider) or not spider.IsLatched then
			if THE_THING.ActiveSpiderQTE then THE_THING.ActiveSpiderQTE[ply] = nil end
			return
		end
		local expected = QTE_KEYS[spider.QTEKeyIdx or 1]
		if expected and btn == expected.code then
			AdvancePlayerSpiderQTE(ply, spider)
		end
	end)

	hook.Add("KeyPress", "TheThing_SpiderQTEKeyPressFallback", function(ply, keyBit)
		local spider = THE_THING.ActiveSpiderQTE and THE_THING.ActiveSpiderQTE[ply] or nil
		if not IsValid(spider) or not spider.IsLatched then return end
		local expected = QTE_KEYS[spider.QTEKeyIdx or 1]
		if expected and keyBit == expected.inBit then
			AdvancePlayerSpiderQTE(ply, spider)
		end
	end)
end

function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	if self.IsLatched or self.IsLeapingToHead then return end
	self.NextSpitTime = CurTime() + (self.SpitCooldown or 4.5)

	local dist = self:GetPos():Distance(target:GetPos())
	if self.loco:IsOnGround() and dist < 320 then
		local leapDir = (target:WorldSpaceCenter() - self:GetPos()):GetNormalized()
		self.loco:Jump()
		self.loco:SetVelocity(leapDir * 520 + Vector(0, 0, 240))
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.SpiderSkitter)
		if snd then self:EmitSound(snd, 84, math.random(112, 136), 0.95) end
	end
end

function ENT:RunBehaviour()
	while IsValid(self) do
		if self:Health() <= 0 then return end

		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			self:PlaySafeActivity({ ACT_IDLE })
			coroutine.wait(0.2)
		elseif self.ThingVentCrawling then
			self.loco:SetDesiredSpeed(0)
			coroutine.yield()
		else
			-- Priority 1: Cautious hiding when >= 2 NPCs/players are nearby OR anyone holds a Flamethrower!
			local shouldHide, threat = self:ShouldHideFromThreats()
			if shouldHide then
				if not self.HideSpot or (IsValid(threat) and self.HideSpot:Distance(threat:GetPos()) < 220) then
					self.HideSpot = self:FindHideSpot(threat)
				end
				if self.HideSpot then
					if self:GetPos():DistToSqr(self.HideSpot) < (52 * 52) then
						self.loco:SetDesiredSpeed(0)
						self:PlaySafeActivity({ ACT_IDLE })
						coroutine.wait(0.25)
					else
						self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
						self.loco:SetDesiredSpeed(self.RunSpeed or 365)
						local steer = self:ComputeSteerPoint(self.HideSpot)
						self.loco:Approach(steer, 1)
						self.loco:FaceTowards(steer)
						if self.loco:IsStuck() then
							self.HideSpot = nil
							self:RecoverFromStuck()
						end
					end
				end
				coroutine.yield()
			else
				self.HideSpot = nil
				-- Solo non-flamethrower victim -> stalk, parabolic jump onto head & 10s latch!
				self:RefreshPreyTarget(1400)

				if IsValid(self.Enemy) then
					local dist = self:GetPos():Distance(self.Enemy:GetPos())
					if dist <= 235 and CurTime() >= (self.NextLatchTime or 0) and math.Rand(0, 1) < 0.70 then
						local latched = self:LatchOntoHead(self.Enemy)
						if not latched then
							self.NextLatchTime = CurTime() + 4.0
						end
					elseif dist <= (self.MeleeRange or 64) then
						self:PerformMeleeAttack(self.Enemy)
					else
						-- Signature Special: Skitter Ambush Burst (brief 1.5s speed surge + erratic dart closing on isolated victim)
						local rushSpeed = self.RunSpeed or 365
						if dist > 180 and dist < 560 and CurTime() >= (self.NextSkitterBurst or 0) then
							self.NextSkitterBurst = CurTime() + 5.5
							self.SkitterBurstEnd = CurTime() + 1.5
							local sk = THE_THING.RandomFrom(THE_THING.Config.Sounds.SpiderSkitter)
							if sk then self:EmitSound(sk, 88, math.random(128, 152), 0.9) end
						end
						if CurTime() < (self.SkitterBurstEnd or 0) then
							rushSpeed = rushSpeed * 1.32
						end
						self:PlaySafeActivity({ ACT_RUN, ACT_WALK })
						local status = self:ChaseStep(self.Enemy, rushSpeed, math.min(210, self.MeleeRange or 64))
						if status == "reached" and IsValid(self.Enemy) then
							if CurTime() >= (self.NextLatchTime or 0) and math.Rand(0, 1) < 0.70 then
								self:LatchOntoHead(self.Enemy)
							else
								self:PerformMeleeAttack(self.Enemy)
							end
						end
					end
				elseif self.InvestigatePos and CurTime() < (self.InvestigateUntil or 0) and self.InvestigateLastKnownSpot then
					self:InvestigateLastKnownSpot(4.5)
				else
					self:PlaySafeActivity({ ACT_WALK, ACT_IDLE })
					self.loco:SetDesiredSpeed(self.WalkSpeed or 180)
					local goal = self:GetPos() + Vector(math.Rand(-260, 260), math.Rand(-260, 260), 0)
					local endT = CurTime() + 1.8
					while IsValid(self) and CurTime() < endT do
						if self:ShouldHideFromThreats() or IsValid(self:FindNearestPrey(900)) then break end
						local steer = self:ComputeSteerPoint(goal)
						self.loco:Approach(steer, 1)
						self.loco:FaceTowards(steer)
						coroutine.yield()
					end
				end
				coroutine.yield()
			end
		end
	end
end
