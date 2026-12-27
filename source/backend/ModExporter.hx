package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
import haxe.io.Bytes;
import haxe.zip.Entry;
import haxe.zip.Writer;
#end

// Gera exports/<mod>.zip e lista o que parece estar faltando
class ModExporter
{
	public static function export(mod:String):String
	{
		#if sys
		try
		{
			var root:String = 'mods/$mod';
			if(!FileSystem.exists(root)) return 'Mod folder not found: $mod';

			var entries:haxe.ds.List<Entry> = new haxe.ds.List<Entry>();
			add(root, mod, entries);
			if(!FileSystem.exists('exports')) FileSystem.createDirectory('exports');

			var output = File.write('exports/$mod.zip', true);
			new Writer(output).write(entries);
			output.close();

			var missing:Array<String> = check(root);
			var report:String = Language.getPhrase('export_saved', 'Saved: exports/{1}.zip (files: {2})', [mod, entries.length]);
			if(missing.length > 0)
				report += '\n\n' + Language.getPhrase('export_missing', 'Possibly missing (ignore base game files):') + '\n' + missing.slice(0, 10).join('\n');
			return report;
		}
		catch(e:Dynamic)
		{
			return 'Export failed: $e';
		}
		#else
		return 'Export is not available here';
		#end
	}

	#if sys
	static function add(path:String, name:String, entries:haxe.ds.List<Entry>)
	{
		for (file in FileSystem.readDirectory(path))
		{
			var full:String = '$path/$file';
			if(FileSystem.isDirectory(full))
			{
				add(full, '$name/$file', entries);
				continue;
			}
			var data:Bytes = File.getBytes(full);
			entries.add({fileName: '$name/$file', fileSize: data.length, dataSize: data.length, fileTime: Date.now(),
				compressed: false, data: data, crc32: haxe.crypto.Crc32.make(data)});
		}
	}

	static function check(root:String):Array<String>
	{
		var missing:Array<String> = [];
		function need(path:String)
			if(!FileSystem.exists('$root/$path') && missing.indexOf(path) < 0) missing.push(path);

		if(!FileSystem.exists('$root/data')) return missing;
		for (song in FileSystem.readDirectory('$root/data'))
		{
			var folder:String = '$root/data/$song';
			if(!FileSystem.isDirectory(folder)) continue;
			for (file in FileSystem.readDirectory(folder))
			{
				if(!StringTools.startsWith(file, song) || !StringTools.endsWith(file, '.json')) continue;
				try
				{
					var chart:Dynamic = haxe.Json.parse(File.getContent('$folder/$file'));
					if(chart.song != null && !Std.isOfType(chart.song, String)) chart = chart.song;
					if(chart.notes == null) continue;

					need('songs/$song/Inst.ogg');
					for (name in ([chart.player1, chart.player2, chart.gfVersion] : Array<String>))
						if(name != null && name != '') need('characters/$name.json');
					if(chart.stage != null && chart.stage != '') need('stages/${chart.stage}.json');
				}
				catch(e:Dynamic)
					missing.push('broken file: data/$song/$file');
			}
		}
		return missing;
	}
	#end
}
