AddCSLuaFile()

SWEP.PrintName = "Combine Pulse-Flamer"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Dark-Energy Plasma Stream (+25% Overdrive >60% Heat) | RMB: Bouncing Plasma Orb | B / E+R: Core Mode (Stream / Overcharge Lance / Sweep) | R: Reload & Vent Core"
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

SWEP.IsThingMultiAmmo = true
SWEP.ReloadDuration = 2.0

SWEP.FlameModes = {
	{
		id = 1,
		tag = "plasma",
		name = "PLASMA STREAM",
		note = "HIGH-VEL / BALANCED",
		color = Color(95, 215, 255),
		range = 470,
		gravDrop = 22,
		radStart = 15,
		radEnd = 27,
		dmgThing = 4.2,
		dmgHuman = 2.0,
		igniteThing = 6.0,
		igniteHuman = 1.6,
		fuelCost = 1,
		fireDelay = 0.090,
		patchChance = 0.34,
		patchCd = 0.45,
		heatAdd = 3.2,
	},
	{
		id = 2,
		tag = "lance",
		name = "OVERCHARGE LANCE",
		note = "580u / BOSS SHREDDER",
		color = Color(165, 240, 255),
		range = 580,
		gravDrop = 8,
		radStart = 12,
		radEnd = 19,
		dmgThing = 6.8,
		dmgHuman = 2.8,
		igniteThing = 7.0,
		igniteHuman = 1.8,
		fuelCost = 2,
		fireDelay = 0.095,
		patchChance = 0.25,
		patchCd = 0.55,
		heatAdd = 5.4,
	},
	{
		id = 3,
		tag = "sweep",
		name = "THERMAL SWEEP",
		note = "WIDE ROOM STERILIZE",
		color = Color(255, 195, 85),
		range = 295,
		gravDrop = 16,
		radStart = 28,
		radEnd = 70,
		dmgThing = 3.6,
		dmgHuman = 1.6,
		igniteThing = 5.5,
		igniteHuman = 1.4,
		fuelCost = 2,
		fireDelay = 0.10,
		patchChance = 0.45,
		patchCd = 0.40,
		heatAdd = 4.0,
	},
}

function SWEP:CanBePickedUpByNPCs()
	return true
end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Firing")
	self:NetworkVar("Bool", 1, "Reloading")
	self:NetworkVar("Bool", 2, "Venting")
	self:NetworkVar("Int", 0, "FlameMode")
	self:NetworkVar("Float", 0, "CoreHeat")
	self:NetworkVar("Float", 1, "ReloadStart")
	self:NetworkVar("Float", 2, "ReloadEnd")
	self:NetworkVar("Float", 3, "VentEnd")
	self:NetworkVar("Float", 4, "LastAltFire")
end

