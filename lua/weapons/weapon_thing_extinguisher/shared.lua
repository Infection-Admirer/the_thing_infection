AddCSLuaFile()

SWEP.PrintName = "CO2 Fire Extinguisher"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Pressurized CO2 Spray Stream | RMB: Wide CO2 Cloud Blast & Self-Extinguish | R: Vent / Repressurize"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 3
SWEP.SlotPos = 4
SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = 100
SWEP.Primary.DefaultClip = 100
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/the_thing/v_thing_extinguisher.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_extinguisher.mdl")
SWEP.ViewModelFOV = 60
SWEP.UseHands = false

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Spraying")
	self:NetworkVar("Float", 0, "BurstTime")
end

function SWEP:Initialize()
	self:SetHoldType("shotgun")
	self:SetSpraying(false)
	self:SetBurstTime(0)
	self.LastSprayTime = 0
	self.NextRegenTime = 0
	self.LastClientBurst = 0
	self.TrustRewardCooldown = {}
end

function SWEP:IsInfiniteAmmo()
	return THE_THING and THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
end

function SWEP:StopSpraySound()
	if self.SprayLoopSound then
		self.SprayLoopSound:Stop()
		self.SprayLoopSound = nil
	end
end

function SWEP:Holster()
	if SERVER then
		self:SetSpraying(false)
		self:StopSpraySound()
	end
	return true
end

function SWEP:OnRemove()
	self:StopSpraySound()
end

function SWEP:OwnerChanged()
	if SERVER then
		self:SetSpraying(false)
		self:StopSpraySound()
	end
end

function SWEP:Deploy()
	self:SetSpraying(false)
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.55)
	self:SetNextSecondaryFire(CurTime() + 0.55)
	self.IdleAt = CurTime() + 0.6
	return true
end

