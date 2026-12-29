AddCSLuaFile()

SWEP.PrintName = "M2 Flamethrower"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Pressurized Flame Stream (forces hidden Things to reveal & stops splitting) | RMB: Wide Napalm Burst | Refill with Napalm Fuel Canisters (+E)"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = 100
SWEP.Primary.DefaultClip = 200
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "thing_napalm"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 6
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 3
SWEP.SlotPos = 1
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = "models/the_thing/v_thing_flamethrower.mdl"
SWEP.WorldModel = "models/the_thing/w_thing_flamethrower.mdl"
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

function SWEP:Initialize()
	self:SetHoldType("shotgun")
	self.NextPatchTime = 0
	self.IsFiringFlame = false
	self.MisfireUntil = 0
end

function SWEP:IsInfiniteAmmo()
	return THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
end

function SWEP:CheckMisfire(owner)
	if not SERVER then return false end
	if not (THE_THING.CVars and THE_THING.CVars.FlamethrowerMisfire and THE_THING.CVars.FlamethrowerMisfire:GetBool()) then return false end
	if CurTime() < (self.MisfireUntil or 0) then return true end
	if CurTime() >= (self.NextMisfireRoll or 0) then
		self.NextMisfireRoll = CurTime() + 1.15
		local chance = THE_THING.CVars.FlamethrowerMisfireChance and THE_THING.CVars.FlamethrowerMisfireChance:GetFloat() or 0.12
		if math.Rand(0, 1) < chance then
			self.MisfireUntil = CurTime() + 1.5
			self:SetFiring(false)
			self:StopFlameSound()
			self:EmitSound("weapons/clipempty_rifle.wav", 78, math.random(76, 92), 0.95)
			if IsValid(owner) and owner:IsPlayer() and THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(owner, "[FLAMETHROWER] Igniter misfired! Sputtering (1.5s)...")
			end
			return true
		end
	end
	return false
end

function SWEP:Equip(newOwner)
	if IsValid(newOwner) and newOwner:IsNPC() then
		self:SetHoldType("ar2")
	else
		self:SetHoldType("shotgun")
	end
end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Firing")
end

function SWEP:StopFlameSound()
	if self.FlameLoopSound then
		self.FlameLoopSound:Stop()
		self.FlameLoopSound = nil
	end
end

function SWEP:Holster()
	if SERVER then
		self:SetFiring(false)
		self:StopFlameSound()
	end
	return true
end

function SWEP:OnRemove()
	self:StopFlameSound()
	if CLIENT then
		if self.FlameEmitter then
			self.FlameEmitter:Finish()
			self.FlameEmitter = nil
		end
		if istable(self.KitModels) then
			for _, m in ipairs(self.KitModels) do
				if IsValid(m) then m:Remove() end
			end
			self.KitModels = nil
		end
	end
end

function SWEP:PrimaryAttack()
	if self:Clip1() <= 0 and not self:IsInfiniteAmmo() then
		if SERVER then
			self:SetFiring(false)
			self:StopFlameSound()
		end
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return
	end

	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if SERVER and self:CheckMisfire(owner) then
		self:SetNextPrimaryFire(CurTime() + 1.5)
		return
	end

	self:SetNextPrimaryFire(CurTime() + 0.11)
	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(1)
	end
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)

	if SERVER then
		self:SetFiring(true)
		self.FiringUntil = CurTime() + 0.18
		if not self.FlameLoopSound then
			self.FlameLoopSound = CreateSound(self, THE_THING.Config.Sounds.FlameLoop)
			self.FlameLoopSound:PlayEx(0.85, 105)
		end

		local shootPos = owner:GetShootPos()
		local aimDir = owner:GetAimVector()
		local arc = THE_THING.TraceLiquidFlameArc(shootPos, aimDir, 360, 38, owner)

		-- Tight pressurized liquid-napalm stream damage & ignition
		for _, ent in ipairs(ents.FindInSphere(shootPos + aimDir * 185, 215)) do
			if IsValid(ent) and ent ~= owner and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "ent_thing_fuelcan" or ent:GetClass() == "ent_thing_dynamite_stick" or ent:GetClass() == "prop_ragdoll") then
				local center = ent:WorldSpaceCenter()
				local arcDist, frac = THE_THING.DistToArcSegments(center, arc.points)
				local maxRad = Lerp(frac, 15, 26)
				if arcDist <= maxRad then
					local visTr = util.TraceLine({
						start = shootPos,
						endpos = center,
						filter = { owner, ent },
						mask = MASK_SOLID_BRUSHONLY,
					})
					if not visTr.Hit then
						if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
							ent:Detonate(owner)
						else
							local isThingOrHidden = THE_THING.IsThingMonster(ent) or THE_THING.IsInfected(ent) or ent:GetClass() == "prop_ragdoll"
							local dmg = DamageInfo()
							dmg:SetDamage(1.5)
							dmg:SetDamageType(DMG_BURN)
							dmg:SetAttacker(owner)
							dmg:SetInflictor(self)
							dmg:SetDamagePosition(center)
							ent:TakeDamageInfo(dmg)

							if ent.Ignite then
								-- Short singe on healthy humans so quick checks never 2-shot them; full burn on Things/corpses!
								ent:Ignite(isThingOrHidden and 4.5 or 1.4)
							end
						end
					end
				end
			end
		end

		-- Periodically deposit lingering napalm ground/wall fire where the liquid stream splashes
		if arc.hitWorld and CurTime() >= (self.NextPatchTime or 0) and math.Rand(0, 1) < 0.32 then
			self.NextPatchTime = CurTime() + 0.50
			local patch = ents.Create("ent_thing_fire_patch")
			if IsValid(patch) then
				patch:SetPos(arc.hitPos + arc.hitNormal * 4)
				patch:SetOwner(owner)
				patch.FireOwner = owner
				patch:Spawn()
				patch:Activate()
			end
		end
	end
