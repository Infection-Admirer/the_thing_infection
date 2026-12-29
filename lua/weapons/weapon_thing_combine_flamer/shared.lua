AddCSLuaFile()

SWEP.PrintName = "Combine Pulse-Flamer"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Pressurized Blue-Amber Plasma-Napalm Stream | RMB: Incendiary Pulse Burst | Refill with Napalm Fuel Canisters (+E)"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = 120
SWEP.Primary.DefaultClip = 200
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "thing_plasma_fuel"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 7
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 3
SWEP.SlotPos = 2
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_combine_flamer.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_combine_flamer.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

function SWEP:CanBePickedUpByNPCs()
	return true
end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Firing")
end

function SWEP:Initialize()
	self:SetHoldType("ar2")
	self.NextPatchTime = 0
	self.MisfireUntil = 0
end

function SWEP:Equip(newOwner)
	self:SetHoldType("ar2")
	if SERVER and IsValid(newOwner) and newOwner:IsNPC() and newOwner.CapabilitiesAdd then
		newOwner:CapabilitiesAdd(CAP_WEAPON_RANGE_ATTACK1)
	end
end

function SWEP:GetNPCBurstSettings()
	return 2, 4, 0.16
end

function SWEP:GetNPCRestTimes()
	return 0.45, 0.85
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
		if IsValid(self.WMEnt) then
			self.WMEnt:Remove()
			self.WMEnt = nil
		end
	end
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
			self:EmitSound("weapons/clipempty_rifle.wav", 78, math.random(78, 92), 0.95)
			if IsValid(owner) and owner:IsPlayer() and THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(owner, "[PULSE-FLAMER] Igniter misfired! Sputtering (1.5s)...")
			end
			return true
		end
	end
	return false
end

function SWEP:FirePlasmaStream(owner, shootPos, aimDir)
	local arc = THE_THING.TraceLiquidFlameArc(shootPos, aimDir, 400, 26, owner)
	for _, ent in ipairs(ents.FindInSphere(shootPos + aimDir * 205, 235)) do
		if IsValid(ent) and ent ~= owner and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "ent_thing_fuelcan" or ent:GetClass() == "ent_thing_dynamite_stick" or ent:GetClass() == "prop_ragdoll") then
			local center = ent:WorldSpaceCenter()
			local arcDist, frac = THE_THING.DistToArcSegments(center, arc.points)
			if arcDist <= Lerp(frac, 14, 25) then
				local visTr = util.TraceLine({ start = shootPos, endpos = center, filter = { owner, ent }, mask = MASK_SOLID_BRUSHONLY })
				if not visTr.Hit then
					if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
						ent:Detonate(owner)
					else
						local isThingOrHidden = THE_THING.IsThingMonster(ent) or THE_THING.IsInfected(ent) or ent:GetClass() == "prop_ragdoll"
						local dmg = DamageInfo()
						dmg:SetDamage(3.2)
						dmg:SetDamageType(bit.bor(DMG_BURN, DMG_PLASMA))
						dmg:SetAttacker(owner)
						dmg:SetInflictor(self)
						dmg:SetDamagePosition(center)
						ent:TakeDamageInfo(dmg)
						if ent.Ignite then ent:Ignite(isThingOrHidden and 5.5 or 1.6) end
					end
				end
			end
		end
	end
	if arc.hitWorld and CurTime() >= (self.NextPatchTime or 0) and math.Rand(0, 1) < 0.30 then
		self.NextPatchTime = CurTime() + 0.50
		local patch = ents.Create("ent_thing_fire_patch")
		if IsValid(patch) then
			patch:SetPos(arc.hitPos + arc.hitNormal * 4)
			patch:SetOwner(owner)
			patch.FireOwner = owner
			patch:Spawn()
		end
	end
end

