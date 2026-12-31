// Coloque em: source/codename/CodenameImporter.hx
package codename;

#if sys
import haxe.Json;
import haxe.ds.ArraySort;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

using StringTools;

typedef CodenameSong =
{
	id:String,
	name:String,
	icon:String,
	color:Array<Int>,
	diffs:Array<String>
}

/**
 * Converte mods da Codename Engine para o formato do Psych 1.0 ao abrir o jogo.
 * AVISO: só suporta charts de 4 teclas. Mais ou menos que 4 não converte corretamente.
 * Cria os arquivos dentro da própria pasta do mod e NUNCA sobrescreve nada.
 * Para reconverter, apague o que foi gerado (characters/, stages/, weeks/, data/<musica>/).
 */
class CodenameImporter
{
	static var modDir:String;
	static var modId:String;
	static var warnings:Array<String>;

	static final FLASH_LUA:String = "function onEvent(name, v1, v2)
	if name ~= 'CNE Flash' then return end
	local secs, color = v1:match('([^,]+),([^,]+)')
	cameraFlash(v2, color, tonumber(secs), true)
end
";

	static final ZOOM_LUA:String = "local base = 1
function onCreatePost()
	base = getProperty('defaultCamZoom')
end
function onEvent(name, v1, v2)
	if name ~= 'CNE Zoom' then return end
	local zoom, secs, mode = v1:match('([^,]+),([^,]+),([^,]+)')
	zoom, secs = tonumber(zoom), tonumber(secs)
	if v2 == 'camHUD' then
		setProperty('camHUD.zoom', zoom)
		return
	end
	if mode == 'stage' then zoom = zoom * base end
	if mode == 'mult' then zoom = zoom * getProperty('defaultCamZoom') end
	if secs > 0 then
		startTween('cneZoomBase', 'this', {defaultCamZoom = zoom}, secs, {ease = 'sineInOut'})
		doTweenZoom('cneZoomCam', 'camGame', zoom, secs, 'sineInOut')
	else
		setProperty('defaultCamZoom', zoom)
		setProperty('camGame.zoom', zoom)
	end
end
";

	public static function importAll(modsRoot:String):Void
	{
		var root = Path.removeTrailingSlashes(modsRoot);
		for (folder in list(root))
		{
			modDir = '$root/$folder';
			if (!isDir(modDir) || !isCodenameMod()) continue;
			modId = format(folder);
			warnings = [];
			importMod(folder);
		}
	}

	static function isCodenameMod():Bool
	{
		if (FileSystem.exists('$modDir/_polymod_meta.json')) return false; // V-Slice
		if (FileSystem.exists('$modDir/data/config/modpack.ini')) return true;
		for (song in list('$modDir/songs'))
			if (isDir('$modDir/songs/$song/charts')) return true;
		for (sub in ['data/characters', 'data/stages'])
			for (file in list('$modDir/$sub'))
				if (isExt(file, 'xml')) return true;
		return false;
	}

	static function importMod(folder:String):Void
	{
		safe('pack.json', function() importPack(folder));
		for (file in list('$modDir/data/characters'))
			if (isExt(file, 'xml')) safe(file, function() importCharacter(file));
		for (file in list('$modDir/data/stages'))
			if (isExt(file, 'xml')) safe(file, function() importStage(file));

		var songs:Array<CodenameSong> = [];
		for (song in list('$modDir/songs'))
			if (isDir('$modDir/songs/$song/charts'))
				safe(song, function() { songs.push(importSong(song)); });
		safe('weeks', function() importWeeks(songs));

		if (warnings.length > 0) save('_codename_log.txt', warnings.join('\n'));
	}

