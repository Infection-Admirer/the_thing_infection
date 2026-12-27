AddCSLuaFile()

SWEP.PrintName = "Outpost Bio-Antiserum (Cure)"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB: Inject Target NPC or Player (Cures Delayed & Active Infections) | RMB: Self-Inject | Spawnmenu-Only"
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
SWEP.SlotPos = 3
SWEP.DrawAmmo = true
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/the_thing/v_thing_cure.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_cure.mdl")
SWEP.ViewModelFOV = 62
SWEP.UseHands = false

function SWEP:Initialize()
	self:SetHoldType("slam")
	self:SetClip1(3)
end

function SWEP:IsInfiniteAmmo()
	return THE_THING.CVars and THE_THING.CVars.InfiniteAmmo and THE_THING.CVars.InfiniteAmmo:GetBool()
end

function SWEP:InjectTarget(owner, target, isSelf)
	if self:Clip1() <= 0 and not self:IsInfiniteAmmo() then
		if SERVER then
			owner:EmitSound("buttons/button10.wav", 70, 95, 0.75)
			if THE_THING.NotifyPlayer then THE_THING.NotifyPlayer(owner, "[CURE] Out of antiserum syringes!") else owner:ChatPrint("[CURE] Out of antiserum syringes!") end
		end
		return
	end
	if not IsValid(target) or (not target:IsPlayer() and not target:IsNPC()) then
		if SERVER and not isSelf then
			owner:EmitSound("buttons/button10.wav", 68, 95)
		end
		return
	end

	self:SetNextPrimaryFire(CurTime() + 1.0)
	self:SetNextSecondaryFire(CurTime() + 1.0)
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
	owner:SetAnimation(PLAYER_ATTACK1)

	if SERVER then
		local hadDelayed = THE_THING.IsIncubating and THE_THING.IsIncubating(target)
		local hadActive = THE_THING.IsInfected and THE_THING.IsInfected(target)
		local cured = THE_THING.CureEntity and THE_THING.CureEntity(target) or false
		THE_THING.ClearedSubjects = THE_THING.ClearedSubjects or {}
		THE_THING.ClearedSubjects[target] = true

		if not self:IsInfiniteAmmo() then
			self:SetClip1(math.max(0, self:Clip1() - 1))
		end
		target:EmitSound("items/medshot4.wav", 78, 108, 0.9)

		local msg
		if cured or hadDelayed or hadActive then
			if not isSelf and target:IsNPC() and THE_THING.ModifyTrust then
				THE_THING.ModifyTrust(target, owner, 25, "Cured with antiserum")
			end
			local name = isSelf and "yourself" or THE_THING.GetSubjectName(target)
			msg = string.format("[CURE] Purged %s infection from %s! Syringes left: %d", (hadDelayed and not hadActive) and "DELAYED" or "THE THING", name, self:Clip1())
		else
			msg = string.format("[CURE] Injected %s (no active or delayed infection detected). Syringes left: %d", isSelf and "yourself" or THE_THING.GetSubjectName(target), self:Clip1())
		end
		if THE_THING.NotifyPlayer then THE_THING.NotifyPlayer(owner, msg) else owner:ChatPrint(msg) end
		if not isSelf and target:IsPlayer() and (cured or hadDelayed or hadActive) then
			if THE_THING.NotifyPlayer then THE_THING.NotifyPlayer(target, "[CURE] " .. owner:Nick() .. " injected you with Bio-Antiserum! You are clean.") end
		end
	end
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 98,
		filter = owner,
	})
	self:InjectTarget(owner, tr.Entity, false)
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end
	self:InjectTarget(owner, owner, true)
end

function SWEP:OnRemove()
	if CLIENT and IsValid(self.WMEnt) then
		self.WMEnt:Remove()
		self.WMEnt = nil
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

		local pos = bpos + bang:Forward() * 3.6 + bang:Right() * 1.5 + bang:Up() * -0.8
		local ang = Angle(bang.p, bang.y, bang.r)
		ang:RotateAroundAxis(ang:Right(), -85)

		wm:SetRenderOrigin(pos)
		wm:SetRenderAngles(ang)
		wm:SetupBones()
		wm:DrawModel()
	end

	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local cx, cy = ScrW() * 0.5, ScrH() - 92
		draw.SimpleTextOutlined(
			string.format("BIO-ANTISERUM CURE (%d/3)  |  LMB: Inject Target  |  RMB: Self-Inject (Cures Delayed & Player Infections)", self:Clip1()),
			"DermaDefaultBold", cx, cy, Color(85, 245, 185), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220)
		)
	end
end
