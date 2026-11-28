if SERVER then return end

-- ============================================================================
-- S.M.A.R.T Bracelet - Sandstorm SWEP Base & Universal Firemode Patch
-- ============================================================================

local cvFMEnable      = CreateClientConVar("smart_patch_fm_enable", "1", true, false, "Enable firemode display on S.M.A.R.T Bracelet", 0, 1)
local cvSandAmmo      = CreateClientConVar("smart_patch_sandstorm_ammo", "1", true, false, "Enable Sandstorm SWEP magazine & reserve ammo compatibility", 0, 1)
local cvSandGL        = CreateClientConVar("smart_patch_sandstorm_gl", "1", true, false, "Enable Sandstorm SWEP underbarrel launcher compatibility", 0, 1)
local cvOtherBases    = CreateClientConVar("smart_patch_other_bases", "1", true, false, "Enable firemode detection for ARC9/ArcCW/TFA/MWB/CW2/HL2 weapons", 0, 1)
local cvMagCount      = CreateClientConVar("smart_patch_magcount", "0", true, false, "Show spare magazine count tag for Sandstorm SWEPs", 0, 1)
local cvFMScale       = CreateClientConVar("smart_patch_fm_scale", "1", true, false, "Firemode display scale multiplier", 0.5, 2.5)
local cvFMOffsetX     = CreateClientConVar("smart_patch_fm_x", "0", true, false, "Firemode display X offset", -200, 200)
local cvFMOffsetY     = CreateClientConVar("smart_patch_fm_y", "0", true, false, "Firemode display Y offset", -200, 200)

-- Fonts matching S.M.A.R.T Bracelet's Bender typeface
local function CreatePatchFonts()
	surface.CreateFont("Bracelet-FireMode", {
		font = "Bender",
		extended = false,
		size = 22,
		weight = 550,
		blursize = 0,
		scanlines = 0,
		antialias = true,
	})

	surface.CreateFont("Bracelet-FireModeTag", {
		font = "Bender",
		extended = false,
		size = 17,
		weight = 700,
		blursize = 0,
		scanlines = 0,
		antialias = true,
	})

	surface.CreateFont("Bracelet-MagTag", {
		font = "Bender",
		extended = false,
		size = 15,
		weight = 550,
		blursize = 0,
		scanlines = 0,
		antialias = true,
	})
end
CreatePatchFonts()
hook.Add("OnScreenSizeChanged", "SMARTPatch_Fonts", CreatePatchFonts)

-- Lazy-cached Sandstorm firemode icons (with procedural fallback if unmounted)
local matCache = {}
local ICON_PATHS = {
	semi   = "sandswep/hud/fm_semi.png",
	burst  = "sandswep/hud/fm_burst.png",
	burst2 = "sandswep/hud/fm_burst2.png",
	auto   = "sandswep/hud/fm_auto.png",
}

local function GetFireModeMaterial(kind)
	local path = ICON_PATHS[kind]
	if not path then return nil end

	local cached = matCache[kind]
	if cached ~= nil then
		return cached or nil
	end

	local mat = Material(path, "smooth mips")
	if not mat or mat:IsError() then
		matCache[kind] = false
		return nil
	end

	matCache[kind] = mat
	return mat
end

-- Procedural fallback icons if Sandstorm SWEP Base assets are not mounted
local function DrawFallbackFireModeIcon(kind, x, y, size, r, g, b, a)
	local count = 1
	if kind == "burst2" then
		count = 2
	elseif kind == "burst" then
		count = 3
	elseif kind == "auto" then
		count = 4
	end

	surface.SetDrawColor(r, g, b, a)
	local barH = math.max(2, math.floor(size * 0.14))
	local barW = math.floor(size * 0.72)
	local totalH = count * barH + (count - 1) * math.max(2, math.floor(size * 0.1))
	local startY = y + math.floor((size - totalH) * 0.5)
	local startX = x + math.floor((size - barW) * 0.5)
	local stepY = barH + math.max(2, math.floor(size * 0.1))

	for i = 0, count - 1 do
		surface.DrawRect(startX, startY + i * stepY, barW, barH)
	end
end