function SWEP:GetActiveFlameMode()
	local idx = self.GetFlameMode and self:GetFlameMode() or 1
	return self.FlameModes[math.Clamp(idx, 1, #self.FlameModes)] or self.FlameModes[1]
end

function SWEP:Initialize()
	self:SetHoldType("ar2")
	self:SetFlameMode(1)
	self:SetCoreHeat(0)
	self:SetReloading(false)
	self:SetVenting(false)
	self.NextPatchTime = 0
	self.MisfireUntil = 0
end

function SWEP:Deploy()
	self:SetHoldType("ar2")
	self:SetFiring(false)
	self:SetReloading(false)
	self:SetVenting(false)
	self:SetNextPrimaryFire(CurTime() + 0.45)
	self:SetNextSecondaryFire(CurTime() + 0.45)
	if SERVER then
		self:EmitSound("weapons/ar2/ar2_reload_push.wav", 68, 122, 0.70)
	end
	return true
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

function SWEP:StopFlameSound(playShutoff)
	if self.FlameLoopSound then
		self.FlameLoopSound:Stop()
		self.FlameLoopSound = nil
		if playShutoff and SERVER then
			self:EmitSound("weapons/physcannon/energy_sing_flyby1.wav", 68, 140, 0.40)
		end
	end
end

function SWEP:Holster()
	if SERVER then
		self:SetFiring(false)
		self:SetReloading(false)
		self:SetVenting(false)
		self:StopFlameSound(false)
	end
	return true
end

function SWEP:OnRemove()
	self:StopFlameSound(false)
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

function SWEP:CycleAmmoMode(owner)
	if not IsValid(owner) or not owner:IsPlayer() or CurTime() < (self.NextModeCycle or 0) then return end
	if self:GetReloading() or self:GetVenting() then return end
	self.NextModeCycle = CurTime() + 0.25
	local nxt = ((self:GetFlameMode() or 1) % #self.FlameModes) + 1
	self:SetFlameMode(nxt)
	if SERVER then
		self:EmitSound("weapons/ar2/ar2_reload_rotate.wav", 74, 110 + nxt * 10, 0.85)
		local spec = self:GetActiveFlameMode()
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(owner, string.format("[PULSE-FLAMER] Core Mode: %s (%s)", spec.name, spec.note))
		end
	end
end

function SWEP:TriggerThermalVent(dur, isEmergency)
	if not SERVER then return end
	local now = CurTime()
	dur = dur or 1.6
	self:SetFiring(false)
	self:StopFlameSound(false)
	self:SetVenting(true)
	self:SetVentEnd(now + dur)
	self:SetNextPrimaryFire(now + dur + 0.08)
	self:SetNextSecondaryFire(now + dur + 0.08)
	self:EmitSound("ambient/gas/steam2.wav", 84, isEmergency and 110 or 126, 0.85)
	self:EmitSound("weapons/ar2/ar2_reload_rotate.wav", 78, isEmergency and 84 or 116, 0.80)
	local owner = self:GetOwner()
	if isEmergency and IsValid(owner) and owner:IsPlayer() and THE_THING.NotifyPlayer then
		THE_THING.NotifyPlayer(owner, "[PULSE-FLAMER] THERMAL OVERHEAT! Emergency plasma-core purge (1.6s)...")
	end
end

function SWEP:CheckMisfire(owner)
	if not SERVER then return false end
	if not (THE_THING.CVars and THE_THING.CVars.FlamethrowerMisfire and THE_THING.CVars.FlamethrowerMisfire:GetBool()) then return false end
	if CurTime() < (self.MisfireUntil or 0) then return true end
	if CurTime() >= (self.NextMisfireRoll or 0) then
		self.NextMisfireRoll = CurTime() + 1.35
		local chance = (THE_THING.CVars.FlamethrowerMisfireChance and THE_THING.CVars.FlamethrowerMisfireChance:GetFloat() or 0.12) * 0.75
		if math.Rand(0, 1) < chance then
			self.MisfireUntil = CurTime() + 1.35
			self:SetFiring(false)
			self:StopFlameSound(true)
			self:EmitSound("weapons/clipempty_rifle.wav", 78, math.random(84, 96), 0.95)
			if IsValid(owner) and owner:IsPlayer() and THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(owner, "[PULSE-FLAMER] Plasma igniter fault! Re-cycling (1.35s)...")
			end
			return true
		end
	end
	return false
end

function SWEP:Reload()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() then return end
	if owner:KeyDown(IN_USE) then
		self:CycleAmmoMode(owner)
		return
	end
	if self:GetReloading() or self:GetVenting() then return end

	local maxClip = self:GetMaxClip1()
	local needsFuel = (self:Clip1() < maxClip) and (self:IsInfiniteAmmo() or owner:GetAmmoCount(self.Primary.Ammo) > 0)

	-- Even with a full fuel cell, pressing R vents built-up Thermal Core heat rapidly!
	if not needsFuel then
		if (self:GetCoreHeat() or 0) >= 20 then
			if SERVER then self:TriggerThermalVent(0.85, false) end
		end
		return
	end

	local dur = self.ReloadDuration or 2.0
	self:SetFiring(false)
	self:StopFlameSound(false)
	self:SetReloading(true)
	self:SetVenting(true)
	self:SetReloadStart(CurTime())
	self:SetReloadEnd(CurTime() + dur)
	self:SetVentEnd(CurTime() + dur * 0.65)
	self:SetNextPrimaryFire(CurTime() + dur + 0.08)
	self:SetNextSecondaryFire(CurTime() + dur + 0.08)
	owner:SetAnimation(PLAYER_RELOAD)

	if SERVER then
		self:EmitSound("weapons/ar2/ar2_reload_rotate.wav", 76, 102, 0.90)
		self:EmitSound("ambient/gas/steam2.wav", 74, 132, 0.55)
		local wep = self
		timer.Simple(dur * 0.55, function()
			if IsValid(wep) and wep:GetReloading() then
				wep:EmitSound("weapons/ar2/ar2_reload_push.wav", 76, 112, 0.90)
			end
		end)
	end
end

function SWEP:FirePlasmaStream(owner, shootPos, aimDir, spec)
	spec = spec or self.FlameModes[1]
	local heat = self.GetCoreHeat and self:GetCoreHeat() or 0
	local overdriveMult = (heat >= 60) and 1.25 or 1.0

	local arc = THE_THING.TraceLiquidFlameArc(shootPos, aimDir, spec.range, spec.gravDrop, owner)
	local searchMid = shootPos + aimDir * (spec.range * 0.5)
	local searchRad = spec.range * 0.56 + spec.radEnd

	for _, ent in ipairs(ents.FindInSphere(searchMid, searchRad)) do
		local isCorpse = IsValid(ent) and THE_THING.IsThingCorpseEntity and THE_THING.IsThingCorpseEntity(ent)
		if IsValid(ent) and ent ~= owner and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "ent_thing_fuelcan" or ent:GetClass() == "ent_thing_dynamite_stick" or isCorpse) then
			local center = ent:WorldSpaceCenter()
			local arcDist, frac = THE_THING.DistToArcSegments(center, arc.points)
			if arcDist <= Lerp(frac, spec.radStart, spec.radEnd) then
				local visTr = util.TraceLine({ start = shootPos, endpos = center, filter = { owner, ent }, mask = MASK_SOLID_BRUSHONLY })
				if not visTr.Hit then
					if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
						ent:Detonate(owner)
					elseif isCorpse then
						THE_THING.BurnCorpseEntity(ent, spec.igniteThing or 6)
					else
						local isThingOrHidden = THE_THING.IsThingMonster(ent) or THE_THING.IsInfected(ent)
						local dmg = DamageInfo()
						dmg:SetDamage((isThingOrHidden and spec.dmgThing or spec.dmgHuman) * overdriveMult)
						dmg:SetDamageType(bit.bor(DMG_BURN, DMG_PLASMA))
						dmg:SetAttacker(owner)
						dmg:SetInflictor(self)
						dmg:SetDamagePosition(center)
						ent:TakeDamageInfo(dmg)
						if ent.Ignite then ent:Ignite(isThingOrHidden and spec.igniteThing or spec.igniteHuman) end
					end
				end
			end
		end
	end

	if arc.hitWorld and CurTime() >= (self.NextPatchTime or 0) and math.Rand(0, 1) < spec.patchChance then
		self.NextPatchTime = CurTime() + spec.patchCd
		local patch = ents.Create("ent_thing_fire_patch")
		if IsValid(patch) then
			patch:SetPos(arc.hitPos + arc.hitNormal * 4)
			patch:SetOwner(owner)
			patch.FireOwner = owner
			if patch.SetIsPlasma then patch:SetIsPlasma(true) end
			patch:Spawn()
			patch:Activate()
		end
	end
end

function SWEP:NPCShoot_Primary(shootPos, shootDir)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if self:CheckMisfire(owner) then return end
	self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 82, math.random(108, 124), 0.8)
	self:FirePlasmaStream(owner, shootPos, shootDir, self.FlameModes[1])
	net.Start("TheThing_NPCFlameFX")
		net.WriteVector(shootPos + shootDir * 18)
		net.WriteVector(shootDir)
		net.WriteBool(true)
	net.Broadcast()
end

function SWEP:PrimaryAttack()
	if self:GetReloading() or self:GetVenting() then return end
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	local spec = self:GetActiveFlameMode()
	if self:Clip1() < spec.fuelCost and not self:IsInfiniteAmmo() then
		if SERVER then self:SetFiring(false); self:StopFlameSound(true) end
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return
	end
	if SERVER and self:CheckMisfire(owner) then
		self:SetNextPrimaryFire(CurTime() + 1.35)
		return
	end

	self:SetNextPrimaryFire(CurTime() + spec.fireDelay)
	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(spec.fuelCost)
	end
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
	owner:SetAnimation(PLAYER_ATTACK1)

	if SERVER then
		local wasFiring = self:GetFiring()
		self:SetFiring(true)
		self.FiringUntil = CurTime() + spec.fireDelay + 0.09
		local newHeat = math.min(100, (self:GetCoreHeat() or 0) + spec.heatAdd)
		self:SetCoreHeat(newHeat)

		if not wasFiring then
			self:EmitSound("weapons/ar2/fire1.wav", 78, 134, 0.55)
			self:EmitSound(THE_THING.Config.Sounds.FlameIgnite or "ambient/fire/ignite.wav", 82, 122, 0.80)
		end
		if not self.FlameLoopSound then
			self.FlameLoopSound = CreateSound(self, THE_THING.Config.Sounds.FlameLoop)
			self.FlameLoopSound:PlayEx(0.85, spec.id == 2 and 142 or 124)
		else
			local pitch = (spec.id == 2 and 142 or (spec.id == 3 and 112 or 124)) + (newHeat * 0.22)
			self.FlameLoopSound:ChangePitch(math.Clamp(pitch, 90, 185), 0.1)
		end

		self:FirePlasmaStream(owner, owner:GetShootPos(), owner:GetAimVector(), spec)

		if newHeat >= 100 then
			self:TriggerThermalVent(1.6, true)
		end
	end
end

-- Overhauled RMB: Launch Bouncing Combine Incendiary Plasma Orb!
function SWEP:SecondaryAttack()
	if self:GetReloading() or self:GetVenting() then return end
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if self:Clip1() < 16 and not self:IsInfiniteAmmo() then
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 95)
		self:SetNextSecondaryFire(CurTime() + 0.45)
		return
	end
	if SERVER and self:CheckMisfire(owner) then
		self:SetNextSecondaryFire(CurTime() + 1.35)
		return
	end

	self:SetNextSecondaryFire(CurTime() + 0.95)
	self:SetNextPrimaryFire(CurTime() + 0.35)
	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(16)
	end
	self:SetLastAltFire(CurTime())
	self:EmitSound("weapons/ar2/ar2_altfire.wav", 94, math.random(108, 124), 0.98)
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
	owner:SetAnimation(PLAYER_ATTACK1)
	owner:ViewPunch(Angle(-2.6, math.Rand(-0.7, 0.7), 0))

	if SERVER then
		local newHeat = math.min(100, (self:GetCoreHeat() or 0) + 22)
		self:SetCoreHeat(newHeat)

		local shootPos = owner:GetShootPos()
		local aimDir = owner:GetAimVector()
		local spawnPos = shootPos + aimDir * 28 + owner:GetRight() * 5 - owner:GetUp() * 3.5

		local orb = ents.Create("ent_thing_plasma_orb")
		if IsValid(orb) then
			orb:SetPos(spawnPos)
			orb:SetAngles(aimDir:Angle())
			orb:SetOwner(owner)
			orb.FireOwner = owner
			orb.FireInflictor = self
			orb:Spawn()
			orb:Activate()
			local phys = orb:GetPhysicsObject()
			if IsValid(phys) then
				phys:SetVelocity(aimDir * 1050)
			end
		end

		if newHeat >= 100 then
			self:TriggerThermalVent(1.6, true)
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
	local now = CurTime()

	if SERVER then
		-- Active thermal venting rapidly bleeds CoreHeat down to 0
		if self:GetVenting() then
			self:SetCoreHeat(math.max(0, (self:GetCoreHeat() or 0) - FrameTime() * 88))
			if now >= (self:GetVentEnd() or 0) then
				self:SetVenting(false)
				self:SetCoreHeat(0)
			end
		end

		-- Complete Plasma Power-Cell reload
		if self:GetReloading() and now >= self:GetReloadEnd() then
			self:SetReloading(false)
			self:SetVenting(false)
			self:SetCoreHeat(0)
			local maxClip = self:GetMaxClip1()
			if self:IsInfiniteAmmo() then
				self:SetClip1(maxClip)
			else
				local need = math.max(0, maxClip - self:Clip1())
				local load = math.min(need, owner:GetAmmoCount(self.Primary.Ammo))
				self:SetClip1(self:Clip1() + load)
				owner:RemoveAmmo(load, self.Primary.Ammo)
			end
			self:SendWeaponAnim(ACT_VM_IDLE)
			return
		end

		local spec = self:GetActiveFlameMode()
		local held = owner:KeyDown(IN_ATTACK) or (self.FiringUntil and now < self.FiringUntil)
		if self:GetFiring() and (not held or (self:Clip1() < spec.fuelCost and not self:IsInfiniteAmmo()) or self:GetReloading() or self:GetVenting()) then
			self:SetFiring(false)
			self:StopFlameSound(true)
			self:SendWeaponAnim(ACT_VM_IDLE)
		end

		-- Passive Thermal Core cooling
		if not self:GetFiring() and not self:GetVenting() and (self:GetCoreHeat() or 0) > 0 then
			self:SetCoreHeat(math.max(0, self:GetCoreHeat() - FrameTime() * 22))
		end
	end

	if CLIENT then
		local pos = self:GetFlameMuzzlePos(owner)
		local dir = owner:GetAimVector()
		local firing = self:GetFiring()
		local venting = self:GetVenting()

		if (firing or venting) and not self.FlameEmitter then
			self.FlameEmitter = ParticleEmitter(pos)
		end

		if firing then
			if not self.WasClientFiring and self.FlameEmitter and THE_THING.EmitFlameIgnitionBurst then
				THE_THING.EmitFlameIgnitionBurst(self.FlameEmitter, pos, dir, true)
			end
			if self.FlameEmitter and now >= (self.NextFlameEmit or 0) then
				self.NextFlameEmit = now + 0.019
				self.FlameEmitter:SetPos(pos)
				if THE_THING.EmitLiquidFlameStream then
					local spec = self:GetActiveFlameMode()
					THE_THING.EmitLiquidFlameStream(self.FlameEmitter, pos, dir, owner:GetVelocity(), "combine", 1.0, spec.tag)
				end
			end
			local dl = DynamicLight(self:EntIndex())
			if dl then
				dl.pos = pos + dir * 48
				local od = (self:GetCoreHeat() or 0) >= 60
				dl.r = od and 175 or 115
				dl.g = od and 235 or 205
				dl.b = 255
				dl.brightness = od and 3.1 or 2.5
				dl.Decay = 850
				dl.Size = od and 265 or 230
				dl.DieTime = now + 0.1
			end
		elseif venting and self.FlameEmitter and now >= (self.NextVentEmit or 0) then
			self.NextVentEmit = now + 0.045
			if THE_THING.EmitThermalVentFX then
				local ventOrigin = pos - dir * 10
				THE_THING.EmitThermalVentFX(self.FlameEmitter, ventOrigin, owner:GetRight(), owner:GetUp())
			end
		end
		self.WasClientFiring = firing
	end