	static function importPack(folder:String):Void
	{
		var title = folder;
		var description = 'Mod da Codename Engine';
		var ini = '$modDir/data/config/modpack.ini';
		if (FileSystem.exists(ini))
		{
			for (line in File.getContent(ini).split('\n'))
			{
				var at = line.indexOf('=');
				if (at < 0) continue;
				var key = line.substr(0, at).trim().toUpperCase();
				var value = line.substr(at + 1).trim().replace('"', '');
				if (key == 'NAME') title = value;
				if (key == 'DESCRIPTION') description = value;
			}
		}
		saveJson('pack.json', {name: title, description: description, restart: false, runsGlobally: false, color: [178, 101, 189]});
	}

	// ---------------- PERSONAGENS ----------------

	static function importCharacter(file:String):Void
	{
		var id = Path.withoutExtension(file);
		var xml = readXml('$modDir/data/characters/$file');
		var isPlayer = str(xml, 'isPlayer', 'false') == 'true';
		var camX = num(xml, 'camx', 0);
		var icon = str(xml, 'icon', id);
		copy('$modDir/images/icons/$icon/icon.png', 'images/icons/$icon.png');

		saveJson('characters/$id.json', {
			animations: anims(xml),
			image: 'characters/' + str(xml, 'sprite', id),
			scale: num(xml, 'scale', 1),
			sing_duration: num(xml, 'holdTime', 4),
			healthicon: icon,
			position: [num(xml, 'x', 0), num(xml, 'y', 0)],
			camera_position: [isPlayer ? -camX : camX, num(xml, 'camy', 0)], // o Psych inverte o X do player
			flip_x: str(xml, 'flipX', 'false') == 'true',
			no_antialiasing: str(xml, 'antialiasing', 'true') == 'false',
			healthbar_colors: color(xml.get('color'), [161, 161, 161]),
			vocals_file: '',
			_editor_isPlayer: isPlayer
		});
	}

	static function anims(node:Xml):Array<Dynamic>
	{
		var out:Array<Dynamic> = [];
		for (a in node.elements())
		{
			if (a.nodeName != 'anim') continue;
			out.push({
				anim: str(a, 'name', 'idle'),
				name: str(a, 'anim', ''),
				fps: Std.int(num(a, 'fps', 24)),
				loop: str(a, 'loop', 'false') == 'true',
				indices: indices(a.get('indices')),
				offsets: [Std.int(num(a, 'x', 0)), Std.int(num(a, 'y', 0))]
			});
		}
		return out;
	}

	// aceita "0,1,2" e "0..14"
	static function indices(value:String):Array<Int>
	{
		var out:Array<Int> = [];
		if (value == null) return out;
		for (part in value.split(','))
		{
			var range = part.trim().split('..');
			var first = Std.parseInt(range[0]);
			if (first == null) continue;
			var last = range.length > 1 ? Std.parseInt(range[1]) : first;
			if (last == null) last = first;
			var dir = last < first ? -1 : 1;
			var i:Int = first;
			while (i != last + dir)
			{
				out.push(i);
				i += dir;
			}
		}
		return out;
	}

	// ---------------- STAGES ----------------

	static function importStage(file:String):Void
	{
		var xml = readXml('$modDir/data/stages/$file');
		var objects:Array<Dynamic> = [];
		var chars:Map<String, Xml> = new Map();
		readStageNodes(xml, str(xml, 'folder', ''), 3, objects, chars);
		for (group in ['gfGroup', 'dadGroup', 'boyfriendGroup'])
			if (!chars.exists(group)) objects.push({type: group});

		saveJson('stages/' + Path.withoutExtension(file) + '.json', {
			directory: '',
			defaultZoom: num(xml, 'zoom', 1.05),
			stageUI: 'normal',
			boyfriend: position(chars.get('boyfriendGroup'), 770, 100),
			girlfriend: position(chars.get('gfGroup'), 400, 130),
			opponent: position(chars.get('dadGroup'), 100, 100),
			hide_girlfriend: false,
			camera_boyfriend: cameraOffset(chars.get('boyfriendGroup')),
			camera_opponent: cameraOffset(chars.get('dadGroup')),
			camera_girlfriend: cameraOffset(chars.get('gfGroup')),
			camera_speed: 1,
			objects: objects
		});
	}

