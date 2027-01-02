package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
#end
import states.FreeplayState.SongMetadata;

// Favoritas, recentes, filtro, ordem e informações das músicas
class FreeplayLibrary
{
	public static var filter:String = 'ALL'; // ALL, FAVORITES, RECENT ou nome de um mod
	public static var sort:Int = 0; // 0 padrão, 1 nome, 2 pontuação
	static var mods:Array<String> = [];
	static var infoCache:Map<String, String> = [];

	public static function id(song:SongMetadata):String
		return song.folder + '|' + song.songName;

	public static function isFavorite(song:SongMetadata):Bool
		return ClientPrefs.data.favorites.indexOf(id(song)) >= 0;

	public static function toggleFavorite(song:SongMetadata)
	{
		if(!ClientPrefs.data.favorites.remove(id(song))) ClientPrefs.data.favorites.push(id(song));
		ClientPrefs.saveSettings();
	}

	public static function played(song:SongMetadata)
	{
		var list:Array<String> = ClientPrefs.data.recent;
		list.remove(id(song));
		list.unshift(id(song));
		if(list.length > 20) list.resize(20);
		ClientPrefs.saveSettings();
	}

	public static function apply(songs:Array<SongMetadata>):Array<SongMetadata>
	{
		mods = [];
		for (song in songs)
			if(song.folder != '' && mods.indexOf(song.folder) < 0) mods.push(song.folder);

		var result:Array<SongMetadata> = switch(filter)
		{
			case 'ALL': songs.copy();
			case 'AZ' | 'SCORE': songs.copy(); // ordenados mais abaixo
			case 'FAVORITES': [for (song in songs) if(isFavorite(song)) song];
			case 'RECENT':
				var found:Array<SongMetadata> = [];
				for (key in ClientPrefs.data.recent)
					for (song in songs)
						if(id(song) == key)
						{
							found.push(song);
							break;
						}
				found;
			default: [for (song in songs) if(song.folder == filter) song];
		}
		if(result.length == 0) // nada para mostrar: volta a mostrar tudo
		{
			filter = 'ALL';
			result = songs.copy();
		}

		sort = filter == 'AZ' ? 1 : filter == 'SCORE' ? 2 : 0;
		if(filter != 'RECENT')
		{
			if(sort == 1)
				result.sort(function(a, b) return Reflect.compare(a.songName.toLowerCase(), b.songName.toLowerCase()));
			else if(sort == 2)
			{
				Difficulty.resetList();
				var scores:Map<String, Int> = [];
				for (song in result)
				{
					var best:Int = 0;
					for (diff in 0...3) best = Std.int(Math.max(best, Highscore.getScore(song.songName, diff)));
					scores.set(id(song), best);
				}
				result.sort(function(a, b) return scores.get(id(b)) - scores.get(id(a)));
			}
		}
		return result;
	}

	// dir: 1 = próximo (E), -1 = anterior (Q)
	public static function nextFilter(dir:Int = 1)
	{
		var options:Array<String> = ['ALL', 'AZ', 'FAVORITES', 'RECENT', 'SCORE'].concat(mods);
		if(ClientPrefs.data.favorites.length == 0) options.remove('FAVORITES');
		if(ClientPrefs.data.recent.length == 0) options.remove('RECENT');
		var index:Int = options.indexOf(filter);
		filter = options[(index + dir + options.length) % options.length];
	}

	public static function filterName():String
	{
		return switch(filter)
		{
			case 'ALL': 'TODAS';
			case 'AZ': 'ORDEM ALFABÉTICA';
			case 'FAVORITES': 'FAVORITAS';
			case 'RECENT': 'RECENTES';
			case 'SCORE': 'MAIOR PONTUAÇÃO';
			default: 'MOD: ' + filter;
		}
	}

	// duração aproximada (última nota do chart) e BPM
	#if sys
	static var finished:sys.thread.Deque<Array<String>> = new sys.thread.Deque();
	static var loading:Map<String, Bool> = [];
	#end

	// lê o chart em segundo plano; devolve null enquanto não terminou
	public static function info(song:SongMetadata, difficulty:Int):String
	{
		var key:String = id(song) + '|' + difficulty;
		#if sys
		var done:Array<String> = finished.pop(false);
		while(done != null)
		{
			infoCache.set(done[0], done[1]);
			loading.remove(done[0]);
			done = finished.pop(false);
		}
		if(infoCache.exists(key)) return infoCache.get(key);
		if(loading.exists(key)) return null;

		// o caminho depende do mod atual, então é resolvido aqui, fora da thread
		var previous:String = Mods.currentModDirectory;
		Mods.currentModDirectory = song.folder;
		var name:String = Paths.formatToSongPath(song.songName);
		var path:String = Paths.json('$name/${Highscore.formatSong(name, difficulty)}');
		Mods.currentModDirectory = previous;

		loading.set(key, true);
		sys.thread.Thread.create(function() finished.add([key, readChart(path)]));
		return null;
		#else
		return '';
		#end
	}

	#if sys
	static function readChart(path:String):String
	{
		try
		{
			if(!FileSystem.exists(path)) return '';
			var chart:Dynamic = haxe.Json.parse(File.getContent(path));
			if(chart.song != null && !Std.isOfType(chart.song, String)) chart = chart.song;

			var last:Float = 0;
			for (section in (chart.notes : Array<Dynamic>))
				for (note in (section.sectionNotes : Array<Dynamic>))
					if(note[0] > last) last = note[0];
			var seconds:Int = Std.int(last / 1000);
			return '~${Std.int(seconds / 60)}:${StringTools.lpad(Std.string(seconds % 60), '0', 2)}   ${chart.bpm} BPM';
		}
		catch(e:Dynamic)
			trace('FreeplayLibrary: $e');
		return '';
	}
	#end
}
