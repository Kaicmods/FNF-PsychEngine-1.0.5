package backend;

import flixel.FlxG;

// 1K a 9K: "noteData" continua sendo a direção (0..3, usada em sprites/cores/animações)
// e "lane" é a pista/tecla (0..keys-1).
class Mania
{
	public static var keys:Int = 4;
	public static var spacing(get, never):Float;
	public static var scale(get, never):Float;
	public static var offset(get, never):Float;

	static var dirs:Array<Array<Int>> = [
		[2], [0, 3], [0, 2, 3], [0, 1, 2, 3], [0, 1, 2, 2, 3],
		[0, 1, 3, 0, 2, 3], [0, 2, 3, 2, 0, 1, 3], [0, 1, 2, 3, 0, 1, 2, 3], [0, 1, 2, 3, 2, 0, 1, 2, 3]
	];

	static function get_spacing():Float return keys <= 5 ? 112 : 560 / keys;
	static function get_scale():Float return spacing / 112;
	static function get_offset():Float return (448 - keys * spacing) / 2;
	public static function dir(lane:Int):Int return dirs[keys - 1][lane];
	public static function dirFor(count:Int, lane:Int):Int return dirs[count - 1][lane];

	public static function setKeys(value:Dynamic)
		keys = Std.int(Math.max(1, Math.min(9, value == null ? 4 : value)));

	public static function binds(count:Int):Array<String>
	{
		if(count == 4) return ['note_left', 'note_down', 'note_up', 'note_right'];
		return [for (i in 0...count) 'k${count}_$i'];
	}

	// cores por pista (5K a 9K já começam com cores diferentes)
	public static var palette:Array<Int> = [0xFFC24B99, 0xFF00E5FF, 0xFF12FA05, 0xFFF9393F, 0xFFFFD500,
		0xFFFF7A00, 0xFF7C5CFF, 0xFF2F6BFF, 0xFFFF6FCF, 0xFFFFFFFF, 0xFF8B4A2B, 0xFF00A86B];
	static var defaults:Array<Int> = [0, 1, 2, 3, 4, 5, 6, 7, 8];
	static var laneShaders:Map<String, shaders.RGBPalette> = [];

	public static function color(count:Int, lane:Int):Null<Int>
	{
		var saved:Null<Int> = ClientPrefs.data.maniaColors.get('${count}_$lane');
		if(saved != null && count != 4) return saved; // o 4K usa a tela normal
		return count > 4 ? palette[defaults[lane]] : null;
	}

	public static function paint(target:shaders.RGBPalette.RGBShaderReference, lane:Int)
	{
		if(keys != 4 && ClientPrefs.data.maniaRGB.exists('${keys}_$lane'))
		{
			var parts:Array<flixel.util.FlxColor> = ClientPrefs.data.maniaRGB.get('${keys}_$lane');
			var custom = new shaders.RGBPalette();
			custom.r = parts[0];
			custom.g = parts[1];
			custom.b = parts[2];
			target.useShared(custom);
			return;
		}
		var value:Null<Int> = color(keys, lane);
		if(value == null) return;

		var id:String = '$lane:$value';
		var shared = laneShaders.get(id);
		if(shared == null)
		{
			shared = new shaders.RGBPalette();
			var main:flixel.util.FlxColor = value;
			shared.r = main;
			shared.g = 0xFFFFFFFF;
			shared.b = main.getDarkened(0.55);
			laneShaders.set(id, shared);
		}
		target.useShared(shared);
	}

	// Mirror / Random: troca as pistas da música inteira
	public static function laneOrder(mirror:Bool, random:Bool):Array<Int>
	{
		var order:Array<Int> = [for (i in 0...keys) mirror ? keys - 1 - i : i];
		if(random) FlxG.random.shuffle(order);
		return order;
	}

	// cores completas (3 partes) de cada pista, editadas em Note Colors
	public static function defaultRGB(count:Int, lane:Int, direction:Int):Array<flixel.util.FlxColor>
	{
		var base:Array<flixel.util.FlxColor> = ClientPrefs.defaultData.arrowRGB[direction];
		if(count <= 4) return base.copy();
		var main:flixel.util.FlxColor = palette[lane];
		return [main, 0xFFFFFFFF, main.getDarkened(0.55)];
	}

	public static function colorsFor(count:Int, lane:Int, direction:Int):Array<flixel.util.FlxColor>
	{
		var key:String = '${count}_$lane';
		if(!ClientPrefs.data.maniaRGB.exists(key))
			ClientPrefs.data.maniaRGB.set(key, defaultRGB(count, lane, direction));
		return ClientPrefs.data.maniaRGB.get(key);
	}

	// estado do rechart
	static var counts:Array<Int> = [];
	static var busy:Array<Float> = [];
	public static function resetChart()
	{
		counts = [for (i in 0...8) 0];
		busy = [for (i in 0...18) -100000.0];
	}

	// devolve a pista da nota, ou -1 se não houver pista livre
	public static function rechart(direction:Int, mustPress:Bool, time:Float, hold:Float):Int
	{
		if(keys == 4) return direction;

		var side:Int = mustPress ? 1 : 0;
		var id:Int = side * 4 + direction;
		var step:Float = keys > 4 ? (counts[id] % 4) / 4 : 0;
		counts[id]++;
		var wanted:Int = Std.int((direction + step) * keys / 4);

		for (distance in 0...keys)
			for (lane in [wanted + distance, wanted - distance])
			{
				if(lane < 0 || lane >= keys || time <= busy[side * 9 + lane] + 2) continue;
				busy[side * 9 + lane] = time + (Math.isNaN(hold) ? 0 : hold);
				return lane;
			}
		return -1;
	}
}