	// filters do Psych: 1 = low quality, 2 = high quality, 3 = ambos
	static function readStageNodes(parent:Xml, folder:String, filters:Int, objects:Array<Dynamic>, chars:Map<String, Xml>):Void
	{
		for (node in parent.elements())
		{
			var group:String = null;
			switch (node.nodeName)
			{
				case 'high-memory': readStageNodes(node, folder, 2, objects, chars);
				case 'low-memory': readStageNodes(node, folder, 1, objects, chars);
				case 'boyfriend' | 'bf' | 'player': group = 'boyfriendGroup';
				case 'dad' | 'opponent': group = 'dadGroup';
				case 'girlfriend' | 'gf': group = 'gfGroup';
				case 'sprite' | 'spr' | 'sparrow': objects.push(stageSprite(node, folder, filters));
				case 'solid' | 'box': objects.push(stageSolid(node, filters));
				default: warnings.push('stage: no <' + node.nodeName + '> nao convertido');
			}
			if (group != null)
			{
				chars.set(group, node);
				objects.push({type: group});
			}
		}
	}

	static function stageSprite(node:Xml, folder:String, filters:Int):Dynamic
	{
		var sprite = str(node, 'sprite', str(node, 'name', ''));
		var image = folder + sprite;
		if (!FileSystem.exists('$modDir/images/$image.png'))
		{
			warnings.push('stage: "$image" nao esta no mod, usando "$sprite" do jogo base');
			image = sprite;
		}

		var scale = num(node, 'scale', 1);
		var scaleX = num(node, 'scalex', scale);
		var scaleY = num(node, 'scaley', scale);
		var x = num(node, 'x', 0);
		var y = num(node, 'y', 0);

		// o Psych sempre faz updateHitbox(); compensa quando a Codename nao fazia
		if (str(node, 'updateHitbox', 'false') != 'true' && (scaleX != 1 || scaleY != 1))
		{
			var size = frameSize('$modDir/images/$image');
			if (size != null)
			{
				x -= size[0] * (scaleX - 1) / 2;
				y -= size[1] * (scaleY - 1) / 2;
			}
		}

		var animated = FileSystem.exists('$modDir/images/$image.xml') || FileSystem.exists('$modDir/images/$image.txt');
		var scroll = num(node, 'scroll', 1);
		var object:Dynamic = {
			type: animated ? 'animatedSprite' : 'sprite',
			name: str(node, 'name', sprite),
			image: image,
			x: x,
			y: y,
			scale: [scaleX, scaleY],
			scroll: [num(node, 'scrollx', scroll), num(node, 'scrolly', scroll)],
			color: str(node, 'color', '#FFFFFF'),
			alpha: num(node, 'alpha', 1),
			angle: num(node, 'angle', 0),
			flipX: str(node, 'flipX', 'false') == 'true',
			flipY: str(node, 'flipY', 'false') == 'true',
			antialiasing: str(node, 'antialiasing', 'true') != 'false',
			filters: filters
		};

		if (animated)
		{
			var frames = anims(node);
			if (frames.length == 0)
				frames.push({anim: 'idle', name: '', fps: 24, loop: true, indices: [], offsets: [0, 0]});
			if (str(node, 'type', '') != '')
				for (a in frames) a.loop = true;
			object.animations = frames;
			object.firstAnim = frames[0].anim;
		}
		return object;
	}

	static function stageSolid(node:Xml, filters:Int):Dynamic
	{
		var scroll = num(node, 'scroll', 1);
		return {
			type: 'square',
			name: str(node, 'name', 'solid'),
			x: num(node, 'x', 0),
			y: num(node, 'y', 0),
			scale: [num(node, 'width', 1), num(node, 'height', 1)],
			scroll: [num(node, 'scrollx', scroll), num(node, 'scrolly', scroll)],
			color: str(node, 'color', '#000000'),
			alpha: num(node, 'alpha', 1),
			angle: num(node, 'angle', 0),
			filters: filters
		};
	}

