package backend;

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
		[0, 2, 3, 0, 1, 3], [0, 2, 3, 2, 0, 1, 3], [0, 1, 2, 3, 0, 1, 2, 3], [0, 1, 2, 3, 2, 0, 1, 2, 3]
	];

	static function get_spacing():Float return keys <= 5 ? 112 : 560 / keys;
	static function get_scale():Float return spacing / 112;
	static function get_offset():Float return (448 - keys * spacing) / 2;
	public static function dir(lane:Int):Int return dirs[keys - 1][lane];

	public static function setKeys(value:Dynamic)
		keys = Std.int(Math.max(1, Math.min(9, value == null ? 4 : value)));

	public static function binds(count:Int):Array<String>
	{
		if(count == 4) return ['note_left', 'note_down', 'note_up', 'note_right'];
		return [for (i in 0...count) 'k${count}_$i'];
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
