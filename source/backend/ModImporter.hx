package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
#end
import haxe.Json;

// Converte músicas de mods V-Slice e Codename para o formato do Psych.
// Só cria arquivos que ainda não existem; nada do mod original é alterado.
class ModImporter
{
	static var done:Map<String, Bool> = []; // cada mod é verificado uma vez por sessão
	public static var needsReload:Bool = false; // true se converteu algo (invalida cache do Freeplay)

	// resumo dos arquivos de origem (quantidade, data e tamanho)
	static function signature(root:String):String
	{
		#if sys
		var total:Int = 0;
		var newest:Float = 0;
		var size:Float = 0;
		function scan(path:String)
		{
			if(!FileSystem.exists(path)) return;
			if(FileSystem.isDirectory(path))
			{
				for (file in FileSystem.readDirectory(path)) scan('$path/$file');
				return;
			}
			var info = FileSystem.stat(path);
			total++;
			size += info.size;
			newest = Math.max(newest, info.mtime.getTime());
		}

		for (folder in ['data/songs', 'data/characters', 'data/stages', 'data/config', 'data/notes', 'data/events'])
			scan('$root/$folder');
		if(FileSystem.exists('$root/songs') && FileSystem.isDirectory('$root/songs'))
			for (song in FileSystem.readDirectory('$root/songs'))
			{
				scan('$root/songs/$song/charts');
				scan('$root/songs/$song/scripts');
				scan('$root/songs/$song/song');
			}
		scan('$root/_polymod_meta.json');

		return total == 0 ? null : '5|$total|$newest|$size';
		#else
		return null;
		#end
	}

	public static function run(modsPath:String, force:Bool = false)
	{
		#if sys
		if(force) done.clear();
		var converted:Array<{file:String, stamp:String}> = [];
		if(!FileSystem.exists(modsPath)) return;
		for (mod in FileSystem.readDirectory(modsPath))
		{
			var root:String = '$modsPath/$mod';
			if(!FileSystem.isDirectory(root) || done.exists(mod)) continue;
			done.set(mod, true); // mods novos entram mesmo com o jogo aberto
			unnest(root);

			// já convertido e nada mudou: não lê nem grava nada de novo
			var stamp:String = signature(root);
			if(stamp == null) continue; // não é V-Slice nem Codename
			var stampFile:String = '$root/.import_stamp';
			if(FileSystem.exists(stampFile) && File.getContent(stampFile) == stamp) continue;
			converted.push({file: stampFile, stamp: stamp});

			// V-Slice tem um conversor próprio
			if(VSliceImporter.isVSlice(root))
			{
				attempt(mod, function() pack(root, mod));
				attempt(mod, function() VSliceImporter.run(root, mod));
				continue;
			}

			// personagens e stages primeiro
			for (file in files('$root/data/characters'))
				attempt(file, function()
				{
					if(StringTools.endsWith(file, '.json')) vsliceCharacter(root, baseName(file));
					else if(StringTools.endsWith(file, '.xml')) codenameCharacter(root, baseName(file));
				});
			for (file in files('$root/data/stages'))
				attempt(file, function()
				{
					if(StringTools.endsWith(file, '.json')) vsliceStage(root, baseName(file));
					else if(StringTools.endsWith(file, '.xml')) codenameStage(root, baseName(file));
				});

			attempt(mod, function() pack(root, mod));

			var songs:Array<Array<Dynamic>> = [];
			var diffs:Array<String> = [];

			// V-Slice: data/songs/<id>/<id>-chart.json
			for (id in folders('$root/data/songs'))
				attempt(id, function() vslice(root, id, songs, diffs));

			// Codename: songs/<nome>/charts/<dificuldade>.json
			for (id in folders('$root/songs'))
				if(FileSystem.exists('$root/songs/$id/charts'))
					attempt(id, function() codename(root, id, songs, diffs));

			// scripts .hx do Codename
			if(FileSystem.exists('$root/data/characters') || FileSystem.exists('$root/songs'))
				attempt(mod, function() CodenameScripts.run(root, format));

			if(songs.length > 0) writeWeek(root, mod, songs, diffs);
		}

		for (item in converted)
			File.saveContent(item.file, item.stamp);
		if(converted.length > 0) needsReload = true;
		#end
	}

	#if sys
	// mod extraído dentro de outra pasta (mods/X/X/...): sobe os arquivos um nível
	static function unnest(root:String)
	{
		try
		{
			var inside:Array<String> = FileSystem.readDirectory(root);
			if(inside.length != 1) return;
			var inner:String = '$root/${inside[0]}';
			if(!FileSystem.isDirectory(inner) || !(FileSystem.exists('$inner/_polymod_meta.json') || FileSystem.exists('$inner/pack.json'))) return;

			var temp:String = '$root/.unnest';
			FileSystem.rename(inner, temp);
			for (file in FileSystem.readDirectory(temp))
				FileSystem.rename('$temp/$file', '$root/$file');
			FileSystem.deleteDirectory(temp);
		}
		catch(e:Dynamic)
			trace('ModImporter: não consegui mover $root: $e');
	}

	static function attempt(id:String, job:Void->Void)
	{
		try
		{
			job();
		}
		catch(e:Dynamic)
		{
			trace('ModImporter: falha em $id: $e');
		}
	}

	static function folders(path:String):Array<String>
	{
		if(!FileSystem.exists(path)) return [];
		return [for (name in FileSystem.readDirectory(path)) if(FileSystem.isDirectory('$path/$name')) name];
	}

	static function read(path:String):Dynamic
		return Json.parse(File.getContent(path));

	static function format(name:String):String
		return StringTools.replace(name, ' ', '-').toLowerCase();

	static function makeDir(path:String)
		if(!FileSystem.exists(path)) FileSystem.createDirectory(path);

	static function copy(from:String, to:String)
		if(FileSystem.exists(from) && !FileSystem.exists(to)) File.copy(from, to);

