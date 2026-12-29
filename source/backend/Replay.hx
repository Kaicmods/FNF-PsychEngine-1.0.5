package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

// Cada evento é [tempo da música, tecla, 1 = apertou / 0 = soltou]
class Replay
{
	public static function path(song:String, difficulty:Int, keys:Int, opponent:Bool):String
	{
		var name:String = Highscore.formatSong(song, difficulty) + '-${keys}k' + (opponent ? '-opp' : '');
		return 'replays/${Mods.currentModDirectory}_$name.json';
	}

	// replays desta música, do mais novo ao mais antigo
	static var files:Array<String> = null;

	public static function list(base:String):Array<String>
	{
		var result:Array<String> = [];
		#if sys
		if(files == null) // lê a pasta uma vez só
			files = FileSystem.exists('replays') ? FileSystem.readDirectory('replays') : [];
		var name:String = base.substr('replays/'.length, base.length - 'replays/.json'.length);
		for (file in files)
			if(file == '$name.json' || StringTools.startsWith(file, name + '__')) result.push('replays/$file');
		result.sort(function(a, b) return Reflect.compare(b, a));
		#end
		return result;
	}

	public static function describe(file:String):String
	{
		#if sys
		try
		{
			var data:Dynamic = haxe.Json.parse(File.getContent(file));
			if(!Std.isOfType(data, Array)) return '${data.date}   ${data.score}   ${data.accuracy}%';
		}
		catch(e:Dynamic) {}
		#end
		return 'Replay';
	}

	public static function save(base:String, events:Array<Array<Float>>, score:Int, accuracy:Float)
	{
		#if sys
		try
		{
			if(!FileSystem.exists('replays')) FileSystem.createDirectory('replays');
			var now:Date = Date.now();
			var file:String = base.substr(0, base.length - 5) + '__' + DateTools.format(now, '%Y%m%d%H%M%S') + '.json';
			files = null;
			File.saveContent(file, haxe.Json.stringify({events: events, score: score, accuracy: accuracy,
				date: DateTools.format(now, '%d/%m/%Y %H:%M')}));
		}
		catch(e:Dynamic)
			trace('Replay: $e');
		#end
	}

	public static function load(file:String):Array<Array<Float>>
	{
		#if sys
		try
		{
			if(FileSystem.exists(file))
			{
				var data:Dynamic = haxe.Json.parse(File.getContent(file));
				return Std.isOfType(data, Array) ? data : data.events;
			}
		}
		catch(e:Dynamic)
		{
			trace('Replay: $e');
		}
		#end
		return null;
	}
}