	// tamanho do frame: pelo atlas XML ou pelo cabecalho do PNG
	static function frameSize(base:String):Array<Float>
	{
		if (FileSystem.exists('$base.xml'))
		{
			var first = readXml('$base.xml').firstElement();
			if (first == null) return null;
			return [num(first, 'frameWidth', num(first, 'width', 0)), num(first, 'frameHeight', num(first, 'height', 0))];
		}
		if (!FileSystem.exists('$base.png')) return null;
		var input = File.read('$base.png', true);
		var head = input.read(24);
		input.close();
		var read32 = function(at:Int):Int
			return (head.get(at) << 24) | (head.get(at + 1) << 16) | (head.get(at + 2) << 8) | head.get(at + 3);
		return [read32(16), read32(20)];
	}

	static function position(node:Xml, x:Float, y:Float):Array<Float>
		return node == null ? [x, y] : [num(node, 'x', x), num(node, 'y', y)];

	static function cameraOffset(node:Xml):Array<Float>
		return node == null ? [0.0, 0.0] : [num(node, 'camxoffset', 0), num(node, 'camyoffset', 0)];

	// ---------------- MUSICAS E CHARTS ----------------

	static function importSong(folder:String):CodenameSong
	{
		var base = '$modDir/songs/$folder';
		var id = format(folder);
		var meta:Dynamic = {};
		if (FileSystem.exists('$base/meta.json'))
			meta = readJson('$base/meta.json');

		var name:String = meta.displayName;
		if (name == null || format(name) != id) name = folder;

		if (!copy('$base/song/Inst.ogg', 'songs/$id/Inst.ogg'))
			warnings.push('$folder: song/Inst.ogg nao encontrado');
		copy('$base/song/Voices.ogg', 'songs/$id/Voices.ogg');

		var diffs:Array<String> = [];
		for (file in list('$base/charts'))
		{
			if (!isExt(file, 'json')) continue;
			var diff = Path.withoutExtension(file);
			var suffix = format(diff) == 'normal' ? '' : '-' + format(diff);
			var target = 'data/$id/$id$suffix.json';
			diffs.push(diff);
			if (!FileSystem.exists('$modDir/$target'))
				safe('$folder/$file', function() convertChart(base, id, name, file, meta, target));
		}

		return {
			id: id,
			name: name,
			icon: meta.icon != null ? meta.icon : 'face',
			color: color(meta.color, [146, 113, 253]),
			diffs: diffs
		};
	}

