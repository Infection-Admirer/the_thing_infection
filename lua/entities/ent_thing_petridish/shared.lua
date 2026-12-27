AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Blood Sample Petri Dish"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "SubjectName")
	self:NetworkVar("Int", 0, "TestState") -- 0 = Untested, 1 = Clean, 2 = Infected
end

function ENT:Initialize()
	if SERVER then
		self:SetModel(THE_THING.Config.Models.PetriDish)
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		-- Keep dish compact and easy to test on floors/tables
		self:SetModelScale(0.52, 0)
		self:Activate()

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetMass(3)
			phys:Wake()
		end

		if self:GetSubjectName() == "" then
			self:SetSubjectName(string.format("Unknown Sample #%02d", math.random(10, 99)))
			self.SampleInfected = (math.random(1, 2) == 1)
		end
		self:SetTestState(0)
	end
end

if SERVER then
	function ENT:AssignSubject(ent, subjectName, isInfected)
		self.SubjectEnt = ent
		self.SampleInfected = isInfected == true
		self:SetSubjectName(subjectName or "Unknown")
		self:SetTestState(0)
	end

	function ENT:RunCopperWireTest(tester)
		if self:GetTestState() ~= 0 then return false end

		local pos = self:WorldSpaceCenter()

		if not self.SampleInfected then
			-- Clean human blood: calm steam sizzle
			self:SetTestState(1)
			self:EmitSound(THE_THING.Config.Sounds.WireSizzle, 74, math.random(115, 130), 0.75)

			net.Start("TheThing_BloodTestFX")
				net.WriteVector(pos)
				net.WriteBool(false)
			net.Broadcast()

			if IsValid(tester) and tester:IsPlayer() then
				tester:ChatPrint(string.format("[BLOOD TEST] %s — CLEAN (Human blood).", self:GetSubjectName()))
			end
			if IsValid(self.SubjectEnt) then
				THE_THING.ClearedSubjects = THE_THING.ClearedSubjects or {}
				THE_THING.ClearedSubjects[self.SubjectEnt] = true
				if THE_THING.BroadcastWitnessedTrust then
					THE_THING.BroadcastWitnessedTrust(self.SubjectEnt, pos, 760, 35, "Passed blood test", false)
				end
			end
			return true
		else
			-- THE THING! Shriek, leap out of dish, splatter blood, and expose nearby culprit!
			self:SetTestState(2)

			local shriek = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
			local erupt = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
			if shriek then self:EmitSound(shriek, 96, math.random(125, 145), 1.0) end
			if erupt then self:EmitSound(erupt, 92, math.random(105, 125), 0.9) end

			local phys = self:GetPhysicsObject()
			if IsValid(phys) then
				phys:Wake()
				local away = IsValid(tester) and (self:GetPos() - tester:GetPos()):GetNormalized() or VectorRand()
				away.z = 0
				phys:ApplyForceCenter((away * 220 + Vector(0, 0, 420)) * phys:GetMass())
				phys:ApplyTorqueCenter(VectorRand() * 900)
			end

			THE_THING.SpawnBloodBurst(pos, 10, 1.15)
			util.ScreenShake(pos, 5, 6, 0.7, 360)

			net.Start("TheThing_BloodTestFX")
				net.WriteVector(pos)
				net.WriteBool(true)
			net.Broadcast()

			THE_THING.BroadcastRadio(
				string.format("[BLOOD TEST] POSITIVE REACTION! %s IS THE THING — A BLOOD CRAWLER ESCAPED THE DISH!", string.upper(self:GetSubjectName())),
				Color(255, 70, 65)
			)

			-- Spawn the Blood Crawler ONLY from positive infected blood tests!
			local crawler = ents.Create("npc_thing_bloodcrawler")
			if IsValid(crawler) then
				local fleeDir = IsValid(tester) and (self:GetPos() - tester:GetPos()) or VectorRand()
				fleeDir.z = 0
				if fleeDir:LengthSqr() < 1 then fleeDir = Vector(1, 0, 0) end
				fleeDir:Normalize()
				crawler:SetPos(pos + fleeDir * 14 + Vector(0, 0, 8))
				crawler:SetAngles(fleeDir:Angle())
				crawler.SpawnedFromDish = true
				crawler:Spawn()
				crawler:Activate()
				if crawler.loco then
					crawler.loco:SetVelocity(fleeDir * 240 + Vector(0, 0, 160))
				end
			end

			-- Force linked NPC culprit to violently erupt if within awareness range
			local culprit = self.SubjectEnt
			local revealRadius = THE_THING.CVars.BloodTestRevealRadius:GetFloat()
			if IsValid(culprit) and culprit:GetPos():Distance(pos) <= revealRadius then
				if (culprit:IsNPC() or culprit:GetClass() == "npc_thing_husky") and THE_THING.InfectedNPCs[culprit] then
					timer.Simple(0.35, function()
						if IsValid(culprit) and THE_THING.InfectedNPCs[culprit] then
							THE_THING.EruptEntity(culprit, tester)
						end
					end)
				elseif culprit:GetClass() == "npc_thing_dog" and culprit.TriggerEruption then
					timer.Simple(0.35, function()
						if IsValid(culprit) then
							culprit:TriggerEruption(tester)
						end
					end)
				end
			end

			return true
		end
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end
		local state = self:GetTestState()
		local statusText = state == 0 and "UNTESTED — Heat copper wire (RMB) and dip (LMB) with Blood Test Kit."
			or (state == 1 and "CLEAN (Human)" or "INFECTED (THE THING!)")
		activator:ChatPrint(string.format("[Petri Dish] Sample: %s | Status: %s", self:GetSubjectName(), statusText))
	end
end

if CLIENT then
	local dishMatrix = Matrix()
	dishMatrix:Scale(Vector(1.0, 1.0, 0.22))

	function ENT:Draw()
		-- Flatten paintcan into a sleek metallic lab Petri Dish
		self:EnableMatrix("RenderMultiply", dishMatrix)
		self:DrawModel()
		self:DisableMatrix("RenderMultiply")

		local state = self:GetTestState()
		local topPos = self:GetPos() + self:GetUp() * 2.1
		local topAng = self:GetAngles()

		-- Draw glistening crimson blood pool inside the dish
		cam.Start3D2D(topPos, topAng, 0.1)
			local r = 34
			if state == 2 then
				-- Boiling / splattered dark blood after Thing reaction
				draw.RoundedBox(r, -r, -r, r * 2, r * 2, Color(140, 10, 12, 235))
				local pulse = math.sin(CurTime() * 14) * 5
				draw.RoundedBox(16, -16 - pulse, -16 - pulse, 32 + pulse * 2, 32 + pulse * 2, Color(215, 25, 25, 200))
			elseif state == 1 then
				draw.RoundedBox(r, -r, -r, r * 2, r * 2, Color(105, 14, 14, 240))
				draw.RoundedBox(10, -10, -10, 20, 20, Color(165, 140, 130, 140)) -- seared spot
			else
				draw.RoundedBox(r, -r, -r, r * 2, r * 2, Color(135, 12, 16, 245))
				draw.RoundedBox(12, -16, -14, 18, 12, Color(200, 50, 55, 110)) -- specular highlight
			end
		cam.End3D2D()
	end
end
