AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.RenderGroup = RENDERGROUP_BOTH
ENT.PrintName = "Laser Landmine Trap"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Armed")
	self:NetworkVar("Vector", 0, "LaserEnd")
end

if SERVER then
	function ENT:Initialize()
		local mdl = "models/the_thing/w_thing_lasermine.mdl"
		if util.IsValidModel(mdl) then
			self:SetModel(mdl)
			self:SetColor(Color(255, 255, 255))
		else
			self:SetModel("models/weapons/w_slam.mdl")
			self:SetColor(Color(115, 130, 110))
		end
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetArmed(false)
		self.HasExploded = false
		self.ArmTime = CurTime() + 1.25
		self.BaseBeamLen = 360
		self:EmitSound("weapons/c4/c4_plant.wav", 74, 108, 0.9)
	end

	function ENT:UpdateBeamOrigin()
		local startPos = self:GetPos() + self:GetUp() * 2.5
		local dir = self:GetUp()
		-- Use MASK_SOLID (filtering out actors) so the laser stops cleanly on closed prop_door_rotating doors & props, never bleeding through them!
		local tr = util.TraceLine({
			start = startPos,
			endpos = startPos + dir * 360,
			filter = function(ent)
				if ent == self then return false end
				if ent:IsPlayer() or ent:IsNPC() or THE_THING.IsThingMonster(ent) then return false end
				return true
			end,
			mask = MASK_SOLID,
		})
		self.BaseBeamLen = tr.HitPos:Distance(startPos)
		self:SetLaserEnd(tr.HitPos)
	end

	function ENT:Detonate(attackerOverride)
		if self.HasExploded then return end
		self.HasExploded = true

		local pos = self:GetPos()
		local owner = IsValid(attackerOverride) and attackerOverride or (IsValid(self.TrapOwner) and self.TrapOwner or self)
		self:EmitSound("weapons/explode" .. math.random(3, 5) .. ".wav", 106, math.random(92, 106), 1.0)
		THE_THING.CreateThingExplosion(pos, 285, 225, owner, self, 2)
		self:Remove()
	end

	function ENT:OnTakeDamage(dmginfo)
		if self.HasExploded then return end
		if dmginfo:GetDamage() >= 1 or dmginfo:IsBulletDamage() or dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BURN) then
			self:Detonate(dmginfo:GetAttacker())
		end
	end

	function ENT:Think()
		if self.HasExploded then return end

		if not self:GetArmed() then
			if CurTime() >= (self.ArmTime or 0) then
				self:UpdateBeamOrigin()
				self:SetArmed(true)
				self:EmitSound("buttons/blip1.wav", 74, 135, 0.85)
			end
			self:NextThink(CurTime() + 0.15)
			return true
		end

		local startPos = self:GetPos() + self:GetUp() * 2.5
		local endPos = startPos + self:GetUp() * math.max(24, self.BaseBeamLen - 4)
		local tr = util.TraceLine({
			start = startPos,
			endpos = endPos,
			filter = self,
			mask = MASK_SHOT,
		})

		if tr.Hit and IsValid(tr.Entity) then
			local hitEnt = tr.Entity
			-- Trappers crouching underneath traps safely duck right under the laser beam without detonating!
			local trapperDucking = hitEnt:IsNPC() and (hitEnt.ThingSpecialistRole == "trapper" or hitEnt.ThingSpecialistRole == "combine_trapper") and ((hitEnt.ThingCrouchingUnderTrap or 0) > CurTime() or hitEnt == self.TrapOwner)
			if not trapperDucking and (hitEnt:IsPlayer() or hitEnt:IsNPC() or THE_THING.IsThingMonster(hitEnt) or hitEnt:GetClass() == "prop_physics") then
				self:EmitSound("buttons/button17.wav", 84, 140, 0.95)
				self:Detonate()
				return
			end
		end

		self:NextThink(CurTime() + 0.06)
		return true
	end
end

if CLIENT then
	local LASER_MAT = Material("cable/redlaser")
	local GLOW_MAT = Material("sprites/glow04_noz")

	function ENT:Initialize()
		self:SetRenderBounds(Vector(-400, -400, -400), Vector(400, 400, 400))
	end

	function ENT:Draw()
		self:DrawModel()
	end

	-- Draw translucent red laser beam & sprites in DrawTranslucent so distant glass doors never depth-cut through the closer laser!
	function ENT:DrawTranslucent()
		if not self:GetArmed() then return end

		local startPos = self:GetPos() + self:GetUp() * 2.5
		local dir = self:GetUp()
		local tr = util.TraceLine({
			start = startPos,
			endpos = startPos + dir * 360,
			filter = function(ent)
				if ent == self then return false end
				if ent:IsPlayer() or ent:IsNPC() or THE_THING.IsThingMonster(ent) then return false end
				return true
			end,
			mask = MASK_SOLID,
		})
		local endPos = tr.HitPos

		render.SetMaterial(LASER_MAT)
		render.DrawBeam(startPos, endPos, 2.2, 0, 1, Color(255, 35, 35, 225))
		render.SetMaterial(GLOW_MAT)
		render.DrawSprite(startPos, 7, 7, Color(255, 45, 40, 235))
		render.DrawSprite(endPos + tr.HitNormal * 0.5, 6, 6, Color(255, 50, 40, 215))
	end
end