local function DrawFireModeIcon(kind, x, y, size, col, alpha)
	local mat = GetFireModeMaterial(kind)
	local a = math.Clamp((col.a or 255) * alpha, 0, 255)
	local shadowA = math.Clamp(150 * alpha, 0, 255)

	if mat then
		surface.SetMaterial(mat)
		surface.SetDrawColor(0, 0, 0, shadowA)
		surface.DrawTexturedRect(x + 1, y + 1, size, size)

		surface.SetDrawColor(col.r, col.g, col.b, a)
		surface.DrawTexturedRect(x, y, size, size)
	else
		DrawFallbackFireModeIcon(kind, x + 1, y + 1, size, 0, 0, 0, shadowA)
		DrawFallbackFireModeIcon(kind, x, y, size, col.r, col.g, col.b, a)
	end
end

-- ============================================================================
-- Firemode Detection (Sandstorm SWEP Base + Common Weapon Bases)
-- ============================================================================

local NON_FIREARM_CLASSES = {
	weapon_physgun    = true,
	weapon_physcannon = true,
	gmod_tool         = true,
	gmod_camera       = true,
	weapon_bugbait    = true,
	weapon_crowbar    = true,
	weapon_stunstick  = true,
	weapon_fists      = true,
	weapon_medkit     = true,
	weapon_slam       = true,
	weapon_frag       = true,
}

local NON_FIREARM_HOLDTYPES = {
	physgun = true,
	melee   = true,
	melee2  = true,
	fist    = true,
	knife   = true,
	normal  = true,
	camera  = true,
	slam    = true,
	grenade = true,
}

local function ParseFireModeString(raw)
	if not isstring(raw) or raw == "" then return nil end
	local s = string.lower(raw)

	if string.find(s, "safe", 1, true) or string.find(s, "holster", 1, true) or string.find(s, "lower", 1, true) then
		return "safe", "SAFE"
	end
	if string.find(s, "ubgl", 1, true) or string.find(s, "underbarrel", 1, true)
		or string.find(s, "m203", 1, true) or string.find(s, "gp25", 1, true) or string.find(s, "gp-25", 1, true) then
		return "gl", "UBGL"
	end
	if string.find(s, "burst", 1, true) then
		local n = tonumber(string.match(s, "(%d+)")) or 3
		return (n == 2) and "burst2" or "burst", n .. "-BURST"
	end
	if string.find(s, "auto", 1, true) then
		return "auto", "AUTO"
	end
	if string.find(s, "bolt", 1, true) then
		return "semi", "BOLT"
	end
	if string.find(s, "pump", 1, true) then
		return "semi", "PUMP"
	end
	if string.find(s, "lever", 1, true) then
		return "semi", "LEVER"
	end
	if string.find(s, "double", 1, true) or string.find(s, "break", 1, true) then
		return "semi", "BREAK"
	end
	if string.find(s, "semi", 1, true) or string.find(s, "single", 1, true) then
		return "semi", "SEMI"
	end

	return nil
end

local function CleanGLName(def)
	local raw = def and (def.GLName or def.Name)
	if not isstring(raw) or raw == "" then return "GL" end

	local up = string.upper(raw)
	up = string.gsub(up, "%s*GRENADE LAUNCHER$", "")
	up = string.gsub(up, "%s*LAUNCHER$", "")
	up = string.Trim(up)

	if up == "" or up == "GL" or up == "UBGL" then
		return "UBGL"
	end
	return up
end

local function DetectSandstormFireMode(wep)
	-- Throwables / C4 charges do not have selector modes
	if wep.GetGrenadeCount or wep.CountCharges then
		return nil
	end

	-- Underbarrel grenade launcher / shotgun mode
	if wep.GetGLMode and wep:GetGLMode() then
		local def = wep.GetGLDef and wep:GetGLDef()
		local cfg = wep.GetGLConfig and wep:GetGLConfig()
		local glName = CleanGLName(def)

		if cfg and cfg.Pellets then
			return "gl", glName
		end
		if glName == "UBGL" then
			return "gl", "UBGL"
		end
		return "gl", "GL - " .. glName
	end

	-- Safety
	if wep.IsSafe and wep:IsSafe() then
		return "safe", "SAFE"
	end

	-- Standalone rocket / grenade launchers
	if wep.Rocket or wep.Grenade then
		return "semi", "SINGLE"
	end

	local mode = (wep.GetFireMode and wep:GetFireMode()) or "semi"
	if mode == "safe" then
		return "safe", "SAFE"
	elseif mode == "auto" then
		return "auto", "AUTO"
	elseif mode == "burst" then
		local bc = tonumber(wep.BurstCount) or 3
		return (bc == 2) and "burst2" or "burst", bc .. "-BURST"
	elseif mode == "pump" then
		if wep.Tubes and wep.GetTubeSwapped then
			return "semi", wep:GetTubeSwapped() and "PUMP T2" or "PUMP T1"
		end
		return "semi", "PUMP"
	elseif mode == "semi" then
		if wep.IsBoltAction and wep:IsBoltAction() then
			return "semi", "BOLT"
		end
		if wep.Tubes and wep.GetTubeSwapped then
			return "semi", wep:GetTubeSwapped() and "SEMI T2" or "SEMI T1"
		end
		return "semi", "SEMI"
	end

	local sharedLabels = SandSwep and SandSwep.BaseShared and SandSwep.BaseShared.FIREMODE_LABELS
	return "semi", (sharedLabels and sharedLabels[mode]) or string.upper(tostring(mode))
