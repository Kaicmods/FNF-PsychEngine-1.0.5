package options;

import backend.Mania;
import objects.StrumNote;

// Cores das notas de 1K a 9K, uma por pista
class ManiaColorsSubState extends MusicBeatSubstate
{
	var count:Int = 5; // Q: -1 tecla, E: +1 tecla (1..9)
	var selected:Int = 0;
	var strums:FlxTypedGroup<StrumNote>;
	var info:FlxText;

	public function new()
	{
		super();

		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF15122B);
		add(bg);
		strums = new FlxTypedGroup<StrumNote>();
		add(strums);

		info = new FlxText(0, 480, FlxG.width, '', 24);
		info.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER);
		add(info);
		rebuild();
	}

	function rebuild()
	{
		while(strums.length > 0)
		{
			var old:StrumNote = strums.members[0];
			strums.remove(old, true);
			old.destroy();
		}

		Mania.keys = count;
		for (i in 0...count)
		{
			var strum:StrumNote = new StrumNote(FlxG.width / 2 - count * Mania.spacing / 2 + Mania.spacing * i, 250, Mania.dir(i), 0);
			strums.add(strum);
			strum.playAnim('static');
			Mania.paint(strum.rgbShader, i);
			strum.rgbShader.enabled = Mania.color(count, i) != null;
		}
		Mania.keys = 4;
		refresh();
	}

	function refresh()
	{
		for (i => strum in strums.members)
		{
			strum.alpha = i == selected ? 1 : 0.5;
			strum.y = i == selected ? 220 : 250;
		}
		info.text = '${count}K - ${selected + 1}\n\n' + Language.getPhrase('mania_help', 'LEFT/RIGHT: note   UP/DOWN: color   SHIFT+UP/DOWN: tone\nQ: -1 key   E: +1 key   RESET: default   BACK: return');
	}

	function changeColor(step:Int)
	{
		var current:Null<Int> = Mania.color(count, selected);
		if(FlxG.keys.pressed.SHIFT) // ajuste fino do tom
		{
			var tone:FlxColor = current == null ? Mania.palette[0] : current;
			tone.hue = (tone.hue + step * 10 + 360) % 360;
			ClientPrefs.data.maniaColors.set('${count}_$selected', tone);
			rebuild();
			return;
		}
		var index:Int = current == null ? -1 : Mania.palette.indexOf(current);
		index = FlxMath.wrap(index + step, 0, Mania.palette.length - 1);
		ClientPrefs.data.maniaColors.set('${count}_$selected', Mania.palette[index]);
		rebuild();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if(controls.BACK)
		{
			ClientPrefs.saveSettings();
			FlxG.sound.play(Paths.sound('cancelMenu'));
			close();
			return;
		}
		if(controls.UI_LEFT_P) { selected = FlxMath.wrap(selected - 1, 0, count - 1); refresh(); }
		if(controls.UI_RIGHT_P) { selected = FlxMath.wrap(selected + 1, 0, count - 1); refresh(); }
		if(controls.UI_UP_P) changeColor(1);
		if(controls.UI_DOWN_P) changeColor(-1);
		// Q: -1 tecla, E: +1 tecla
		if(FlxG.keys.justPressed.Q || FlxG.keys.justPressed.E)
		{
			count = FlxMath.wrap(count + (FlxG.keys.justPressed.E ? 1 : -1), 1, 9);
			selected = 0;
			rebuild();
		}
		if(controls.RESET)
		{
			ClientPrefs.data.maniaColors.remove('${count}_$selected');
			rebuild();
		}
	}
}