	static function addSong(songs:Array<Array<Dynamic>>, diffs:Array<String>, name:String, icon:String, found:Array<String>)
	{
		var entry:Array<Dynamic> = [name, icon, [146, 113, 253]];
		songs.push(entry);
		for (diff in found)
			if(diffs.indexOf(diff) < 0) diffs.push(diff);
	}

	// _polymod_meta.json (V-Slice) ou modpack.ini (Codename) -> pack.json
	static function pack(root:String, mod:String)
	{
		var name:String = mod;
		var description:String = '';
		var found:Bool = false;
		if(FileSystem.exists('$root/_polymod_meta.json'))
		{
			var meta:Dynamic = read('$root/_polymod_meta.json');
			name = or(meta.title, mod);
			description = or(meta.description, '');
			found = true;
		}
		else if(FileSystem.exists('$root/data/config/modpack.ini'))
		{
			for (line in File.getContent('$root/data/config/modpack.ini').split('\n'))
			{
				var at:Int = line.indexOf('=');
				if(at < 0) continue;
				var key:String = StringTools.trim(line.substr(0, at)).toLowerCase();
				var value:String = StringTools.replace(StringTools.trim(line.substr(at + 1)), '"', '');
				if(key == 'name') name = value;
				if(key == 'description') description = value;
			}
			found = true;
		}
		if(!found) return;

		if(!FileSystem.exists('$root/pack.json'))
			File.saveContent('$root/pack.json', Json.stringify({name: name, description: description,
				restart: false, runsGlobally: false, color: [146, 113, 253]}));
		icon('$root/_polymod_icon.png', '$root/pack.png');
	}

	static function icon(from:String, to:String)
	{
		if(!FileSystem.exists(from) || FileSystem.exists(to)) return;
		#if openfl
		var source = openfl.display.BitmapData.fromFile(from);
		var small = new openfl.display.BitmapData(150, 150, true, 0);
		var matrix = new openfl.geom.Matrix();
		matrix.scale(150 / source.width, 150 / source.height);
		small.draw(source, matrix, null, null, null, true);
		File.saveBytes(to, small.encode(small.rect, new openfl.display.PNGEncoderOptions()));
		#else
		File.copy(from, to);
		#end
	}

	static function or(value:Dynamic, fallback:Dynamic):Dynamic
		return value == null ? fallback : value;

	// tamanho do primeiro quadro (de preferência da animação parada)
	static function frameSize(xmlPath:String, prefix:String):Array<Float>
	{
		if(!FileSystem.exists(xmlPath)) return null;
		var content:String = File.getContent(xmlPath);
		if(content.charCodeAt(0) == 0xFEFF) content = content.substr(1);
		var chosen:Xml = null;
		for (node in Xml.parse(content).firstElement().elements())
		{
			if(chosen == null) chosen = node;
			if(prefix != null && node.get('name') != null && StringTools.startsWith(node.get('name'), prefix))
			{
				chosen = node;
				break;
			}
		}
		if(chosen == null) return null;
		var width:String = or(chosen.get('frameWidth'), chosen.get('width'));
		var height:String = or(chosen.get('frameHeight'), chosen.get('height'));
		return [Std.parseFloat(width), Std.parseFloat(height)];
	}

	static function stageName(id:String):String
	{
		var names:Map<String, String> = ['mainStage' => 'stage', 'spookyMansion' => 'spooky', 'phillyTrain' => 'philly',
			'limoRide' => 'limo', 'mallXmas' => 'mall', 'tankmanBattlefield' => 'tank'];
		if(id == null) return 'stage';
		return names.exists(id) ? names.get(id) : id;
	}

