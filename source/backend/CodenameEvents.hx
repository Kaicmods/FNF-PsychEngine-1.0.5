package backend;

// Lua dos eventos nativos do Codename
class CodenameEvents
{
	public static function header(name:String):String
		return "local p = {}\n"
			+ "local function num(i, d) return tonumber(p[i]) or d end\n"
			+ "local function yes(i) return p[i] == 'true' end\n"
			+ "local function secs(i) return num(i, 4) * getPropertyFromClass('backend.Conductor', 'stepCrochet') / 1000 end\n"
			+ "local function read(value) p = {} for part in string.gmatch(value .. '|', '([^|]*)|') do p[#p + 1] = part end end\n"
			+ "local event = 'CNE " + name + "'\n";

	// p[] são os parâmetros na ordem do Codename
	public static function body(name:String):String
	{
		if(name == 'Camera Modulo Change')
			return "local every, power, unit, offset = nil, 1, 4, 0\n"
				+ "function onEvent(n, v1)\n  if n ~= event then return end\n  read(v1)\n"
				+ "  every, power = num(1, 4), num(2, 1)\n"
				+ "  unit = p[3] == 'STEP' and 1 or (p[3] == 'MEASURE' and 16 or 4)\n"
				+ "  offset = num(4, 0)\n  setProperty('camZoomingMult', 0)\nend\n"
				+ "function onStepHit()\n  if every and (curStep - offset * unit) % (every * unit) == 0 then\n"
				+ "    triggerEvent('Add Camera Zoom', tostring(0.015 * power), tostring(0.03 * power))\n  end\nend\n";

		if(name == 'Alt Animation Toggle')
			return "local alt = {}\n"
				+ "function onEvent(n, v1)\n  if n ~= event then return end\n  read(v1)\n"
				+ "  alt[p[3] == 'boyfriend'] = yes(1)\n"
				+ "  setProperty(p[3] .. '.idleSuffix', yes(2) and '-alt' or '')\nend\n"
				+ "function onSpawnNote(i)\n"
				+ "  if alt[getPropertyFromGroup('notes', i, 'mustPress')] then setPropertyFromGroup('notes', i, 'animSuffix', '-alt') end\nend\n";

		var code:String = switch(name)
		{
			case 'Camera Position':
				"  local x, y = num(1, 0), num(2, 0)\n"
				+ "  if yes(7) then x = x + getProperty('camFollow.x') y = y + getProperty('camFollow.y') end\n"
				+ "  triggerEvent('Camera Follow Pos', tostring(x), tostring(y))\n";
			case 'Camera Zoom':
				"  local cam = p[3] == 'camHUD' and 'camHUD' or 'camGame'\n"
				+ "  local zoom = num(2, 1)\n"
				+ "  if base == nil then base = getProperty('defaultCamZoom') end\n"
				+ "  if p[7] == 'stage' and cam == 'camGame' then zoom = zoom * base end\n"
				+ "  if yes(8) then zoom = zoom * (cam == 'camGame' and getProperty('defaultCamZoom') or 1) end\n"
				+ "  if cam == 'camGame' then setProperty('defaultCamZoom', zoom) end\n"
				+ "  if yes(1) then doTweenZoom('cneZoom' .. cam, cam, zoom, secs(4), 'sineInOut')\n"
				+ "  else setProperty(cam .. '.zoom', zoom) end\n";
			case 'Camera Flash':
				"  local color = tonumber(p[2])\n"
				+ "  color = color and string.format('%06X', color % 16777216) or string.gsub(p[2] or 'FFFFFF', '#', '')\n"
				+ "  local cam = p[4] or 'camHUD'\n"
				+ "  if yes(1) then cameraFade(cam, color, secs(3), true) else cameraFlash(cam, color, secs(3), true) end\n";
			case 'Camera Bop':
				"  local power = num(1, 1)\n"
				+ "  triggerEvent('Add Camera Zoom', tostring(0.015 * power), tostring(0.03 * power))\n";
			case 'Scroll Speed Change':
				"  local speed = num(2, 1)\n"
				+ "  if not yes(6) then speed = speed / getPropertyFromClass('states.PlayState', 'SONG.speed') end\n"
				+ "  triggerEvent('Change Scroll Speed', tostring(speed), tostring(yes(1) and secs(3) or 0))\n";
			case 'HScript Call':
				"  local args = {}\n"
				+ "  for part in string.gmatch(p[2] or '', '[^,]+') do args[#args + 1] = part end\n"
				+ "  callOnHScript(p[1], args)\n";
			default: '';
		}
		return "local base = nil\nfunction onEvent(n, v1)\n  if n ~= event then return end\n  read(v1)\n" + code + "end\n";
	}
}