end

local function DetectOtherBaseFireMode(wep)
	-- ARC9
	if wep.ARC9 then
		if wep.GetUBGL and wep:GetUBGL() then
			return "gl", "UBGL"
		end
		if wep.GetSafe and wep:GetSafe() then
			return "safe", "SAFE"
		end
		local fm = wep.GetCurrentFiremode and wep:GetCurrentFiremode()
		if isnumber(fm) then
			if fm == 0 then return "safe", "SAFE" end
			if fm < 0 then return "auto", "AUTO" end
			if fm == 1 then
				local manual = wep.GetProcessedValue and wep:GetProcessedValue("ManualAction", true)
				return "semi", manual and "BOLT" or "SEMI"
			end
			return (fm == 2) and "burst2" or "burst", fm .. "-BURST"
		end
	end

	-- ArcCW
	if wep.ArcCW then
		if wep.GetInUBGL and wep:GetInUBGL() then
			return "gl", "UBGL"
		end
		local fm = wep.GetCurrentFiremode and wep:GetCurrentFiremode()
		if istable(fm) and isnumber(fm.Mode) then
			if fm.Mode == 0 then return "safe", "SAFE" end
			if fm.Mode >= 2 then return "auto", "AUTO" end
			if fm.Mode == 1 then
				local manual = (wep.GetBuff_Override and wep:GetBuff_Override("Override_ManualAction")) or wep.ManualAction
				return "semi", manual and "BOLT" or "SEMI"
			end
			if fm.Mode < 0 then
				local bc = math.abs(fm.Mode)
				return (bc == 2) and "burst2" or "burst", bc .. "-BURST"
			end
		end
	end

	-- TacRP
	if wep.ArcticTacRP then
		if wep.GetSafe and wep:GetSafe() then
			return "safe", "SAFE"
		end
		local fm = wep.GetCurrentFiremode and wep:GetCurrentFiremode()
		if isnumber(fm) then
			if fm == 0 then return "safe", "SAFE" end
			if fm >= 2 then return "auto", "AUTO" end
			if fm == 1 then return "semi", "SEMI" end
			if fm < 0 then
				local bc = math.abs(fm)
				return (bc == 2) and "burst2" or "burst", bc .. "-BURST"
			end
		end
	end

	-- TFA Base
	if wep.IsTFAWeapon then
		if wep.IsSafety and wep:IsSafety() then
			return "safe", "SAFE"
		end
		local name = wep.GetFireModeName and wep:GetFireModeName()
		local kind, label = ParseFireModeString(name)
		if kind then return kind, label end

		if istable(wep.FireModes) and wep.GetFireMode then
			kind, label = ParseFireModeString(wep.FireModes[wep:GetFireMode()])
			if kind then return kind, label end
		end
	end

	-- Modern Warfare Base (mg_base)
	local base = wep.Base or ""
	if base == "mg_base" or string.StartWith(base, "mg_") or (istable(wep.Firemodes) and isfunction(wep.GetFiremode)) then
		if wep.HasFlag and wep:HasFlag("UsingUnderbarrel") then
			return "gl", "UBGL"
		end
		if wep.HasFlag and wep:HasFlag("Lowered") then
			return "safe", "SAFE"
		end
		local idx = wep.GetFiremode and wep:GetFiremode()
		local fm = idx and istable(wep.Firemodes) and wep.Firemodes[idx]
		if istable(fm) and isstring(fm.Name) then
			local kind, label = ParseFireModeString(fm.Name)
			if kind then return kind, label end
		end
	end

	-- CW 2.0 / FAS:2
	if (wep.CW20Weapon or wep.IsFAS2Weapon) and isstring(wep.FireMode) then
		local kind, label = ParseFireModeString(wep.FireMode)
		if kind then return kind, label end
	end

	-- Generic / Vanilla HL2 Firearms
	local cls = wep:GetClass()
	if NON_FIREARM_CLASSES[cls] then return nil end

	local ht = string.lower(wep:GetHoldType() or "")
	if NON_FIREARM_HOLDTYPES[ht] and wep:Clip1() < 0 then return nil end
	if wep:Clip1() < 0 and wep:GetMaxClip1() <= 0 then return nil end

	if istable(wep.Primary) and wep.Primary.Automatic ~= nil then
		return wep.Primary.Automatic and "auto" or "semi", wep.Primary.Automatic and "AUTO" or "SEMI"
	end

	return nil