	static function vslice(root:String, id:String, songs:Array<Array<Dynamic>>, diffs:Array<String>)
	{
		var base:String = '$root/data/songs/$id';
		if(!FileSystem.exists('$base/$id-chart.json') || !FileSystem.exists('$base/$id-metadata.json')) return;

		var chart:Dynamic = read('$base/$id-chart.json');
		var meta:Dynamic = read('$base/$id-metadata.json');
		if(chart == null || meta == null) return;
		var play:Dynamic = meta.playData;
		if(play == null) play = {};
		var chars:Dynamic = play.characters;
		if(chars == null) chars = {player: 'bf', opponent: 'dad', girlfriend: 'gf'};
		var song:String = format(id);

		var bpms:Array<Array<Float>> = [];
		if(meta.timeChanges != null)
			for (c in (meta.timeChanges : Array<Dynamic>))
				if(c != null && c.bpm != null)
					bpms.push([num(c.t, 0), num(c.bpm, 100)]);
		if(bpms.length == 0) bpms = [[0, 100]];

		var focus:Array<Array<Float>> = [];
		if(chart.events != null)
			for (e in (chart.events : Array<Dynamic>))
				if(e != null && e.e == 'FocusCamera')
				{
					var who:Dynamic = e.v;
					if(who != null && !Std.isOfType(who, Int) && !Std.isOfType(who, Float))
						who = Reflect.field(who, 'char');
					if(who != null) focus.push([e.t, Std.parseInt(Std.string(who)) == 0 ? 1 : 0]);
				}

		var events:Array<Array<Dynamic>> = [];
		if(chart.events != null)
			for (e in (chart.events : Array<Dynamic>))
			{
				var v:Dynamic = e.v;
				var step:Float = bpms.length > 0 && bpms[0][1] > 0 ? 15 / bpms[0][1] : 0.1; // segundos por step
				switch((e.e : String))
				{
					case 'FocusCamera':
						var who:Dynamic = Std.isOfType(v, Int) ? v : Reflect.field(v, 'char');
						var index:Null<Int> = Std.parseInt(Std.string(who));
						var x:Float = Std.isOfType(v, Int) ? 0 : num(v.x, 0);
						var y:Float = Std.isOfType(v, Int) ? 0 : num(v.y, 0);
						if(index == -1) // ponto fixo do stage
							addEvent(root, events, e.t, 'Camera Follow Pos', Std.string(x), Std.string(y));
						else if(index != null && index >= 0 && index <= 2)
							addEvent(root, events, e.t, 'Focus Camera', ['boyfriend', 'dad', 'gf'][index], '');
					case 'ZoomCamera':
						var mode:String = v.mode == null ? 'stage' : v.mode;
						var time:Float = v.ease == 'INSTANT' ? 0 : num(v.duration, 4) * step;
						addEvent(root, events, e.t, 'Zoom Camera', mode + ':' + num(v.zoom, 1), Std.string(time));
					case 'PlayAnimation':
						var target:String = switch(Std.string(v.target))
						{
							case 'bf' | 'boyfriend': 'bf';
							case 'gf' | 'girlfriend': 'gf';
							default: 'dad';
						}
						addEvent(root, events, e.t, 'Play Animation', Std.string(v.anim), target);
					case 'ScrollSpeed':
						addEvent(root, events, e.t, 'Change Scroll Speed', Std.string(num(v.scroll, 1)), Std.string(num(v.duration, 4) * step));
					default: // eventos do próprio mod: mantém o nome para scripts Lua
						if(v != null && Reflect.hasField(v, 'v1')) // mods que vieram do Psych
							addEvent(root, events, e.t, e.e, Std.string(v.v1), v.v2 == null ? '' : Std.string(v.v2));
						else
							addEvent(root, events, e.t, e.e, v == null ? '' : Json.stringify(v), '');
				}
			}

		var found:Array<String> = chart.notes == null ? [] : Reflect.fields(chart.notes);
		for (diff in found)
		{
			var notes:Array<Array<Dynamic>> = [];
			var rawNotes:Array<Dynamic> = Reflect.field(chart.notes, diff);
			if(rawNotes == null) continue;
			for (n in rawNotes)
			{
				if(n == null || n.t == null || n.d == null) continue;
				var data:Int = Std.int(num(n.d, -1));
				// 0-3 player, 4-7 opponent (V-Slice padrão); ignora inválidas
				if(data < 0 || data > 7) continue;
				var length:Float = n.l == null ? 0 : num(n.l, 0);
				var kind:String = n.k == null ? '' : Std.string(n.k);
				notes.push([n.t, data, length, kind]);
			}
			var speed:Dynamic = chart.scrollSpeed == null ? null : Reflect.field(chart.scrollSpeed, diff);
			if(speed == null && chart.scrollSpeed != null) speed = Reflect.field(chart.scrollSpeed, 'default');

			writeChart(root, song, diff, notes, bpms, focus, events, {
				player1: chars.player, player2: chars.opponent, gfVersion: chars.girlfriend,
				stage: FileSystem.exists('$root/data/stages/${play.stage}.json') ? play.stage : stageName(play.stage), speed: speed == null ? 1.5 : speed
			});
		}

		if(chars.girlfriend == null || chars.girlfriend == '')
			script(root, 'data/$song', 'importado-sem-gf', "function onCreatePost()\n  setProperty('gf.visible', false)\nend\n");

		var audio:String = '$root/songs/$id';
		var target:String = '$root/songs/$song';
		if(FileSystem.exists(audio))
		{
			makeDir(target);
			// instrumentais e vozes (vários nomes que o V-Slice usa)
			for (name in ['Inst', 'Inst-Erect', 'Inst-Nightmare', 'inst'])
				copy('$audio/$name.ogg', '$target/Inst.ogg');
			copy('$audio/Voices.ogg', '$target/Voices.ogg');
			copy('$audio/Voices-${chars.player}.ogg', '$target/Voices-Player.ogg');
			copy('$audio/Voices-${chars.opponent}.ogg', '$target/Voices-Opponent.ogg');
			// alguns mods salvam como Voices-bf / Voices-dad em minúsculo
			if(chars.player != null) copy('$audio/Voices-${Std.string(chars.player).toLowerCase()}.ogg', '$target/Voices-Player.ogg');
			if(chars.opponent != null) copy('$audio/Voices-${Std.string(chars.opponent).toLowerCase()}.ogg', '$target/Voices-Opponent.ogg');
		}
		var display:String = meta.songName == null ? id : Std.string(meta.songName);
		addSong(songs, diffs, display, chars.opponent == null ? 'dad' : chars.opponent, found);
	}

