package states.editors.content;

import backend.Song;
import haxe.Json;

// Exporta o chart para Psych Engine 0.7.3 e Codename Engine (não altera o chart aberto)
class ChartExport
{
	// a 0.7.3 só tem 4 teclas: charts de outra quantidade são juntados em 4
	public static function psych073(song:SwagSong, keys:Int):String
	{
		var out:Dynamic = Reflect.copy(song);
		Reflect.deleteField(out, 'format');
		Reflect.deleteField(out, 'mania');

		var sections:Array<Dynamic> = [];
		for (section in song.notes)
		{
			var copy:Dynamic = Reflect.copy(section);
			var result:Array<Dynamic> = [];
			var used:Map<String, Bool> = [];
			for (note in section.sectionNotes)
			{
				var data:Array<Dynamic> = (cast note : Array<Dynamic>).copy();
				// psych_v1: primeiro player | 0.7.3: primeiro quem a seção foca
				var player:Bool = data[1] < keys;
				var dir:Int = Std.int((Std.int(data[1]) % keys) * 4 / keys);
				data[1] = dir + (player == section.mustHitSection ? 0 : 4);

				var id:String = '${data[0]}_${data[1]}';
				if(used.exists(id)) continue;
				used.set(id, true);
				result.push(data);
			}
			copy.sectionNotes = result;
			sections.push(copy);
		}
		out.notes = sections;
		out.validScore = true;
		return Json.stringify({song: out}, '\t');
	}

	public static function codename(song:SwagSong, keys:Int):String
	{
		var types:Array<String> = [];
		var lines:Array<Array<Dynamic>> = [[], [], []]; // oponente, player, gf
		var events:Array<Dynamic> = [];
		var time:Float = 0;
		var bpm:Float = song.bpm;
		var focus:Int = -1;

		for (section in song.notes)
		{
			if(section.changeBPM == true && section.bpm > 0 && section.bpm != bpm)
			{
				bpm = section.bpm;
				events.push({time: time, name: 'BPM Change', params: ([bpm] : Array<Dynamic>)});
			}

			var target:Int = section.gfSection == true ? 2 : (section.mustHitSection ? 1 : 0);
			if(target != focus)
			{
				focus = target;
				events.push({time: time, name: 'Camera Movement', params: ([target] : Array<Dynamic>)});
			}

			for (raw in section.sectionNotes)
			{
				var note:Array<Dynamic> = cast raw;
				var player:Bool = note[1] < keys;
				var line:Int = player ? 1 : 0;
				if(!player && section.gfSection == true && !section.mustHitSection) line = 2;

				var type:String = note[3];
				if((type == null || type == '') && section.altAnim == true && !player) type = 'Alt Anim Note';

				var id:Int = 0;
				if(type != null && type != '')
				{
					if(!types.contains(type)) types.push(type);
					id = types.indexOf(type) + 1;
				}
				lines[line].push({time: note[0], id: Std.int(note[1]) % keys, sLen: note[2], type: id});
			}

			var beats:Float = section.sectionBeats > 0 ? section.sectionBeats : 4;
			time += beats * 60000 / bpm;
		}

		for (event in song.events)
		{
			var data:Array<Dynamic> = cast event;
			for (sub in (data[1] : Array<Dynamic>))
			{
				var values:Array<Dynamic> = cast sub;
				events.push({time: data[0], name: values[0], params: ([values[1], values[2]] : Array<Dynamic>)});
			}
		}
		events.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

		function strumLine(type:Int, character:String, position:String, notes:Array<Dynamic>):Dynamic
			return {type: type, characters: [character], position: position, notes: notes,
				visible: type != 2, keyCount: keys, vocalsSuffix: ''};

		return Json.stringify({
			codenameChart: true,
			stage: song.stage,
			scrollSpeed: song.speed,
			noteTypes: types,
			strumLines: [
				strumLine(0, song.player2, 'dad', lines[0]),
				strumLine(1, song.player1, 'boyfriend', lines[1]),
				strumLine(2, song.gfVersion, 'girlfriend', lines[2])
			],
			events: events
		}, '\t');
	}

	public static function codenameMeta(song:SwagSong, difficulty:String):String
		return Json.stringify({
			name: Paths.formatToSongPath(song.song), displayName: song.song, bpm: song.bpm,
			beatsPerMeasure: 4, stepsPerBeat: 4, needsVoices: song.needsVoices,
			icon: song.player2, color: '#9271FD', difficulties: [difficulty]
		}, '\t');
}
