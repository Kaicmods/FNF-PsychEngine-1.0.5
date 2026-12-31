package substates;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

// Mostra os dialogos .json de mods V-Slice (data/dialogue/*/<musica>.json) antes da musica.
class ModDialogueSubState extends MusicBeatSubstate
{
	var lines:Array<Dynamic>;
	var done:Void->Void;
	var index:Int = -1;
	var fullText:String = '';
	var timer:Float = 0;
	var speaker:FlxText;
	var body:FlxText;

	public static function find(song:String):Array<Dynamic>
	{
		#if (MODS_ALLOWED && sys)
		var root:String = Paths.mods(Mods.currentModDirectory + '/data/dialogue');
		if(!FileSystem.exists(root)) return null;
		for (folder in FileSystem.readDirectory(root))
		{
			var path:String = '$root/$folder/$song.json';
			if(!FileSystem.exists(path)) continue;
			try
			{
				var text:String = File.getContent(path);
				var data:Dynamic = haxe.Json.parse(text.substring(text.indexOf('{'), text.lastIndexOf('}') + 1));
				var list:Array<Dynamic> = data.dialogue;
				if(list != null && list.length > 0) return list;
			}
			catch(e:Dynamic) trace('Dialogo com erro em $path: $e');
		}
		#end
		return null;
	}

	public function new(lines:Array<Dynamic>, camera:FlxCamera, done:Void->Void)
	{
		super();
		this.lines = lines;
		this.done = done;
		this.cameras = [camera];

		var box:FlxSprite = new FlxSprite(40, FlxG.height - 260).makeGraphic(FlxG.width - 80, 220, FlxColor.BLACK);
		box.alpha = 0.85;
		add(box);

		speaker = new FlxText(70, box.y + 14, FlxG.width - 140, '', 24);
		speaker.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.YELLOW, LEFT);
		add(speaker);

		body = new FlxText(70, box.y + 52, FlxG.width - 140, '', 32);
		body.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, LEFT);
		add(body);

		var hint:FlxText = new FlxText(70, box.y + 188, FlxG.width - 140, 'ENTER: continuar  |  ESC: pular', 16);
		hint.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.GRAY, RIGHT);
		add(hint);

		for (member in members) member.cameras = [camera];
		next();
	}

	function next()
	{
		index++;
		if(index >= lines.length)
		{
			finish();
			return;
		}
		var line:Dynamic = lines[index];
		var value:Dynamic = line.text;
		fullText = Std.isOfType(value, Array) ? (value : Array<Dynamic>).join(' ') : Std.string(value);
		speaker.text = line.speaker == 'player' ? 'Jogador' : 'Oponente';
		body.text = '';
		timer = 0;
	}

	function finish()
	{
		close();
		done();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(index >= lines.length) return;

		timer += elapsed;
		var typing:Bool = body.text.length < fullText.length;
		if(typing) body.text = fullText.substr(0, Std.int(timer * 35));

		if(controls.BACK)
		{
			index = lines.length;
			finish();
		}
		else if(controls.ACCEPT)
		{
			if(typing) { body.text = fullText; timer = fullText.length; }
			else next();
		}
	}
}