end

local function ResolveFireMode(wep)
	if not IsValid(wep) then return nil end

	if wep.IsSandSwep then
		return DetectSandstormFireMode(wep)
	end

	if cvOtherBases:GetBool() then
		return DetectOtherBaseFireMode(wep)
	end

	return nil
end

-- ============================================================================
-- Sandstorm SWEP Ammo / Magazine / Underbarrel GL Adapter
-- ============================================================================

local WeaponMeta = FindMetaTable("Weapon")
local PlayerMeta = FindMetaTable("Player")

local PRI_TOKEN = -9901
local SEC_TOKEN = -9902

local function ResolveSandstormAmmoOverrides(ply, wep, origClip1, origMaxClip1, origPriType, origGetAmmo)
	local out = { active = false }

	if not IsValid(wep) or not wep.IsSandSwep then
		return out
	end

	local useAmmoCompat = cvSandAmmo:GetBool()
	local useGLCompat = cvSandGL:GetBool()
	if not useAmmoCompat and not useGLCompat then
		return out
	end

	-- Check if the player also carries Sandstorm throwable grenades when HL2 Grenade ammo is 0
	if useAmmoCompat then
		local hl2Frag = origGetAmmo(ply, "Grenade")
		if hl2Frag <= 0 then
			local sandFrags = 0
			for _, invWep in ipairs(ply:GetWeapons()) do
				if IsValid(invWep) and invWep.IsSandSwep and invWep.GetGrenadeCount and not invWep.CountCharges then
					sandFrags = sandFrags + math.max(invWep:GetGrenadeCount() or 0, 0)
				end
			end
			if sandFrags > 0 then
				out.active = true
				out.frag = sandFrags
			end
		end
	end

	-- Throwables / C4 charges themselves hide primary clip block
	if wep.GetGrenadeCount or wep.CountCharges then
		return out
	end

	-- 1. Active Underbarrel Grenade Launcher / Shotgun Mode
	if useGLCompat and wep.GetGLMode and wep:GetGLMode() then
		out.active  = true
		out.clip    = (wep.GetGLLoaded and wep:GetGLLoaded()) and 1 or math.max(wep:Clip2() or 0, 0)
		out.maxClip = 1
		out.ammo    = (wep.GetGLReserve and wep:GetGLReserve()) or 0
		out.alt     = 0
		return out
	end

	-- 2. Standard Firearm / Shotgun / Launcher Mode
	if useAmmoCompat then
		out.active = true

		local magSize = (wep.GetMagSize and wep:GetMagSize()) or origMaxClip1(wep)
		out.maxClip = math.max(magSize or 1, 1)
		out.clip    = origClip1(wep)

		local spare = (wep.GetSpareRounds and wep:GetSpareRounds()) or 0
		local priType = origPriType(wep)
		local unabsorbed = (priType and priType >= 0) and math.max(origGetAmmo(ply, priType), 0) or 0
		out.ammo = spare + unabsorbed

		if cvMagCount:GetBool() and wep.GetMagCount and not (wep.PoolsAmmo and wep:PoolsAmmo()) and not wep.Rocket then
			out.magCount = wep:GetMagCount()
		end
	end

	-- Secondary slot: Underbarrel GL total rounds (when attached & in rifle mode) or dual-tube 2nd tube
	if useGLCompat and wep.GetGLDef and wep:GetGLDef() then
		out.active = true
		local loaded = (wep.GetGLLoaded and wep:GetGLLoaded()) and 1 or 0
		local reserve = (wep.GetGLReserve and wep:GetGLReserve()) or 0
		out.alt = loaded + reserve
	elseif useAmmoCompat and wep.Tubes and wep.GetOtherTube then
		out.active = true
		out.alt = math.max(wep:GetOtherTube() or 0, 0)
	end

	return out
end

-- ============================================================================
-- 3D2D Firemode & Magazine Tag Rendering on Bracelet
-- ============================================================================

local animState = {
	wep   = NULL,
	key   = nil,
	slide = 0,
	flash = 0,
}

