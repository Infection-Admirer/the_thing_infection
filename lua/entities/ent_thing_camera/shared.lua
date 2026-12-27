AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Security Camera"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "CamHealth")
	self:NetworkVar("Int", 1, "CamMaxHealth")
	self:NetworkVar("Bool", 0, "IsDestroyed")
	self:NetworkVar("Bool", 1, "IsPowered")
	self:NetworkVar("String", 0, "CamLabel")
	self:NetworkVar("Float", 0, "AlertUntil")
	self:NetworkVar("String", 1, "LastAlertText")
	self:NetworkVar("Float", 1, "BasePitch")
	self:NetworkVar("Float", 2, "BaseYaw")
end

function ENT:IsOperational()
	return self:GetIsPowered() and not self:GetIsDestroyed() and self:GetCamHealth() > 0
end

local CUSTOM_CAM_MODEL = "models/the_thing/security_camera.mdl"
local FALLBACK_CAM_MODEL = "models/maxofs2d/camera.mdl"

function ENT:GetLensPos()
	local ang = self:GetLensAngles()
	return self:GetPos() + ang:Forward() * 11.6 + ang:Up() * 1.3
end

function ENT:GetLensAngles()
	local baseP = self:GetBasePitch()
	local baseY = self:GetBaseYaw()
	if self:GetIsDestroyed() then
		return Angle(math.min(68, baseP + 28), baseY, 10)
	end
	if not self:GetIsPowered() then
		return Angle(baseP, baseY, 0)
	end
	local pan = math.sin(CurTime() * 0.45 + self:EntIndex() * 1.7) * 32
	return Angle(baseP, baseY + pan, 0)
end

