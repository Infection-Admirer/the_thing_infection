AddCSLuaFile()

SWEP.PrintName = "Flamethrower Tripwire Trap"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Plant Tripwire Flamethrower Trap on Wall/Doorframe (Burns anything touching the tripwire hook!) | RMB: Disarm Trap"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = 2
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_flametrap"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 4
SWEP.SlotPos = 5
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_flametrap.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_flametrap.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

function SWEP:Initialize()
	self:SetHoldType("slam")
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	local infAmmo = THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
	if not infAmmo and owner:IsPlayer() and owner:GetAmmoCount(self.Primary.Ammo) <= 0 then
		self:EmitSound("weapons/clipempty_pistol.wav", 68, 100)
		self:SetNextPrimaryFire(CurTime() + 0.35)
		return
	end
	self:SetNextPrimaryFire(CurTime() + 0.85)

	if not SERVER then return end

	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 125,
		filter = owner,
	})
	if not tr.Hit or tr.HitSky then
		owner:ChatPrint("[FLAME TRAP] Aim at a wall, doorframe, or hallway corner to mount the nozzle & tripwire.")
		return
	end

	local trap = ents.Create("ent_thing_flametrap")
	if not IsValid(trap) then return end

	local ang = tr.HitNormal:Angle()
	ang:RotateAroundAxis(ang:Right(), -90)
	trap:SetPos(tr.HitPos + tr.HitNormal * 8)
	trap:SetAngles(ang)
	trap.TrapOwner = owner
	trap:Spawn()
	trap:Activate()

	if not infAmmo and owner:IsPlayer() then
		owner:RemoveAmmo(1, self.Primary.Ammo)
	end
	self:SendWeaponAnim(ACT_SLAM_TRIPMINE_ATTACH2)
	owner:SetAnimation(PLAYER_ATTACK1)
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:SetNextSecondaryFire(CurTime() + 0.5)

	if not SERVER then return end
	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 130,
		filter = owner,
	})
	if IsValid(tr.Entity) and tr.Entity:GetClass() == "ent_thing_flametrap" then
		tr.Entity:Remove()
		owner:EmitSound("buttons/button19.wav", 72, 108, 0.85)
		owner:ChatPrint("[FLAME TRAP] Dismantled tripwire flamethrower trap.")
	end
end

if CLIENT then
	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		draw.SimpleTextOutlined("TRIPWIRE FLAME TRAP  |  LMB: Mount Nozzle & Tripwire Hook  |  RMB: Dismantle", "DermaDefaultBold", cx, cy, Color(255, 165, 80), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
	end
end
