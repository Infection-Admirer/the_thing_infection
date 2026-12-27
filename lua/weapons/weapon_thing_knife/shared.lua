AddCSLuaFile()

SWEP.PrintName = "HL2 Survival Knife"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Fast Slash | RMB: Heavy Thrust Stab (2x Backstab & Heavy Barricade/Crate Damage)"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 0
SWEP.SlotPos = 2
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/weapons/c_crowbar.mdl")
SWEP.WorldModel = Model("models/the_thing/w_outpost_knife_v2.mdl")
SWEP.ViewModelFOV = 54
SWEP.UseHands = true

local KnifeSoundCache = {}
local function PickKnifeSound(cssPath, hl2Path)
	local cached = KnifeSoundCache[cssPath]
	if cached then return cached end
	local chosen = file.Exists("sound/" .. cssPath, "GAME") and cssPath or hl2Path
	KnifeSoundCache[cssPath] = chosen
	return chosen
end

local function ComputeHandKnifeTransform(ent, isViewModel)
	local bone = ent:LookupBone("ValveBiped.Bip01_R_Hand")
	if not bone then return nil, nil end

	local m = ent:GetBoneMatrix(bone)
	local bpos, bang
	if m then
		bpos = m:GetTranslation()
		bang = m:GetAngles()
	else
		bpos, bang = ent:GetBonePosition(bone)
	end
	if not bpos or not bang then return nil, nil end

	-- Seat handle cleanly inside the curled right palm with crossguard at thumb/index
	local fwdOff = isViewModel and 3.1 or 3.1
	local rightOff = isViewModel and 1.45 or 1.45
	local upOff = isViewModel and -1.65 or -1.65
	local pos = bpos + bang:Forward() * fwdOff + bang:Right() * rightOff + bang:Up() * upOff

	local ang = Angle(bang.p, bang.y, bang.r)
	ang:RotateAroundAxis(ang:Forward(), 180) -- blade (+Z) exits thumb/index side; edge (+X) faces forward
	ang:RotateAroundAxis(ang:Right(), 16)    -- natural slight forward combat rake
	return pos, ang
end

function SWEP:Initialize()
	self:SetHoldType("melee")
	self.SlashToggle = false
end

function SWEP:Deploy()
	self:SendWeaponAnim(ACT_VM_DRAW)
	local owner = self:GetOwner()
	if IsValid(owner) then
		local vm = owner:GetViewModel()
		if IsValid(vm) then vm:SetPlaybackRate(1.15) end
		if SERVER then
			owner:EmitSound(PickKnifeSound("weapons/knife/knife_deploy1.wav", "npc/manhack/mh_blade_snick1.wav"), 68, 122, 0.45)
		end
	end
	self:SetNextPrimaryFire(CurTime() + 0.42)
	self:SetNextSecondaryFire(CurTime() + 0.42)
	self.IdleAt = CurTime() + 0.55
	return true
end

function SWEP:Holster()
	if CLIENT then
		render.SetBlend(1)
	end
	return true
end

function SWEP:Think()
	if self.IdleAt and CurTime() >= self.IdleAt then
		self.IdleAt = nil
		local owner = self:GetOwner()
		if IsValid(owner) and owner:GetActiveWeapon() == self then
			self:SendWeaponAnim(ACT_VM_IDLE)
			local vm = owner:GetViewModel()
			if IsValid(vm) then vm:SetPlaybackRate(1.0) end
		end
	end
end

