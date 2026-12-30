AddCSLuaFile()

SWEP.PrintName = "M2 Flamethrower"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fire Napalm Stream | RMB: Launch Sticky Napalm Glob | B / E+R: Valve Mode (Jet / Inferno Fan / Drench) | R: Swap Fuel Tank / Clear Misfire"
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

SWEP.ViewModel = Model("models/the_thing/v_thing_flamethrower.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_flamethrower.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

SWEP.IsThingMultiAmmo = true
SWEP.ReloadDuration = 2.1

SWEP.FlameModes = {
	{
		id = 1,
		tag = "jet",
		name = "PRESSURIZED JET",
		note = "LONG ARC / FOCUSED",
		color = Color(255, 178, 65),
		range = 430,
		gravDrop = 38,
		radStart = 16,
		radEnd = 28,
		dmgThing = 3.2,
		dmgHuman = 1.6,
		igniteThing = 5.5,
		igniteHuman = 1.4,
		fuelCost = 1,
		fireDelay = 0.095,
		patchChance = 0.34,
		patchCd = 0.45,
		heatAdd = 2.4,
	},
	{
		id = 2,
		tag = "fan",
		name = "INFERNO FAN",
		note = "WIDE SWARM CLEAR",
		color = Color(255, 110, 42),
		range = 275,
		gravDrop = 22,
		radStart = 28,
		radEnd = 68,
		dmgThing = 2.8,
		dmgHuman = 1.4,
		igniteThing = 5.0,
		igniteHuman = 1.3,
		fuelCost = 2,
		fireDelay = 0.105,
		patchChance = 0.42,
		patchCd = 0.42,
		heatAdd = 3.2,
	},
	{
		id = 3,
		tag = "drench",
		name = "NAPALM DRENCH",
		note = "HEAVY STICKY POOLS",
		color = Color(255, 210, 88),
		range = 325,
		gravDrop = 58,
		radStart = 18,
		radEnd = 36,
		dmgThing = 2.6,
		dmgHuman = 1.3,
		igniteThing = 7.0,
		igniteHuman = 1.6,
		fuelCost = 2,
		fireDelay = 0.11,
		patchChance = 0.78,
		patchCd = 0.24,
		heatAdd = 2.6,
	},
}

function SWEP:CanBePickedUpByNPCs()
	return true
end

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Firing")
	self:NetworkVar("Bool", 1, "Reloading")
	self:NetworkVar("Int", 0, "FlameMode")
	self:NetworkVar("Float", 0, "BarrelHeat")
	self:NetworkVar("Float", 1, "ReloadStart")
	self:NetworkVar("Float", 2, "ReloadEnd")
	self:NetworkVar("Float", 3, "LastAltFire")
	self:NetworkVar("Float", 4, "MisfireEnd")
end

function SWEP:GetActiveFlameMode()
	local idx = self.GetFlameMode and self:GetFlameMode() or 1
	return self.FlameModes[math.Clamp(idx, 1, #self.FlameModes)] or self.FlameModes[1]
end

function SWEP:Initialize()
	self:SetHoldType("shotgun")
	self:SetFlameMode(1)
	self:SetBarrelHeat(0)
	self:SetReloading(false)
	self.NextPatchTime = 0
	self.MisfireUntil = 0
end

function SWEP:IsInfiniteAmmo()
	return THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
end

function SWEP:Deploy()
	local owner = self:GetOwner()
	self:SetHoldType((IsValid(owner) and owner:IsNPC()) and "ar2" or "shotgun")
	self:SetFiring(false)
	self:SetReloading(false)
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.45)
	self:SetNextSecondaryFire(CurTime() + 0.45)
	if SERVER then
		self:EmitSound("ambient/fire/mtov_flame2.wav", 62, 128, 0.45)
	end
	return true
end

function SWEP:Equip(newOwner)
	if IsValid(newOwner) and newOwner:IsNPC() then
		self:SetHoldType("ar2")
		if SERVER and newOwner.CapabilitiesAdd then
			newOwner:CapabilitiesAdd(CAP_WEAPON_RANGE_ATTACK1)
		end
	else
		self:SetHoldType("shotgun")
	end
end

function SWEP:StopFlameSound(playShutoff)
	if self.FlameLoopSound then
		self.FlameLoopSound:Stop()
		self.FlameLoopSound = nil
		if playShutoff and SERVER then
			self:EmitSound("ambient/gas/steam2.wav", 68, math.random(124, 142), 0.35)
		end
	end
end

function SWEP:Holster()
	if SERVER then
		self:SetFiring(false)
		self:SetReloading(false)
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
		if istable(self.KitModels) then
			for _, m in ipairs(self.KitModels) do
				if IsValid(m) then m:Remove() end
			end
			self.KitModels = nil
		end
	end
end

function SWEP:CycleAmmoMode(owner)
	if not IsValid(owner) or not owner:IsPlayer() or CurTime() < (self.NextModeCycle or 0) then return end
	if self:GetReloading() then return end
	self.NextModeCycle = CurTime() + 0.25
	local nxt = ((self:GetFlameMode() or 1) % #self.FlameModes) + 1
	self:SetFlameMode(nxt)
	if SERVER then
		self:EmitSound("buttons/lever7.wav", 72, 94 + nxt * 10, 0.85)
		local spec = self:GetActiveFlameMode()
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(owner, string.format("[M2 FLAMETHROWER] Valve set to %s (%s)", spec.name, spec.note))
		end
	end
end

function SWEP:CheckMisfire(owner)
	if not SERVER then return false end
	if not (THE_THING.CVars and THE_THING.CVars.FlamethrowerMisfire and THE_THING.CVars.FlamethrowerMisfire:GetBool()) then return false end
	if CurTime() < (self.MisfireUntil or 0) then return true end
	if CurTime() >= (self.NextMisfireRoll or 0) then
		self.NextMisfireRoll = CurTime() + 1.25
		local chance = THE_THING.CVars.FlamethrowerMisfireChance and THE_THING.CVars.FlamethrowerMisfireChance:GetFloat() or 0.12
		if math.Rand(0, 1) < chance then
			self.MisfireUntil = CurTime() + 1.5
			self:SetMisfireEnd(self.MisfireUntil)
			self:SetFiring(false)
			self:StopFlameSound(true)
			self:EmitSound("weapons/clipempty_rifle.wav", 78, math.random(76, 92), 0.95)
			if IsValid(owner) and owner:IsPlayer() and THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(owner, "[M2 FLAMETHROWER] Igniter misfired! Sputtering (press R to re-light)...")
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
	if self:GetReloading() then return end

	-- Pressing R during a misfire manually clears & re-lights the pilot immediately!
	if SERVER and CurTime() < (self.MisfireUntil or 0) then
		self.MisfireUntil = 0
		self:SetMisfireEnd(0)
		self:EmitSound("ambient/fire/mtov_flame2.wav", 76, 118, 0.8)
		self:EmitSound("buttons/lever7.wav", 72, 115, 0.85)
		if THE_THING.NotifyPlayer then
			THE_THING.NotifyPlayer(owner, "[M2 FLAMETHROWER] Pilot light re-ignited!")
		end
		return
	end

	local maxClip = self:GetMaxClip1()
	if self:Clip1() >= maxClip then return end
	if not self:IsInfiniteAmmo() and owner:GetAmmoCount(self.Primary.Ammo) <= 0 then return end

	local dur = self.ReloadDuration or 2.1
	self:SetFiring(false)
	self:StopFlameSound(true)
	self:SetReloading(true)
	self:SetReloadStart(CurTime())
	self:SetReloadEnd(CurTime() + dur)
	self:SetNextPrimaryFire(CurTime() + dur + 0.08)
	self:SetNextSecondaryFire(CurTime() + dur + 0.08)
	self:SendWeaponAnim(ACT_VM_RELOAD)
	owner:SetAnimation(PLAYER_RELOAD)

	if SERVER then
		self:EmitSound("physics/metal/metal_canister_impact_soft2.wav", 74, 96, 0.85)
		local wep = self
		timer.Simple(dur * 0.45, function()
			if IsValid(wep) and wep:GetReloading() then
				wep:EmitSound("items/battery_pickup.wav", 70, 86, 0.80)
			end
		end)
		timer.Simple(dur * 0.78, function()
			if IsValid(wep) and wep:GetReloading() then
				wep:EmitSound("ambient/gas/steam2.wav", 72, 132, 0.45)
				wep:EmitSound("ambient/fire/mtov_flame2.wav", 72, 122, 0.70)
			end
		end)
	end
end

function SWEP:FireNapalmStream(owner, shootPos, aimDir, spec)
	local arc = THE_THING.TraceLiquidFlameArc(shootPos, aimDir, spec.range, spec.gravDrop, owner)
	local searchMid = shootPos + aimDir * (spec.range * 0.5)
	local searchRad = spec.range * 0.56 + spec.radEnd

	for _, ent in ipairs(ents.FindInSphere(searchMid, searchRad)) do
		local isCorpse = IsValid(ent) and THE_THING.IsThingCorpseEntity and THE_THING.IsThingCorpseEntity(ent)
		if IsValid(ent) and ent ~= owner and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "ent_thing_fuelcan" or ent:GetClass() == "ent_thing_dynamite_stick" or isCorpse) then
			local center = ent:WorldSpaceCenter()
			local arcDist, frac = THE_THING.DistToArcSegments(center, arc.points)
			local maxRad = Lerp(frac, spec.radStart, spec.radEnd)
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
					elseif isCorpse then
						THE_THING.BurnCorpseEntity(ent, spec.igniteThing or 6)
					else
						local isThingOrHidden = THE_THING.IsThingMonster(ent) or THE_THING.IsInfected(ent)
						local dmg = DamageInfo()
						dmg:SetDamage(isThingOrHidden and spec.dmgThing or spec.dmgHuman)
						dmg:SetDamageType(DMG_BURN)
						dmg:SetAttacker(owner)
						dmg:SetInflictor(self)
						dmg:SetDamagePosition(center)
						ent:TakeDamageInfo(dmg)

						if ent.Ignite then
							ent:Ignite(isThingOrHidden and spec.igniteThing or spec.igniteHuman)
						end
					end
				end
			end
		end
	end

	-- Periodically deposit clinging napalm ground/wall fire where the liquid stream splashes
	if arc.hitWorld and CurTime() >= (self.NextPatchTime or 0) and math.Rand(0, 1) < spec.patchChance then
		self.NextPatchTime = CurTime() + spec.patchCd
		local patch = ents.Create("ent_thing_fire_patch")
		if IsValid(patch) then
			patch:SetPos(arc.hitPos + arc.hitNormal * 4)
			patch:SetOwner(owner)
			patch.FireOwner = owner
			if patch.SetIsPlasma then patch:SetIsPlasma(false) end
			patch:Spawn()
			patch:Activate()
		end
	end
end

function SWEP:NPCShoot_Primary(shootPos, shootDir)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	if self:CheckMisfire(owner) then return end
	self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 84, math.random(92, 108), 0.8)
	self:FireNapalmStream(owner, shootPos, shootDir, self.FlameModes[1])
	net.Start("TheThing_NPCFlameFX")
		net.WriteVector(shootPos + shootDir * 20)
		net.WriteVector(shootDir)
		net.WriteBool(false)
	net.Broadcast()
end

function SWEP:PrimaryAttack()
	if self:GetReloading() then return end
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	local spec = self:GetActiveFlameMode()
	if self:Clip1() < spec.fuelCost and not self:IsInfiniteAmmo() then
		if SERVER then
			self:SetFiring(false)
			self:StopFlameSound(true)
		end
		self:EmitSound("weapons/clipempty_rifle.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return
	end

	if SERVER and self:CheckMisfire(owner) then
		self:SetNextPrimaryFire(CurTime() + 1.5)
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
		self:SetBarrelHeat(math.min(100, (self:GetBarrelHeat() or 0) + spec.heatAdd))

		if not wasFiring then
			self:EmitSound(THE_THING.Config.Sounds.FlameIgnite or "ambient/fire/ignite.wav", 86, math.random(94, 106), 0.90)
		end
		if not self.FlameLoopSound then
			self.FlameLoopSound = CreateSound(self, THE_THING.Config.Sounds.FlameLoop)
			self.FlameLoopSound:PlayEx(0.88, spec.id == 2 and 92 or 106)
		else
			self.FlameLoopSound:ChangePitch(spec.id == 2 and 92 or (spec.id == 3 and 98 or 108), 0.1)
		end

		self:FireNapalmStream(owner, owner:GetShootPos(), owner:GetAimVector(), spec)
	end
end

-- Overhauled RMB: Launch physical Sticky Napalm Fireball Glob!
function SWEP:SecondaryAttack()
	if self:GetReloading() then return end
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

	self:SetNextSecondaryFire(CurTime() + 1.05)
	self:SetNextPrimaryFire(CurTime() + 0.40)
	if not self:IsInfiniteAmmo() then
		self:TakePrimaryAmmo(14)
	end
	self:SetLastAltFire(CurTime())
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
	owner:SetAnimation(PLAYER_ATTACK1)
	owner:ViewPunch(Angle(-3.2, math.Rand(-0.9, 0.9), 0))
	self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 96, math.random(78, 92), 1.0)
	self:EmitSound("weapons/grenade_launcher1.wav", 82, 86, 0.65)

	if SERVER then
		self:SetBarrelHeat(math.min(100, (self:GetBarrelHeat() or 0) + 14))
		local shootPos = owner:GetShootPos()
		local aimDir = owner:GetAimVector()
		local spawnPos = shootPos + aimDir * 28 + owner:GetRight() * 5 - owner:GetUp() * 4

		local glob = ents.Create("ent_thing_napalm_glob")
		if IsValid(glob) then
			glob:SetPos(spawnPos)
			glob:SetAngles(aimDir:Angle())
			glob:SetOwner(owner)
			glob.FireOwner = owner
			glob.FireInflictor = self
			glob:Spawn()
			glob:Activate()
			local phys = glob:GetPhysicsObject()
			if IsValid(phys) then
				phys:SetVelocity(aimDir * 860 + Vector(0, 0, 125))
			end
		end

		net.Start("TheThing_NPCFlameFX")
			net.WriteVector(spawnPos)
			net.WriteVector(aimDir)
			net.WriteBool(false)
		net.Broadcast()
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
	local now = CurTime()

	if SERVER then
		-- Complete pressurized fuel-canister reload
		if self:GetReloading() and now >= self:GetReloadEnd() then
			self:SetReloading(false)
			self:SetBarrelHeat(math.max(0, (self:GetBarrelHeat() or 0) - 35))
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
		local stillHeld = owner:KeyDown(IN_ATTACK) or (self.FiringUntil and now < self.FiringUntil)
		if self:GetFiring() and (not stillHeld or (self:Clip1() < spec.fuelCost and not self:IsInfiniteAmmo()) or self:GetReloading()) then
			self:SetFiring(false)
			self:StopFlameSound(true)
			self:SendWeaponAnim(ACT_VM_IDLE)
		end

		-- Passive barrel cooling when not actively spraying
		if not self:GetFiring() and (self:GetBarrelHeat() or 0) > 0 then
			self:SetBarrelHeat(math.max(0, self:GetBarrelHeat() - FrameTime() * 18))
		end
	end

	if CLIENT then
		local firing = self:GetFiring()
		local pos = self:GetFlameMuzzlePos(owner)
		local dir = owner:GetAimVector()

		if firing then
			if not self.FlameEmitter then self.FlameEmitter = ParticleEmitter(pos) end
			if not self.WasClientFiring and self.FlameEmitter and THE_THING.EmitFlameIgnitionBurst then
				THE_THING.EmitFlameIgnitionBurst(self.FlameEmitter, pos, dir, false)
			end
			if self.FlameEmitter and now >= (self.NextFlameEmit or 0) then
				self.NextFlameEmit = now + 0.020
				self.FlameEmitter:SetPos(pos)
				if THE_THING.EmitLiquidFlameStream then
					local spec = self:GetActiveFlameMode()
					THE_THING.EmitLiquidFlameStream(self.FlameEmitter, pos, dir, owner:GetVelocity(), "napalm", 1.0, spec.tag)
				end
			end
			local dlight = DynamicLight(self:EntIndex())
			if dlight then
				dlight.pos = pos + dir * 48
				dlight.r = 255
				dlight.g = math.random(130, 165)
				dlight.b = 32
				dlight.brightness = 2.6
				dlight.Decay = 850
				dlight.Size = 240
				dlight.DieTime = now + 0.1
			end
		end
		self.WasClientFiring = firing
	end
end

if CLIENT then
	local PILOT_SPRITE = Material("sprites/light_glow02_add")

	function SWEP:CalcViewModelView(vm, oldPos, oldAng, pos, ang)
		local p = Vector(pos.x, pos.y, pos.z)
		local a = Angle(ang.p, ang.y, ang.r)
		local now = CurTime()

		-- Smooth pressurized jet vibration while spraying
		if self:GetFiring() then
			local jx = math.sin(now * 58) * 0.14
			local jy = math.cos(now * 73) * 0.12
			p = p - a:Forward() * (0.85 + math.sin(now * 34) * 0.15) + a:Right() * jx + a:Up() * jy
			a:RotateAroundAxis(a:Right(), 0.9 + math.sin(now * 44) * 0.45)
		end

		-- Smooth damped-spring kickback on RMB Sticky Napalm Glob launch
		local altAge = now - (self:GetLastAltFire() or 0)
		if altAge >= 0 and altAge < 0.45 then
			local k = math.min(altAge / 0.04, 1) * math.exp(-altAge * 9.5)
			p = p - a:Forward() * (3.2 * k) + a:Up() * (0.65 * k)
			a:RotateAroundAxis(a:Right(), 4.8 * k)
		end

		-- Smooth procedural fuel-tank swap reload animation
		if self:GetReloading() and self:GetReloadEnd() > now then
			local rStart = self:GetReloadStart() or (self:GetReloadEnd() - 2.1)
			local rDur = math.max(0.2, self:GetReloadEnd() - rStart)
			local f = math.Clamp((now - rStart) / rDur, 0, 1)
			local dip = math.sin(f * math.pi)
			local lockBump = (f > 0.62 and f < 0.86) and math.sin(((f - 0.62) / 0.24) * math.pi) or 0
			p = p - a:Up() * (4.6 * dip - 1.2 * lockBump) - a:Forward() * (1.8 * dip) + a:Right() * (1.4 * dip)
			a:RotateAroundAxis(a:Forward(), -22 * dip)
			a:RotateAroundAxis(a:Right(), -14 * dip + 8 * lockBump)
		end

		return p, a
	end

	function SWEP:PostDrawViewModel(vm, wep, ply)
		if not IsValid(vm) then return end
		local att = vm:GetAttachment(1)
		local pilotPos = att and (att.Pos + att.Ang:Forward() * 2.0 - att.Ang:Up() * 0.8) or (vm:GetPos() + vm:GetForward() * 34 + vm:GetRight() * 7.5 - vm:GetUp() * 6.5)
		local now = CurTime()

		-- Flickering blue-white pilot flame at the brass igniter nozzle (dims during misfire!)
		local misfiring = now < (self:GetMisfireEnd() or 0)
		if not misfiring then
			local flicker = 3.8 + math.sin(now * 26) * 1.1 + math.cos(now * 41) * 0.7
			render.SetMaterial(PILOT_SPRITE)
			render.DrawSprite(pilotPos, flicker * 1.85, flicker * 1.85, Color(65, 175, 255, 230))
			render.DrawSprite(pilotPos + Vector(0, 0, 0.4), flicker * 0.9, flicker * 0.9, Color(220, 245, 255, 255))
		end

		-- Orange-red barrel heat glow when sustained fire heats the shroud!
		local heatFrac = math.Clamp((self:GetBarrelHeat() or 0) / 100, 0, 1)
		if heatFrac > 0.35 or self:GetFiring() then
			local glowA = math.Clamp((heatFrac - 0.25) * 190 + (self:GetFiring() and 95 or 0), 0, 235)
			local sz = 10 + heatFrac * 14 + (self:GetFiring() and math.Rand(4, 10) or 0)
			render.SetMaterial(PILOT_SPRITE)
			render.DrawSprite(pilotPos + Vector(0, 0, 0.6), sz, sz, Color(255, 130, 35, glowA))
		end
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
		local spec = self:GetActiveFlameMode()
		local now = CurTime()
		local reserve = LocalPlayer():GetAmmoCount(self.Primary.Ammo)
		local titleTxt = "M2 FLAMETHROWER • " .. spec.name
		local ammoTxt = string.format("%d / %d", self:Clip1(), reserve)
		local misfiring = now < (self:GetMisfireEnd() or 0)
		local hint = misfiring
			and "IGNITER MISFIRE! Press [R] to Re-Light Pilot"
			or "[RMB] Napalm Glob  |  [B/E+R] Valve Mode  |  [R] Tank Swap"

		surface.SetFont("DermaDefaultBold")
		local barW = math.max(330, surface.GetTextSize(titleTxt) + surface.GetTextSize(ammoTxt) + 28, surface.GetTextSize(hint) + 12)
		local x = w * 0.5 - barW * 0.5
		local y = h - 98

		local fuelFrac = math.Clamp(self:Clip1() / math.max(1, self:GetMaxClip1()), 0, 1)
		local heatFrac = math.Clamp((self:GetBarrelHeat() or 0) / 100, 0, 1)

		draw.RoundedBox(5, x - 12, y - 26, barW + 24, 74, Color(14, 16, 20, 212))
		surface.SetDrawColor(spec.color.r, spec.color.g, spec.color.b, 235)
		surface.DrawRect(x - 12, y - 26, 4, 74)

		draw.SimpleText(titleTxt, "DermaDefaultBold", x, y - 20, spec.color)
		draw.SimpleText(ammoTxt, "DermaDefaultBold", x + barW, y - 20, Color(235, 235, 235), TEXT_ALIGN_RIGHT)

		-- Tank Pressure Bar (or Reload progress)
		surface.SetDrawColor(38, 30, 26, 225)
		surface.DrawRect(x, y - 2, barW, 14)
		if self:GetReloading() and self:GetReloadEnd() > now then
			local rStart = self:GetReloadStart() or (self:GetReloadEnd() - 2.1)
			local rf = math.Clamp((now - rStart) / math.max(0.15, self:GetReloadEnd() - rStart), 0, 1)
			surface.SetDrawColor(255, 215, 75, 240)
			surface.DrawRect(x + 2, y, (barW - 4) * rf, 10)
			draw.SimpleText("SWAPPING NAPALM TANK...", "DermaDefaultBold", w * 0.5, y + 5, Color(20, 18, 16), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		else
			surface.SetDrawColor(255, math.floor(85 + fuelFrac * 115), 32, 240)
			surface.DrawRect(x + 2, y, (barW - 4) * fuelFrac, 10)
		end

		-- Barrel Heat Mini-Bar
		surface.SetDrawColor(28, 24, 24, 220)
		surface.DrawRect(x, y + 16, barW, 7)
		surface.SetDrawColor(255, math.floor(175 - heatFrac * 125), 35, 235)
		surface.DrawRect(x + 1, y + 17, (barW - 2) * heatFrac, 5)

		draw.SimpleText(hint, "DermaDefaultBold", w * 0.5, y + 34, misfiring and Color(255, 95, 75) or Color(195, 200, 208), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end
