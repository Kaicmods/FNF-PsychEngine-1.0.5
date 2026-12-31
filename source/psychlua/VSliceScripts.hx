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
	static var failed:Map<String, Bool> = []; // erros já mostrados
	static var game:VPlayState;
	static var characters:Map<String, String> = []; // id do V-Slice -> nome no Psych

	static var dialogueSeen:String; // para nao repetir ao reiniciar a musica

	public static function load()
	{
		destroy();
		if(!PlayState.seenCutscene) dialogueSeen = null;
		var play:PlayState = PlayState.instance;
		if(Mods.currentModDirectory == null || Mods.currentModDirectory.length < 1) return;

		var root:String = Paths.mods(Mods.currentModDirectory);

		var song:String = Paths.formatToSongPath(PlayState.SONG.song);
		var map:String = '$root/data/$song/vslice-characters.json';
		if(FileSystem.exists(map))
		{
			var data:Dynamic = haxe.Json.parse(File.getContent(map));
			for (id in Reflect.fields(data)) characters.set(id, Reflect.field(data, id));
		}

		game = new VPlayState(play, song);
		var files:Array<String> = [];
		// a busca já entra nas subpastas: listar scripts/songs de novo rodaria tudo duas vezes
		for (folder in ['$root/scripts', '$root/data/$song', '$root/data/songs/$song', '$root/source'])
			if(FileSystem.exists(folder)) find(folder, files);
		for (file in files)
			for (info in VSliceTranspiler.classes(File.getContent(file)))
			{
				if(info.menu) continue;
				var base:String = kindOf(info.base.substr(info.base.lastIndexOf('.') + 1));
				if(base == null)
				{
					trace('[V-Slice] $file: "extends ${info.base}" ainda não é suportado');
					continue;
				}

				try
				{
					var iris:Iris = new Iris(info.code, new IrisConfig('$file:${info.name}', false, true));
					expose(iris);
					if(base == 'Stage') exposeStage(iris);
					if(base == 'Character') exposeCharacter(iris);
					if(base == 'NoteKind') iris.set('self', {scoreable: true}, true);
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
		// no V-Slice o stage monta os objetos em buildStage, antes dos outros eventos
		for (script in scripts)
			if(script.base == 'Stage' && active(script)) run(script, 'buildStage', []);
		call('onCreate', [{}]);
		// no V-Slice os módulos montam o HUD aqui
		call('onStateChangeEnd', [{}]);
		// o stage costuma aplicar shader em cada personagem que entra
		for (script in scripts)
			if(script.base == 'Stage' && active(script))
				for (role in ['dad', 'bf', 'gf'])
					if(role != 'gf' || play.gf != null)
						run(script, 'addCharacter', [new VCharacter(game, null, null, role), role]);
	}

	static function kindOf(base:String):String
	{
		if(base == null) return null;
		if(base == 'SongEvent' || base == 'ScriptedSongEvent') return 'SongEvent';
		if(base == 'Song' || base == 'ScriptedSong') return 'Song';
		if(base == 'Module' || base == 'ScriptedModule' || base == 'BaseModule') return 'Module';
		if(base.indexOf('NoteKind') >= 0 || base == 'NoteType') return 'NoteKind';
		if(StringTools.endsWith(base, 'Character') || base == 'BaseCharacter' || base == 'ScriptedCharacter') return 'Character';
		if(base == 'Stage' || base == 'ScriptedStage' || base == 'BaseStage') return 'Stage';
		return null;
	}

	static function exposeStage(iris:Iris)
	{
		var stage:VStage = game.currentStage;
		iris.set('self', stage, true);
		iris.set('getNamedProp', stage.getNamedProp, true);
		iris.set('getDad', stage.getDad, true);
		iris.set('getBoyfriend', stage.getBoyfriend, true);
		iris.set('getGirlfriend', stage.getGirlfriend, true);
		iris.set('add', stage.add, true);
		iris.set('remove', stage.remove, true);
		iris.set('refresh', stage.refresh, true);
	}

	// 'self' e playAnimation apontam para o papel em que o personagem está agora
	static function exposeCharacter(iris:Iris, ?role:String)
	{
		var character:VCharacter = new VCharacter(game, null, null, role == null ? 'dad' : role);
		iris.set('self', character, true);
		iris.set('playAnimation', character.playAnimation, true);
		iris.set('getCurrentAnimation', character.getCurrentAnimation, true);
		iris.set('hasAnimation', character.hasAnimation, true);
	}

	// o script está valendo agora? (stage e personagem só quando estão em cena)
	static function active(script:{iris:Iris, id:String, base:String}):Bool
	{
		switch(script.base)
		{
			case 'Module': return true;
			case 'Song':
				// o id da variação vem como "musica-variacao", igual ao nome convertido
				var id:String = Paths.formatToSongPath(script.id);
				return id == Paths.formatToSongPath(PlayState.SONG.song)
					|| id == Paths.formatToSongPath(backend.Song.loadedSongName);
			case 'Stage': return script.id == PlayState.curStage;
			case 'Character':
				var play:PlayState = PlayState.instance;
				if(play == null) return false;
				for (entry in [{role: 'dad', char: play.dad}, {role: 'bf', char: play.boyfriend}, {role: 'gf', char: play.gf}])
					if(entry.char != null && characterId(entry.char.curCharacter) == script.id)
					{
						exposeCharacter(script.iris, entry.role);
						return true;
					}
		}
		return false;
	}

	static function run(script:{iris:Iris, id:String, base:String}, callback:String, args:Array<Dynamic>)
	{
		if(!script.iris.exists(callback)) return;
		try
		{
			var method:Dynamic = script.iris.interp.variables.get(callback);
			// completa os argumentos que o script declarou e não usamos
			if(method != null) Reflect.callMethod(null, method, args);
		}
		catch(e:Dynamic)
		{
			var key:String = '${script.id}.$callback';
			if(!failed.exists(key))
			{
				failed.set(key, true);
				error('$key: $e');
			}
		}
	}

	// false = o script cancelou a contagem para tocar um vídeo antes.
	// Só respeita o cancelamento se o vídeo abriu, para o jogo nunca ficar travado.
	public static function countdown():Bool
	{
		var play:PlayState = PlayState.instance;
		var folder:String = Paths.formatToSongPath(backend.Song.loadedSongName);
		if(PlayState.isStoryMode && dialogueSeen != folder && Mods.currentModDirectory != null
			&& Mods.currentModDirectory.length > 0)
		{
			var lines:Array<Dynamic> = substates.ModDialogueSubState.find(folder);
			if(lines != null)
			{
				dialogueSeen = folder;
				play.inCutscene = true;
				play.openSubState(new substates.ModDialogueSubState(lines, play.camOther, function() play.startCountdown()));
				return false;
			}
		}

		if(scripts.length < 1) return true;
		var event:Dynamic = {eventCanceled: false};
		var cancel = function() event.eventCanceled = true;
		event.cancel = cancel;
		event.cancelEvent = cancel;
		call('onCountdownStart', [event]);
		return !(event.eventCanceled && PlayState.instance.videoCutscene != null);
	}

	// acerto ou erro de nota; o script pode mudar quanto de vida ela dá ou tira
	public static function note(callback:String, note:objects.Note, opponent:Bool)
	{
		if(scripts.length < 1) return;
		var play:PlayState = PlayState.instance;
		var health:Float = callback == 'onNoteMiss' ? -note.missHealth : (opponent || note.isSustainNote ? 0 : note.hitHealth);
		var direction:Int = note.noteData;
		var event:Dynamic = {
			note: {kind: note.noteType, direction: direction, strumTime: note.strumTime, isSustainNote: note.isSustainNote,
				noteData: {kind: note.noteType, time: note.strumTime, getDirection: function() return direction,
					getMustHitNote: function() return !opponent}},
			healthChange: health, judgement: note.rating, comboCount: play.combo, eventCanceled: false
		};
		var cancel = function() event.eventCanceled = true;
		event.cancel = cancel;
		event.cancelEvent = cancel;

		for (script in scripts)
		{
			if(script.base == 'NoteKind')
			{
				if(sameKind(script.id, note.noteType)) run(script, callback, [event]);
			}
			else if(active(script)) run(script, callback, [event]);
		}
		if(event.eventCanceled && callback == 'onNoteMiss') event.healthChange = 0; // erro cancelado não tira vida
		if(event.healthChange != health) play.health += event.healthChange - health;
	}

	// o conversor troca símbolos proibidos em nomes de arquivo por '-'
	static function sameKind(kind:String, type:String):Bool
	{
		for (symbol in ['/', '\\', ':', '*', '?', '"', '<', '>', '|'])
			kind = StringTools.replace(kind, symbol, '-');
		return kind == type;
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
		// nomes do V-Slice usados por alguns mods
		iris.set('OptionsState', options.OptionsState, true);
		iris.set('VideoCutscene', {play: playVideo}, true);
		iris.set('GameOverSubState', new VGameOver(), true);
		iris.set('PauseSubState', {musicSuffix: ''}, true);
		iris.set('BlendMode', {ADD: openfl.display.BlendMode.ADD, MULTIPLY: openfl.display.BlendMode.MULTIPLY,
			SCREEN: openfl.display.BlendMode.SCREEN, NORMAL: openfl.display.BlendMode.NORMAL,
			OVERLAY: openfl.display.BlendMode.OVERLAY, SUBTRACT: openfl.display.BlendMode.SUBTRACT}, true);
		iris.set('Save', {instance: {modOptions: modOptions}}, true);
		iris.set('Preferences', {downscroll: backend.ClientPrefs.data.downScroll}, true);
		iris.set('FullScreenScaleMode', {gameNotchSize: {x: 0, y: 0}}, true);
		iris.set('IntervalShake', {shake: ignoreShake}, true);
		iris.set('FlxTweenManager', flixel.tweens.FlxTween.FlxTweenManager, true);
		iris.set('FlxTimerManager', flixel.util.FlxTimer.FlxTimerManager, true);
		iris.set('FlxTextBorderStyle', {OUTLINE: flixel.text.FlxText.FlxTextBorderStyle.OUTLINE,
			SHADOW: flixel.text.FlxText.FlxTextBorderStyle.SHADOW, NONE: flixel.text.FlxText.FlxTextBorderStyle.NONE}, true);
		iris.set('FlxKey', {NONE: -1, fromString: function(name:String):Int return flixel.input.keyboard.FlxKey.fromString(name)}, true);
		iris.set('FlxRect', flixel.math.FlxRect, true);
		iris.set('__onFrame', VFrames.add, true);
		#if (!flash && sys)
		iris.set('DropShadowShader', VDropShadow, true);
		#end
		iris.set('PlayStatePlaylist', {isStoryMode: PlayState.isStoryMode, playlistSongIds: PlayState.storyPlaylist}, true);
		iris.set('ModuleHandler', {getModule: getModule}, true);
		iris.set('CharacterDataParser', {fetchCharacter: fetchCharacter}, true);
		iris.set('CharacterType', {BF: 'bf', DAD: 'dad', GF: 'gf'}, true);
		iris.set('Paths', {image: image, getSparrowAtlas: sparrow, frag: frag, sound: sound, music: music, font: font, videos: videos}, true);
		iris.set('FlxColor', VColor, true);
		iris.set('FunkinSprite', VSprite, true);
		iris.set('FlxSprite', VSprite, true);
		iris.set('FlxG', flixel.FlxG, true);
		iris.set('FlxTween', flixel.tweens.FlxTween, true);
		iris.set('FlxTimer', VTimer, true);
		iris.set('FlxBackdrop', VBackdrop, true);
		iris.set('FunkinMemory', {cacheSound: ignore, cacheTexture: ignore}, true);
		iris.set('FunkinSound', {playOnce: playOnce}, true);
		#if (!flash && sys)
		iris.set('AdjustColorShader', VAdjustColor, true);
		#end
		iris.set('Conductor', {instance: new VConductor()}, true);
		iris.set('FlxEase', flixel.tweens.FlxEase, true);
		iris.set('FlxMath', VMath, true);
		iris.set('FlxText', VText, true);
		iris.set('FlxPoint', VPoint, true);
		#if (!flash && sys)
		iris.set('FlxRuntimeShader', flixel.addons.display.FlxRuntimeShader, true);
		#end
		iris.set('ShaderFilter', openfl.filters.ShaderFilter, true);
		iris.set('Assets', {getText: getText, exists: FileSystem.exists}, true);
	}

	static var modOptions:Map<String, Dynamic> = new Map();
	static function ignoreShake(target:Dynamic, ?duration:Float, ?interval:Float, ?x:Float, ?y:Float)
		flixel.FlxG.camera.shake(0.003, duration == null ? 0.3 : duration);

	static function image(key:String, ?library:String):Dynamic
		return Paths.image(key);

	static function sparrow(key:String, ?library:String):Dynamic
		return Paths.fileExists('images/$key.xml', TEXT) ? Paths.getSparrowAtlas(key) : null;

	static function sound(key:String, ?library:String):Dynamic return Paths.sound(key);
	static function music(key:String, ?library:String):Dynamic return Paths.music(key);
	static function font(key:String):String return Paths.font(key);
	static function ignore(key:Dynamic) {} // o Psych carrega quando precisar
	static function playOnce(asset:Dynamic, ?volume:Float)
		flixel.FlxG.sound.play(asset, volume == null ? 1 : volume);

	static function videos(key:String, ?library:String):String return key;

	static function playVideo(name:String)
		PlayState.instance.startVideo(name);

	static function frag(key:String):String
		return Paths.mods(Mods.currentModDirectory + '/shaders/$key.frag');

	static function getText(path:String):String
		return FileSystem.exists(path) ? File.getContent(path) : null;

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
			if(active(script)) run(script, callback, args);
	}

	// evento da música: chama o SongEvent que tem o mesmo nome
	public static function event(name:String, value1:String)
	{
		if(scripts.length < 1) return;
		var value:Dynamic = value1;
		try value = haxe.Json.parse(value1) catch(e:Dynamic) {}

		var getString = function(key:String):String
			return value == null || Reflect.field(value, key) == null ? null : Std.string(Reflect.field(value, key));
		call('onSongEvent', [{eventData: {eventKind: name, value: value, getString: getString}}]);

		for (script in scripts)
			if(script.base == 'SongEvent' && script.id == name && script.iris.exists('handleEvent'))
				run(script, 'handleEvent', [{value: value, eventKind: name}]);
	}

	public static function destroy()
	{
		if(scripts.length > 0) call('onDestroy', [{}]);
		for (script in scripts) script.iris.destroy();
		scripts = [];
		characters = [];
		failed = [];
		game = null;
	}

	static function error(message:String)
	{
		trace('[V-Slice] $message');
		PlayState.instance.addTextToDebug('[V-Slice] $message', flixel.util.FlxColor.RED);
	}
}
#end