end

if CLIENT then
	local CORE_SPRITE = Material("sprites/light_glow02_add")

	function SWEP:CalcViewModelView(vm, oldPos, oldAng, pos, ang)
		local p = Vector(pos.x, pos.y, pos.z)
		local a = Angle(ang.p, ang.y, ang.r)
		local now = CurTime()

		-- Tight high-frequency Combine plasma hum recoil while firing
		if self:GetFiring() then
			local od = ((self:GetCoreHeat() or 0) >= 60) and 1.35 or 1.0
			p = p - a:Forward() * (0.75 * od + math.sin(now * 62) * 0.12) + a:Right() * (math.cos(now * 84) * 0.10 * od)
			a:RotateAroundAxis(a:Right(), 0.75 * od + math.sin(now * 55) * 0.35)
		end

		-- Crisp pulse kickback on RMB Bouncing Plasma Orb shot
		local altAge = now - (self:GetLastAltFire() or 0)
		if altAge >= 0 and altAge < 0.42 then
			local k = math.min(altAge / 0.035, 1) * math.exp(-altAge * 10.5)
			p = p - a:Forward() * (2.8 * k) + a:Up() * (0.55 * k)
			a:RotateAroundAxis(a:Right(), 4.2 * k)
		end

		-- Smooth power-cell swap reload or thermal vent tilt
		if self:GetReloading() and self:GetReloadEnd() > now then
			local rStart = self:GetReloadStart() or (self:GetReloadEnd() - 2.0)
			local rDur = math.max(0.2, self:GetReloadEnd() - rStart)
			local f = math.Clamp((now - rStart) / rDur, 0, 1)
			local dip = math.sin(f * math.pi)
			local lockBump = (f > 0.56 and f < 0.80) and math.sin(((f - 0.56) / 0.24) * math.pi) or 0
			p = p - a:Up() * (4.2 * dip - 1.1 * lockBump) - a:Forward() * (1.6 * dip) + a:Right() * (1.5 * dip)
			a:RotateAroundAxis(a:Forward(), -26 * dip)
			a:RotateAroundAxis(a:Right(), -12 * dip + 7 * lockBump)
		elseif self:GetVenting() then
			local sh = math.sin(now * 36) * 0.18
			p = p - a:Up() * 1.1 + a:Right() * sh
			a:RotateAroundAxis(a:Forward(), -12)
		end

		return p, a
	end

	function SWEP:PostDrawViewModel(vm, wep, ply)
		if not IsValid(vm) then return end
		local att = vm:GetAttachment(1)
		local muzPos = att and (att.Pos + att.Ang:Forward() * 1.5) or (vm:GetPos() + vm:GetForward() * 34 + vm:GetRight() * 7.2 - vm:GetUp() * 5.5)
		local now = CurTime()
		local heatFrac = math.Clamp((self:GetCoreHeat() or 0) / 100, 0, 1)
		local isOD = heatFrac >= 0.60
		local pulse = 1.0 + math.sin(now * (isOD and 38 or 18)) * 0.22

		-- Pulsing cyan-white Combine dark-energy plasma pilot arc (brightens dramatically in Thermal Overdrive!)
		render.SetMaterial(CORE_SPRITE)
		local sz = (5.5 + heatFrac * 10 + (self:GetFiring() and 8 or 0)) * pulse
		render.DrawSprite(muzPos, sz, sz, isOD and Color(185, 245, 255, 240) or Color(85, 200, 255, 215))
		render.DrawSprite(muzPos, sz * 0.45, sz * 0.45, Color(240, 252, 255, 255))
	end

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
		local spec = self:GetActiveFlameMode()
		local now = CurTime()
		local heatFrac = math.Clamp((self:GetCoreHeat() or 0) / 100, 0, 1)
		local isOD = heatFrac >= 0.60
		local reserve = LocalPlayer():GetAmmoCount(self.Primary.Ammo)

		local titleTxt = "PULSE-FLAMER • " .. spec.name
		local ammoTxt = string.format("%d / %d", self:Clip1(), reserve)
		local hint = isOD
			and "THERMAL OVERDRIVE (+25% DMG) — Press [R] to Vent!"
			or "[RMB] Plasma Orb  |  [B/E+R] Core Mode  |  [R] Reload/Vent"

		surface.SetFont("DermaDefaultBold")
		local barW = math.max(330, surface.GetTextSize(titleTxt) + surface.GetTextSize(ammoTxt) + 28, surface.GetTextSize(hint) + 12)
		local x, y = w * 0.5 - barW * 0.5, h - 98
		local fuelFrac = math.Clamp(self:Clip1() / math.max(1, self:GetMaxClip1()), 0, 1)

		draw.RoundedBox(5, x - 12, y - 26, barW + 24, 74, Color(10, 16, 22, 215))
		surface.SetDrawColor(spec.color.r, spec.color.g, spec.color.b, 240)
		surface.DrawRect(x - 12, y - 26, 4, 74)

		draw.SimpleText(titleTxt, "DermaDefaultBold", x, y - 20, spec.color)
		draw.SimpleText(ammoTxt, "DermaDefaultBold", x + barW, y - 20, Color(230, 242, 255), TEXT_ALIGN_RIGHT)

		-- Plasma Cell Bar (or Reload / Vent status)
		surface.SetDrawColor(24, 34, 44, 225)
		surface.DrawRect(x, y - 2, barW, 14)
		if self:GetReloading() and self:GetReloadEnd() > now then
			local rStart = self:GetReloadStart() or (self:GetReloadEnd() - 2.0)
			local rf = math.Clamp((now - rStart) / math.max(0.15, self:GetReloadEnd() - rStart), 0, 1)
			surface.SetDrawColor(125, 235, 255, 245)
			surface.DrawRect(x + 2, y, (barW - 4) * rf, 10)
			draw.SimpleText("SWAPPING PLASMA CELL & VENTING...", "DermaDefaultBold", w * 0.5, y + 5, Color(10, 18, 24), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		elseif self:GetVenting() then
			surface.SetDrawColor(165, 240, 255, 245)
			surface.DrawRect(x + 2, y, (barW - 4) * heatFrac, 10)
			draw.SimpleText("THERMAL CORE PURGING...", "DermaDefaultBold", w * 0.5, y + 5, Color(10, 18, 24), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		else
			surface.SetDrawColor(85, 200, 255, 240)
			surface.DrawRect(x + 2, y, (barW - 4) * fuelFrac, 10)
		end

		-- Thermal Core Overdrive Bar (60% marker line!)
		surface.SetDrawColor(22, 28, 36, 225)
		surface.DrawRect(x, y + 16, barW, 8)
		local hCol = isOD and Color(255, 195, 75, 245) or Color(105, 220, 255, 235)
		surface.SetDrawColor(hCol)
		surface.DrawRect(x + 1, y + 17, (barW - 2) * heatFrac, 6)
		surface.SetDrawColor(255, 255, 255, 140)
		surface.DrawRect(x + math.floor(barW * 0.60), y + 15, 2, 10)

		draw.SimpleText(hint, "DermaDefaultBold", w * 0.5, y + 35, isOD and Color(255, 215, 95) or Color(185, 215, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end
