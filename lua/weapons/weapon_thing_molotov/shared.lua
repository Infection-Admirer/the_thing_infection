AddCSLuaFile()

SWEP.PrintName = "Molotov Cocktail"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Overhand Throw | RMB: Underhand Toss — Shatters into burning napalm that stops Thing revival."
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = 3
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_molotov"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 6
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 4
SWEP.SlotPos = 1
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_molotov.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_molotov.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

function SWEP:Initialize()
	self:SetHoldType("grenade")
end

function SWEP:Holster()
	if CLIENT then
		local owner = self:GetOwner()
		if IsValid(owner) and owner:IsPlayer() then
			local vm = owner:GetViewModel()
			if IsValid(vm) then vm:SetSubMaterial() end
		end
	end
	return true
end

function SWEP:ThrowBottle(speed, upBoost)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	local infAmmo = THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
	if not infAmmo and owner:IsPlayer() and owner:GetAmmoCount(self.Primary.Ammo) <= 0 then
		self:EmitSound("weapons/clipempty_pistol.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return
	end

	self:SetNextPrimaryFire(CurTime() + 1.05)
	self:SetNextSecondaryFire(CurTime() + 1.05)
	self:SendWeaponAnim(ACT_VM_THROW)
	owner:SetAnimation(PLAYER_ATTACK1)

	if not infAmmo and owner:IsPlayer() then
		owner:RemoveAmmo(1, self.Primary.Ammo)
	end

	if SERVER then
		local proj = ents.Create("ent_thing_molotov_proj")
		if IsValid(proj) then
			local aim = owner:GetAimVector()
			local pos = owner:GetShootPos() + aim * 20 + owner:GetRight() * 5
			proj:SetPos(pos)
			proj:SetAngles(owner:EyeAngles())
			proj:SetOwner(owner)
			proj.ThrowOwner = owner
			proj:Spawn()
			proj:Activate()

			local phys = proj:GetPhysicsObject()
			if IsValid(phys) then
				phys:SetVelocity(aim * speed + Vector(0, 0, upBoost) + owner:GetVelocity() * 0.35)
				phys:AddAngleVelocity(Vector(math.Rand(-220, 220), math.Rand(240, 420), math.Rand(-120, 120)))
			end
		end
		owner:EmitSound("weapons/slam/throw.wav", 78, math.random(95, 112), 0.9)
	end

	timer.Simple(0.45, function()
		if IsValid(self) and IsValid(self:GetOwner()) and self:GetOwner():GetActiveWeapon() == self then
			self:SendWeaponAnim(ACT_VM_DRAW)
		end
	end)
end

function SWEP:PrimaryAttack()
	self:ThrowBottle(790, 145)
end

function SWEP:SecondaryAttack()
	self:ThrowBottle(410, 110)
end

if CLIENT then
	function SWEP:PreDrawViewModel(vm, wep, ply)
		if THE_THING and THE_THING.HideStaticFlameSubMat then
			THE_THING.HideStaticFlameSubMat(vm)
		end
	end

	function SWEP:PostDrawViewModel(vm, wep, ply)
		if IsValid(vm) then
			vm:SetSubMaterial()
		end
		if THE_THING and THE_THING.DrawMolotovFire and THE_THING.GetLocalBonePoint then
			local wickPos = THE_THING.GetLocalBonePoint(vm, 0, Vector(1.8, 0.4, 8.7))
			local sway = IsValid(ply) and (-ply:GetVelocity() * 0.004) or vector_origin
			THE_THING.DrawMolotovFire(wickPos, 1.0, self:EntIndex() + 900, sway, false, self)
		end
	end

	function SWEP:DrawWorldModel()
		if THE_THING and THE_THING.HideStaticFlameSubMat then
			THE_THING.HideStaticFlameSubMat(self)
		end
		self:DrawModel()
		if THE_THING and THE_THING.DrawMolotovFire and THE_THING.GetLocalBonePoint then
			local wickPos = THE_THING.GetLocalBonePoint(self, 0, Vector(1.8, 0.4, 8.7))
			THE_THING.DrawMolotovFire(wickPos, 1.05, self:EntIndex() + 905, vector_origin, true, self)
		end
	end

	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		draw.SimpleTextOutlined("MOLOTOV COCKTAIL  |  LMB: Overhand  |  RMB: Underhand", "DermaDefaultBold", cx, cy, Color(255, 195, 110), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
	end
end