	static function codename(root:String, id:String, songs:Array<Array<Dynamic>>, diffs:Array<String>)
	{
		var base:String = '$root/songs/$id';
		var meta:Dynamic = FileSystem.exists('$base/meta.json') ? read('$base/meta.json') : {};
		var song:String = format(id);
		var found:Array<String> = [];
		var icon:String = meta.icon == null ? 'face' : meta.icon;
		var playerVoice:String = null, opponentVoice:String = null;

		// Voices-<sufixo ou personagem>.ogg
		function findVoice(line:Dynamic):String
		{
			var names:Array<String> = [];
			if(line.vocalsSuffix != null && line.vocalsSuffix != '') names.push(line.vocalsSuffix);
			if(line.characters != null && line.characters[0] != null) names.push('-' + line.characters[0]);
			for (name in names)
				if(FileSystem.exists('$base/song/Voices$name.ogg')) return '$base/song/Voices$name.ogg';
			return null;
		}

		for (file in FileSystem.readDirectory('$base/charts'))
		{
			if(!StringTools.endsWith(file, '.json')) continue;
			var chart:Dynamic = read('$base/charts/$file');
			if(chart.strumLines == null) continue;

			var diff:String = file.substr(0, file.length - 5).toLowerCase();
			var types:Array<Dynamic> = chart.noteTypes == null ? [] : chart.noteTypes;
			var lines:Array<Dynamic> = chart.strumLines;
			var notes:Array<Array<Dynamic>> = [];
			var player1:String = 'bf', player2:String = 'dad', gf:String = 'gf';

			var keys:Int = 0;
			for (line in lines)
				if(line.type == 0 || line.type == 1) keys = Std.int(Math.max(keys, num(line.keyCount, 4)));
			keys = Std.int(Math.max(1, Math.min(9, keys == 0 ? 4 : keys)));

			for (line in lines)
			{
				var side:Int = line.type;
				var who:String = line.characters == null ? null : line.characters[0];
				if(who != null)
				{
					if(side == 0) player2 = who;
					else if(side == 1) player1 = who;
					else gf = who;
				}
				if(side != 0 && side != 1) continue;
				if(side == 1 && playerVoice == null) playerVoice = findVoice(line);
				else if(side == 0 && opponentVoice == null) opponentVoice = findVoice(line);

				for (n in (line.notes : Array<Dynamic>))
				{
					var column:Int = n.id;
					if(column < 0 || column >= keys) continue;
					var type:Int = n.type == null ? 0 : n.type;
					var kind:String = type > 0 && type <= types.length ? types[type - 1] : '';
					var length:Float = n.sLen == null ? 0 : n.sLen;
					var note:Array<Dynamic> = [n.time, side == 1 ? column : column + keys, length, kind];
					notes.push(note);
				}
			}

			var bpm:Float = meta.bpm == null ? 100 : meta.bpm;
			var bpms:Array<Array<Float>> = [[0, bpm]];
			var focus:Array<Array<Float>> = [];
			var events:Array<Array<Dynamic>> = [];
			if(chart.events != null)
				for (e in (chart.events : Array<Dynamic>))
				{
					var params:Array<Dynamic> = e.params == null ? [] : e.params;
					switch((e.name : String))
					{
						case 'Camera Movement':
							var line:Dynamic = lines[Std.int(num(params[0], 0))];
							if(line != null)
								addEvent(root, events, e.time, 'Focus Camera', line.type == 1 ? 'boyfriend' : (line.type == 0 ? 'dad' : 'gf'), '');
						case 'Play Animation':
							var line:Dynamic = lines[Std.int(num(params[0], 0))];
							var target:String = line != null && line.type == 1 ? 'bf' : (line != null && line.type == 2 ? 'gf' : 'dad');
							addEvent(root, events, e.time, 'Play Animation', Std.string(params[1]), target);
						case 'Add Camera Zoom':
							var hud:Bool = params[1] == 'camHUD';
							addEvent(root, events, e.time, 'Add Camera Zoom', hud ? '0' : Std.string(params[0]), hud ? Std.string(params[0]) : '0');
						case 'BPM Change' | 'Time Signature Change':
						case 'Continuous BPM Change':
							bpms.push([e.time, num(params[0], bpm)]);
						case 'Camera Position' | 'Camera Zoom' | 'Camera Flash' | 'Camera Bop' | 'Camera Modulo Change'
							| 'Scroll Speed Change' | 'HScript Call':
							builtin(root, events, e.time, e.name, params.join('|'));
						case 'Alt Animation Toggle' | 'Character Change':
							// troca o índice da strumline pelo personagem
							var at:Int = e.name == 'Character Change' ? 0 : 2;
							var line:Dynamic = lines[Std.int(num(params[at], 0))];
							var values:Array<Dynamic> = params.copy();
							values[at] = line != null && line.type == 1 ? 'boyfriend' : (line != null && line.type == 2 ? 'gf' : 'dad');
							if(e.name == 'Character Change')
								addEvent(root, events, e.time, 'Change Character', values[0], Std.string(params[2]));
							else builtin(root, events, e.time, e.name, values.join('|'));
						default:
							// evento do mod: todos os parâmetros vão juntos para o script .hx
							addEvent(root, events, e.time, e.name, params.join('|'), '__cne');
					}
					if(e.name == 'BPM Change') bpms.push([e.time, e.params[0]]);
					else if(e.name == 'Camera Movement')
					{
						var index:Int = e.params[0];
						if(index >= 0 && index < lines.length) focus.push([e.time, lines[index].type == 1 ? 1 : 0]);
					}
				}

			writeChart(root, song, diff, notes, bpms, focus, events, {
				player1: player1, player2: player2, gfVersion: gf,
				stage: chart.stage == null ? 'stage' : chart.stage,
				speed: chart.scrollSpeed == null ? 1.5 : chart.scrollSpeed,
				keys: keys
			});
			found.push(diff);
		}
		if(found.length == 0) return;

		var target:String = '$root/songs/$song';
		makeDir(target);
		copy('$base/song/Inst.ogg', '$target/Inst.ogg');
		copy('$base/song/Voices.ogg', '$target/Voices.ogg');
		if(playerVoice != null) copy(playerVoice, '$target/Voices-Player.ogg');
		if(opponentVoice != null) copy(opponentVoice, '$target/Voices-Opponent.ogg');
		addSong(songs, diffs, song, icon, found);
	}

	static function sorted(events:Array<Array<Dynamic>>):Array<Array<Dynamic>>
	{
		var copy:Array<Array<Dynamic>> = events.copy();
		copy.sort(function(a, b) return Reflect.compare((a[0] : Float), (b[0] : Float)));
		return copy;
	}

	static function script(root:String, folder:String, name:String, code:String)
	{
		makeDirs('$root/$folder');
		if(!FileSystem.exists('$root/$folder/$name.lua')) File.saveContent('$root/$folder/$name.lua', code);
	}

	// evento nativo do Codename: vira um script Lua com o prefixo CNE
	static function builtin(root:String, events:Array<Array<Dynamic>>, time:Float, name:String, params:String)
	{
		addEvent(root, events, time, 'CNE ' + name, params, '');
		var body:String = CodenameEvents.body(name);
		script(root, 'custom_events', 'CNE ' + name, CodenameEvents.header(name) + body);
	}

