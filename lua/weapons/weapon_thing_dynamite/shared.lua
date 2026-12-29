AddCSLuaFile()

SWEP.PrintName = "Lightable Dynamite"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "Press E: Light Fuse (4.2s) | LMB: Overhand Throw | RMB: Underhand Toss.\nUnlit sticks stay live and detonate on contact with fire or explosions!"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = 4
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_dynamite"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 6
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 4
SWEP.SlotPos = 2
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_dynamite.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_dynamite.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "FuseLit")
	self:NetworkVar("Float", 0, "FuseEnd")
end

function SWEP:Initialize()
	self:SetHoldType("grenade")
	self:SetFuseLit(false)
	self:SetFuseEnd(0)
	self.NextUseToggle = 0
end

function SWEP:Holster()
	if SERVER and self:GetFuseLit() then
		-- Drop the lit stick at feet rather than silently extinguishing it
		self:ThrowStick(120, 40)
	end
	return true
end

function SWEP:Think()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	-- Press E (+use) to spark and light the dynamite fuse!
	if owner:KeyPressed(IN_USE) and CurTime() >= (self.NextUseToggle or 0) and not self:GetFuseLit() then
		self.NextUseToggle = CurTime() + 0.45
		if SERVER then
			self:SetFuseLit(true)
			self:SetFuseEnd(CurTime() + 4.2)
			owner:EmitSound("ambient/fire/mtov_flame2.wav", 78, math.random(108, 122), 0.9)
		end
	end

	-- Sizzle audio & cook-off detonation if held past 0.0s!
	if SERVER and self:GetFuseLit() then
		if CurTime() >= (self.NextCookSpark or 0) then
			self.NextCookSpark = CurTime() + 0.4
			owner:EmitSound("ambient/energy/spark" .. math.random(1, 3) .. ".wav", 66, 130, 0.5)
		end
		if CurTime() >= self:GetFuseEnd() then
			self:SetFuseLit(false)
			self:SetFuseEnd(0)
			owner:EmitSound("weapons/explode3.wav", 105, 100, 1.0)
			THE_THING.CreateThingExplosion(owner:WorldSpaceCenter(), 290, 185, owner, self, 2)
		end
	end
end

function SWEP:ThrowStick(speed, upBoost)
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	local infAmmo = THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
	if not infAmmo and owner:IsPlayer() and owner:GetAmmoCount(self.Primary.Ammo) <= 0 then
		self:EmitSound("weapons/clipempty_pistol.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return
	end

	self:SetNextPrimaryFire(CurTime() + 0.85)
	self:SetNextSecondaryFire(CurTime() + 0.85)
	self:SendWeaponAnim(ACT_VM_THROW)
	owner:SetAnimation(PLAYER_ATTACK1)

	if not infAmmo and owner:IsPlayer() then
		owner:RemoveAmmo(1, self.Primary.Ammo)
	end

	if SERVER then
		local wasLit = self:GetFuseLit()
		local rem = math.Clamp(self:GetFuseEnd() - CurTime(), 0.25, 4.2)
		self:SetFuseLit(false)
		self:SetFuseEnd(0)

		local stick = ents.Create("ent_thing_dynamite_stick")
		if IsValid(stick) then
			local aim = owner:GetAimVector()
			stick:SetPos(owner:GetShootPos() + aim * 20 + owner:GetRight() * 5)
			stick:SetAngles(owner:EyeAngles() + Angle(90, 0, 0))
			stick:SetOwner(owner)
			stick.ThrowOwner = owner
			stick:Spawn()
			stick:Activate()

			if wasLit then
				stick:LightFuse(rem, owner, 4.2)
			end

			local phys = stick:GetPhysicsObject()
			if IsValid(phys) then
				phys:SetVelocity(aim * speed + Vector(0, 0, upBoost) + owner:GetVelocity() * 0.35)
				phys:AddAngleVelocity(Vector(math.Rand(-240, 240), math.Rand(180, 380), math.Rand(-160, 160)))
			end
		end
		owner:EmitSound("weapons/slam/throw.wav", 78, math.random(95, 110), 0.9)
	end

	timer.Simple(0.4, function()
		if IsValid(self) and IsValid(self:GetOwner()) and self:GetOwner():GetActiveWeapon() == self then
			self:SendWeaponAnim(ACT_VM_DRAW)
		end
	end)
end

function SWEP:PrimaryAttack()
	self:ThrowStick(760, 140)
end

function SWEP:SecondaryAttack()
	self:ThrowStick(380, 100)
end

if CLIENT then
	function SWEP:PostDrawViewModel(vm, wep, ply)
		if self:GetFuseLit() and THE_THING and THE_THING.DrawDynamiteFuseFire and THE_THING.GetLocalBonePoint and THE_THING.GetDynamiteFusePoint then
			local frac = math.Clamp(1 - (self:GetFuseEnd() - CurTime()) / 4.2, 0, 1)
			local fusePos = THE_THING.GetLocalBonePoint(vm, 0, THE_THING.GetDynamiteFusePoint(frac))
			THE_THING.DrawDynamiteFuseFire(fusePos, 1.0, self:EntIndex() + 920, false, self)
		end
	end

	function SWEP:DrawWorldModel()
		self:DrawModel()
		if self:GetFuseLit() and THE_THING and THE_THING.DrawDynamiteFuseFire and THE_THING.GetLocalBonePoint and THE_THING.GetDynamiteFusePoint then
			local frac = math.Clamp(1 - (self:GetFuseEnd() - CurTime()) / 4.2, 0, 1)
			local fusePos = THE_THING.GetLocalBonePoint(self, 0, THE_THING.GetDynamiteFusePoint(frac))
			THE_THING.DrawDynamiteFuseFire(fusePos, 1.05, self:EntIndex() + 925, true, self)
		end
	end

	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		if self:GetFuseLit() then
			local rem = math.max(0, self:GetFuseEnd() - CurTime())
			draw.SimpleTextOutlined(string.format("DYNAMITE FUSE LIT: %.1fs  |  LMB: Overhand  |  RMB: Underhand", rem), "DermaDefaultBold", cx, cy, Color(255, 110, 65), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
		else
			draw.SimpleTextOutlined("DYNAMITE (UNLIT)  |  [E]: Light Fuse  |  LMB: Overhand  |  RMB: Underhand (Explodes on Fire/Blast)", "DermaDefaultBold", cx, cy, Color(240, 200, 145), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
		end
	end
end
