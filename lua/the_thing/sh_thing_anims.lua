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
			-- Erratic jerking sprint (asymmetric head-whip, twitching spine roll) + wide twin-arm flail slash
			local twitch = math.sin(t * 1.8) * math.cos(t * 0.7)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(14 * runFrac + atkFrac * 24, twitch * 14 * runFrac, math.sin(t) * 11 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(16 + twitch * 18, -14 + math.sin(t * 2.1) * 20 * runFrac, 22 + twitch * 16))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-18 - atkFrac * 52 + math.sin(t) * 26 * runFrac, 22 + atkFrac * 34, 14))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(16 - atkFrac * 58 - math.sin(t) * 26 * runFrac, -24 - atkFrac * 34, -14))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, 18 + atkFrac * 24, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -20 - atkFrac * 24, 0))

		elseif variant == "palmer" then
			-- Violent backward-arched spine sprint thrusting the Chest-Maw forward + torso-snap jaw-lunge
			local heave = math.sin(t * 1.25)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine1", Angle(-14 * runFrac - atkFrac * 26, heave * 9 * runFrac, heave * 7 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(-12 * runFrac + atkFrac * 34, -heave * 10 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Neck1",  Angle(-28 - atkFrac * 22, 0, 14))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(-52 + heave * 12, 16 + math.sin(t * 1.7) * 14, 24))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-24 + heave * 24 * runFrac - atkFrac * 35, 32, 18))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(-24 - heave * 24 * runFrac - atkFrac * 35, -32, -18))

		elseif variant == "splitface" then
			-- Heavy limping lurch dragging oversized Bennings right arm + massive overhead haymaker cleave
			local limp = math.sin(t * 0.85)
			AddBoneAng(ent, "ValveBiped.Bip01_Pelvis", Angle(0, limp * 8 * runFrac, limp * 10 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(18 * runFrac + atkFrac * 32, -8 - limp * 12 * runFrac, -10 + limp * 9 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(12 + limp * 10, -24 + math.sin(t * 1.3) * 16, 18))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(24 - atkFrac * 88 + limp * 18 * runFrac, -24 - atkFrac * 20, -22))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -18 + atkFrac * 42, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-16 - limp * 22 * runFrac, 18, 12))

		elseif variant == "norris" then
			-- Low predatory hunch-scuttle with forward-cocked twin scythe forearms + rapid alternating X-slash
			local alt = (math.floor(lastAtk * 3) % 2 == 0) and 1 or -1
			local sc = math.sin(t * 1.45)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine1", Angle(22 * runFrac + 10, sc * 10 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(26 + atkFrac * 18, -sc * 12 * runFrac, -6))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(24 + sc * 10, -26 + math.cos(t * 1.9) * 18, 28))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-32 - atkFrac * (alt > 0 and 68 or 24) + sc * 18 * runFrac, 28, 14))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(-32 - atkFrac * (alt < 0 and 68 or 24) - sc * 18 * runFrac, -28, -14))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, 26 + atkFrac * 30, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -26 - atkFrac * 30, 0))

		elseif variant == "spitter" then
			-- Heavy waddling bloated stride + dramatic neck-swell & forward heave on vomit/bile spit
			local waddle = math.sin(t * 0.72)
			local isSpit = (animState == THE_THING.ANIM_SPECIAL) and 1 or 0
			AddBoneAng(ent, "ValveBiped.Bip01_Pelvis", Angle(0, 0, waddle * 12 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine1", Angle(16 + isSpit * 24 + atkFrac * 16, waddle * 10 * runFrac, waddle * 8 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(18 + isSpit * 22 + atkFrac * 18, -waddle * 8 * runFrac, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Neck1",  Angle(-14 - isSpit * 24, 0, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_Head1",  Angle(-22 - isSpit * 18, math.sin(t * 0.9) * 10, -10))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(8 + waddle * 14 * runFrac - atkFrac * 38, 16, 12))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(8 - waddle * 14 * runFrac - atkFrac * 38, -16, -12))

		elseif variant == "blair" then
			-- Towering gorilla-gallop sway + double-fisted ground-smash windup & wide sweeping claw arcs
			local gal = math.sin(t * 0.9)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(18 + gal * 10 * runFrac + atkFrac * 36, gal * 14 * runFrac, gal * 9 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-20 - atkFrac * 72 + gal * 34 * runFrac, 24 + atkFrac * 26, 16))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(-20 - atkFrac * 72 - gal * 34 * runFrac, -24 - atkFrac * 26, -16))
			AddBoneAng(ent, "ValveBiped.Bip01_L_Forearm",  Angle(0, 14 + atkFrac * 22, 0))
			AddBoneAng(ent, "ValveBiped.Bip01_R_Forearm",  Angle(0, -14 - atkFrac * 22, 0))

		elseif variant == "amalgam" then
			-- Menacing sweeping stride (subtle on custom amalgam_thing_v3.mdl)
			local sw = math.sin(t * 0.85)
			AddBoneAng(ent, "ValveBiped.Bip01_Spine2", Angle(8 + atkFrac * 22, sw * 10 * runFrac, sw * 6 * runFrac))
			AddBoneAng(ent, "ValveBiped.Bip01_L_UpperArm", Angle(-10 - atkFrac * 56 + sw * 22 * runFrac, 18, 10))
			AddBoneAng(ent, "ValveBiped.Bip01_R_UpperArm", Angle(-10 - atkFrac * 56 - sw * 22 * runFrac, -18, -10))
		end
	end
end