function SWEP:NPCShoot_Primary(shootPos, shootDir)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if self:CheckMisfire(owner) then return end
	self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 82, math.random(105, 120), 0.8)
	self:FirePlasmaStream(owner, shootPos, shootDir)
	net.Start("TheThing_NPCFlameFX")
		net.WriteVector(shootPos + shootDir * 18)
		net.WriteVector(shootDir)
		net.WriteBool(true)
	net.Broadcast()
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if self:Clip1() <= 0 and not self:IsInfiniteAmmo() then
		if SERVER then self:SetFiring(false); self:StopFlameSound() end
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return
	end
	if SERVER and self:CheckMisfire(owner) then
		self:SetNextPrimaryFire(CurTime() + 1.5)
		return
	end

	self:SetNextPrimaryFire(CurTime() + 0.095)
	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(1)
	end
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)

	if SERVER then
		self:SetFiring(true)
		self.FiringUntil = CurTime() + 0.18
		if not self.FlameLoopSound then
			self.FlameLoopSound = CreateSound(self, THE_THING.Config.Sounds.FlameLoop)
			self.FlameLoopSound:PlayEx(0.85, 122)
		end
		self:FirePlasmaStream(owner, owner:GetShootPos(), owner:GetAimVector())
	end
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if self:Clip1() < 14 and not self:IsInfiniteAmmo() then
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 95)
		self:SetNextSecondaryFire(CurTime() + 0.45)
		return
	end
	if SERVER and self:CheckMisfire(owner) then
		self:SetNextSecondaryFire(CurTime() + 1.5)
		return
	end

	self:SetNextSecondaryFire(CurTime() + 0.85)
	self:SetNextPrimaryFire(CurTime() + 0.32)
	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(14)
	end
	self:EmitSound("weapons/ar2/ar2_altfire.wav", 90, math.random(108, 122), 0.95)
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)

	if SERVER then
		local shootPos = owner:GetShootPos()
		local aimDir = owner:GetAimVector()
		local tr = util.TraceHull({
			start = shootPos,
			endpos = shootPos + aimDir * 950,
			mins = Vector(-10, -10, -10),
			maxs = Vector(10, 10, 10),
			filter = owner,
		})
		local hitPos = tr.HitPos
		for _, ent in ipairs(ents.FindInSphere(hitPos, 82)) do
			if IsValid(ent) and ent ~= owner and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "prop_ragdoll") then
				local center = ent:WorldSpaceCenter()
				local visTr = util.TraceLine({ start = hitPos + tr.HitNormal * 4, endpos = center, filter = { owner, ent }, mask = MASK_SOLID_BRUSHONLY })
				if not visTr.Hit then
					local dmg = DamageInfo()
					dmg:SetDamage(26)
					dmg:SetDamageType(bit.bor(DMG_BURN, DMG_PLASMA))
					dmg:SetAttacker(owner)
					dmg:SetInflictor(self)
					dmg:SetDamagePosition(center)
					ent:TakeDamageInfo(dmg)
					if ent.Ignite then ent:Ignite(6) end
				end
			end
		end
		local ed = EffectData()
		ed:SetOrigin(hitPos)
		ed:SetNormal(tr.HitNormal)
		ed:SetMagnitude(2)
		util.Effect("AR2Impact", ed, true, true)
		local patch = ents.Create("ent_thing_fire_patch")
		if IsValid(patch) then
			patch:SetPos(hitPos + tr.HitNormal * 4)
			patch.FireOwner = owner
			patch:Spawn()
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
		return owner:GetShootPos() + owner:GetAimVector() * 26 + owner:GetRight() * 7.5 - owner:GetUp() * 6.0
	end
	local att = self:GetAttachment(1)
	if att then return att.Pos + att.Ang:Forward() * 2.5 end
	return owner:GetShootPos() + owner:GetAimVector() * 30 + owner:GetRight() * 7 - owner:GetUp() * 6
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if SERVER then
		local held = owner:KeyDown(IN_ATTACK) or (self.FiringUntil and CurTime() < self.FiringUntil)
		if self:GetFiring() and (not held or (self:Clip1() <= 0 and not self:IsInfiniteAmmo())) then
			self:SetFiring(false)
			self:StopFlameSound()
			self:SendWeaponAnim(ACT_VM_IDLE)
		end
	end
	if CLIENT and self:GetFiring() then
		local pos = self:GetFlameMuzzlePos(owner)
		local dir = owner:GetAimVector()
		if not self.FlameEmitter then self.FlameEmitter = ParticleEmitter(pos) end
		if self.FlameEmitter and CurTime() >= (self.NextFlameEmit or 0) then
			self.NextFlameEmit = CurTime() + 0.022
			self.FlameEmitter:SetPos(pos)
			if THE_THING.EmitLiquidFlameStream then
				THE_THING.EmitLiquidFlameStream(self.FlameEmitter, pos, dir, owner:GetVelocity(), "combine", 1.0)
			end
		end
		local dl = DynamicLight(self:EntIndex())
		if dl then
			dl.pos = pos + dir * 42
			dl.r = 145; dl.g = 195; dl.b = 255
			dl.brightness = 2.2; dl.Decay = 800; dl.Size = 210
			dl.DieTime = CurTime() + 0.1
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

		if not IsValid(self.WMEnt) then
			self.WMEnt = ClientsideModel(self.WorldModel, RENDERGROUP_OPAQUE)
			if IsValid(self.WMEnt) then
				self.WMEnt:SetNoDraw(true)
			end
		end

		local wm = self.WMEnt
		if not IsValid(wm) then
			self:DrawModel()
			return
		end

		local bone = owner:LookupBone("ValveBiped.Bip01_R_Hand")
		if not bone then
			self:DrawModel()
			return
		end

		local m = owner:GetBoneMatrix(bone)
		local bpos, bang
		if m then
			bpos = m:GetTranslation()
			bang = m:GetAngles()
		else
			bpos, bang = owner:GetBonePosition(bone)
		end
		if not bpos or not bang then
			self:DrawModel()
			return
		end

		local pos = bpos + bang:Forward() * 7.0 + bang:Right() * 1.4 + bang:Up() * -2.2
		local ang = Angle(bang.p, bang.y, bang.r)
		ang:RotateAroundAxis(ang:Forward(), 180)
		ang:RotateAroundAxis(ang:Right(), -8)

		wm:SetRenderOrigin(pos)
		wm:SetRenderAngles(ang)
		wm:SetupBones()
		wm:DrawModel()
	end

	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local w, h = ScrW(), ScrH()
		local barW, barH = 230, 16
		local x, y = w * 0.5 - barW * 0.5, h - 78
		local frac = math.Clamp(self:Clip1() / math.max(1, self:GetMaxClip1()), 0, 1)
		draw.RoundedBox(4, x - 6, y - 24, barW + 12, barH + 34, Color(12, 18, 24, 205))
		draw.SimpleText("COMBINE PULSE-FLAMER", "DermaDefaultBold", w * 0.5, y - 13, Color(115, 215, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		surface.SetDrawColor(28, 36, 44, 220)
		surface.DrawRect(x, y, barW, barH)
		surface.SetDrawColor(85, 195, 255, 240)
		surface.DrawRect(x + 2, y + 2, (barW - 4) * frac, barH - 4)
	end
end