end

function SWEP:SecondaryAttack()
	if self:Clip1() < 12 and not self:IsInfiniteAmmo() then
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 95)
		self:SetNextSecondaryFire(CurTime() + 0.5)
		return
	end

	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if SERVER and self:CheckMisfire(owner) then
		self:SetNextSecondaryFire(CurTime() + 1.5)
		return
	end

	self:SetNextSecondaryFire(CurTime() + 0.95)
	self:SetNextPrimaryFire(CurTime() + 0.35)
	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(12)
	end
	self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 92, math.random(85, 102), 1.0)

	if SERVER then
		local shootPos = owner:GetShootPos()
		local aimDir = owner:GetAimVector()

		net.Start("TheThing_NPCFlameFX")
			net.WriteVector(shootPos + aimDir * 22)
			net.WriteVector(aimDir)
			net.WriteBool(false)
		net.Broadcast()

		for _, ent in ipairs(ents.FindInSphere(shootPos + aimDir * 130, 125)) do
			if IsValid(ent) and ent ~= owner and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "ent_thing_fuelcan" or ent:GetClass() == "ent_thing_dynamite_stick" or ent:GetClass() == "prop_ragdoll") then
				local center = ent:WorldSpaceCenter()
				local toEnt = center - shootPos
				if toEnt:GetNormalized():Dot(aimDir) > 0.84 then
					local visTr = util.TraceLine({
						start = shootPos,
						endpos = center,
						filter = { owner, ent },
						mask = MASK_SOLID_BRUSHONLY,
					})
					if not visTr.Hit then
						local isThingOrHidden = THE_THING.IsThingMonster(ent) or THE_THING.IsInfected(ent) or ent:GetClass() == "prop_ragdoll"
						local dmg = DamageInfo()
						dmg:SetDamage(8)
						dmg:SetDamageType(DMG_BURN)
						dmg:SetAttacker(owner)
						dmg:SetInflictor(self)
						dmg:SetDamagePosition(center)
						dmg:SetDamageForce(aimDir * 24000)
						ent:TakeDamageInfo(dmg)
						if ent.Ignite then ent:Ignite(isThingOrHidden and 6 or 2.2) end

						if ent.loco then
							ent.loco:SetVelocity(aimDir * 360 + Vector(0, 0, 150))
						end
					end
				end
			end
		end

		for i = 1, 2 do
			local spread = (aimDir + VectorRand() * 0.10):GetNormalized()
			local tr = util.TraceLine({
				start = shootPos,
				endpos = shootPos + spread * 240,
				filter = owner,
				mask = MASK_SOLID_BRUSHONLY,
			})
			local patch = ents.Create("ent_thing_fire_patch")
			if IsValid(patch) then
				patch:SetPos(tr.Hit and (tr.HitPos + tr.HitNormal * 4) or (shootPos + spread * 140))
				patch:SetOwner(owner)
				patch.FireOwner = owner
				patch:Spawn()
				patch:Activate()
			end
		end
	end
end