function SWEP:PerformStrike(isHeavy)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	local cooldown = isHeavy and 0.78 or 0.36
	self:SetNextPrimaryFire(CurTime() + cooldown)
	self:SetNextSecondaryFire(CurTime() + cooldown)

	local range = isHeavy and 82 or 72
	local shootPos = owner:GetShootPos()
	local aim = owner:GetAimVector()

	owner:LagCompensation(true)
	local tr = util.TraceHull({
		start = shootPos,
		endpos = shootPos + aim * range,
		mins = Vector(-8, -8, -8),
		maxs = Vector(8, 8, 8),
		filter = owner,
		mask = MASK_SHOT_HULL,
	})
	owner:LagCompensation(false)

	local vm = owner:GetViewModel()
	if isHeavy then
		self:SendWeaponAnim(ACT_VM_HITKILL)
		if IsValid(vm) then vm:SetPlaybackRate(1.1) end
		owner:ViewPunch(Angle(-2.0, 0.8, 1.1))
		self:SetNWFloat("KnifeAnimStart", CurTime())
		self:SetNWBool("KnifeAnimHeavy", true)
		self:SetNWInt("KnifeAnimSide", 1)
		self.IdleAt = CurTime() + 0.65
	else
		self.SlashToggle = not self.SlashToggle
		self:SendWeaponAnim(tr.Hit and ACT_VM_HITCENTER or ACT_VM_MISSCENTER)
		if IsValid(vm) then vm:SetPlaybackRate(1.38) end
		owner:ViewPunch(Angle(0.9, self.SlashToggle and -1.6 or 1.6, self.SlashToggle and -0.8 or 0.8))
		self:SetNWFloat("KnifeAnimStart", CurTime())
		self:SetNWBool("KnifeAnimHeavy", false)
		self:SetNWInt("KnifeAnimSide", self.SlashToggle and 1 or -1)
		self.IdleAt = CurTime() + 0.36
	end
	owner:SetAnimation(PLAYER_ATTACK1)

	if not tr.Hit then
		if SERVER then
			local snd = isHeavy
				and PickKnifeSound("weapons/knife/knife_slash2.wav", "npc/fast_zombie/claw_miss2.wav")
				or PickKnifeSound(self.SlashToggle and "weapons/knife/knife_slash1.wav" or "weapons/knife/knife_slash2.wav",
					self.SlashToggle and "npc/fast_zombie/claw_miss1.wav" or "npc/fast_zombie/claw_miss2.wav")
			owner:EmitSound(snd, 70, isHeavy and math.random(84, 94) or math.random(102, 112), 0.78)
		end
		return
	end

	if SERVER then
		local ent = tr.Entity
		local baseDmg = isHeavy and 66 or 34

		-- 2x Backstab multiplier on heavy thrust from behind
		if isHeavy and IsValid(ent) and (ent:IsPlayer() or ent:IsNPC() or THE_THING.IsThingMonster(ent)) then
			local targetFwd = ent:GetForward()
			targetFwd.z = 0
			local atkDir = aim
			atkDir.z = 0
			if targetFwd:Dot(atkDir) > 0.45 then
				baseDmg = baseDmg * 2.0
			end
		end

		-- Extra chopping damage against wooden barricades & crates
		if IsValid(ent) and ent:GetClass() == "ent_thing_barricade" then
			baseDmg = baseDmg * 1.85
		end

		local dmg = DamageInfo()
		dmg:SetDamage(baseDmg)
		dmg:SetDamageType(DMG_SLASH)
		dmg:SetAttacker(owner)
		dmg:SetInflictor(self)
		dmg:SetDamagePosition(tr.HitPos)
		dmg:SetDamageForce(aim * (isHeavy and 14000 or 6500))

		if IsValid(ent) then
			ent:TakeDamageInfo(dmg)
			if ent:IsPlayer() or ent:IsNPC() or THE_THING.IsThingMonster(ent) then
				local snd
				if isHeavy then
					snd = PickKnifeSound("weapons/knife/knife_stab.wav", "physics/flesh/flesh_bloody_impact_hard1.wav")
					owner:EmitSound(snd, 78, math.random(92, 100), 0.88)
				else
					local idx = math.random(1, 4)
					local hl2Idx = ((idx - 1) % 3) + 1
					snd = PickKnifeSound("weapons/knife/knife_hit" .. idx .. ".wav", "npc/fast_zombie/claw_strike" .. hl2Idx .. ".wav")
					owner:EmitSound(snd, 76, math.random(106, 116), 0.84)
				end
				THE_THING.SpawnBloodBurst(tr.HitPos, isHeavy and 4 or 2, 0.75)
			else
				local metalIdx = (math.random(1, 2) == 1) and "2" or "6"
				local snd = PickKnifeSound("weapons/knife/knife_hitwall1.wav", "physics/metal/metal_sheet_impact_hard" .. metalIdx .. ".wav")
				owner:EmitSound(snd, 74, math.random(118, 130), 0.72)
				util.Decal("ManhackCut", tr.HitPos + tr.HitNormal, tr.HitPos - tr.HitNormal)
			end
		else
			local metalIdx = (math.random(1, 2) == 1) and "2" or "6"
			local snd = PickKnifeSound("weapons/knife/knife_hitwall1.wav", "physics/metal/metal_sheet_impact_hard" .. metalIdx .. ".wav")
			owner:EmitSound(snd, 72, math.random(118, 130), 0.72)
			util.Decal("ManhackCut", tr.HitPos + tr.HitNormal, tr.HitPos - tr.HitNormal)
		end
	end