	static function addEvent(root:String, events:Array<Array<Dynamic>>, time:Float, name:String, value1:String, value2:String)
	{
		var list:Array<Array<String>> = [[name, value1, value2]];
		var event:Array<Dynamic> = [time, list];
		events.push(event);

		if(name == 'Screen Flash' || name == 'Camera Fade')
			script(root, 'custom_events', name, "function onEvent(name, value1, value2)\n"
				+ "  if name == '" + name + "' then " + (name == 'Screen Flash' ? 'cameraFlash' : 'cameraFade')
				+ "('camGame', value2, tonumber(value1) or 0.5, true) end\nend\n");

		if(name == 'Focus Camera')
			script(root, 'custom_events', name, "function onEvent(name, value1, value2)\n"
				+ "  if name == 'Focus Camera' then triggerEvent('Camera Follow Pos', '', '') cameraSetTarget(value1) end\nend\n");
		else if(name == 'Zoom Camera')
			script(root, 'custom_events', name, "local base = nil\n"
				+ "function onEvent(name, value1, value2)\n"
				+ "  if name ~= 'Zoom Camera' then return end\n"
				+ "  if base == nil then base = getProperty('defaultCamZoom') end\n"
				+ "  local mode, zoom = string.match(value1, '(%a+):([%d%.]+)')\n"
				+ "  zoom = tonumber(zoom) or 1\n"
				+ "  if mode == 'stage' then zoom = zoom * base end\n"
				+ "  local time = tonumber(value2) or 0\n"
				+ "  setProperty('defaultCamZoom', zoom)\n"
				+ "  if time > 0 then doTweenZoom('importZoom', 'camGame', zoom, time, 'sineInOut')\n"
				+ "  else setProperty('camGame.zoom', zoom) end\n"
				+ "end\n");
	}

	// nomes de notas especiais para os do Psych; os do mod ganham um script próprio
	static function noteType(root:String, kind:String):String
	{
		if(kind == null || kind == '') return '';
		switch(kind.toLowerCase())
		{
			case 'hurt' | 'hurt note' | 'hurtnote': return 'Hurt Note';
			case 'noanim' | 'no animation' | 'no_animation' | 'nonanim': return 'No Animation';
			case 'alt' | 'alt anim' | 'alt animation' | 'altanim': return 'Alt Animation';
			case 'gf' | 'gf sing' | 'gfsing' | 'girlfriend': return 'GF Sing';
			case 'hey' | 'hey!': return 'Hey!';
			case 'pixel' | 'pixel note': return ''; // skin, não type
		}

		var name:String = kind;
		for (symbol in ['/', '\\', ':', '*', '?', '"', '<', '>', '|'])
			name = StringTools.replace(name, symbol, '-');

		var texture:String = null;
		for (path in ['notes/$name', 'noteSkins/$name', name, 'NOTE_$name'])
			for (folder in ['images', 'shared/images'])
				if(texture == null && FileSystem.exists('$root/$folder/$path.png') && FileSystem.exists('$root/$folder/$path.xml'))
					texture = image(root, path, null);

		var colors:Array<String> = ['FFD500', 'FF3030', '7C5CFF', '00E5FF', 'FF7A00', '12FA05'];
		var sum:Int = 0;
		for (i in 0...name.length) sum += name.charCodeAt(i);
		var change:String = texture != null ? "setPropertyFromGroup('unspawnNotes', i, 'texture', '" + texture + "')"
			: "setPropertyFromGroup('unspawnNotes', i, 'rgbShader.r', getColorFromHex('" + colors[sum % colors.length] + "'))";

		script(root, 'custom_notetypes', name, "-- criado pelo importador: edite para dar o efeito da nota\n"
			+ "function onCreatePost()\n"
			+ "  for i = 0, getProperty('unspawnNotes.length') - 1 do\n"
			+ "    if getPropertyFromGroup('unspawnNotes', i, 'noteType') == [[" + name + "]] then\n"
			+ "      " + change + "\n"
			+ "    end\n  end\nend\n");
		return name;
	}

	static function writeChart(root:String, song:String, diff:String, notes:Array<Array<Dynamic>>,
		bpms:Array<Array<Float>>, focus:Array<Array<Float>>, events:Array<Array<Dynamic>>, info:Dynamic)
	{
		var folder:String = '$root/data/$song';
		var path:String = '$folder/$song${diff == 'normal' ? '' : '-' + diff}.json';
		if(FileSystem.exists(path)) return;

		notes.sort(function(a, b) return Reflect.compare((a[0] : Float), (b[0] : Float)));
		bpms.sort(function(a, b) return Reflect.compare(a[0], b[0]));
		focus.sort(function(a, b) return Reflect.compare(a[0], b[0]));

		for (note in notes) note[3] = noteType(root, note[3]);

		var sections:Array<Dynamic> = [];
		var time:Float = 0;
		var bpm:Float = bpms.length > 0 ? bpms[0][1] : 100;
		if(bpm <= 0) bpm = 100;
		var last:Float = notes.length > 0 ? notes[notes.length - 1][0] : 0;
		var noteIndex:Int = 0;
		var bpmIndex:Int = 0;
		var focusIndex:Int = 0;
		var mustHit:Bool = false;

		while(time <= last || sections.length == 0)
		{
			var changed:Bool = false;
			while(bpmIndex < bpms.length && bpms[bpmIndex][0] <= time + 10)
			{
				var next:Float = bpms[bpmIndex++][1];
				if(next > 0 && next != bpm)
				{
					bpm = next;
					changed = true;
				}
			}
			var end:Float = time + 240000 / bpm;
			while(focusIndex < focus.length && focus[focusIndex][0] < time + 120000 / bpm)
				mustHit = focus[focusIndex++][1] == 1;

			var inside:Array<Dynamic> = [];
			while(noteIndex < notes.length && (notes[noteIndex][0] : Float) < end - 1)
				inside.push(notes[noteIndex++]);

			sections.push({sectionNotes: inside, mustHitSection: mustHit, sectionBeats: 4, bpm: bpm, changeBPM: changed});
			time = end;
		}

		makeDir('$root/data');
		makeDir(folder);
		var data:Dynamic = {
			format: 'psych_v1', song: song, notes: sections, events: sorted(events), needsVoices: true, offset: 0,
			bpm: bpms.length > 0 ? bpms[0][1] : 100, speed: info.speed,
			player1: info.player1, player2: info.player2, gfVersion: info.gfVersion, stage: info.stage
		};
		if(info.keys != null && info.keys != 4) data.keys = info.keys;
		File.saveContent(path, Json.stringify(data));
	}