if SERVER then
	local function ClearChildFlames(ent)
		if not IsValid(ent) then return end
		for _, ch in ipairs(ent:GetChildren() or {}) do
			if IsValid(ch) and ch:GetClass() == "entityflame" then
				ch:Remove()
			end
		end
	end

	local function EmitSteamPuff(pos)
		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetScale(0.6)
		util.Effect("Impact", ed, true, true)
	end

	function SWEP:ExtinguishArea(owner, origin, radius, pushDir)
		local extinguishedCount = 0
		local now = CurTime()

		for _, ent in ipairs(ents.FindInSphere(origin, radius)) do
			if IsValid(ent) and ent ~= self then
				local cls = ent:GetClass()
				if cls == "ent_thing_fire_patch" then
					sound.Play("ambient/gas/steam2.wav", ent:GetPos(), 72, math.random(135, 155), 0.55)
					ent:Remove()
					extinguishedCount = extinguishedCount + 1
				elseif cls == "env_fire" then
					ent:Fire("Extinguish", "0")
					SafeRemoveEntity(ent)
					extinguishedCount = extinguishedCount + 1
				elseif cls == "entityflame" then
					local par = ent:GetParent()
					if IsValid(par) and par.Extinguish then
						par:Extinguish()
					end
					SafeRemoveEntity(ent)
					extinguishedCount = extinguishedCount + 1
				elseif cls == "ent_thing_dynamite_stick" then
					if ent.GetIsLit and ent:GetIsLit() then
						ent:SetIsLit(false)
						ent:SetDetonateAt(0)
						sound.Play("ambient/water/water_spray1.wav", ent:GetPos(), 76, math.random(128, 148), 0.7)
						extinguishedCount = extinguishedCount + 1
					end
				elseif cls == "ent_thing_molotov_proj" then
					if ent:IsOnFire() then
						ent:Extinguish()
						ClearChildFlames(ent)
						extinguishedCount = extinguishedCount + 1
					end
				elseif ent:IsPlayer() or ent:IsNPC() or (THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent))
					or cls == "prop_ragdoll" or cls == "ent_thing_fuelcan" or string.find(cls, "prop_physics", 1, true) ~= nil then
					local wasBurning = ent:IsOnFire()
					if wasBurning then
						ent:Extinguish()
						ClearChildFlames(ent)
						sound.Play("ambient/water/water_spray1.wav", ent:WorldSpaceCenter(), 76, math.random(125, 145), 0.65)
						EmitSteamPuff(ent:WorldSpaceCenter())
						extinguishedCount = extinguishedCount + 1

						-- Reward friendly trust for saving a burning human/Combine ally!
						local isThing = THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent)
						if IsValid(owner) and owner:IsPlayer() and ent:IsNPC() and not isThing then
							local nextReward = self.TrustRewardCooldown[ent] or 0
							if now >= nextReward then
								self.TrustRewardCooldown[ent] = now + 6.0
								if THE_THING and THE_THING.AdjustTrust then
									THE_THING.AdjustTrust(ent, owner, 10, "Extinguished fire on ally")
								end
							end
						end
					end

					-- Light pressurized CO2 shove on active Things
					if pushDir and THE_THING and THE_THING.IsThingMonster and THE_THING.IsThingMonster(ent) and ent.loco and ent.loco.SetVelocity then
						ent.loco:SetVelocity(pushDir * 165 + Vector(0, 0, 40))
					end
				end
			end
		end

		return extinguishedCount
	end
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if self:Clip1() <= 0 and not self:IsInfiniteAmmo() then
		if SERVER then
			self:SetSpraying(false)
			self:StopSpraySound()
		end
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 120, 0.7)
		self:SetNextPrimaryFire(CurTime() + 0.3)
		return
	end

	self:SetNextPrimaryFire(CurTime() + 0.07)
	self.LastSprayTime = CurTime()
	if not self:IsInfiniteAmmo() then
		self:SetClip1(math.max(0, self:Clip1() - 1))
	end

	if SERVER then
		if not self:GetSpraying() then
			self:SetSpraying(true)
			self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
		end
		if not self.SprayLoopSound then
			self.SprayLoopSound = CreateSound(self, "ambient/gas/steam2.wav")
			self.SprayLoopSound:PlayEx(0.75, 118)
		end

		local shootPos = owner:GetShootPos()
		local aimDir = owner:GetAimVector()
		local tr = util.TraceLine({
			start = shootPos,
			endpos = shootPos + aimDir * 265,
			filter = owner,
			mask = MASK_SHOT,
		})

		-- Sweep 3 stations along the CO2 stream so ground fire, wall fire & burning NPCs/Things all extinguish reliably
		self:ExtinguishArea(owner, shootPos + aimDir * 65, 90, aimDir)
		self:ExtinguishArea(owner, shootPos + aimDir * 145, 90, aimDir)
		self:ExtinguishArea(owner, tr.HitPos, 95, aimDir)
	end
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	local inf = self:IsInfiniteAmmo()
	if self:Clip1() < 15 and not inf then
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 110, 0.7)
		self:SetNextSecondaryFire(CurTime() + 0.4)
		return
	end

	self:SetNextSecondaryFire(CurTime() + 0.90)
	self:SetNextPrimaryFire(CurTime() + 0.35)
	self.LastSprayTime = CurTime()
	if not inf then
		self:SetClip1(math.max(0, self:Clip1() - 15))
	end

	self:SetBurstTime(CurTime())
	if SERVER then
		self:EmitSound("ambient/gas/steam2.wav", 88, math.random(92, 108), 0.95)
		self:EmitSound("ambient/water/water_spray2.wav", 84, math.random(108, 124), 0.85)

		-- Immediately self-extinguish the user!
		if owner:IsOnFire() then
			owner:Extinguish()
			for _, ch in ipairs(owner:GetChildren() or {}) do
				if IsValid(ch) and ch:GetClass() == "entityflame" then
					ch:Remove()
				end
			end
		end

		local center = owner:GetPos() + Vector(0, 0, 28) + owner:GetAimVector() * 75
		self:ExtinguishArea(owner, center, 175, owner:GetAimVector())
	end
end