	static function convertChart(base:String, id:String, name:String, file:String, meta:Dynamic, target:String):Void
	{
		var chart:Dynamic = readJson('$base/charts/$file');
		if (chart.strumLines == null)
		{
			warnings.push('$id/$file: nao e um chart da Codename');
			return;
		}
		if (meta.bpm == null && chart.meta != null) meta = chart.meta;

		var lines:Array<Dynamic> = chart.strumLines;
		var noteTypes:Array<String> = chart.noteTypes != null ? chart.noteTypes : [];
		var speed:Float = chart.scrollSpeed != null ? chart.scrollSpeed : 1;
		var startBpm:Float = meta.bpm != null ? meta.bpm : 100;

		// primeira strumline de cada tipo: 0 oponente, 1 player, 2 extra/GF
		var found:Map<Int, Dynamic> = new Map();
		for (line in lines)
			if (!found.exists(Std.int(line.type))) found.set(Std.int(line.type), line);
		var player = firstCharacter(found.get(1), 'bf');
		var opponent = firstCharacter(found.get(0), 'dad');
		var gf = firstCharacter(found.get(2), 'gf');
		if (found.exists(1)) copyVocals(base, id, found.get(1), player, 'Player');
		if (found.exists(0)) copyVocals(base, id, found.get(0), opponent, 'Opponent');

		for (line in lines)
		{
			var keys:Int = line.keyCount != null ? Std.int(line.keyCount) : 4;
			if ((line.type == 0 || line.type == 1) && keys != 4)
			{
				var aviso = 'AVISO: $id/$file usa $keys teclas, mas este importador so suporta 4. O chart pode ficar errado.';
				trace('[Codename] $aviso');
				warnings.push(aviso);
				break;
			}
		}

		// notas: no psych_v1, 0-3 = player e 4-7 = oponente
		var notes:Array<Array<Dynamic>> = [];
		var lost = 0;
		for (line in lines)
		{
			var side = Std.int(line.type);
			var lineNotes:Array<Dynamic> = line.notes != null ? line.notes : [];
			if (side == 2 && line != found.get(2))
			{
				lost += lineNotes.length;
				continue;
			}
			for (note in lineNotes)
			{
				var lane = Std.int(note.id);
				if (lane < 0 || lane > 3)
				{
					lost++;
					continue;
				}
				var index:Int = note.type != null ? Std.int(note.type) : 0;
				var kind:String = index > 0 && index <= noteTypes.length ? noteTypes[index - 1] : '';
				if (kind == 'Alt Anim Note') kind = 'Alt Animation';
				if (kind == 'No Anim Note') kind = 'No Animation';
				if (side == 2) kind = 'GF Sing';
				var hit:Float = note.time;
				var sustain:Float = note.sLen != null ? note.sLen : 0;
				notes.push([hit, side == 1 ? lane : lane + 4, sustain, kind]);
			}
		}
		if (lost > 0) warnings.push('$id/$file: $lost notas ignoradas (mais de 4 teclas ou strumline extra)');
		ArraySort.sort(notes, function(a, b) return Reflect.compare(a[0], b[0]));

		// eventos (locais do chart + globais do events.json)
		var local:Array<Dynamic> = chart.events != null ? chart.events : [];
		var events = local.copy();
		if (FileSystem.exists('$base/events.json'))
		{
			var extra:Array<Dynamic> = readJson('$base/events.json').events;
			if (extra != null) events = events.concat(extra);
		}
		ArraySort.sort(events, function(a, b) return Reflect.compare(a.time, b.time));

		var output:Array<Dynamic> = [];
		var changes:Array<{time:Float, kind:String, value:Dynamic}> = [];
		var bpm = startBpm;
		var cameraLocked = false;

		function add(time:Float, event:String, v1:Dynamic, v2:Dynamic):Void
		{
			var entry:Array<Dynamic> = [time, [[event, text(v1), text(v2)]]];
			output.push(entry);
		}

		for (event in events)
		{
			var time:Float = event.time;
			var p:Array<Dynamic> = event.params != null ? event.params : [];
			switch (Std.string(event.name))
			{
				case 'Camera Movement':
					changes.push({time: time, kind: 'camera', value: p[0]});
					// um pouco antes, para o sectionHit ja encontrar a camera solta
					if (cameraLocked) add(time - 20, 'Camera Follow Pos', '', '');
					cameraLocked = false;
				case 'BPM Change' | 'Continuous BPM Change':
					bpm = p[0];
					changes.push({time: time, kind: 'bpm', value: p[0]});
				case 'Time Signature Change':
					changes.push({time: time, kind: 'beats', value: p[0]});
				case 'Alt Animation Toggle':
					changes.push({time: time, kind: 'alt', value: p});
				case 'Camera Position':
					add(time, 'Camera Follow Pos', p[0], p[1]);
					cameraLocked = true;
				case 'Add Camera Zoom':
					var amount:Float = p[0];
					var hud = p[1] == 'camHUD';
					add(time, 'Add Camera Zoom', hud ? 0.0 : amount, hud ? amount : 0.0);
				case 'Camera Bop':
					var power:Float = p[0] != null ? p[0] : 1;
					add(time, 'Add Camera Zoom', 0.015 * power, 0.03 * power);
				case 'Play Animation':
					var line:Dynamic = lines[Std.int(p[0])];
					var who = line == null || line.type == 0 ? 'dad' : (line.type == 1 ? 'bf' : 'gf');
					add(time, 'Play Animation', p[1], who);
				case 'Scroll Speed Change':
					var value:Float = p[1];
					var multiplier:Float = p[5] == true ? value : value / speed;
					var duration:Float = p[0] == true ? seconds(p[2], bpm) : 0;
					add(time, 'Change Scroll Speed', multiplier, duration);
				case 'Camera Flash':
					var rgb:Int = p[1] != null ? Std.int(p[1]) : 0xFFFFFF;
					var length:Float = seconds(p[2], bpm);
					save('custom_events/CNE Flash.lua', FLASH_LUA);
					add(time, 'CNE Flash', length + ',' + StringTools.hex(rgb & 0xFFFFFF, 6), p[3]);
				case 'Camera Zoom':
					var mode = p[7] == true ? 'mult' : (p[6] == 'stage' ? 'stage' : 'direct');
					var tween:Float = p[0] == true ? seconds(p[3], bpm) : 0;
					var zoom:Float = p[1];
					save('custom_events/CNE Zoom.lua', ZOOM_LUA);
					add(time, 'CNE Zoom', zoom + ',' + tween + ',' + mode, p[2]);
				case 'HScript Call' | 'Camera Modulo Change':
					warnings.push('$id/$file: evento "' + event.name + '" sem equivalente, ignorado');
				default:
					add(time, event.name, p[0], p[1]);
			}
		}

		// secoes: cortadas em cada compasso, troca de camera ou de BPM
		var end:Float = 0;
		for (n in notes)
		{
			var start:Float = n[0];
			var length:Float = n[2];
			end = Math.max(end, start + length);
		}
		for (c in changes) end = Math.max(end, c.time);

		var sections:Array<Dynamic> = [];
		var time = 0.0;
		var beats:Float = meta.beatsPerMeasure != null ? meta.beatsPerMeasure : 4;
		var curBpm:Float = startBpm > 0 ? startBpm : 100;
		var used = 0;  // steps ja usados no compasso atual
		var focus = 0; // strumline que a camera segue
		var noteAt = 0;
		var changeAt = 0;
		var newBpm = false;
		var altDad = false;
		var altBf = false;

		while (sections.length == 0 || noteAt < notes.length || time <= end)
		{
			while (changeAt < changes.length && changes[changeAt].time <= time + 7500 / curBpm)
			{
				var change = changes[changeAt++];
				switch (change.kind)
				{
					case 'camera':
						focus = Std.int(change.value);
					case 'bpm':
						if (change.value > 0)
						{
							curBpm = change.value;
							newBpm = true;
						}
					case 'beats':
						beats = change.value;
						used = 0;
					case 'alt':
						var alt:Array<Dynamic> = change.value;
						var line:Dynamic = lines[Std.int(alt[2])];
						if (line != null && line.type == 1) altBf = alt[0] == true;
						else altDad = alt[0] == true;
					default:
				}
			}

			var step = 15000 / curBpm;
			var measure = Std.int(Math.max(1, Math.round(beats * 4)));
			var steps = measure - used;
			if (changeAt < changes.length)
			{
				var until = Math.round((changes[changeAt].time - time) / step);
				if (until > 0 && until < steps) steps = until;
			}
			var next = time + steps * step;

			var inside:Array<Array<Dynamic>> = [];
			while (noteAt < notes.length && notes[noteAt][0] < next - 1)
				inside.push(notes[noteAt++]);

			var side = lines[focus] != null ? Std.int(lines[focus].type) : 0;
			var mustHit = side == 1;
			var gfSection = false;
			var hasBf = false;
			var hasDad = false;
			for (n in inside)
			{
				if (altBf && n[1] < 4 && n[3] == '') n[3] = 'Alt Animation';
				if (n[3] == 'GF Sing') continue;
				if (n[1] < 4) hasBf = true;
				else hasDad = true;
			}
			// camera na GF sem fazer a GF cantar as notas dos outros
			if (side == 2 && (!hasDad || !hasBf))
			{
				gfSection = true;
				mustHit = hasDad;
			}

			var section:Dynamic = {
				sectionNotes: inside,
				sectionBeats: steps / 4,
				mustHitSection: mustHit,
				gfSection: gfSection,
				altAnim: altDad,
				changeBPM: newBpm,
				bpm: curBpm
			};
			sections.push(section);
			newBpm = false;
			used = (used + steps) % measure;
			time = next;
		}

		var voices = false;
		for (sound in list('$base/song'))
			if (sound.startsWith('Voices')) voices = true;

		saveJson(target, {
			song: name,
			notes: sections,
			events: output,
			bpm: startBpm,
			needsVoices: voices && meta.needsVoices != false,
			speed: speed,
			offset: 0,
			player1: player,
			player2: opponent,
			gfVersion: gf,
			stage: chart.stage != null ? chart.stage : 'stage',
			format: 'psych_v1'
		});
	}

