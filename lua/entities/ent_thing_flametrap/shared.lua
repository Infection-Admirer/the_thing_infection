AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.RenderGroup = RENDERGROUP_BOTH
ENT.PrintName = "Tripwire Flamethrower Trap"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Armed")
	self:NetworkVar("Bool", 1, "Firing")
	self:NetworkVar("Vector", 0, "WireEnd")
end

if SERVER then
	function ENT:Initialize()
		local mdl = "models/the_thing/w_thing_flametrap.mdl"
		if util.IsValidModel(mdl) then
			self:SetModel(mdl)
			self:SetColor(Color(255, 255, 255))
		else
			self:SetModel("models/props_junk/PropaneCanister001a.mdl")
			self:SetModelScale(0.75, 0)
			self:SetColor(Color(210, 95, 42))
		end
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetArmed(false)
		self:SetFiring(false)
		self.ArmTime = CurTime() + 1.2
		self.FireEndTime = 0
		self.ChargesLeft = 2
		self.NextBurnTick = 0
		self:EmitSound("physics/metal/metal_canister_impact_hard2.wav", 78, 105, 0.9)
	end

	function ENT:SetupTripwire()
		local startPos = self:GetPos() + self:GetUp() * 8
		local dir = self:GetUp()
		local tr = util.TraceLine({
			start = startPos,
			endpos = startPos + dir * 240,
			filter = function(ent)
				if ent == self then return false end
				if ent:IsPlayer() or ent:IsNPC() or THE_THING.IsThingMonster(ent) then return false end
				return true
			end,
			mask = MASK_SOLID,
		})
		self:SetWireEnd(tr.HitPos)
	end

	function ENT:TriggerFlameBurst()
		if self:GetFiring() or self.ChargesLeft <= 0 then return end
		self.ChargesLeft = self.ChargesLeft - 1
		self:SetFiring(true)
		self:SetArmed(false)
		self.FireEndTime = CurTime() + 3.8
		self.NextBurnTick = 0
		self:EmitSound("buttons/lever4.wav", 84, 125, 0.95)
		self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 96, 95, 1.0)
	end

	function ENT:ExplodeTrap(attacker)
		if self.HasExploded then return end
		self.HasExploded = true
		local pos = self:GetPos()
		local owner = IsValid(attacker) and attacker or (IsValid(self.TrapOwner) and self.TrapOwner or self)
		self:EmitSound("weapons/explode" .. math.random(3, 5) .. ".wav", 104, math.random(92, 108), 1.0)
		self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 98, 92, 1.0)
		THE_THING.CreateThingExplosion(pos, 240, 155, owner, self, 4)
		self:Remove()
	end

	function ENT:OnTakeDamage(dmginfo)
		if self.HasExploded then return end
		if dmginfo:IsBulletDamage() or dmginfo:IsDamageType(DMG_BUCKSHOT) or dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE) or dmginfo:GetDamage() >= 5 then
			self:ExplodeTrap(dmginfo:GetAttacker())
		elseif dmginfo:IsDamageType(DMG_BURN) then
			self:TriggerFlameBurst()
		end
	end

	function ENT:Think()
		local now = CurTime()

		if self:GetFiring() then
			if now >= self.FireEndTime then
				self:SetFiring(false)
				if self.ChargesLeft <= 0 then
					self:SetColor(Color(75, 65, 62))
				else
					self.ArmTime = now + 2.5
				end
				self:NextThink(now + 0.2)
				return true
			end

			if now >= (self.NextBurnTick or 0) then
				self.NextBurnTick = now + 0.16
				local origin = self:GetPos() + self:GetUp() * 10
				local dir = self:GetUp()
				local owner = IsValid(self.TrapOwner) and self.TrapOwner or self

				-- Burn everything along the tighter pressurized 260-unit liquid-napalm arc!
				local arc = THE_THING.TraceLiquidFlameArc(origin, dir, 260, 22, self)
				for _, ent in ipairs(ents.FindInSphere(origin + dir * 135, 165)) do
					if IsValid(ent) and ent ~= self then
						local cls = ent:GetClass()
						local isCorpse = THE_THING.IsThingCorpseEntity and THE_THING.IsThingCorpseEntity(ent)
						if cls == "ent_thing_dynamite_stick" or ent:IsPlayer() or ent:IsNPC() or THE_THING.IsThingMonster(ent) or isCorpse then
							local center = ent:WorldSpaceCenter()
							local arcDist, frac = THE_THING.DistToArcSegments(center, arc.points)
							if arcDist <= Lerp(frac, 16, 26) then
								local visTr = util.TraceLine({
									start = origin,
									endpos = center,
									filter = { self, ent },
									mask = MASK_SOLID_BRUSHONLY,
								})
								if not visTr.Hit then
									if cls == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
										ent:Detonate(owner)
									elseif isCorpse then
										THE_THING.BurnCorpseEntity(ent, 5)
									else
										local dmg = DamageInfo()
										dmg:SetDamage(14)
										dmg:SetDamageType(DMG_BURN)
										dmg:SetAttacker(owner)
										dmg:SetInflictor(self)
										dmg:SetDamagePosition(center)
										ent:TakeDamageInfo(dmg)
										if ent.Ignite and not ent:IsOnFire() then
											ent:Ignite(5)
										end
									end
								end
							end
						end
					end
				end

				-- Spawn ground fire patches along the flame stream
				if math.Rand(0, 1) < 0.35 then
					local spot = origin + dir * math.Rand(60, 220)
					local tr = util.TraceLine({
						start = spot + Vector(0, 0, 20),
						endpos = spot - Vector(0, 0, 96),
						filter = self,
						mask = MASK_SOLID_BRUSHONLY,
					})
					if tr.Hit then
						local patch = ents.Create("ent_thing_fire_patch")
						if IsValid(patch) then
							patch:SetPos(tr.HitPos + Vector(0, 0, 2))
							patch.FireOwner = owner
							patch:Spawn()
						end
					end
				end
			end

			self:NextThink(now + 0.08)
			return true
		end

		if not self:GetArmed() then
			if self.ChargesLeft > 0 and now >= (self.ArmTime or 0) then
				self:SetupTripwire()
				self:SetArmed(true)
				self:EmitSound("buttons/blip1.wav", 70, 110, 0.75)
			end
			self:NextThink(now + 0.2)
			return true
		end

		-- Check if any entity touches the tripwire hook/wire!
		local startPos = self:GetPos() + self:GetUp() * 8
		local endPos = self:GetWireEnd()
		if endPos:LengthSqr() > 1 then
			local tr = util.TraceHull({
				start = startPos,
				endpos = endPos,
				mins = Vector(-5, -5, -5),
				maxs = Vector(5, 5, 5),
				filter = self,
				mask = MASK_SHOT,
			})
			if tr.Hit and IsValid(tr.Entity) then
				local e = tr.Entity
				local trapperDucking = e:IsNPC() and (e.ThingSpecialistRole == "trapper" or e.ThingSpecialistRole == "combine_trapper") and ((e.ThingCrouchingUnderTrap or 0) > CurTime() or e == self.TrapOwner)
				if not trapperDucking and (e:IsPlayer() or e:IsNPC() or THE_THING.IsThingMonster(e) or e:GetClass() == "prop_physics") then
					self:TriggerFlameBurst()
				end
			end
		end

		self:NextThink(now + 0.08)
		return true
	end
