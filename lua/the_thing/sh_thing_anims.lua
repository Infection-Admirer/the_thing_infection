-- The Thing: Outpost 31 Infection
-- Hybrid Animation Engine: Per-variant procedural ValveBiped run/attack/merge/split skeletal animations
-- (preserves victim clothing models while giving every Thing unmistakably distinct locomotion & strikes!)

THE_THING = THE_THING or {}
THE_THING.Anims = THE_THING.Anims or {}

-- AnimState enum stored in NWInt("TheThing_AnimState")
THE_THING.ANIM_NORMAL   = 0
THE_THING.ANIM_ATTACK   = 1
THE_THING.ANIM_SPECIAL  = 2
THE_THING.ANIM_MERGING  = 3
THE_THING.ANIM_SPLITTING = 4

if CLIENT then
	local ZERO_ANG = Angle(0, 0, 0)
	local ANIM_BONES = {
		"ValveBiped.Bip01_Spine",
		"ValveBiped.Bip01_Spine1",
		"ValveBiped.Bip01_Spine2",
		"ValveBiped.Bip01_Neck1",
		"ValveBiped.Bip01_Head1",
		"ValveBiped.Bip01_L_UpperArm",
		"ValveBiped.Bip01_R_UpperArm",
		"ValveBiped.Bip01_L_Forearm",
		"ValveBiped.Bip01_R_Forearm",
		"ValveBiped.Bip01_Pelvis",
	}

	local function AddBoneAng(ent, bName, ang)
		local b = ent:LookupBone(bName)
		if b and b >= 0 then
			ent:ManipulateBoneAngles(b, ang)
		end
	end

	-- Call once per frame on visible transformed ValveBiped Thing monsters
	function THE_THING.ApplyProceduralThingAnim(ent, variant, now)
		if not IsValid(ent) then return end
		if variant == "spiderhead" or variant == "bloodcrawler" or variant == "severed_limb"
			or variant == "immobile" or variant == "dog" or variant == "trueform" then
			return
		end

		local boneCount = ent:GetBoneCount() or 0
		if boneCount <= 1 then return end

		local vel = ent:GetVelocity()
		local spd = Vector(vel.x, vel.y, 0):Length()
		local runFrac = math.Clamp(spd / 260, 0, 1.35)
		local animState = ent.GetAnimState and ent:GetAnimState() or ent:GetNWInt("TheThing_AnimState", 0)
		local lastAtk = ent:GetNWFloat("TheThing_LastAttackTime", 0)
		local atkAge = now - lastAtk
		local atkFrac = (atkAge >= 0 and atkAge < 0.62) and math.sin((atkAge / 0.62) * math.pi) or 0
		local seed = (ent:EntIndex() * 1.73)

		-- Merging / Splitting writhing convulsion override
		if animState == THE_THING.ANIM_MERGING or animState == THE_THING.ANIM_SPLITTING then
			local dir = (animState == THE_THING.ANIM_SPLITTING) and 1 or -1
			local conv = math.sin(now * 22 + seed)
			local conv2 = math.cos(now * 17 + seed)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine1", Angle(dir * 18 + conv * 14, conv2 * 16, conv * 12))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(dir * 22 + conv2 * 12, conv * 18, -conv2 * 14))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(dir * -32 + conv * 18, conv2 * 26, conv * 20))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(dir * -28 + conv * 22, dir * 35, 22))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(dir * -28 - conv * 22, dir * -35, -22))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, 28 + conv * 20, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -28 - conv * 20, 0))
			return
		end

		local t = now * (6.2 + runFrac * 5.2) + seed

		if variant == "assimilator" then
			-- Erratic jerking sprint (ValveBiped arms: L p<0 / R p>0 abduct gently outward, yaw<0 swings forward & bends elbow forward!)
			local twitch = math.sin(t * 1.8) * math.cos(t * 0.7)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(12 * runFrac + atkFrac * 20, twitch * 4.5 * runFrac, math.sin(t) * 4 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(12, -10, 10))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-7, -10 + math.sin(t) * 18 * runFrac - atkFrac * 42, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(7, -10 - math.sin(t) * 18 * runFrac - atkFrac * 42, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, -14 - atkFrac * 20, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -14 - atkFrac * 20, 0))

		elseif variant == "palmer" then
			-- Violent backward-arched spine sprint thrusting the Chest-Maw forward + torso-snap jaw-lunge
			local heave = math.sin(t * 1.25)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine1", Angle(-12 * runFrac - atkFrac * 22, heave * 4 * runFrac, heave * 3 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(-10 * runFrac + atkFrac * 28, -heave * 4 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Neck1",  Angle(-22 - atkFrac * 18, 0, 10))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(-38, 12, 14))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-8, -12 + heave * 14 * runFrac - atkFrac * 34, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(8, -12 - heave * 14 * runFrac - atkFrac * 34, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, -12 - atkFrac * 18, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -12 - atkFrac * 18, 0))

		elseif variant == "splitface" then
			-- Heavy limping lurch with oversized Bennings right arm + overhead cleave
			local limp = math.sin(t * 0.85)
			AddBoneAng(ent, "ValveBiped.Bip01_Pelvis", Angle(0, limp * 7 * runFrac, limp * 8 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(14 * runFrac + atkFrac * 24, -6 - limp * 5 * runFrac, -8 + limp * 3.5 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(10, -16, 10))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(9, -14 - atkFrac * 52 + limp * 14 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -16 - atkFrac * 22, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-7, -8 - limp * 14 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, -10, 0))

		elseif variant == "norris" then
			-- Low predatory hunch-scuttle with natural forward-held twin scythe forearms + alternating slash
			local alt = (math.floor(lastAtk * 3) % 2 == 0) and 1 or -1
			local sc = math.sin(t * 1.45)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine1", Angle(12 * runFrac + 5, sc * 3.5 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(12 + atkFrac * 14, -sc * 3.5 * runFrac, -2))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(10, -8, 6))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-8, -18 - atkFrac * (alt > 0 and 42 or 16) + sc * 12 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(8, -18 - atkFrac * (alt < 0 and 42 or 16) - sc * 12 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, -14 - atkFrac * 22, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -14 - atkFrac * 22, 0))

		elseif variant == "spitter" then
			-- Heavy waddling bloated stride + dramatic neck-swell & forward heave on vomit/bile spit
			local waddle = math.sin(t * 0.72)
			local isSpit = (animState == THE_THING.ANIM_SPECIAL) and 1 or 0
			AddBoneAng(ent, "ValveBiped.Bip01_Pelvis", Angle(0, 0, waddle * 10 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine1", Angle(14 + isSpit * 20 + atkFrac * 14, waddle * 4 * runFrac, waddle * 3 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(14 + isSpit * 18 + atkFrac * 14, -waddle * 3 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Neck1",  Angle(-12 - isSpit * 20, 0, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(-18 - isSpit * 14, 0, -8))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-8, -6 + waddle * 10 * runFrac - atkFrac * 28, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(8, -6 - waddle * 10 * runFrac - atkFrac * 28, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, -10 - atkFrac * 14, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -10 - atkFrac * 14, 0))

		elseif variant == "blair" then
			-- Towering gorilla-gallop sway + double-fisted ground-smash windup & wide sweeping claw arcs
			local gal = math.sin(t * 0.9)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(14 + gal * 4 * runFrac + atkFrac * 28, gal * 5 * runFrac, gal * 3.5 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-9, -14 - atkFrac * 48 + gal * 18 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(9, -14 - atkFrac * 48 - gal * 18 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, -16 - atkFrac * 20, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -16 - atkFrac * 20, 0))

		elseif variant == "amalgam" then
			-- Custom amalgam_thing_v4.mdl carries its own native bone animations; keep overlay subtle
			local sw = math.sin(t * 0.85)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(6 + atkFrac * 14, sw * 3 * runFrac, sw * 2 * runFrac))
		end
	end
end