if SERVER then
	function ENT:IsStationPowered()
		if string.lower(game.GetMap() or "") ~= "gm_outpost31" then
			return true
		end
		if THE_THING.CVars and THE_THING.CVars.OutpostSpecialFeatures and not THE_THING.CVars.OutpostSpecialFeatures:GetBool() then
			return true
		end
		return THE_THING.OutpostPowerOn ~= false
	end

	function ENT:Initialize()
		local useCustom = util.IsValidModel(CUSTOM_CAM_MODEL)
		self:SetModel(useCustom and CUSTOM_CAM_MODEL or FALLBACK_CAM_MODEL)
		self:SetModelScale(useCustom and 1.0 or 1.25, 0)
		if self:PhysicsInit(SOLID_VPHYSICS) then
			self:SetSolid(SOLID_VPHYSICS)
		else
			self:PhysicsInitBox(Vector(-6, -6, -3.5), Vector(11.5, 6, 5.5))
			self:SetSolid(SOLID_OBB)
		end
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetCollisionGroup(COLLISION_GROUP_NONE)
		self:SetUseType(SIMPLE_USE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:EnableMotion(false)
		end

		self:SetCamMaxHealth(100)
		self:SetCamHealth(100)
		self:SetIsDestroyed(false)
		self:SetIsPowered(self:IsStationPowered())
		if self:GetCamLabel() == "" then
			local room = THE_THING.GetOutpostRoomName and THE_THING.GetOutpostRoomName(self:GetPos()) or "SECTOR"
			self:SetCamLabel(string.upper(room) .. " CAM")
		end
		local ang = self:GetAngles()
		self:SetBasePitch(ang.p)
		self:SetBaseYaw(ang.y)
		self:SetAlertUntil(0)
		self:SetLastAlertText("")
		self.NextSparkTime = CurTime() + math.Rand(1.4, 2.8)
	end

	function ENT:SetBaseOrientation(ang)
		self:SetAngles(ang)
		self:SetBasePitch(ang.p)
		self:SetBaseYaw(ang.y)
	end

	function ENT:SetPowerOnline(online)
		online = online == true
		if self:GetIsPowered() == online then return end
		self:SetIsPowered(online)
		if not online then
			self:SetAlertUntil(0)
		end
	end

	function ENT:TriggerAlert(alertType, suspect)
		if not self:IsOperational() then return end
		self:SetAlertUntil(CurTime() + 9.0)
		self:SetLastAlertText(alertType or "ANOMALY")
		self:EmitSound("buttons/blip2.wav", 66, 130, 0.55)
	end

	function ENT:OnTakeDamage(dmginfo)
		if self:GetIsDestroyed() then return end
		local dmg = dmginfo:GetDamage() or 0
		if dmg <= 0 then return end

		if dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE) then
			dmg = dmg * 1.5
		elseif dmginfo:IsDamageType(DMG_SLASH) or dmginfo:IsDamageType(DMG_CLUB) then
			dmg = dmg * 1.2
		end
		dmg = math.max(1, math.Round(dmg))

		local newHP = math.max(0, self:GetCamHealth() - dmg)
		self:SetCamHealth(newHP)

		local ed = EffectData()
		ed:SetOrigin(self:WorldSpaceCenter())
		ed:SetMagnitude(2)
		ed:SetScale(0.9)
		util.Effect("Sparks", ed, true, true)
		self:EmitSound("physics/metal/metal_box_impact_bullet" .. math.random(1, 3) .. ".wav", 74, math.random(108, 128), 0.78)

		if newHP <= 0 then
			self:DestroyCamera(dmginfo:GetAttacker())
		end
	end

	function ENT:DestroyCamera(attacker)
		if self:GetIsDestroyed() then return end
		self:SetCamHealth(0)
		self:SetIsDestroyed(true)
		self:SetAlertUntil(0)
		self:SetColor(Color(68, 62, 58))

		local pos = self:WorldSpaceCenter()
		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetMagnitude(4)
		ed:SetScale(1.8)
		util.Effect("Sparks", ed, true, true)
		self:EmitSound("physics/glass/glass_impact_bullet" .. math.random(1, 4) .. ".wav", 82, math.random(92, 112), 0.9)
		self:EmitSound("ambient/energy/zap" .. math.random(1, 3) .. ".wav", 78, math.random(95, 110), 0.8)

		if THE_THING.OnCameraDestroyed then
			THE_THING.OnCameraDestroyed(self, attacker)
		end
	end

	function ENT:RepairWithHammer(ply, amount)
		amount = amount or 40
		local maxHP = self:GetCamMaxHealth()
		local curHP = self:GetCamHealth()
		local label = (self:GetCamLabel() ~= "") and self:GetCamLabel() or "SECURITY CAMERA"
		if not self:GetIsDestroyed() and curHP >= maxHP then
			if IsValid(ply) and ply:IsPlayer() and THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(ply, "[CAMERA] " .. label .. " is already at 100% integrity.", Color(145, 235, 165))
			end
			return false
		end

		local newHP = math.min(maxHP, curHP + amount)
		self:SetCamHealth(newHP)

		local pos = self:WorldSpaceCenter()
		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetMagnitude(2)
		ed:SetScale(0.9)
		util.Effect("Sparks", ed, true, true)
		self:EmitSound("physics/metal/metal_solid_impact_hard4.wav", 78, 112, 0.82)
		self:EmitSound("ambient/energy/spark1.wav", 68, 116, 0.65)

		if THE_THING.AlertThingsToNoise then
			THE_THING.AlertThingsToNoise(pos, 520, ply, "barricade")
		end

		if newHP >= maxHP then
			self:SetIsDestroyed(false)
			self:SetColor(Color(255, 255, 255))
			self:EmitSound("buttons/blip1.wav", 72, 110, 0.72)
			if IsValid(ply) and ply:IsPlayer() then
				if THE_THING.NotifyPlayer then
					THE_THING.NotifyPlayer(ply, "[CAMERA] " .. label .. " fully repaired (100%)!", Color(120, 240, 150))
				end
				if THE_THING.ModifyTrust then
					for _, npc in ipairs(ents.FindInSphere(pos, 420)) do
						if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye"
							and not THE_THING.IsInfected(npc) and not THE_THING.IsThingMonster(npc) then
							THE_THING.ModifyTrust(npc, ply, 8, "Repaired " .. label)
						end
					end
				end
			end
			if THE_THING.SyncMonitorCounts then THE_THING.SyncMonitorCounts() end
		elseif IsValid(ply) and ply:IsPlayer() and THE_THING.NotifyPlayer then
			local pct = math.floor((newHP / math.max(1, maxHP)) * 100)
			THE_THING.NotifyPlayer(ply, string.format("[CAMERA] Repairing %s: %d%% (%d/%d HP)", label, pct, newHP, maxHP), Color(245, 205, 95))
		end
		return true
	end

	function ENT:ResetToIntact()
		self:SetCamHealth(self:GetCamMaxHealth())
		self:SetIsDestroyed(false)
		self:SetAlertUntil(0)
		self:SetColor(Color(255, 255, 255))
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end
		local label = (self:GetCamLabel() ~= "") and self:GetCamLabel() or "SECURITY CAMERA"
		if self:GetIsDestroyed() then
			if THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(activator, "[CAMERA] " .. label .. " is DESTROYED — repair with Barricade Hammer.", Color(255, 85, 70))
			end
		elseif not self:GetIsPowered() then
			if THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(activator, "[CAMERA] " .. label .. " is OFFLINE — restore generator power.", Color(255, 165, 75))
			end
		elseif THE_THING.StartViewingCameras then
			THE_THING.StartViewingCameras(activator, self)
		end
	end

	function ENT:Think()
		if self:GetIsDestroyed() or self:GetCamHealth() < (self:GetCamMaxHealth() * 0.5) then
			if CurTime() >= (self.NextSparkTime or 0) then
				self.NextSparkTime = CurTime() + math.Rand(1.4, 2.8)
				local ed = EffectData()
				ed:SetOrigin(self:WorldSpaceCenter() + Vector(math.Rand(-4, 4), math.Rand(-4, 4), math.Rand(0, 4)))
				ed:SetMagnitude(1)
				ed:SetScale(0.75)
				util.Effect("Sparks", ed, true, true)
			end
		end
		self:NextThink(CurTime() + 0.35)
		return true
	end