local COL_SAFE_BG   = Color(255, 175, 35, 225)
local COL_GL_BG     = Color(80, 205, 255, 225)
local COL_BADGE_TXT = Color(12, 15, 18, 250)

local function GetBraceletTextColor()
	local cvR = GetConVar("ColorTR")
	local cvG = GetConVar("ColorTG")
	local cvB = GetConVar("ColorTB")
	local cvA = GetConVar("ColorTA")
	return Color(
		cvR and cvR:GetInt() or 255,
		cvG and cvG:GetInt() or 255,
		cvB and cvB:GetInt() or 255,
		cvA and cvA:GetInt() or 255
	)
end

local function DrawBraceletExtras(ply, wep, pos, ang, scale, magCount)
	if not scale or scale <= 0.0001 then return end

	local showFM = cvFMEnable:GetBool()
	local kind, label
	if showFM then
		kind, label = ResolveFireMode(wep)
	end

	if not kind and not magCount then return end

	local ft = FrameTime()
	local stateKey = (kind or "") .. "|" .. (label or "")
	if wep ~= animState.wep then
		animState.wep = wep
		animState.key = stateKey
		animState.slide = 0
		animState.flash = 0
	elseif stateKey ~= animState.key then
		animState.key = stateKey
		animState.slide = 14
		animState.flash = 1
	end

	animState.slide = Lerp(math.min(ft * 14, 1), animState.slide, 0)
	animState.flash = Lerp(math.min(ft * 8, 1), animState.flash, 0)

	local textCol = GetBraceletTextColor()
	local alphaFrac = math.Clamp((textCol.a or 255) / 255, 0, 1)
	local offX = cvFMOffsetX:GetFloat()
	local offY = cvFMOffsetY:GetFloat()
	local fmScale = cvFMScale:GetFloat()

	cam.Start3D2D(pos, ang, scale)
		-- Optional spare magazine count tag above AMMO label when enabled
		if magCount ~= nil then
			local magLabel = magCount .. (magCount == 1 and " MAG" or " MAGS")
			local magCol = magCount > 0
				and Color(textCol.r * 0.78, textCol.g * 0.78, textCol.b * 0.78, 220 * alphaFrac)
				or Color(200, 40, 40, 230 * alphaFrac)
			draw.SimpleText(magLabel, "Bracelet-MagTag", -69, -28, Color(0, 0, 0, 150 * alphaFrac), TEXT_ALIGN_RIGHT)
			draw.SimpleText(magLabel, "Bracelet-MagTag", -70, -29, magCol, TEXT_ALIGN_RIGHT)
		end

		if kind and label then
			-- Seamlessly extend S.M.A.R.T Bracelet's right-hand vertical spine when at default offset
			if math.abs(offX) < 1 and math.abs(offY) < 1 then
				local extH = math.Round(28 * fmScale)
				draw.RoundedBox(0, 10, 84, 2, extH, Color(255, 255, 255, 25 * alphaFrac))
				draw.RoundedBox(0, 9, 84 + extH, 4, 4, Color(255, 255, 255, 255 * alphaFrac))
			end

			local baseX = offX - animState.slide
			local baseY = 89 + offY

			-- Custom scale support around anchor (baseX, baseY)
			local matScaled
			if math.abs(fmScale - 1) > 0.01 then
				matScaled = Matrix()
				matScaled:Translate(Vector(baseX, baseY, 0))
				matScaled:Scale(Vector(fmScale, fmScale, 1))
				matScaled:Translate(Vector(-baseX, -baseY, 0))
				cam.PushModelMatrix(matScaled, true)
			end

			if kind == "safe" or kind == "gl" then
				-- Holographic pill badge for SAFE and Underbarrel Launcher modes
				surface.SetFont("Bracelet-FireModeTag")
				local tw, th = surface.GetTextSize(label)
				local padX = 8
				local boxW = tw + padX * 2
				local boxH = math.max(th + 4, 20)
				local boxX = baseX - boxW
				local boxY = baseY + 1

				local bg = (kind == "safe") and COL_SAFE_BG or COL_GL_BG
				local boost = animState.flash * 35
				local bgCol = Color(
					math.min(bg.r + boost, 255),
					math.min(bg.g + boost, 255),
					math.min(bg.b + boost, 255),
					bg.a * alphaFrac
				)

				draw.RoundedBox(2, boxX + 1, boxY + 1, boxW, boxH, Color(0, 0, 0, 140 * alphaFrac))
				draw.RoundedBox(2, boxX, boxY, boxW, boxH, bgCol)
				draw.SimpleText(
					label,
					"Bracelet-FireModeTag",
					boxX + boxW * 0.5,
					boxY + boxH * 0.5,
					Color(COL_BADGE_TXT.r, COL_BADGE_TXT.g, COL_BADGE_TXT.b, COL_BADGE_TXT.a * alphaFrac),
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			else
				-- Icon + Text layout (reusing Sandstorm's fm_semi / fm_burst / fm_burst2 / fm_auto icons)
				surface.SetFont("Bracelet-FireMode")
				local tw, th = surface.GetTextSize(label)
				local iconSize = 22
				local iconX = baseX - tw - 6 - iconSize
				local iconY = baseY + math.floor((th - iconSize) * 0.5)

				local drawCol = Color(
					Lerp(animState.flash, textCol.r, 255),
					Lerp(animState.flash, textCol.g, 255),
					Lerp(animState.flash, textCol.b, 255),
					textCol.a
				)

				DrawFireModeIcon(kind, iconX, iconY, iconSize, drawCol, alphaFrac)

				draw.SimpleText(label, "Bracelet-FireMode", baseX + 1, baseY + 1, Color(0, 0, 0, 150 * alphaFrac), TEXT_ALIGN_RIGHT)
				draw.SimpleText(label, "Bracelet-FireMode", baseX, baseY, drawCol, TEXT_ALIGN_RIGHT)
			end

			if matScaled then
				cam.PopModelMatrix()
			end
		end
	cam.End3D2D()
end

-- Fallback 3D2D plane calculation when original AmmoCount_enable is 0
local function ComputeFallbackAmmoTransform(ply, vm)
	if not IsValid(ply) or not IsValid(vm) then return nil end

	local bone = vm:LookupBone("ValveBiped.Bip01_L_Forearm") or vm:LookupBone("L Forearm")
	if not bone then return nil end

	local arm = vm:GetBoneMatrix(bone)
	if not arm then return nil end

	local inspecting = (VManip ~= nil and VManip.GetCurrentAnim and VManip:GetCurrentAnim() == "checkbracelet")
	local cvX = GetConVar(inspecting and "checkX" or "AmmoCountX")
	local cvY = GetConVar(inspecting and "checkY" or "AmmoCountY")
	local cvZ = GetConVar(inspecting and "checkZ" or "AmmoCountZ")
	local cvEye = GetConVar("AmmoCountEye")
	local cvS = GetConVar("AmmoCountS")
	local cvRX = GetConVar("AmmoCountRX")
	local cvRY = GetConVar("AmmoCountRY")
	local cvRZ = GetConVar("AmmoCountRZ")

	local armAng = arm:GetAngles()
	local pos = arm:GetTranslation()
		+ armAng:Forward() * (10 + (cvZ and cvZ:GetFloat() or 0))
		+ armAng:Right() * (cvY and cvY:GetFloat() or 0)
		+ armAng:Up() * (3.1 + (cvX and cvX:GetFloat() or 0) - (inspecting and 1 or 0))

	local ang = arm:GetAngles()
	local rot = 0
	local rScale = 1
	if (cvEye and cvEye:GetInt() == 1) or inspecting then
		ang = ply:EyeAngles()
		rot = 80
		rScale = 0.7
	end

	ang:RotateAroundAxis(ang:Up(), 180)
	ang:RotateAroundAxis(ang:Right(), -90)
	ang:RotateAroundAxis(ang:Up(), 10 + rot + (cvRX and cvRX:GetFloat() or 0))
	ang:RotateAroundAxis(ang:Right(), cvRY and cvRY:GetFloat() or 0)
	ang:RotateAroundAxis(ang:Forward(), cvRZ and cvRZ:GetFloat() or 0)

	local s = 0.02 * rScale * (cvS and cvS:GetFloat() or 1) * (inspecting and 0.7 or 1)
	return pos, ang, s
end

-- ============================================================================
-- Non-Destructive Wrapper for S.M.A.R.T Bracelet's DrawWristBand
-- ============================================================================

local capturedPos = Vector()
local capturedAng = Angle()
local VMANIP_STUB = {
	GetCurrentAnim = function() return "" end,
}

local function InstallBraceletPatch()
	if not isfunction(_G.DrawWristBand) then return false end

	if _G.DrawWristBand ~= _G._SMART_PatchedWrapper then
		_G._SMART_OrigDrawWristBand = _G.DrawWristBand
	end

	local origDrawWristBand = _G._SMART_OrigDrawWristBand
	if not isfunction(origDrawWristBand) then return false end

	local function PatchedDrawWristBand(vm)
		local ply = LocalPlayer()
		if not IsValid(ply) or not IsValid(vm) then return end

		local wep = ply:GetActiveWeapon()
		-- Prevent original wrist_band.lua from erroring when player has no active weapon (e.g. tossed disposable launcher)
		if not IsValid(wep) then return end

		local origStart3D2D = cam.Start3D2D
		local origClip1     = WeaponMeta.Clip1
		local origMaxClip1  = WeaponMeta.GetMaxClip1
		local origPriType   = WeaponMeta.GetPrimaryAmmoType
		local origSecType   = WeaponMeta.GetSecondaryAmmoType
		local origGetAmmo   = PlayerMeta.GetAmmoCount
		local hadNilVManip  = (_G.VManip == nil)

		local overrides = ResolveSandstormAmmoOverrides(ply, wep, origClip1, origMaxClip1, origPriType, origGetAmmo)

		local startCalls = 0
		local lastScale = nil

		cam.Start3D2D = function(pos, ang, scale)
			startCalls = startCalls + 1
			if pos and ang and scale then
				capturedPos.x, capturedPos.y, capturedPos.z = pos.x, pos.y, pos.z
				capturedAng.p, capturedAng.y, capturedAng.r = ang.p, ang.y, ang.r
				lastScale = scale
			end
			return origStart3D2D(pos, ang, scale)
		end

		if overrides.active then
			if overrides.clip ~= nil then
				WeaponMeta.Clip1 = function(self)
					if self == wep then return overrides.clip end
					return origClip1(self)
				end
			end
			if overrides.maxClip ~= nil then
				WeaponMeta.GetMaxClip1 = function(self)
					if self == wep then return overrides.maxClip end
					return origMaxClip1(self)
				end
			end
			if overrides.ammo ~= nil then
				WeaponMeta.GetPrimaryAmmoType = function(self)
					if self == wep then return PRI_TOKEN end
					return origPriType(self)
				end
			end
			if overrides.alt ~= nil then
				WeaponMeta.GetSecondaryAmmoType = function(self)
					if self == wep then return SEC_TOKEN end
					return origSecType(self)
				end
			end

			PlayerMeta.GetAmmoCount = function(self, ammoType)
				if self == ply then
					if ammoType == PRI_TOKEN and overrides.ammo ~= nil then
						return overrides.ammo
					end
					if ammoType == SEC_TOKEN and overrides.alt ~= nil then
						return overrides.alt
					end
					if ammoType == "Grenade" and overrides.frag ~= nil then
						return overrides.frag
					end
				end
				return origGetAmmo(self, ammoType)
			end
		end

		-- Guard original wrist_band.lua lines 916/920/952 against nil VManip
		if hadNilVManip then
			_G.VManip = VMANIP_STUB
		end

		local ok, err = pcall(origDrawWristBand, vm)

		-- Guaranteed restoration of all engine functions and globals
		if hadNilVManip then
			_G.VManip = nil
		end
		cam.Start3D2D = origStart3D2D
		WeaponMeta.Clip1 = origClip1
		WeaponMeta.GetMaxClip1 = origMaxClip1
		WeaponMeta.GetPrimaryAmmoType = origPriType
		WeaponMeta.GetSecondaryAmmoType = origSecType
		PlayerMeta.GetAmmoCount = origGetAmmo

		if not ok then
			ErrorNoHalt("[S.M.A.R.T Patch] Error in DrawWristBand: " .. tostring(err) .. "\n")
			return
		end

		-- If DrawWristBand early-returned (e.g. bracelet hidden during transition), skip extras
		if startCalls == 0 then return end

		local cvAmmoEnable = GetConVar("AmmoCount_enable")
		local ammoPanelDrawn = (not cvAmmoEnable) or (cvAmmoEnable:GetInt() == 1)

		if ammoPanelDrawn and lastScale then
			DrawBraceletExtras(ply, wep, capturedPos, capturedAng, lastScale, overrides.magCount)
		elseif cvFMEnable:GetBool() then
			local fbPos, fbAng, fbScale = ComputeFallbackAmmoTransform(ply, vm)
			if fbPos then
				DrawBraceletExtras(ply, wep, fbPos, fbAng, fbScale, overrides.magCount)
			end
		end
	end

	_G._SMART_PatchedWrapper = PatchedDrawWristBand
	_G.DrawWristBand = PatchedDrawWristBand

	-- Upgrade original bracelet draw hooks with NULL-safe weapon/hands checks
	hook.Add("PostDrawPlayerHands", "DrawWristBand", function()
		local cvEnabled = GetConVar("wristband_enabled")
		if cvEnabled and cvEnabled:GetInt() ~= 1 then return end

		local ply = LocalPlayer()
		if not IsValid(ply) then return end

		local wep = ply:GetActiveWeapon()
		local hands = ply:GetHands()
		if not IsValid(wep) or not IsValid(hands) then return end

		if wep.Base ~= "mg_base" then
			DrawWristBand(hands)
		end
	end)

	hook.Add("PostDrawViewModel", "DrawWristBandforMWB", function()
		local cvEnabled = GetConVar("wristband_enabled")
		if cvEnabled and cvEnabled:GetInt() ~= 1 then return end

		local ply = LocalPlayer()
		if not IsValid(ply) then return end

		local wep = ply:GetActiveWeapon()
		local hands = ply:GetHands()
		if not IsValid(wep) or not IsValid(hands) then return end

		if wep.Base == "mg_base" then
			DrawWristBand(hands)
		end
	end)

	return true
end

if not InstallBraceletPatch() then
	hook.Add("InitPostEntity", "SMARTPatch_DeferredInstall", function()
		InstallBraceletPatch()
	end)
end

-- ============================================================================
-- Tool Menu Settings (Utilities -> S.M.A.R.T Bracelet -> Compatibility Patch)
-- ============================================================================

hook.Add("AddToolMenuCategories", "SMARTPatch_Category", function()
	spawnmenu.AddToolCategory("Utilities", "S.M.A.R.T Bracelet", "#S.M.A.R.T Bracelet")
end)

hook.Add("PopulateToolMenu", "SMARTPatch_Settings", function()
	spawnmenu.AddToolMenuOption(
		"Utilities",
		"S.M.A.R.T Bracelet",
		"SMART_SandstormPatchSettings",
		"Compatibility Patch",
		"",
		"",
		function(panel)
			panel:ClearControls()
			panel:Help("S.M.A.R.T Bracelet - Sandstorm & Firemode Patch")

			panel:CheckBox("Enable Firemode Display", "smart_patch_fm_enable")
			panel:ControlHelp("Displays Sandstorm icons + holographic text for firemodes, SAFE, and UBGL.")

			panel:CheckBox("Sandstorm Magazine & Reserve Compat", "smart_patch_sandstorm_ammo")
			panel:ControlHelp("Reads Sandstorm SWEP magazines/spare rounds and fixes permanent 0 reserve / EMPTY alert.")

			panel:CheckBox("Sandstorm Underbarrel Launcher Compat", "smart_patch_sandstorm_gl")
			panel:ControlHelp("Shows underbarrel M203/GP-25/Masterkey loaded & reserve rounds.")

			panel:CheckBox("Show Spare Magazine Count Tag", "smart_patch_magcount")
			panel:ControlHelp("Displays remaining magazine count above the AMMO label on Sandstorm SWEPs.")

			panel:CheckBox("Universal Firemode Detection", "smart_patch_other_bases")
			panel:ControlHelp("Also detect firemodes for ARC9, ArcCW, TacRP, TFA, MWB, CW 2.0, and HL2 weapons.")

			panel:Help("Firemode Layout")
			panel:NumSlider("Scale", "smart_patch_fm_scale", 0.5, 2.5, 2)
			panel:NumSlider("Offset X", "smart_patch_fm_x", -200, 200, 1)
			panel:NumSlider("Offset Y", "smart_patch_fm_y", -200, 200, 1)

			local resetBtn = vgui.Create("DButton")
			resetBtn:SetText("Reset Patch Settings to Default")
			resetBtn.DoClick = function()
				RunConsoleCommand("smart_patch_fm_enable", cvFMEnable:GetDefault())
				RunConsoleCommand("smart_patch_sandstorm_ammo", cvSandAmmo:GetDefault())
				RunConsoleCommand("smart_patch_sandstorm_gl", cvSandGL:GetDefault())
				RunConsoleCommand("smart_patch_other_bases", cvOtherBases:GetDefault())
				RunConsoleCommand("smart_patch_magcount", cvMagCount:GetDefault())
				RunConsoleCommand("smart_patch_fm_scale", cvFMScale:GetDefault())
				RunConsoleCommand("smart_patch_fm_x", cvFMOffsetX:GetDefault())
				RunConsoleCommand("smart_patch_fm_y", cvFMOffsetY:GetDefault())
			end
			panel:AddItem(resetBtn)
		end
	)
end)