	static function writeWeek(root:String, mod:String, songs:Array<Array<Dynamic>>, diffs:Array<String>)
	{
		var path:String = '$root/weeks/imported-${format(mod)}.json';
		if(FileSystem.exists(path)) return;

		var order:Array<String> = ['easy', 'normal', 'hard'];
		diffs.sort(function(a, b)
		{
			var x:Int = order.indexOf(a), y:Int = order.indexOf(b);
			return (x < 0 ? 9 : x) - (y < 0 ? 9 : y);
		});

		makeDir('$root/weeks');
		File.saveContent(path, Json.stringify({
			songs: songs, weekCharacters: ['', 'bf', 'gf'], weekBackground: 'stage', weekBefore: '', storyName: '',
			weekName: mod, freeplayColor: [146, 113, 253], startUnlocked: true, hiddenUntilUnlocked: false,
			hideStoryMode: true, hideFreeplay: false,
			difficulties: [for (d in diffs) d.charAt(0).toUpperCase() + d.substr(1)].join(', ')
		}));
	}

	static function files(path:String):Array<String>
		return FileSystem.exists(path) ? FileSystem.readDirectory(path) : [];

	static function baseName(file:String):String
		return file.substr(0, file.lastIndexOf('.'));

	static function num(value:Dynamic, fallback:Float):Float
	{
		if(value == null) return fallback;
		var result:Float = Std.parseFloat(Std.string(value));
		return Math.isNaN(result) ? fallback : result;
	}

	static function pair(value:Dynamic, x:Float, y:Float):Array<Float>
	{
		if(value == null) return [x, y];
		if(Std.isOfType(value, Array)) return [num(value[0], x), num(value[1], y)];
		return [num(value, x), num(value, y)];
	}

	static function makeDirs(path:String)
	{
		var current:String = '';
		for (part in path.split('/'))
		{
			current += (current == '' ? '' : '/') + part;
			makeDir(current);
		}
	}

	static function copyFolder(from:String, to:String)
	{
		makeDirs(to);
		for (name in FileSystem.readDirectory(from))
		{
			if(FileSystem.isDirectory('$from/$name')) copyFolder('$from/$name', '$to/$name');
			else copy('$from/$name', '$to/$name');
		}
	}

	// traz a imagem (e o XML) para mods/<mod>/images e devolve o nome usado pelo Psych
	static function image(root:String, asset:String, library:String):String
	{
		var parts:Array<String> = asset.split(':');
		var name:String = parts[parts.length - 1];
		var places:Array<String> = ['images', 'shared/images'];
		if(parts.length > 1) places.push('${parts[0]}/images');
		if(library != null && library.length > 0) places.push('$library/images');

		for (place in places)
		{
			var source:String = '$root/$place/$name';
			var isFolder:Bool = FileSystem.exists(source) && FileSystem.isDirectory(source);
			if(!isFolder && !FileSystem.exists('$source.png')) continue;
			if(place == 'images') break;

			var target:String = '$root/images/$name';
			var slash:Int = target.lastIndexOf('/');
			makeDirs(target.substr(0, slash));
			if(isFolder) copyFolder(source, target);
			for (ext in ['.png', '.xml', '.txt'])
				copy(source + ext, target + ext);
			break;
		}
		return name;
	}

	static function save(folder:String, name:String, data:Dynamic)
	{
		makeDirs(folder);
		if(!FileSystem.exists('$folder/$name.json'))
			File.saveContent('$folder/$name.json', Json.stringify(data));
	}

	static function saveCharacter(root:String, id:String, anims:Array<Dynamic>, image:String, scale:Float, flip:Bool,
		position:Array<Float>, camera:Array<Float>, icon:String, sing:Float, pixel:Bool, color:Array<Int>)
	{
		save('$root/characters', id, {
			animations: anims, image: image, scale: scale, flip_x: flip, position: position, camera_position: camera,
			healthicon: icon, sing_duration: sing, no_antialiasing: pixel, healthbar_colors: color, vocals_file: ''
		});
	}

