package psychlua;

#if HSCRIPT_ALLOWED
import crowplexus.iris.Iris;
import crowplexus.iris.IrisConfig;
import psychlua.VSliceApi;
import flixel.FlxBasic;
import objects.Character;
import states.PlayState;
import sys.FileSystem;
import sys.io.File;

// Camada de compatibilidade: roda Module e SongEvent de scripts .hxc do V-Slice.
@:access(crowplexus.iris.Iris)
class VSliceScripts
{
	static var scripts:Array<{iris:Iris, id:String, base:String}> = [];
	static var game:VPlayState;
	static var characters:Map<String, String> = []; // id do V-Slice -> nome no Psych

	public static function load()
	{
		destroy();
		var play:PlayState = PlayState.instance;
		if(Mods.currentModDirectory == null || Mods.currentModDirectory.length < 1) return;

		var root:String = Paths.mods(Mods.currentModDirectory);
		if(!FileSystem.exists('$root/scripts')) return;

		var song:String = Paths.formatToSongPath(PlayState.SONG.song);
		var map:String = '$root/data/$song/vslice-characters.json';
		if(FileSystem.exists(map))
		{
			var data:Dynamic = haxe.Json.parse(File.getContent(map));
			for (id in Reflect.fields(data)) characters.set(id, Reflect.field(data, id));
		}

		game = new VPlayState(play, song);
		var files:Array<String> = [];
		find('$root/scripts', files);
		for (file in files)
			for (info in VSliceTranspiler.classes(File.getContent(file)))
			{
				var base:String = info.base.substr(info.base.lastIndexOf('.') + 1);
				if(base != 'Module' && base != 'SongEvent') continue; // stage/personagem/nota: ainda não

				try
				{
					var iris:Iris = new Iris(info.code, new IrisConfig('$file:${info.name}', false, true));
					expose(iris);
					iris.parse(true);
					iris.execute();
					var id:Dynamic = iris.interp.variables.get('__id');
					scripts.push({iris: iris, id: id == null ? info.name : id, base: base});
				}
				catch(e:Dynamic)
					error('$file (${info.name}): $e');
			}
		if(scripts.length < 1) return;

		// coberturas que o conversor deixou invisíveis: agora o script controla a visibilidade
		for (prop in game.covers())
		{
			prop.visible = false;
			prop.alpha = 1;
		}
		call('onCreate', [{}]);
	}

	static function find(folder:String, list:Array<String>)
	{
		for (file in FileSystem.readDirectory(folder))
		{
			var path:String = '$folder/$file';
			if(FileSystem.isDirectory(path)) find(path, list);
			else if(StringTools.endsWith(file, '.hxc')) list.push(path);
		}
	}

	static function expose(iris:Iris)
	{
		iris.set('PlayState', {instance: game}, true);
		iris.set('ModuleHandler', {getModule: getModule}, true);
		iris.set('CharacterDataParser', {fetchCharacter: fetchCharacter}, true);
		iris.set('CharacterType', {BF: 'bf', DAD: 'dad', GF: 'gf'}, true);
		iris.set('Paths', {image: image, getSparrowAtlas: sparrow}, true);
		iris.set('FlxColor', VColor, true);
		iris.set('FunkinSprite', VSprite, true);
		iris.set('FlxSprite', VSprite, true);
		iris.set('FlxG', flixel.FlxG, true);
		iris.set('FlxTween', flixel.tweens.FlxTween, true);
		iris.set('FlxTimer', flixel.util.FlxTimer, true);
		iris.set('Conductor', {instance: new VConductor()}, true);
	}

	static function image(key:String, ?library:String):Dynamic
		return Paths.image(key);

	static function sparrow(key:String, ?library:String):Dynamic
		return Paths.fileExists('images/$key.xml', TEXT) ? Paths.getSparrowAtlas(key) : null;

	static function getModule(id:String):Dynamic
	{
		for (script in scripts)
			if(script.id == id)
			{
				var iris:Iris = script.iris;
				return {scriptGet: function(name:String):Dynamic return iris.interp.variables.get(name),
					scriptSet: function(name:String, value:Dynamic) iris.interp.variables.set(name, value)};
			}
		return null;
	}

	static function fetchCharacter(id:String):VCharacter
	{
		var name:String = characters.exists(id) ? characters.get(id) : id;
		if(!Paths.fileExists('characters/$name.json', TEXT)) return null;
		return new VCharacter(game, id, name);
	}

	public static function characterId(name:String):String
	{
		for (id => psych in characters)
			if(psych == name) return id;
		return name;
	}

	public static function call(callback:String, args:Array<Dynamic>)
	{
		for (script in scripts)
			if(script.base == 'Module' && script.iris.exists(callback))
				script.iris.call(callback, args);
	}

	// evento da música: chama o SongEvent que tem o mesmo nome
	public static function event(name:String, value1:String)
	{
		if(scripts.length < 1) return;
		var value:Dynamic = value1;
		try value = haxe.Json.parse(value1) catch(e:Dynamic) {}

		for (script in scripts)
			if(script.base == 'SongEvent' && script.id == name && script.iris.exists('handleEvent'))
				script.iris.call('handleEvent', [{value: value, eventKind: name}]);
	}

	public static function destroy()
	{
		if(scripts.length > 0) call('onDestroy', [{}]);
		for (script in scripts) script.iris.destroy();
		scripts = [];
		characters = [];
		game = null;
	}

	static function error(message:String)
	{
		trace('[V-Slice] $message');
		PlayState.instance.addTextToDebug('[V-Slice] $message', flixel.util.FlxColor.RED);
	}
}
#end