	static function firstCharacter(line:Dynamic, fallback:String):String
	{
		if (line == null || line.characters == null) return fallback;
		var names:Array<String> = line.characters;
		return names.length > 0 ? names[0] : fallback;
	}

	static function copyVocals(base:String, id:String, line:Dynamic, character:String, target:String):Void
	{
		var options:Array<String> = [line.vocalsSuffix, '-$character', '-$target'];
		for (option in options)
		{
			if (option == null || option == '') continue;
			var suffix = option.startsWith('-') ? option : '-$option';
			if (copy('$base/song/Voices$suffix.ogg', 'songs/$id/Voices-$target.ogg')) return;
		}
	}

	static function seconds(steps:Float, bpm:Float):Float
		return steps * 15 / bpm;

	// ---------------- WEEKS ----------------

	static function importWeeks(songs:Array<CodenameSong>):Void
	{
		var dir = '$modDir/data/weeks/weeks';
		var used:Map<String, Bool> = new Map();
		var order:Array<String> = [];
		var menuChars = ['dad', 'spooky', 'pico', 'mom', 'parents-christmas', 'senpai', 'tankman', 'bf', 'gf'];

		var names:Array<String> = [];
		var listed = '$modDir/data/weeks/weeks.txt';
		if (FileSystem.exists(listed))
		{
			for (line in File.getContent(listed).split('\n'))
				if (FileSystem.exists('$dir/${line.trim()}.xml')) names.push(line.trim());
		}
		for (file in list(dir))
			if (isExt(file, 'xml') && !names.contains(Path.withoutExtension(file)))
				names.push(Path.withoutExtension(file));

		for (name in names)
		{
			var xml = readXml('$dir/$name.xml');
			var picked:Array<CodenameSong> = [];
			for (node in xml.elements())
			{
				if (node.nodeName != 'song' || node.firstChild() == null) continue;
				var wanted = format(node.firstChild().nodeValue.trim());
				for (song in songs)
				{
					if (song.id != wanted) continue;
					picked.push(song);
					used.set(song.id, true);
				}
			}
			if (picked.length == 0) continue;

			var chars:Array<String> = [];
			for (c in str(xml, 'chars', 'dad,bf,gf').split(','))
				chars.push(menuChars.contains(c.trim()) ? c.trim() : '');
			while (chars.length < 3) chars.push('');

			var week = '$modId-$name';
			copy('$modDir/images/menus/storymenu/weeks/' + str(xml, 'sprite', name) + '.png', 'images/storymenu/$week.png');
			saveWeek(week, str(xml, 'name', name), picked, chars, false);
			order.push(week);
		}

		var rest = [for (song in songs) if (!used.exists(song.id)) song];
		if (rest.length > 0)
		{
			saveWeek('$modId-freeplay', 'Freeplay', rest, ['', 'bf', 'gf'], true);
			order.push('$modId-freeplay');
		}
		if (order.length > 0) save('weeks/weekList.txt', order.join('\n'));
	}