function SWEP:GetFlameMuzzlePos(owner)
	if not IsValid(owner) then return self:GetPos() end
	if CLIENT and owner == LocalPlayer() and not owner:ShouldDrawLocalPlayer() then
		local vm = owner:GetViewModel()
		if IsValid(vm) then
			local att = vm:GetAttachment(1)
			if att then return att.Pos + att.Ang:Forward() * 2.0 end
		end
		return owner:GetShootPos() + owner:GetAimVector() * 26 + owner:GetRight() * 7.5 - owner:GetUp() * 6.5
	end
	local att = self:GetAttachment(1)
	if att then return att.Pos + att.Ang:Forward() * 2.5 end
	return owner:GetShootPos() + owner:GetAimVector() * 28 + owner:GetRight() * 7 - owner:GetUp() * 6
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if SERVER then
		local stillHeld = owner:KeyDown(IN_ATTACK) or (self.FiringUntil and CurTime() < self.FiringUntil)
		if self:GetFiring() and (not stillHeld or (self:Clip1() <= 0 and not self:IsInfiniteAmmo())) then
			self:SetFiring(false)
			self:StopFlameSound()
			self:SendWeaponAnim(ACT_VM_IDLE)
		end
	end

	if CLIENT and self:GetFiring() then
		local pos = self:GetFlameMuzzlePos(owner)
		local dir = owner:GetAimVector()

		if not self.FlameEmitter then
			self.FlameEmitter = ParticleEmitter(pos)
		end

		if self.FlameEmitter and CurTime() >= (self.NextFlameEmit or 0) then
			self.NextFlameEmit = CurTime() + 0.022
			self.FlameEmitter:SetPos(pos)
			if THE_THING.EmitLiquidFlameStream then
				THE_THING.EmitLiquidFlameStream(self.FlameEmitter, pos, dir, owner:GetVelocity(), "napalm", 1.0)
			end
		end

		local dlight = DynamicLight(self:EntIndex())
		if dlight then
			dlight.pos = pos + dir * 42
			dlight.r = 255
			dlight.g = 145
			dlight.b = 35
			dlight.brightness = 2.2
			dlight.Decay = 800
			dlight.Size = 210
			dlight.DieTime = CurTime() + 0.1
		end
	end
end

if CLIENT then
	local PILOT_SPRITE = Material("sprites/light_glow02_add")

	function SWEP:PostDrawViewModel(vm, wep, ply)
		if not IsValid(vm) then return end
		local att = vm:GetAttachment(1)
		local pilotPos
		if att then
			pilotPos = att.Pos + att.Ang:Forward() * 2.0 - att.Ang:Up() * 0.8
		else
			pilotPos = vm:GetPos() + vm:GetForward() * 34 + vm:GetRight() * 7.5 - vm:GetUp() * 6.5
		end
		-- Flickering blue-white pilot flame right at our custom brass igniter nozzle!
		local flicker = 3.8 + math.sin(CurTime() * 26) * 1.1 + math.cos(CurTime() * 41) * 0.7
		render.SetMaterial(PILOT_SPRITE)
		render.DrawSprite(pilotPos, flicker * 1.8, flicker * 1.8, Color(65, 175, 255, 225))
		render.DrawSprite(pilotPos + Vector(0, 0, 0.4), flicker * 0.85, flicker * 0.85, Color(215, 242, 255, 255))
	end

	function SWEP:DrawWorldModel()
		self:DrawModel()
		local att = self:GetAttachment(1)
		if att then
			local pilotPos = att.Pos + att.Ang:Forward() * 2.5
			local flicker = 5.5 + math.sin(CurTime() * 24) * 1.4
			render.SetMaterial(PILOT_SPRITE)
			render.DrawSprite(pilotPos, flicker, flicker, Color(80, 190, 255, 225))
		end
	end

	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local w, h = ScrW(), ScrH()
		local barW, barH = 220, 16
		local x = w * 0.5 - barW * 0.5
		local y = h - 78

		local frac = math.Clamp(self:Clip1() / math.max(1, self:GetMaxClip1()), 0, 1)
		draw.RoundedBox(4, x - 6, y - 24, barW + 12, barH + 34, Color(14, 16, 20, 195))
		draw.SimpleText("M2 NAPALM PRESSURE", "DermaDefaultBold", w * 0.5, y - 13, Color(245, 175, 75), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		surface.SetDrawColor(40, 32, 28, 220)
		surface.DrawRect(x, y, barW, barH)
		surface.SetDrawColor(255, math.floor(95 + frac * 105), 35, 240)
		surface.DrawRect(x + 2, y + 2, (barW - 4) * frac, barH - 4)
	end
end