	static function vsliceCharacter(root:String, id:String)
	{
		if(FileSystem.exists('$root/characters/$id.json')) return;
		var data:Dynamic = read('$root/data/characters/$id.json');
		if(data.assetPath == null || data.animations == null) return;

		var render:String = data.renderType == null ? 'sparrow' : Std.string(data.renderType).toLowerCase();
		var isAtlas:Bool = render == 'animateatlas' || render == 'atlas' || render == 'textureatlas' || render == 'flxanimate';
		var isMulti:Bool = render == 'multisparrow' || render == 'multi';

		// copia asset principal (pasta de atlas OU png/xml)
		var images:Array<String> = [image(root, data.assetPath, null)];
		var anims:Array<Dynamic> = [];
		for (anim in (data.animations : Array<Dynamic>))
		{
			if(anim == null) continue;
			// multisparrow / animações com sheet próprio
			if(anim.assetPath != null)
			{
				var extra:String = image(root, anim.assetPath, null);
				if(extra != null && images.indexOf(extra) < 0) images.push(extra);
			}
			var indices:Array<Int> = [];
			if(anim.frameIndices != null)
			{
				for (idx in (anim.frameIndices : Array<Dynamic>))
					indices.push(Std.int(num(idx, 0)));
			}
			var prefix:String = anim.prefix != null ? Std.string(anim.prefix) : (anim.name != null ? Std.string(anim.name) : '');
			// Animate Atlas usa o nome do símbolo; se não tiver prefix, cai no name
			if(isAtlas && (prefix == null || prefix.length == 0) && anim.name != null)
				prefix = Std.string(anim.name);
			anims.push({
				anim: anim.name,
				name: prefix,
				fps: Std.int(num(anim.frameRate, 24)),
				loop: anim.looped == true,
				indices: indices,
				offsets: pair(anim.offsets, 0, 0)
			});
		}

		var scale:Float = num(data.scale, 1);
		var position:Array<Float> = pair(data.offsets, 0, 0);

		// só calcula offset por frame se for sparrow/packer (tem XML)
		if(!isAtlas)
		{
			var idle:String = null;
			for (entry in (data.animations : Array<Dynamic>))
				if(entry != null && (entry.name == 'idle' || entry.name == 'danceLeft'))
					idle = entry.prefix != null ? entry.prefix : entry.name;
			var size:Array<Float> = frameSize('$root/images/${images[0]}.xml', idle);
			if(size != null)
			{
				// V-Slice ancora nos pés; Psych no topo-esquerdo
				var base:Array<Float> = id.indexOf('gf') == 0 ? [351.5, 657] : (data.flipX == true ? [219.5, 785] : [235, 785]);
				position = [position[0] + base[0] - size[0] / 2, position[1] + base[1] - size[1] * (scale + 1) / 2];
			}
		}

		var iconId:String = id;
		if(data.healthIcon != null && data.healthIcon.id != null) iconId = data.healthIcon.id;
		image(root, 'icons/icon-' + iconId, null);
		// tira o "icon-" se o V-Slice já salvou só o id
		image(root, 'icons/' + iconId, null);

		var colors:Array<Int> = [161, 161, 161];
		if(data.healthIcon != null && data.healthIcon.colors != null)
		{
			var raw:Array<Dynamic> = data.healthIcon.colors;
			if(raw.length >= 3) colors = [Std.int(num(raw[0], 161)), Std.int(num(raw[1], 161)), Std.int(num(raw[2], 161))];
		}

		// Psych detecta atlas sozinho se images/<path>/Animation.json existir
		saveCharacter(root, id, anims, images.join(','), scale, data.flipX == true,
			position, flipX(pair(data.cameraOffsets, 0, 0), data.flipX == true),
			iconId, num(data.singTime, 4), data.isPixel == true, colors);
	}

	static function codenameCharacter(root:String, id:String)
	{
		if(FileSystem.exists('$root/characters/$id.json')) return;
		var xml:Xml = Xml.parse(File.getContent('$root/data/characters/$id.xml')).firstElement();

		var anims:Array<Dynamic> = [];
		for (node in xml.elementsNamed('anim'))
		{
			var indices:Array<Int> = [];
			if(node.get('indices') != null)
				for (part in node.get('indices').split(','))
				{
					var range:Array<String> = part.split('..');
					var from:Int = Std.int(num(range[0], 0));
					var to:Int = Std.int(num(range[range.length - 1], from));
					for (i in from...to + 1) indices.push(i);
				}
			anims.push({anim: node.get('name'), name: node.get('anim'), fps: Std.int(num(node.get('fps'), 24)),
				loop: node.get('loop') == 'true', indices: indices, offsets: [num(node.get('x'), 0), num(node.get('y'), 0)]});
		}

		var color:Array<Int> = [161, 161, 161];
		var hex:String = xml.get('color');
		if(hex != null)
		{
			var value:Null<Int> = Std.parseInt('0x' + hex.substr(hex.length - 6));
			if(value != null) color = [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];
		}
		var sprite:String = xml.get('sprite') == null ? id : xml.get('sprite');
		saveCharacter(root, id, anims, image(root, 'characters/$sprite', null), num(xml.get('scale'), 1), xml.get('flipX') == 'true',
			[num(xml.get('x'), 0), num(xml.get('y'), 0)], flipX([num(xml.get('camx'), 0), num(xml.get('camy'), 0)], xml.get('flipX') == 'true'),
			xml.get('icon') == null ? id : xml.get('icon'), num(xml.get('holdTime'), 4), xml.get('antialiasing') == 'false', color);
	}

	static function prop(name:String, asset:String, x:Float, y:Float, scale:Array<Float>, scroll:Array<Float>,
		alpha:Float, flip:Bool, anims:Array<Dynamic>):Dynamic
	{
		var solid:Bool = StringTools.startsWith(asset, '#');
		return {type: solid ? 'square' : (anims.length > 0 ? 'animatedSprite' : 'sprite'), name: name, image: solid ? '' : asset,
			x: x, y: y, scale: scale, scroll: scroll, alpha: alpha, angle: 0, color: solid ? asset.substr(asset.length - 6) : 'FFFFFF',
			filters: 3, antialiasing: true, flipX: flip, flipY: false, animations: anims,
			firstAnimation: anims.length > 0 ? anims[0].anim : null};
	}

	// o Psych inverte o X da câmera no lado do jogador
	static function flipX(point:Array<Float>, player:Bool):Array<Float>
		return player ? [-point[0], point[1]] : point;

	static function saveStage(root:String, id:String, zoom:Float, pixel:Bool, bf:Array<Float>, gf:Array<Float>,
		dad:Array<Float>, objects:Array<Dynamic>, ?cameras:Array<Array<Float>>)
	{
		save('$root/stages', id, {
			directory: '', defaultZoom: zoom, isPixelStage: pixel, boyfriend: bf, girlfriend: gf, opponent: dad,
			hide_girlfriend: false, camera_boyfriend: cameras == null ? [0.0, 0.0] : cameras[0], camera_opponent: cameras == null ? [0.0, 0.0] : cameras[1],
			camera_girlfriend: cameras == null ? [0.0, 0.0] : cameras[2],
			camera_speed: 1, objects: objects
		});
	}

