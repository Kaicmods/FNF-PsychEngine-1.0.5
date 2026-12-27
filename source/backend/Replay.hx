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

	public static function save(file:String, events:Array<Array<Float>>)
	{
		#if sys
		try
		{
			if(!FileSystem.exists('replays')) FileSystem.createDirectory('replays');
			File.saveContent(file, haxe.Json.stringify(events));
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
			if(FileSystem.exists(file)) return haxe.Json.parse(File.getContent(file));
		}
		catch(e:Dynamic)
		{
			trace('Replay: $e');
		}
		#end
		return null;
	}
}
