package backend;

// Converte uma week do V-Slice (data/levels/*.json) para o formato do Psych, na hora de carregar
@:access(backend.ModImporter)
class VSliceLevel
{
	public static function isLevel(data:Dynamic):Bool
		return data != null && data.titleAsset != null;

	#if MODS_ALLOWED
	public static function convert(data:Dynamic, path:String):Dynamic
	{
		path = StringTools.replace(path, '\\', '/');
		var cut:Int = path.lastIndexOf('/data/levels/');
		if(cut < 0) cut = path.lastIndexOf('/weeks/');
		var root:String = path.substr(0, cut);

		var songs:Array<Dynamic> = [];
		for (id in (data.songs : Array<Dynamic>))
			songs.push(songEntry(root, ModImporter.format(Std.string(id))));

		// só mostra as dificuldades que a primeira música realmente tem
		var diffs:Array<String> = [];
		if(songs.length > 0)
		{
			var song:String = songs[0][0];
			for (diff in ['Easy', 'Normal', 'Hard', 'Erect', 'Nightmare'])
			{
				var file:String = diff == 'Normal' ? song : '$song-${diff.toLowerCase()}';
				if(FileSystem.exists('$root/data/$song/$file.json')) diffs.push(diff);
			}
		}

		// copia imagens que estejam em shared/images para images
		var title:String = ModImporter.image(root, data.titleAsset, null);
		var props:Array<Dynamic> = data.props == null ? [] : data.props;
		for (prop in props)
			if(prop.assetPath != null) prop.assetPath = ModImporter.image(root, prop.assetPath, null);

		// se o importador já colocou as músicas no Freeplay, não duplica
		var imported:Bool = false;
		if(FileSystem.exists('$root/weeks'))
			for (file in FileSystem.readDirectory('$root/weeks'))
				if(StringTools.startsWith(file, 'vslice-')) imported = true;

		return {
			songs: songs, weekCharacters: ['', '', ''], weekBackground: '', weekBefore: '',
			storyName: data.name, weekName: data.name, startUnlocked: true, hiddenUntilUnlocked: false,
			hideStoryMode: true, // músicas do V-Slice ficam só no Freeplay
			hideFreeplay: imported, difficulties: diffs.join(','),
			titleImage: title, bgColor: data.background, props: props
		};
	}

	// ícone e cor do oponente para o Freeplay
	static function songEntry(root:String, song:String):Array<Dynamic>
	{
		var icon:String = 'face';
		var color:Array<Int> = [146, 113, 253];
		for (file in [song, '$song-hard', '$song-easy'])
		{
			var path:String = '$root/data/$song/$file.json';
			if(!FileSystem.exists(path)) continue;
			try
			{
				var chart:Dynamic = tjson.TJSON.parse(File.getContent(path));
				if(chart.song != null && !Std.isOfType(chart.song, String)) chart = chart.song;
				var character:String = '$root/characters/${chart.player2}.json';
				if(FileSystem.exists(character))
				{
					var json:Dynamic = tjson.TJSON.parse(File.getContent(character));
					if(json.healthicon != null) icon = json.healthicon;
					if(json.healthbar_colors != null) color = json.healthbar_colors;
				}
			}
			catch(e:Dynamic) trace('ERROR! icone de $song: $e');
			break;
		}
		return [song, icon, color];
	}
	#end
}
