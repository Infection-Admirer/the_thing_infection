AddCSLuaFile()

SWEP.PrintName = "Remote Dynamite & Detonator"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Plant Dynamite Charge on Surface | RMB: Detonate All Planted Charges | R: Disarm Aimed Charge"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = 4
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "thing_c4"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 6
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 4
SWEP.SlotPos = 3
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_detonator.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_detonator.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

function SWEP:Initialize()
	self:SetHoldType("slam")
	self.NextDisarm = 0
end

function SWEP:GetOwnedCharges()
	local owner = self:GetOwner()
	local listCharges = {}
	if not IsValid(owner) then return listCharges end
	for _, ent in ipairs(ents.FindByClass("ent_thing_dynamite_c4")) do
		if IsValid(ent) and ent.ChargeOwner == owner and not ent.HasExploded then
			table.insert(listCharges, ent)
		end
	end
	return listCharges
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
	self:SetNextPrimaryFire(CurTime() + 0.65)

	if not SERVER then return end

	local charges = self:GetOwnedCharges()
	if #charges >= 8 then
		owner:ChatPrint("[DYNAMITE] Maximum 8 planted charges active — press RMB to detonate!")
		return
	end

	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 115,
		filter = owner,
	})
	if not tr.Hit or tr.HitSky then
		owner:ChatPrint("[DYNAMITE] Move closer to a wall, floor, door, or prop to plant a charge.")
		return
	end

	local charge = ents.Create("ent_thing_dynamite_c4")
	if not IsValid(charge) then return end

	local ang = tr.HitNormal:Angle()
	ang:RotateAroundAxis(ang:Right(), -90)
	charge:SetPos(tr.HitPos + tr.HitNormal * 2.5)
	charge:SetAngles(ang)
	charge.ChargeOwner = owner
	charge:Spawn()
	charge:Activate()

	if IsValid(tr.Entity) and not tr.Entity:IsWorld() and not tr.Entity:IsPlayer() and not tr.Entity:IsNPC() then
		charge:SetParent(tr.Entity)
	end

	if not infAmmo and owner:IsPlayer() then
		owner:RemoveAmmo(1, self.Primary.Ammo)
	end
	self:SendWeaponAnim(ACT_SLAM_TRIPMINE_ATTACH2)
	owner:SetAnimation(PLAYER_ATTACK1)
	owner:EmitSound("buttons/button15.wav", 74, 115, 0.85)
	owner:SetNWInt("TheThing_ActiveCharges", #charges + 1)
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:SetNextSecondaryFire(CurTime() + 0.7)

	if not SERVER then return end

	local charges = self:GetOwnedCharges()
	if #charges == 0 then
		owner:EmitSound("buttons/button10.wav", 70, 95, 0.7)
		return
	end

	self:SendWeaponAnim(ACT_SLAM_DETONATOR_DETONATE)
	owner:EmitSound("buttons/button17.wav", 80, 120, 0.9)
	owner:SetNWInt("TheThing_ActiveCharges", 0)

	for i, charge in ipairs(charges) do
		timer.Simple((i - 1) * 0.08, function()
			if IsValid(charge) and not charge.HasExploded then
				charge:Detonate(owner)
			end
		end)
	end
end

function SWEP:Reload()
	if not SERVER then return end
	if CurTime() < (self.NextDisarm or 0) then return end
	self.NextDisarm = CurTime() + 0.5
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 120,
		filter = owner,
	})
	if IsValid(tr.Entity) and tr.Entity:GetClass() == "ent_thing_dynamite_c4" then
		tr.Entity:Remove()
		owner:EmitSound("buttons/button19.wav", 72, 110, 0.8)
		owner:SetNWInt("TheThing_ActiveCharges", #self:GetOwnedCharges())
	end
end

if CLIENT then
	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local owner = LocalPlayer()
		local count = IsValid(owner) and owner:GetNWInt("TheThing_ActiveCharges", 0) or 0
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		draw.SimpleTextOutlined(
			string.format("REMOTE DYNAMITE (%d ARMED)  |  LMB: Plant  |  RMB: Detonate  |  R: Disarm", count),
			"DermaDefaultBold", cx, cy, Color(255, 130, 105), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220)
		)
	end
end
