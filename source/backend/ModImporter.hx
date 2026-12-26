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
	public static function run(modsPath:String)
	{
		#if sys
		if(!FileSystem.exists(modsPath)) return;
		for (mod in FileSystem.readDirectory(modsPath))
		{
			var root:String = '$modsPath/$mod';
			if(!FileSystem.isDirectory(root)) continue;

			var songs:Array<Array<Dynamic>> = [];
			var diffs:Array<String> = [];

			// V-Slice: data/songs/<id>/<id>-chart.json
			for (id in folders('$root/data/songs'))
				attempt(id, function() vslice(root, id, songs, diffs));

			// Codename: songs/<nome>/charts/<dificuldade>.json
			for (id in folders('$root/songs'))
				if(FileSystem.exists('$root/songs/$id/charts'))
					attempt(id, function() codename(root, id, songs, diffs));

			if(songs.length > 0) writeWeek(root, mod, songs, diffs);
		}
		#end
	}

	#if sys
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
		var play:Dynamic = meta.playData;
		var chars:Dynamic = play.characters;
		var song:String = format(id);

		var bpms:Array<Array<Float>> = [for (c in (meta.timeChanges : Array<Dynamic>)) [c.t, c.bpm]];
		var focus:Array<Array<Float>> = [];
		if(chart.events != null)
			for (e in (chart.events : Array<Dynamic>))
				if(e.e == 'FocusCamera')
				{
					var who:Dynamic = e.v;
					if(who != null && !Std.isOfType(who, Int)) who = Reflect.field(who, 'char');
					if(who != null) focus.push([e.t, Std.parseInt(Std.string(who)) == 0 ? 1 : 0]);
				}

		var found:Array<String> = Reflect.fields(chart.notes);
		for (diff in found)
		{
			var notes:Array<Array<Dynamic>> = [];
			for (n in (Reflect.field(chart.notes, diff) : Array<Dynamic>))
			{
				var data:Int = n.d;
				if(data < 0 || data > 7) continue;
				var length:Float = n.l == null ? 0 : n.l;
				var kind:String = n.k == null ? '' : n.k;
				var note:Array<Dynamic> = [n.t, data, length, kind];
				notes.push(note);
			}
			var speed:Dynamic = chart.scrollSpeed == null ? null : Reflect.field(chart.scrollSpeed, diff);
			if(speed == null && chart.scrollSpeed != null) speed = Reflect.field(chart.scrollSpeed, 'default');

			writeChart(root, song, diff, notes, bpms, focus, {
				player1: chars.player, player2: chars.opponent, gfVersion: chars.girlfriend,
				stage: stageName(play.stage), speed: speed == null ? 1.5 : speed
			});
		}

		var audio:String = '$root/songs/$id';
		var target:String = '$root/songs/$song';
		if(FileSystem.exists(audio))
		{
			makeDir(target);
			copy('$audio/Inst.ogg', '$target/Inst.ogg');
			copy('$audio/Voices.ogg', '$target/Voices.ogg');
			copy('$audio/Voices-${chars.player}.ogg', '$target/Voices-Player.ogg');
			copy('$audio/Voices-${chars.opponent}.ogg', '$target/Voices-Opponent.ogg');
		}
		addSong(songs, diffs, meta.songName == null ? id : song, chars.opponent, found);
	}

	static function codename(root:String, id:String, songs:Array<Array<Dynamic>>, diffs:Array<String>)
	{
		var base:String = '$root/songs/$id';
		var meta:Dynamic = FileSystem.exists('$base/meta.json') ? read('$base/meta.json') : {};
		var song:String = format(id);
		var found:Array<String> = [];
		var icon:String = meta.icon == null ? 'face' : meta.icon;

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

				for (n in (line.notes : Array<Dynamic>))
				{
					var column:Int = n.id;
					if(column < 0 || column > 3) continue;
					var type:Int = n.type == null ? 0 : n.type;
					var kind:String = type > 0 && type <= types.length ? types[type - 1] : '';
					var length:Float = n.sLen == null ? 0 : n.sLen;
					var note:Array<Dynamic> = [n.time, side == 1 ? column : column + 4, length, kind];
					notes.push(note);
				}
			}

			var bpm:Float = meta.bpm == null ? 100 : meta.bpm;
			var bpms:Array<Array<Float>> = [[0, bpm]];
			var focus:Array<Array<Float>> = [];
			if(chart.events != null)
				for (e in (chart.events : Array<Dynamic>))
				{
					if(e.name == 'BPM Change') bpms.push([e.time, e.params[0]]);
					else if(e.name == 'Camera Movement')
					{
						var index:Int = e.params[0];
						if(index >= 0 && index < lines.length) focus.push([e.time, lines[index].type == 1 ? 1 : 0]);
					}
				}

			writeChart(root, song, diff, notes, bpms, focus, {
				player1: player1, player2: player2, gfVersion: gf,
				stage: chart.stage == null ? 'stage' : chart.stage,
				speed: chart.scrollSpeed == null ? 1.5 : chart.scrollSpeed
			});
			found.push(diff);
		}
		if(found.length == 0) return;

		var target:String = '$root/songs/$song';
		makeDir(target);
		copy('$base/song/Inst.ogg', '$target/Inst.ogg');
		copy('$base/song/Voices.ogg', '$target/Voices.ogg');
		addSong(songs, diffs, song, icon, found);
	}

	static function writeChart(root:String, song:String, diff:String, notes:Array<Array<Dynamic>>,
		bpms:Array<Array<Float>>, focus:Array<Array<Float>>, info:Dynamic)
	{
		var folder:String = '$root/data/$song';
		var path:String = '$folder/$song${diff == 'normal' ? '' : '-' + diff}.json';
		if(FileSystem.exists(path)) return;

		notes.sort(function(a, b) return Reflect.compare((a[0] : Float), (b[0] : Float)));
		bpms.sort(function(a, b) return Reflect.compare(a[0], b[0]));
		focus.sort(function(a, b) return Reflect.compare(a[0], b[0]));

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
		File.saveContent(path, Json.stringify({
			format: 'psych_v1', song: song, notes: sections, events: [], needsVoices: true, offset: 0,
			bpm: bpms.length > 0 ? bpms[0][1] : 100, speed: info.speed,
			player1: info.player1, player2: info.player2, gfVersion: info.gfVersion, stage: info.stage
		}));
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
	#end
}
