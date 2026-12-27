AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Outpost 31 Main Generator"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "GenHealth")
	self:NetworkVar("Int", 1, "GenMaxHealth")
	self:NetworkVar("Bool", 0, "IsDestroyed")
	self:NetworkVar("String", 0, "GenLabel")
end

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/props_vehicles/generatortrailer01.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			if self.IsOutpostMapGen then
				phys:EnableMotion(false)
			else
				phys:Wake()
			end
		end

		self:SetGenMaxHealth(350)
		self:SetGenHealth(350)
		self:SetIsDestroyed(false)
		if self:GetGenLabel() == "" then
			self:SetGenLabel("MAIN GENERATOR")
		end
		self.NextSparkTime = CurTime() + math.Rand(1.2, 2.4)
	end

	function ENT:OnTakeDamage(dmginfo)
		if self:GetIsDestroyed() then return end
		if self.IsOutpostMapGen and THE_THING.CVars and THE_THING.CVars.OutpostSpecialFeatures and not THE_THING.CVars.OutpostSpecialFeatures:GetBool() then
			return
		end

		local dmg = dmginfo:GetDamage() or 0
		if dmg <= 0 then return end

		if dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE) then
			dmg = dmg * 1.6
		elseif dmginfo:IsDamageType(DMG_BULLET) or dmginfo:IsDamageType(DMG_BUCKSHOT) then
			dmg = dmg * 0.55
		end
		dmg = math.max(1, math.Round(dmg))

		local newHP = math.max(0, self:GetGenHealth() - dmg)
		self:SetGenHealth(newHP)

		local hitPos = dmginfo:GetDamagePosition()
		if not hitPos or hitPos:LengthSqr() < 1 then
			hitPos = self:WorldSpaceCenter()
		end

		local ed = EffectData()
		ed:SetOrigin(hitPos)
		ed:SetMagnitude(2)
		ed:SetScale(1.2)
		util.Effect("Sparks", ed, true, true)
		self:EmitSound("physics/metal/metal_box_impact_bullet" .. math.random(1, 3) .. ".wav", 80, math.random(86, 108), 0.85)

		if newHP <= 0 then
			self:DestroyGenerator(dmginfo:GetAttacker())
		end
	end

	function ENT:DestroyGenerator(attacker)
		if self:GetIsDestroyed() then return end
		self:SetGenHealth(0)
		self:SetIsDestroyed(true)
		self:SetColor(Color(65, 58, 55))

		local pos = self:WorldSpaceCenter()
		local ed = EffectData()
		ed:SetOrigin(pos + Vector(0, 0, 20))
		ed:SetMagnitude(5)
		ed:SetScale(2.5)
		util.Effect("Sparks", ed, true, true)

		local ex = EffectData()
		ex:SetOrigin(pos + Vector(0, 0, 18))
		ex:SetScale(1.6)
		util.Effect("Explosion", ex, true, true)

		self:EmitSound("ambient/explosions/explode_4.wav", 98, 92, 0.95)
		util.ScreenShake(pos, 8, 6, 1.1, 680)

		if self.IsOutpostMapGen then
			if THE_THING.OnOutpostGeneratorDestroyed then
				THE_THING.OnOutpostGeneratorDestroyed(self, attacker)
			else
				THE_THING.OutpostGeneratorDestroyed = true
				if THE_THING.SetOutpostPower then
					THE_THING.SetOutpostPower(false, true)
				end
			end
		end
	end

	function ENT:RepairWithHammer(ply, amount)
		amount = amount or 45
		local label = (self:GetGenLabel() ~= "") and self:GetGenLabel() or "MAIN GENERATOR"
		local maxHP = self:GetGenMaxHealth()
		local curHP = self:GetGenHealth()
		if not self:GetIsDestroyed() and curHP >= maxHP then
			if IsValid(ply) and ply:IsPlayer() then
				local msg = string.format("[GENERATOR] %s is already at 100%% integrity.", label)
				if THE_THING.NotifyPlayer then
					THE_THING.NotifyPlayer(ply, msg, Color(145, 235, 165))
				else
					ply:ChatPrint(msg)
				end
			end
			return false
		end

		local wasDestroyed = self:GetIsDestroyed()
		local newHP = math.min(maxHP, curHP + amount)
		self:SetGenHealth(newHP)

		local pos = self:WorldSpaceCenter()
		local ed = EffectData()
		ed:SetOrigin(pos + Vector(0, 0, 22))
		ed:SetMagnitude(2)
		ed:SetScale(1.0)
		util.Effect("Sparks", ed, true, true)
		self:EmitSound("physics/metal/metal_solid_impact_hard4.wav", 84, 102, 0.9)
		self:EmitSound("ambient/energy/spark1.wav", 72, 110, 0.72)

		if THE_THING.AlertThingsToNoise then
			THE_THING.AlertThingsToNoise(pos, 720, ply, "barricade")
		end

		if newHP >= maxHP then
			self:SetIsDestroyed(false)
			self:SetColor(Color(255, 255, 255))
			self:EmitSound("vehicles/Airboat/fan_motor_start1.wav", 84, 100, 0.75)

			local fullMsg = string.format("[GENERATOR] %s fully repaired (100%%)!", label)
			if self.IsOutpostMapGen then
				if THE_THING.OnOutpostGeneratorRepaired then
					local onlineCount, totalCount, restoredPower = THE_THING.OnOutpostGeneratorRepaired(self, ply, wasDestroyed)
					if restoredPower then
						fullMsg = string.format("[GENERATOR] %s fully repaired (100%%)! Power restored (%d/%d online).", label, onlineCount, totalCount)
					else
						fullMsg = string.format("[GENERATOR] %s fully repaired (100%%)! (%d/%d online).", label, onlineCount, totalCount)
					end
				else
					THE_THING.OutpostGeneratorDestroyed = false
					if (wasDestroyed or not THE_THING.OutpostPowerOn) and THE_THING.SetOutpostPower then
						THE_THING.SetOutpostPower(true)
					end
					fullMsg = string.format("[GENERATOR] %s fully repaired (100%%)! Power restored.", label)
				end
			end

			if IsValid(ply) and ply:IsPlayer() then
				if THE_THING.NotifyPlayer then
					THE_THING.NotifyPlayer(ply, fullMsg, Color(120, 240, 150))
				else
					ply:ChatPrint(fullMsg)
				end
				if THE_THING.ModifyTrust then
					for _, npc in ipairs(ents.FindInSphere(pos, 520)) do
						if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye"
							and not THE_THING.IsInfected(npc) and not THE_THING.IsThingMonster(npc) then
							THE_THING.ModifyTrust(npc, ply, 15, "Repaired " .. label)
						end
					end
				end
			end
		else
			if IsValid(ply) and ply:IsPlayer() then
				local pct = math.floor((newHP / math.max(1, maxHP)) * 100)
				local msg = string.format("[GENERATOR] Repairing %s: %d%% (%d/%d HP)", label, pct, newHP, maxHP)
				if THE_THING.NotifyPlayer then
					THE_THING.NotifyPlayer(ply, msg, Color(245, 205, 95))
				else
					ply:ChatPrint(msg)
				end
			end
		end
		return true
	end

	function ENT:ResetToIntact()
		self:SetGenHealth(self:GetGenMaxHealth())
		self:SetIsDestroyed(false)
		self:SetColor(Color(255, 255, 255))
	end

	function ENT:Think()
		if self:GetIsDestroyed() or self:GetGenHealth() < (self:GetGenMaxHealth() * 0.6) then
			local now = CurTime()
			if now >= (self.NextSparkTime or 0) then
				self.NextSparkTime = now + math.Rand(1.2, 2.4)
				local ed = EffectData()
				ed:SetOrigin(self:WorldSpaceCenter() + Vector(math.Rand(-24, 24), math.Rand(-24, 24), math.Rand(12, 34)))
				ed:SetMagnitude(2)
				ed:SetScale(1.0)
				util.Effect("Sparks", ed, true, true)
				self:EmitSound("ambient/energy/spark5.wav", 66, math.random(88, 108), 0.5)
			end
		end
		self:NextThink(CurTime() + 0.3)
		return true
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:Think()
		local destroyed = self:GetIsDestroyed()
		local maxHP = math.max(1, self:GetGenMaxHealth())
		if destroyed or self:GetGenHealth() < (maxHP * 0.5) then
			if CurTime() >= (self.NextSmokeTime or 0) then
				self.NextSmokeTime = CurTime() + (destroyed and 0.16 or 0.34)
				local emitter = self.SmokeEmitter
				if not emitter then
					emitter = ParticleEmitter(self:GetPos())
					self.SmokeEmitter = emitter
				end
				if emitter then
					local p = emitter:Add("particle/smokesprites_0001", self:WorldSpaceCenter() + Vector(math.Rand(-18, 18), math.Rand(-18, 18), 28))
					if p then
						p:SetVelocity(Vector(math.Rand(-12, 12), math.Rand(-12, 12), math.Rand(32, 62)))
						p:SetDieTime(math.Rand(1.2, 2.1))
						p:SetStartAlpha(destroyed and 155 or 95)
						p:SetEndAlpha(0)
						p:SetStartSize(math.Rand(12, 18))
						p:SetEndSize(math.Rand(34, 52))
						p:SetRoll(math.Rand(0, 360))
						p:SetRollDelta(math.Rand(-0.8, 0.8))
						p:SetColor(destroyed and 36 or 72, destroyed and 34 or 70, destroyed and 34 or 68)
					end
				end
			end
		elseif self.SmokeEmitter then
			self.SmokeEmitter:Finish()
			self.SmokeEmitter = nil
		end
		self:SetNextClientThink(CurTime() + 0.12)
		return true
	end

	function ENT:OnRemove()
		if self.SmokeEmitter then
			self.SmokeEmitter:Finish()
			self.SmokeEmitter = nil
		end
	end
end