function SWEP:Reload()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	if self:Clip1() >= self.Primary.ClipSize then return end
	if CurTime() < (self.NextManualRefill or 0) then return end
	self.NextManualRefill = CurTime() + 0.6

	self:SetClip1(math.min(self.Primary.ClipSize, self:Clip1() + 25))
	if SERVER then
		self:EmitSound("ambient/gas/steam2.wav", 70, 148, 0.55)
	end
end

function SWEP:GetNozzlePos(owner)
	if not IsValid(owner) then return self:GetPos() end
	if CLIENT and owner == LocalPlayer() and not owner:ShouldDrawLocalPlayer() then
		local vm = owner:GetViewModel()
		if IsValid(vm) then
			local att = vm:GetAttachment(1)
			if att then return att.Pos end
		end
		return owner:GetShootPos() + owner:GetAimVector() * 24 + owner:GetRight() * 8 - owner:GetUp() * 5
	end
	local att = self:GetAttachment(1)
	if att then return att.Pos end
	return owner:GetShootPos() + owner:GetAimVector() * 22 + owner:GetRight() * 7 - owner:GetUp() * 4
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	local now = CurTime()

	if SERVER then
		local stillHeld = owner:IsPlayer() and owner:KeyDown(IN_ATTACK) and (self:Clip1() > 0 or self:IsInfiniteAmmo())
		if self:GetSpraying() and not stillHeld then
			self:SetSpraying(false)
			self:StopSpraySound()
			self:SendWeaponAnim(ACT_VM_IDLE)
		end

		-- Smooth auto-repressurize after 1.2s idle
		if not self:GetSpraying() and (now - (self.LastSprayTime or 0)) > 1.2 and self:Clip1() < self.Primary.ClipSize then
			if now >= (self.NextRegenTime or 0) then
				self.NextRegenTime = now + 0.15
				self:SetClip1(math.min(self.Primary.ClipSize, self:Clip1() + 2))
			end
		end
	end

	if self.IdleAt and now >= self.IdleAt and not self:GetSpraying() then
		self.IdleAt = nil
		if owner:GetActiveWeapon() == self then
			self:SendWeaponAnim(ACT_VM_IDLE)
		end
	end

	if CLIENT then
		-- Continuous pressurized icy CO2 mist stream
		if self:GetSpraying() and now >= (self.NextMistEmit or 0) then
			self.NextMistEmit = now + 0.025
			local pos = self:GetNozzlePos(owner)
			local dir = owner:GetAimVector()
			local em = ParticleEmitter(pos)
			if em then
				for _ = 1, 3 do
					local p = em:Add("particle/smokesprites_000" .. math.random(1, 9), pos + dir * math.Rand(1, 6))
					if p then
						local vDir = (dir + VectorRand() * 0.09):GetNormalized()
						p:SetVelocity(vDir * math.Rand(520, 740) + owner:GetVelocity() * 0.25)
						p:SetDieTime(math.Rand(0.32, 0.56))
						p:SetStartAlpha(195)
						p:SetEndAlpha(0)
						p:SetStartSize(math.Rand(3.5, 6.0))
						p:SetEndSize(math.Rand(18, 26))
						p:SetRoll(math.Rand(-180, 180))
						p:SetRollDelta(math.Rand(-4, 4))
						p:SetAirResistance(140)
						p:SetGravity(Vector(0, 0, -45))
						p:SetCollide(true)
						p:SetBounce(0.25)
						p:SetColor(228, 244, 255)
					end
				end
				em:Finish()
			end
		end

		-- Dramatic 24-particle wide frosty CO2 burst on RMB
		local bTime = self:GetBurstTime()
		if bTime > (self.LastClientBurst or 0) then
			self.LastClientBurst = bTime
			local pos = self:GetNozzlePos(owner)
			local dir = owner:GetAimVector()
			local em = ParticleEmitter(pos)
			if em then
				for _ = 1, 24 do
					local p = em:Add("particle/smokesprites_000" .. math.random(1, 9), pos + VectorRand() * 6)
					if p then
						local vDir = (dir * 0.8 + VectorRand() * 0.65):GetNormalized()
						p:SetVelocity(vDir * math.Rand(240, 480))
						p:SetDieTime(math.Rand(0.45, 0.85))
						p:SetStartAlpha(210)
						p:SetEndAlpha(0)
						p:SetStartSize(math.Rand(7, 12))
						p:SetEndSize(math.Rand(28, 42))
						p:SetRoll(math.Rand(-180, 180))
						p:SetRollDelta(math.Rand(-3, 3))
						p:SetAirResistance(160)
						p:SetGravity(Vector(0, 0, -35))
						p:SetCollide(true)
						p:SetBounce(0.2)
						p:SetColor(222, 242, 255)
					end
				end
				em:Finish()
			end
		end
	end