end

if CLIENT then
	local WIRE_MAT = Material("cable/cable2")

	function ENT:Initialize()
		self:SetRenderBounds(Vector(-320, -320, -320), Vector(320, 320, 320))
		self.HookProp = ClientsideModel("models/props_junk/meathook001a.mdl", RENDERGROUP_OPAQUE)
		if IsValid(self.HookProp) then
			self.HookProp:SetNoDraw(true)
			self.HookProp:SetModelScale(0.45, 0)
		end
	end

	function ENT:OnRemove()
		if IsValid(self.HookProp) then
			self.HookProp:Remove()
		end
	end

	function ENT:Draw()
		self:DrawModel()
		local startPos = self:GetPos() + self:GetUp() * 8
		local endPos = self:GetWireEnd()
		if self:GetArmed() and endPos:LengthSqr() > 1 and IsValid(self.HookProp) then
			self.HookProp:SetPos(endPos)
			self.HookProp:SetAngles((startPos - endPos):Angle())
			self.HookProp:DrawModel()
		end
	end

	function ENT:DrawTranslucent()
		local startPos = self:GetPos() + self:GetUp() * 8
		local endPos = self:GetWireEnd()
		if self:GetArmed() and endPos:LengthSqr() > 1 then
			render.SetMaterial(WIRE_MAT)
			render.DrawBeam(startPos, endPos, 1.3, 0, 4, Color(210, 195, 165, 220))
		end

		if self:GetFiring() then
			local dir = self:GetUp()
			if THE_THING.DrawLiquidFlameCore then
				THE_THING.DrawLiquidFlameCore(startPos, dir, 260, 22, "napalm", self)
			end
			local dlight = DynamicLight(self:EntIndex())
			if dlight then
				dlight.pos = startPos + dir * 42
				dlight.r = 255
				dlight.g = math.random(120, 165)
				dlight.b = 30
				dlight.brightness = 2.6
				dlight.Decay = 700
				dlight.Size = 210
				dlight.DieTime = CurTime() + 0.1
			end
			if CurTime() >= (self.NextJetPuff or 0) then
				self.NextJetPuff = CurTime() + 0.024
				local emitter = ParticleEmitter(startPos)
				if emitter then
					if THE_THING.EmitLiquidFlameStream then
						THE_THING.EmitLiquidFlameStream(emitter, startPos, dir, vector_origin, "napalm", 0.95)
					end
					emitter:Finish()
				end
			end
		end
	end
end
