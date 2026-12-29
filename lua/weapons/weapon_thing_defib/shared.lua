AddCSLuaFile()

SWEP.PrintName = "Outpost Defibrillator"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB (near dead NPC/player corpse <= 20s): Charge & Shock to Revive.\nWARNING: Defibrillating an INFECTED corpse severs your hands and kills you in 4s!"
SWEP.Category = "The Thing"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Slot = 0
SWEP.SlotPos = 3
SWEP.Weight = 3
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.ViewModel = Model("models/the_thing/v_thing_defib_v3.mdl")
SWEP.WorldModel = Model("models/the_thing/w_thing_defib_v3.mdl")
SWEP.UseHands = false

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Charging")
	self:NetworkVar("Float", 0, "ChargeEnd")
end

function SWEP:Initialize()
	self:SetHoldType("slam")
	self:SetCharging(false)
	self:SetChargeEnd(0)
end

function SWEP:Deploy()
	self:SetHoldType("slam")
	self:SetCharging(false)
	self:SetChargeEnd(0)
	self:SendWeaponAnim(ACT_VM_DRAW)
	return true
end

function SWEP:FindTargetCorpse(owner)
	local function isCorpse(ent)
		if not IsValid(ent) then return false end
		local cls = ent:GetClass()
		return cls == "prop_ragdoll" or cls == "hl2mp_ragdoll"
	end
	local tr = util.TraceHull({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 98,
		mins = Vector(-12, -12, -12),
		maxs = Vector(12, 12, 12),
		filter = owner,
	})
	if isCorpse(tr.Entity) then
		return tr.Entity
	end
	for _, ent in ipairs(ents.FindInSphere(owner:GetPos(), 95)) do
		if isCorpse(ent) then
			return ent
		end
	end
	return nil
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) or not owner:IsPlayer() or self:GetCharging() then return end
	self:SetNextPrimaryFire(CurTime() + 1.6)

	if not SERVER then return end
	local rag = self:FindTargetCorpse(owner)
	if not IsValid(rag) then
		owner:ChatPrint("[DEFIB] Move closer to a fallen NPC or player corpse to defibrillate.")
		return
	end
	self.ChargeTarget = rag
	self:SetCharging(true)
	self:SetChargeEnd(CurTime() + 1.4)
	self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
	owner:EmitSound("ambient/energy/weld2.wav", 78, 128, 0.85)
end

function SWEP:Think()
	if not SERVER or not self:GetCharging() then return end
	if CurTime() >= self:GetChargeEnd() then
		self:SetCharging(false)
		self:SetChargeEnd(0)
		local owner = self:GetOwner()
		local rag = self.ChargeTarget
		self.ChargeTarget = nil
		if not IsValid(owner) or not owner:Alive() or not IsValid(rag) then return end

		local ok, reason = THE_THING.AttemptDefibCorpse(owner, rag)
		if ok then
			owner:ChatPrint("[DEFIB] CLEAR! Subject successfully revived.")
		elseif reason == "burned" then
			owner:ChatPrint("[DEFIB] Corpse is charred — unrevivable!")
		elseif reason == "expired" then
			owner:ChatPrint("[DEFIB] Too late — flatline (>20s window expired).")
		elseif reason == "infected_trap" then
			-- Hands severed trap already triggered!
		end
	end
end

if CLIENT then
	function SWEP:DrawHUD()
		if self:GetCharging() then
			local rem = math.max(0, self:GetChargeEnd() - CurTime())
			local frac = math.Clamp(1 - (rem / 1.4), 0, 1)
			local w, h = ScrW(), ScrH()
			draw.RoundedBox(5, w * 0.5 - 120, h * 0.62, 240, 26, Color(14, 18, 22, 220))
			surface.SetDrawColor(255, 205, 55, 240)
			surface.DrawRect(w * 0.5 - 116, h * 0.62 + 4, 232 * frac, 18)
			draw.SimpleText("CHARGING DEFIBRILLATOR...", "DermaDefaultBold", w * 0.5, h * 0.62 + 13, Color(18, 18, 18), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end
end