	static function saveWeek(file:String, title:String, songs:Array<CodenameSong>, chars:Array<String>, freeplayOnly:Bool):Void
	{
		var entries:Array<Dynamic> = [];
		var diffs:Array<String> = [];
		for (song in songs)
		{
			var entry:Array<Dynamic> = [song.name, song.icon, song.color];
			entries.push(entry);
			for (diff in song.diffs)
			{
				var label = diff.charAt(0).toUpperCase() + diff.substr(1);
				if (!diffs.contains(label)) diffs.push(label);
			}
		}
		var rank = function(d:String):Int
		{
			var i = ['Easy', 'Normal', 'Hard'].indexOf(d);
			return i < 0 ? 3 : i;
		};
		ArraySort.sort(diffs, function(a, b) return rank(a) - rank(b));

		saveJson('weeks/$file.json', {
			songs: entries,
			weekCharacters: chars,
			weekBackground: 'stage',
			weekBefore: '',
			storyName: title,
			weekName: title,
			freeplayColor: [146, 113, 253],
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			hideStoryMode: freeplayOnly,
			hideFreeplay: false,
			difficulties: diffs.join(',')
		});
	}

	// ---------------- AJUDANTES ----------------

	static function safe(label:String, task:Void->Void):Void
	{
		try
		{
			task();
		}
		catch (e:Dynamic)
		{
			trace('[Codename] $label: $e');
			warnings.push('$label: $e');
		}
	}

