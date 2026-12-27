AddCSLuaFile()

SWEP.PrintName = "Hazmat Patch Kit"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Patch Your Hazmat Suit (+35% Bio-Seal, up to 85% max)\nRMB: Patch a Nearby Teammate or NPC's Hazmat Suit | 3 Patches per Kit"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = 3
SWEP.Primary.DefaultClip = 3
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 4
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 5
SWEP.SlotPos = 2
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_hazmatpatch.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_hazmatpatch.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

local PATCH_REPAIR_AMOUNT = 35
local PATCH_MAX_SEAL = 85

function SWEP:Initialize()
	self:SetHoldType("slam")
	self:SetClip1(3)
end

function SWEP:Deploy()
	self:SendWeaponAnim(ACT_VM_DRAW)
	self:SetNextPrimaryFire(CurTime() + 0.45)
	self:SetNextSecondaryFire(CurTime() + 0.45)
	return true
end

function SWEP:TryPatchTarget(owner, target, isSelf)
	local infAmmo = THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
	if self:Clip1() <= 0 and not infAmmo then
		if SERVER then
			owner:EmitSound("buttons/button10.wav", 70, 95, 0.75)
			owner:ChatPrint("[HAZMAT PATCH] Out of patches! Spawn or pick up a fresh Patch Kit.")
		end
		return
	end

	if not IsValid(target) or not (THE_THING.HasHazmat and THE_THING.HasHazmat(target)) then
		if SERVER then
			owner:EmitSound("buttons/button10.wav", 70, 95, 0.7)
			if isSelf then
				owner:ChatPrint("[HAZMAT PATCH] You must be wearing an HL2 Hazmat Suit to apply a patch.")
			else
				owner:ChatPrint("[HAZMAT PATCH] Aim closely at a Hazmat-suited player or NPC to patch their suit.")
			end
		end
		return
	end

	local curSeal = THE_THING.GetHazmatSeal and THE_THING.GetHazmatSeal(target) or target:GetNWInt("TheThing_HazmatSeal", 100)
	if curSeal >= PATCH_MAX_SEAL then
		if SERVER then
			owner:EmitSound("buttons/button10.wav", 70, 105, 0.7)
			owner:ChatPrint(string.format("[HAZMAT PATCH] Bio-Seal is already at %d%% (field patches only restore damaged suits up to %d%%).", curSeal, PATCH_MAX_SEAL))
		end
		return
	end

	self:SetNextPrimaryFire(CurTime() + 1.15)
	self:SetNextSecondaryFire(CurTime() + 1.15)
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
	owner:SetAnimation(PLAYER_ATTACK1)

	if SERVER then
		local newSeal = math.min(PATCH_MAX_SEAL, curSeal + PATCH_REPAIR_AMOUNT)
		target:SetNWInt("TheThing_HazmatSeal", newSeal)
		if not infAmmo then
			self:SetClip1(math.max(0, self:Clip1() - 1))
		end

		owner:EmitSound("physics/cardboard/cardboard_box_impact_soft2.wav", 78, math.random(112, 128), 0.9)
		timer.Simple(0.32, function()
			if IsValid(target) then
				target:EmitSound("items/suitchargeok1.wav", 74, 118, 0.8)
			end
		end)

		local stateStr = (newSeal > 40) and "BIO-SEAL RESTORED" or "STILL DAMAGED"
		if isSelf then
			owner:ChatPrint(string.format("[HAZMAT PATCH] Patched suit tear: %d%% -> %d%% (%s). Patches left: %d", curSeal, newSeal, stateStr, self:Clip1()))
		else
			local tName = target:IsPlayer() and target:Nick() or (THE_THING.GetSubjectName and THE_THING.GetSubjectName(target) or "Ally")
			owner:ChatPrint(string.format("[HAZMAT PATCH] Patched %s's Hazmat Suit: %d%% -> %d%%. Patches left: %d", tName, curSeal, newSeal, self:Clip1()))
			if target:IsPlayer() then
				target:ChatPrint(string.format("[HAZMAT PATCH] %s patched your Hazmat Suit (%d%% -> %d%%)!", owner:Nick(), curSeal, newSeal))
			elseif THE_THING.ModifyTrust then
				THE_THING.ModifyTrust(target, owner, 18, "Patched Hazmat Suit")
				if THE_THING.BroadcastWitnessedTrust then
					THE_THING.BroadcastWitnessedTrust(owner, target:WorldSpaceCenter(), 520, 10, "Helped ally", true)
				end
			end
		end
	end
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:SetNextPrimaryFire(CurTime() + 0.45)
	self:TryPatchTarget(owner, owner, true)
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:SetNextSecondaryFire(CurTime() + 0.45)

	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 115,
		filter = owner,
	})
	self:TryPatchTarget(owner, tr.Entity, false)
end

if CLIENT then
	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local owner = LocalPlayer()
		if not IsValid(owner) then return end
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		local left = self:Clip1()
		local seal = owner:GetNWBool("TheThing_HasHazmat", false) and owner:GetNWInt("TheThing_HazmatSeal", 100) or -1
		local sealTxt = (seal >= 0) and string.format("Own Seal: %d%%", seal) or "No Hazmat Equipped"
		draw.SimpleTextOutlined(
			string.format("HAZMAT PATCH KIT (%d/3)  |  %s  |  LMB: Patch Self (+35%%, max 85%%)  |  RMB: Patch Ally", left, sealTxt),
			"DermaDefaultBold", cx, cy, Color(245, 215, 85), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220)
		)
	end
end