end

function SWEP:PrimaryAttack()
	self:PerformStrike(false)
end

function SWEP:SecondaryAttack()
	self:PerformStrike(true)
end

function SWEP:OnRemove()
	if CLIENT then
		render.SetBlend(1)
		if IsValid(self.VMKnifeEnt) then
			self.VMKnifeEnt:Remove()
			self.VMKnifeEnt = nil
		end
		if IsValid(self.WMEnt) then
			self.WMEnt:Remove()
			self.WMEnt = nil
		end
	end
end

if CLIENT then
	function SWEP:CalcViewModelView(vm, oldPos, oldAng, pos, ang)
		local p = pos
		local a = Angle(ang.p, ang.y, ang.r)

		-- Keep hollow shoulder cuffs behind camera at native c_crowbar FOV 54
		p = p + a:Forward() * -2.2 + a:Right() * -0.4 + a:Up() * 1.0
		a:RotateAroundAxis(a:Right(), 15)
		a:RotateAroundAxis(a:Up(), 6)

		local start = self:GetNWFloat("KnifeAnimStart", 0)
		local dt = CurTime() - start
		if start > 0 and dt >= 0 then
			local isHeavy = self:GetNWBool("KnifeAnimHeavy", false)
			local side = self:GetNWInt("KnifeAnimSide", 1)
			if isHeavy and dt < 0.58 then
				if dt < 0.15 then
					local t = dt / 0.15
					t = t * t * (3 - 2 * t)
					p = p + a:Forward() * (-2.5 * t) + a:Up() * (-1.0 * t)
					a:RotateAroundAxis(a:Right(), -8 * t)
				elseif dt < 0.32 then
					local t = (dt - 0.15) / 0.17
					t = t * t * (3 - 2 * t)
					p = p + a:Forward() * (-2.5 + 5.7 * t) + a:Up() * (-1.0 + 2.2 * t) + a:Right() * (-1.8 * t)
					a:RotateAroundAxis(a:Right(), -8 + 22 * t)
					a:RotateAroundAxis(a:Forward(), -14 * t)
				else
					local t = (dt - 0.32) / 0.26
					t = t * t * (3 - 2 * t)
					p = p + a:Forward() * (3.2 * (1 - t)) + a:Up() * (1.2 * (1 - t)) + a:Right() * (-1.8 * (1 - t))
					a:RotateAroundAxis(a:Right(), 14 * (1 - t))
					a:RotateAroundAxis(a:Forward(), -14 * (1 - t))
				end
			elseif (not isHeavy) and dt < 0.34 then
				local s = math.sin((dt / 0.34) * math.pi)
				a:RotateAroundAxis(a:Up(), side * 12 * s)
				a:RotateAroundAxis(a:Forward(), side * 12 * s)
				p = p + a:Right() * (-side * 1.2 * s) + a:Forward() * (0.8 * s)
			end
		end

		return p, a
	end

	function SWEP:PreDrawViewModel(vm, wep, ply)
		-- Hide c_crowbar.mdl mesh while preserving bone updates & real c_arms hands
		render.SetBlend(0)
	end

	function SWEP:ViewModelDrawn(vm)
		-- Immediately restore blend before drawing the knife and c_arms playermodel hands
		render.SetBlend(1)
		if not IsValid(vm) then return end

		if not IsValid(self.VMKnifeEnt) then
			self.VMKnifeEnt = ClientsideModel(self.WorldModel, RENDERGROUP_OPAQUE)
			if IsValid(self.VMKnifeEnt) then
				self.VMKnifeEnt:SetNoDraw(true)
			end
		end

		local km = self.VMKnifeEnt
		if not IsValid(km) then return end

		local pos, ang = ComputeHandKnifeTransform(vm, true)
		if not pos or not ang then return end

		km:SetRenderOrigin(pos)
		km:SetRenderAngles(ang)
		km:SetupBones()
		km:DrawModel()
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

		local pos, ang = ComputeHandKnifeTransform(owner, false)
		if not pos or not ang then
			self:DrawModel()
			return
		end

		wm:SetRenderOrigin(pos)
		wm:SetRenderAngles(ang)
		wm:SetupBones()
		wm:DrawModel()
	end
end
