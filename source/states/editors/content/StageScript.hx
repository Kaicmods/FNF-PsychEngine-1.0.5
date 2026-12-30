package states.editors.content;

// gera o stages/<nome>.lua com os personagens extras e as mudanças por tempo
class StageScript
{
	public static inline var MARK = '-- GERADO PELO STAGE EDITOR';

	static function q(value:Dynamic):String
	{
		var text:String = Std.string(value);
		text = StringTools.replace(text, '\\', '\\\\');
		return "'" + StringTools.replace(text, "'", "\\'") + "'";
	}

	public static function build(extras:Array<Dynamic>, changes:Array<Dynamic>):String
	{
		var lines:Array<String> = [MARK + ' (edite pelo editor)', 'local extras = {'];
		for (e in extras)
			lines.push('  {tag=${q(e.tag)}, sing=${q(e.sing)}},');
		lines.push('}');

		var sorted:Array<Dynamic> = changes.copy();
		sorted.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
		lines.push('local changes = {');
		for (c in sorted)
		{
			var image:String = c.image == null ? 'nil' : q(c.image);
			lines.push('  {time=${c.time}, target=${q(c.target)}, x=${c.x}, y=${c.y}, alpha=${c.alpha}, duration=${c.duration}, image=$image},');
		}
		lines.push('}');
		lines.push("local nextChange = 1\nlocal anims = {'singLEFT', 'singDOWN', 'singUP', 'singRIGHT'}\n\nfunction onCreatePost()");

		for (e in extras)
		{
			var where:String = e.front == true ? 'game.members.indexOf(game.boyfriendGroup) + 1' : 'game.members.indexOf(game.dadGroup)';
			lines.push('  runHaxeCode([==[\n'
				+ '    var c = new Character(${e.x}, ${e.y}, ${q(e.character)}, ${e.isPlayer == true});\n'
				+ '    c.x += c.positionArray[0];\n    c.y += c.positionArray[1];\n'
				+ '    game.insert($where, c);\n    setVar(${q(e.tag)}, c);\n  ]==])');
		}
		lines.push("end

local function sing(side, dir)
  for _, e in ipairs(extras) do
    if e.sing == side then
      playAnim(e.tag, anims[(dir % 4) + 1], true)
      setProperty(e.tag .. '.holdTimer', 0)
    end
  end
end

function goodNoteHit(id, dir, noteType, sustain) sing('player', dir) end
function opponentNoteHit(id, dir, noteType, sustain) sing('opponent', dir) end

function onBeatHit()
  if curBeat % 2 ~= 0 then return end
  for _, e in ipairs(extras) do
    runHaxeCode([==[var c = getVar(']==] .. e.tag .. [==['); if(c != null && (c.getAnimationName().indexOf('sing') != 0 || c.isAnimationFinished())) c.dance();]==])
  end
end

function onUpdatePost(elapsed)
  local now = getSongPosition() / 1000
  while changes[nextChange] ~= nil and now >= changes[nextChange].time do
    local c = changes[nextChange]
    local target = c.target
    if target == 'dad' or target == 'boyfriend' or target == 'gf' then target = target .. 'Group' end
    if c.image ~= nil then loadGraphic(target, c.image) end
    if c.duration > 0 then
      doTweenX('stgX' .. nextChange, target, c.x, c.duration, 'quadInOut')
      doTweenY('stgY' .. nextChange, target, c.y, c.duration, 'quadInOut')
      doTweenAlpha('stgA' .. nextChange, target, c.alpha, c.duration, 'linear')
    else
      setProperty(target .. '.x', c.x)
      setProperty(target .. '.y', c.y)
      setProperty(target .. '.alpha', c.alpha)
    end
    nextChange = nextChange + 1
  end
end
");
		return lines.join('\n');
	}
}