	static function vsliceStage(root:String, id:String)
	{
		if(FileSystem.exists('$root/stages/$id.json')) return;
		var data:Dynamic = read('$root/data/stages/$id.json');
		var layers:Array<{z:Float, order:Int, object:Dynamic}> = [];
		var pixel:Bool = false;

		var props:Array<Dynamic> = data.props == null ? [] : data.props;
		for (p in props)
		{
			var anims:Array<Dynamic> = [];
			if(p.animations != null)
				for (anim in (p.animations : Array<Dynamic>))
				{
					var first:Bool = anim.name == p.startingAnimation;
					var entry:Dynamic = {anim: anim.name, name: anim.prefix, fps: Std.int(num(anim.frameRate, 24)),
						loop: anim.looped == true, indices: anim.frameIndices == null ? [] : anim.frameIndices, offsets: pair(anim.offsets, 0, 0)};
					if(first) anims.unshift(entry);
					else anims.push(entry);
				}
			var asset:String = p.assetPath;
			if(asset == null) continue;
			if(!StringTools.startsWith(asset, '#')) asset = image(root, asset, data.directory);
			if(p.isPixel == true) pixel = true;

			var position:Array<Float> = pair(p.position, 0, 0);
			var object:Dynamic = prop(p.name, asset, position[0], position[1], pair(p.scale, 1, 1), pair(p.scroll, 1, 1),
				num(p.alpha, 1), p.flipX == true, anims);
			if(p.isPixel == true) object.antialiasing = false;
			object.angle = num(p.angle, 0);
			layers.push({z: num(p.zIndex, 0), order: layers.length, object: object});
		}

		// V-Slice guarda a posição dos pés; usamos a diferença em relação ao stage principal
		var chars:Dynamic = data.characters == null ? {} : data.characters;
		function place(key:String, type:String, vx:Float, vy:Float, px:Float, py:Float, z:Float):Array<Float>
		{
			var info:Dynamic = Reflect.field(chars, key);
			var position:Array<Float> = pair(info == null ? null : info.position, vx, vy);
			layers.push({z: info == null ? z : num(info.zIndex, z), order: layers.length, object: {type: type}});
			return [px + position[0] - vx, py + position[1] - vy];
		}
		var gf:Array<Float> = place('gf', 'gf', 751.5, 787, 400, 130, 100);
		var dad:Array<Float> = place('dad', 'dad', 335, 885, 100, 100, 200);
		var bf:Array<Float> = place('bf', 'boyfriend', 989.5, 885, 770, 100, 300);

		layers.sort(function(a, b) return a.z == b.z ? a.order - b.order : Reflect.compare(a.z, b.z));
		function camera(key:String, x:Float, y:Float):Array<Float>
		{
			var info:Dynamic = Reflect.field(chars, key);
			var point:Array<Float> = pair(info == null ? null : info.cameraOffsets, x, y);
			return [point[0] - x, point[1] - y];
		}
		saveStage(root, id, num(data.cameraZoom, 1), pixel, bf, gf, dad, [for (layer in layers) layer.object],
			[camera('bf', -100, -100), camera('dad', 150, -100), camera('gf', 0, 0)]);
	}

	static function codenameStage(root:String, id:String)
	{
		if(FileSystem.exists('$root/stages/$id.json')) return;
		var xml:Xml = Xml.parse(File.getContent('$root/data/stages/$id.xml')).firstElement();
		var folder:String = xml.get('folder') == null ? '' : xml.get('folder');
		var objects:Array<Dynamic> = [];
		var positions:Map<String, Array<Float>> = ['boyfriend' => [770, 100], 'gf' => [400, 130], 'dad' => [100, 100]];
		var placed:Array<String> = [];
		var types:Map<String, String> = ['boyfriend' => 'boyfriend', 'bf' => 'boyfriend', 'girlfriend' => 'gf', 'gf' => 'gf', 'dad' => 'dad', 'opponent' => 'dad'];

		function walk(parent:Xml)
		{
			for (node in parent.elements())
			{
				var tag:String = node.nodeName;
				if(types.exists(tag))
				{
					var type:String = types.get(tag);
					var normal:Array<Float> = positions.get(type);
					positions.set(type, [num(node.get('x'), normal[0]), num(node.get('y'), normal[1])]);
					objects.push({type: type});
					placed.push(type);
				}
				else if(tag == 'sprite' || tag == 'spr' || tag == 'sparrow')
				{
					var sprite:String = node.get('sprite') == null ? node.get('name') : node.get('sprite');
					if(sprite == null) continue;
					var anims:Array<Dynamic> = [];
					for (anim in node.elementsNamed('anim'))
						anims.push({anim: anim.get('name'), name: anim.get('anim'), fps: Std.int(num(anim.get('fps'), 24)),
							loop: anim.get('loop') != 'false', indices: [], offsets: [num(anim.get('x'), 0), num(anim.get('y'), 0)]});

					var scale:Float = num(node.get('scale'), 1);
					var scroll:Float = num(node.get('scroll'), 1);
					objects.push(prop(node.get('name'), image(root, folder + sprite, null), num(node.get('x'), 0), num(node.get('y'), 0),
						[num(node.get('scalex'), scale), num(node.get('scaley'), scale)],
						[num(node.get('scrollx'), scroll), num(node.get('scrolly'), scroll)],
						num(node.get('alpha'), 1), node.get('flipX') == 'true', anims));
				}
				else walk(node);
			}
		}
		walk(xml);

		for (type in ['gf', 'dad', 'boyfriend'])
			if(placed.indexOf(type) < 0) objects.push({type: type});
		saveStage(root, id, num(xml.get('zoom'), 1), false, positions.get('boyfriend'), positions.get('gf'), positions.get('dad'), objects);
	}
	#end
}