end

if CLIENT then
	local LED_MAT = Material("sprites/glow04_noz")
	local COL_LED_OK = Color(80, 255, 125, 220)
	local COL_LED_ALERT = Color(255, 50, 45, 255)

	function ENT:Draw()
		local liveAng = self:GetLensAngles()
		self:SetRenderAngles(liveAng)
		self:DrawModel()

		if self:IsOperational() then
			local alert = CurTime() < self:GetAlertUntil()
			if (not alert) or math.sin(CurTime() * 14) > 0 then
				local ledPos = self:GetPos() + liveAng:Forward() * 8.7 + liveAng:Right() * 2.2 + liveAng:Up() * 3.1
				render.SetMaterial(LED_MAT)
				render.DrawSprite(ledPos, alert and 10 or 6, alert and 10 or 6, alert and COL_LED_ALERT or COL_LED_OK)
			end
		end
	end

	function ENT:Think()
		local destroyed = self:GetIsDestroyed()
		local maxHP = math.max(1, self:GetCamMaxHealth())
		if destroyed or self:GetCamHealth() < (maxHP * 0.5) then
			if CurTime() >= (self.NextSmokeTime or 0) then
				self.NextSmokeTime = CurTime() + (destroyed and 0.20 or 0.42)
				local emitter = self.SmokeEmitter
				if not emitter then
					emitter = ParticleEmitter(self:GetPos())
					self.SmokeEmitter = emitter
				end
				if emitter then
					local p = emitter:Add("particle/smokesprites_0001", self:WorldSpaceCenter() + Vector(0, 0, 4))
					if p then
						p:SetVelocity(Vector(math.Rand(-6, 6), math.Rand(-6, 6), math.Rand(18, 36)))
						p:SetDieTime(math.Rand(0.9, 1.5))
						p:SetStartAlpha(destroyed and 130 or 80)
						p:SetEndAlpha(0)
						p:SetStartSize(math.Rand(5, 8))
						p:SetEndSize(math.Rand(14, 22))
						p:SetRoll(math.Rand(0, 360))
						p:SetRollDelta(math.Rand(-0.8, 0.8))
						p:SetColor(42, 40, 40)
					end
				end
			end
		elseif self.SmokeEmitter then
			self.SmokeEmitter:Finish()
			self.SmokeEmitter = nil
		end
		self:SetNextClientThink(CurTime() + 0.16)
		return true
	end

	function ENT:OnRemove()
		if self.SmokeEmitter then
			self.SmokeEmitter:Finish()
			self.SmokeEmitter = nil
		end
	end
end