	static function list(path:String):Array<String>
		return isDir(path) ? FileSystem.readDirectory(path) : [];

	static function isDir(path:String):Bool
		return FileSystem.exists(path) && FileSystem.isDirectory(path);

	static function isExt(file:String, ext:String):Bool
		return Path.extension(file).toLowerCase() == ext;

	// igual ao Paths.formatToSongPath do Psych
	static function format(path:String):String
	{
		var s = path.replace(' ', '-');
		s = ~/[~&;:<>#]/g.replace(s, '-');
		s = ~/[.,'"%?!]/g.replace(s, '');
		return s.trim().toLowerCase();
	}

	static function readJson(path:String):Dynamic
	{
		var content = File.getContent(path);
		var start = content.indexOf('{'); // pula BOM
		return Json.parse(start > 0 ? content.substr(start) : content);
	}

	static function readXml(path:String):Xml
	{
		var content = File.getContent(path);
		var start = content.indexOf('<'); // pula BOM
		return Xml.parse(start > 0 ? content.substr(start) : content).firstElement();
	}

	static function str(node:Xml, key:String, fallback:String):String
	{
		var value = node.get(key);
		return value == null ? fallback : value;
	}

	static function num(node:Xml, key:String, fallback:Float):Float
	{
		var value = node.get(key);
		if (value == null) return fallback;
		var parsed = Std.parseFloat(value);
		return Math.isNaN(parsed) ? fallback : parsed;
	}

	static function text(value:Dynamic):String
		return value == null ? '' : Std.string(value);

	static function color(value:String, fallback:Array<Int>):Array<Int>
	{
		if (value == null) return fallback;
		var hex = value.replace('#', '').replace('0x', '');
		if (hex.length == 8) hex = hex.substr(2);
		var n = Std.parseInt('0x$hex');
		return n == null ? fallback : [(n >> 16) & 0xFF, (n >> 8) & 0xFF, n & 0xFF];
	}

	static function save(relative:String, content:String):Void
	{
		var path = '$modDir/$relative';
		if (FileSystem.exists(path)) return;
		makeDir(Path.directory(path));
		File.saveContent(path, content);
	}

	static function saveJson(relative:String, data:Dynamic):Void
		save(relative, Json.stringify(data, null, '\t'));

	static function copy(source:String, relative:String):Bool
	{
		var path = '$modDir/$relative';
		if (FileSystem.exists(path)) return true;
		if (!FileSystem.exists(source)) return false;
		makeDir(Path.directory(path));
		File.copy(source, path);
		return true;
	}

	static function makeDir(path:String):Void
	{
		if (!FileSystem.exists(path)) FileSystem.createDirectory(path);
	}
}
#end
