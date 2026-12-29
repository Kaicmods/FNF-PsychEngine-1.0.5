package backend;

import psychlua.VSliceTranspiler;

// Traduz os .hx de mods Codename para o HScript desta engine
class CodenameScripts
{
	#if sys
	public static function run(root:String, format:String->String)
	{
		for (file in list('$root/data/stages'))
			convert('$root/data/stages/$file', '$root/stages/$file', stageObjects('$root/data/stages/' + file.substr(0, file.length - 3) + '.xml'));
		for (pair in [['data/characters', 'characters'], ['data/notes', 'custom_notetypes'], ['data/events', 'custom_events'], ['songs', 'scripts']])
			for (file in list('$root/${pair[0]}'))
				convert('$root/${pair[0]}/$file', '$root/${pair[1]}/$file', []);

		if(!FileSystem.exists('$root/songs')) return;
		for (song in FileSystem.readDirectory('$root/songs'))
			for (file in list('$root/songs/$song/scripts'))
				convert('$root/songs/$song/scripts/$file', '$root/data/${format(song)}/$file', []);
	}

	static function list(folder:String):Array<String>
	{
		if(!FileSystem.exists(folder) || !FileSystem.isDirectory(folder)) return [];
		return [for (file in FileSystem.readDirectory(folder)) if(file.toLowerCase().endsWith('.hx')) file];
	}

	// nomes dos sprites do stage, que no Codename viram variáveis do script
	static function stageObjects(xmlPath:String):Array<String>
	{
		var names:Array<String> = [];
		if(!FileSystem.exists(xmlPath)) return names;
		var find:EReg = ~/<(sprite|spr|sparrow)\b[^>]*?\bname\s*=\s*"([A-Za-z_][A-Za-z0-9_]*)"/;
		var text:String = File.getContent(xmlPath);
		while(find.match(text))
		{
			names.push(find.matched(2));
			text = find.matchedRight();
		}
		return names;
	}

	static function convert(from:String, to:String, sprites:Array<String>)
	{
		if(FileSystem.exists(to)) return;
		try
		{
			var code:String = translate(File.getContent(from), sprites);
			var folder:String = to.substr(0, to.lastIndexOf('/'));
			if(!FileSystem.exists(folder)) FileSystem.createDirectory(folder);
			File.saveContent(to, code);
		}
		catch(e:Dynamic) trace('Codename script $from: $e');
	}

	@:access(psychlua.VSliceTranspiler)
	static function translate(source:String, sprites:Array<String>):String
	{
		var code:String = VSliceTranspiler.stripComments(source);
		code = ~/import\s+funkin\.[^;\n]*;?/g.replace(code, '');
		code = ~/\b((public|private|static|override)\s+)+(?=(var|function)\b)/g.replace(code, '');

		// guarda quais funções existem e se recebem argumento
		var found:Map<String, Bool> = [];
		for (name in ['create', 'postCreate', 'update', 'postUpdate', 'beatHit', 'stepHit', 'measureHit', 'onStartSong', 'onSongStart',
			'onSongEnd', 'onStartCountdown', 'onCountdown', 'onPlayerHit', 'onDadHit', 'onNoteHit', 'onPlayerMiss', 'onEvent', 'onGameOver'])
		{
			var header:EReg = new EReg('\\bfunction\\s+' + name + '\\s*\\(\\s*([^)]*)\\)', '');
			if(!header.match(code)) continue;
			var hasArg:Bool = header.matched(1).trim().length > 0;
			found.set(name, hasArg);
			code = new EReg('\\bfunction\\s+' + name + '\\s*\\(', 'g').replace(code, 'function __cne_$name(');
		}

		code = VSliceTranspiler.members(code);

		function call(name:String, arg:String):String
			return found.exists(name) ? '\t__cne_$name(' + (found.get(name) ? arg : '') + ');\n' : '';

		var out:StringBuf = new StringBuf();
		out.add('// traduzido do Codename pela engine\n');
		out.add(code);
		out.add('\n');

		function hook(psych:String, args:String, body:String)
			if(body.length > 0) out.add('function $psych($args) {\n$body}\n');

		var setup:String = '';
		for (name in sprites)
			if(new EReg('\\b' + name + '\\b', '').match(code)) setup += '\t$name = getVar("$name");\n';

		hook('onCreatePost', '', setup + call('create', '') + call('postCreate', ''));
		hook('onUpdate', 'elapsed', call('update', 'elapsed'));
		hook('onUpdatePost', 'elapsed', call('postUpdate', 'elapsed'));
		hook('onBeatHit', '', call('beatHit', 'curBeat'));
		hook('onStepHit', '', call('stepHit', 'curStep'));
		hook('onSectionHit', '', call('measureHit', 'curSection'));
		hook('onSongStart', '', call('onStartSong', '') + call('onSongStart', ''));
		hook('onEndSong', '', call('onSongEnd', 'null'));
		hook('onStartCountdown', '', call('onStartCountdown', '__event(null, boyfriend)'));
		hook('onCountdownTick', 'tick, counter', call('onCountdown', '{swagCounter: counter}'));
		hook('goodNoteHit', 'note', call('onPlayerHit', '__event(note, boyfriend)') + call('onNoteHit', '__event(note, boyfriend)'));
		hook('opponentNoteHit', 'note', call('onDadHit', '__event(note, dad)') + call('onNoteHit', '__event(note, dad)'));
		hook('noteMiss', 'note', call('onPlayerMiss', '__event(note, boyfriend)'));
		hook('onEvent', 'name, value1, value2', call('onEvent', '{event: {name: name, params: __params(value1, value2)}}'));
		hook('onGameOver', '', call('onGameOver', '__event(null, boyfriend)'));

		out.add('function __params(value1, value2) {\n'
			+ '\tif(value2 != "__cne") return [value1, value2];\n'
			+ '\tvar list = [];\n'
			+ '\tfor(part in value1.split("|")) {\n'
			+ '\t\tvar number = Std.parseFloat(part);\n'
			+ '\t\tif(part == "true" || part == "false") list.push(part == "true");\n'
			+ '\t\telse if(Math.isNaN(number)) list.push(part);\n'
			+ '\t\telse list.push(number);\n'
			+ '\t}\n\treturn list;\n}\n');
		out.add('function __event(note, character) {\n'
			+ '\treturn {note: note, character: character, noteType: note == null ? null : note.noteType,\n'
			+ '\t\tdirection: note == null ? 0 : note.noteData, cancel: function() {}, preventDefault: function() {}};\n}\n');
		return out.toString();
	}
	#end
}