end

if CLIENT then
	function SWEP:DrawWorldModel()
		local owner = self:GetOwner()
		if not IsValid(owner) then
			self:DrawModel()
			return
		end

		if not IsValid(self.WMEnt) and file.Exists(self.WorldModel, "GAME") then
			self.WMEnt = ClientsideModel(self.WorldModel, RENDERGROUP_OPAQUE)
			if IsValid(self.WMEnt) then
				self.WMEnt:SetNoDraw(true)
				self.WMEnt:SetModelScale(0.85, 0)
			end
		end
		if not IsValid(self.WMEnt) then
			self:DrawModel()
			return
		end

		local bone = owner:LookupBone("ValveBiped.Bip01_R_Hand")
		if not bone then return end
		local m = owner:GetBoneMatrix(bone)
		local bpos, bang
		if m then
			bpos = m:GetTranslation()
			bang = m:GetAngles()
		else
			bpos, bang = owner:GetBonePosition(bone)
		end
		if not bpos or not bang then return end

		local ang = Angle(bang.p, bang.y, bang.r)
		ang:RotateAroundAxis(ang:Right(), -12)
		local pos = bpos + ang:Forward() * 2.4 + ang:Right() * -1.0 + ang:Up() * -2.2

		self.WMEnt:SetRenderOrigin(pos)
		self.WMEnt:SetRenderAngles(ang)
		self.WMEnt:SetupBones()
		self.WMEnt:DrawModel()
	end

	function SWEP:OnRemove()
		self:StopSpraySound()
		if IsValid(self.WMEnt) then
			self.WMEnt:Remove()
			self.WMEnt = nil
		end
	end

	function SWEP:DrawHUD()
		if THE_THING and THE_THING.CVars and THE_THING.CVars.HideOverlays and THE_THING.CVars.HideOverlays:GetBool() then
			return
		end
		local w, h = ScrW(), ScrH()
		local pct = math.Clamp(math.Round((self:Clip1() / math.max(1, self.Primary.ClipSize)) * 100), 0, 100)
		local line1 = string.format("CO2 EXTINGUISHER  •  PRESSURE: %d%%", pct)
		local line2 = "[LMB] Spray Stream  |  [RMB] Wide Cloud & Self-Extinguish"

		surface.SetFont("DermaDefaultBold")
		local tw1, th1 = surface.GetTextSize(line1)
		local tw2, th2 = surface.GetTextSize(line2)
		local bw = math.max(tw1, tw2) + 18
		local barH = 6
		local bh = th1 + th2 + barH + 18
		local bx = w - bw - 28
		local by = h - 172

		draw.RoundedBox(5, bx, by, bw, bh, Color(12, 16, 20, 200))
		surface.SetDrawColor(105, 218, 252, 220)
		surface.DrawRect(bx, by, 4, bh)
		draw.SimpleText(line1, "DermaDefaultBold", bx + 11, by + 5, Color(145, 230, 255))
		surface.SetDrawColor(35, 44, 52, 220)
		surface.DrawRect(bx + 11, by + 7 + th1, bw - 20, barH)
		surface.SetDrawColor(105, 218, 252, 235)
		surface.DrawRect(bx + 11, by + 7 + th1, (bw - 20) * (pct / 100), barH)
		draw.SimpleText(line2, "DermaDefaultBold", bx + 11, by + 11 + th1 + barH, Color(210, 218, 225))
	end
end
